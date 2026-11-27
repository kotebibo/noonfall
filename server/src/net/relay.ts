// The lockstep relay of contract C4. It owns each run's clock: every 1/30 s it closes a tick,
// merges the latest input of every slot into one row, appends the row to the run's log and
// broadcasts it. It never waits for a client and it never simulates: when the run is over it
// writes the log as a `.nfl` file and hands it on to be re-run headless, the only judge.
//
// The clock is injected, so tests close ticks without real time passing.

import { randomBytes } from "node:crypto";
import { writeFileSync } from "node:fs";
import { config } from "../config.ts";
import { encode, inputHash, loadoutHash, MAX_TICKS, RECORD_SIZE, TICK_RATE, type NflLog } from "./nfl.ts";
import { decodeClientFrame, encodeMessage, encodeTick, HASH_EVERY, parseClientMessage, ProtocolError } from "./protocol.ts";
import type { ClientMessage, Outcome, ServerMessage } from "./protocol.ts";
import { lobbyPlayers, Rooms, type Player, type Room } from "./rooms.ts";
import type { RunStore } from "./runs.ts";

export interface Clock {
  /** Milliseconds on a clock that never goes backwards. */
  now(): number;
  setTimer(fn: () => void, ms: number): unknown;
  clearTimer(timer: unknown): void;
}

export const realClock: Clock = {
  now: () => performance.now(),
  setTimer: (fn, ms) => setTimeout(fn, ms),
  clearTimer: (timer) => clearTimeout(timer as NodeJS.Timeout),
};

/** One player's socket, reduced to what the relay needs so tests can stand in for it. */
export interface Conn {
  send(data: string | Uint8Array): void;
  close(code: number, reason: string): void;
}

export const CLOSE_NORMAL = 1000;
/** The client broke the protocol (WebSocket "policy violation"). */
export const CLOSE_VIOLATION = 1008;
/** The same token opened another socket; this one gives way. */
export const CLOSE_REPLACED = 4001;
export const CLOSE_EXPIRED = 4002;

/** How many ticks a silent slot keeps its last record before it goes neutral. */
export const REPEAT_TICKS = 6;
/**
 * How long sockets stay open after `end`. Godot's WebSocketPeer drops every frame that arrives
 * in the same poll as a close frame, so the relay lets each client read `end` and close first.
 */
export const END_LINGER_MS = 2000;
/** The scheduled input lead announced in `start`. Advisory in version 1: the latest input wins. */
export const INPUT_LEAD = 3;
/** SPEC: rooms play the fixed kits. OPEN arrives with owned loadouts. */
const RUN_CLASS = 0;
const NEUTRAL = Buffer.alloc(RECORD_SIZE);

/** A closed run, as handed to the verifier. */
export interface FinishedRun {
  id: string;
  room: string;
  nflPath: string;
  /** The log's input hash as the relay computed it. */
  inputHash: string;
  seed: string;
  players: { slot: number; name: string; kit: string }[];
  /** Ticks in the log. */
  ticks: number;
  reason: "over" | "abandoned";
  /** What each client said its simulation ended with. */
  claims: { slot: number; tick: number; outcome: Outcome }[];
  /** Every state hash a client reported. */
  hashes: { slot: number; tick: number; hash: string }[];
}

interface Slot {
  player: Player;
  /** The latest INPUT since the previous close. */
  pending: Buffer | null;
  /** The last record the slot really sent. */
  last: Buffer;
  /** Consecutive ticks closed without an input from this slot. */
  missed: number;
  claim: { tick: number; outcome: Outcome } | null;
  /** The tick of the slot's newest HASH; a slot reports each tick at most once, in order. */
  hashedTo: number;
}

interface Run {
  id: string;
  room: Room;
  seed: Buffer;
  /** When `start` was sent, on the relay's clock. */
  t0: number;
  /** Ticks closed so far. */
  tick: number;
  slots: Slot[];
  rows: Buffer[];
  hashes: FinishedRun["hashes"];
  /** The first hash reported for each tick, to compare the others against. */
  firstHash: Map<number, string>;
  desynced: boolean;
  timer: unknown;
  ended: boolean;
}

export class Relay {
  rooms: Rooms;
  #clock: Clock;
  #store: RunStore;
  #onEnd: (run: FinishedRun) => void;
  #conns = new Map<Player, Conn>();
  #sessions = new Map<Conn, { room: Room; player: Player }>();
  #runs = new Map<Room, Run>();

  constructor(options: { store: RunStore; onEnd: (run: FinishedRun) => void; clock?: Clock }) {
    this.#clock = options.clock ?? realClock;
    this.#store = options.store;
    this.#onEnd = options.onEnd;
    this.rooms = new Rooms(() => this.#clock.now());
  }

  /** True when this token may open a socket now: its room is still a lobby. */
  admits(code: string, token: string): boolean {
    return this.rooms.authenticate(code, token)?.room.state === "lobby";
  }

  /** Attaches a player's socket to their room. Returns false, with the socket closed, when it is not admitted. */
  open(code: string, token: string, conn: Conn): boolean {
    const session = this.rooms.authenticate(code, token);
    if (!session || session.room.state !== "lobby") {
      conn.close(CLOSE_VIOLATION, "no lobby for this room and token");
      return false;
    }
    const { room, player } = session;
    const previous = this.#conns.get(player);
    if (previous) {
      this.#sessions.delete(previous);
      previous.close(CLOSE_REPLACED, "opened elsewhere");
    }
    this.#conns.set(player, conn);
    this.#sessions.set(conn, session);
    this.#send(player, { t: "hello", room: room.code, slot: player.slot });
    this.#lobby(room);
    return true;
  }

  /** A frame arrived on a socket: text is a control message, binary an INPUT or a HASH. */
  receive(conn: Conn, data: Uint8Array, isBinary: boolean): void {
    const session = this.#sessions.get(conn);
    if (!session) return;
    try {
      if (isBinary) this.#frame(session.room, session.player, data);
      else this.#message(session.room, session.player, parseClientMessage(Buffer.from(data).toString("utf8")));
    } catch (err) {
      if (!(err instanceof ProtocolError)) throw err;
      conn.close(CLOSE_VIOLATION, err.message);
      this.closed(conn);
    }
  }

  /** A socket closed. In a lobby the player leaves; in a run the slot stays and its inputs are substituted. */
  closed(conn: Conn): void {
    const session = this.#sessions.get(conn);
    if (!session) return;
    const { room, player } = session;
    this.#sessions.delete(conn);
    this.#conns.delete(player);
    const run = this.#runs.get(room);
    if (run) {
      this.#endIfDone(run);
    } else if (room.state === "lobby") {
      this.#leave(room, player);
      this.#lobby(room);
    }
  }

  /** Forgets stale rooms and closes any socket still sitting in one. Call it now and then. */
  sweep(): void {
    for (const room of this.rooms.sweep()) {
      for (const player of room.players) this.#disconnect(player, CLOSE_EXPIRED, "room expired");
    }
  }

  #send(player: Player, message: ServerMessage): void {
    this.#conns.get(player)?.send(encodeMessage(message));
  }

  #broadcast(room: Room, data: ServerMessage | Uint8Array): void {
    const payload = data instanceof Uint8Array ? data : encodeMessage(data);
    for (const player of room.players) this.#conns.get(player)?.send(payload);
  }

  #lobby(room: Room): void {
    if (room.state === "lobby") this.#broadcast(room, { t: "lobby", players: lobbyPlayers(room), host: room.host.slot });
  }

  #disconnect(player: Player, code: number, reason: string): void {
    const conn = this.#conns.get(player);
    if (!conn) return;
    this.#conns.delete(player);
    this.#sessions.delete(conn);
    conn.close(code, reason);
  }

  /** Takes a player out of a lobby and tells everyone whose slot moved down their new slot. */
  #leave(room: Room, player: Player): void {
    const moved = room.players.filter((p) => p.slot > player.slot);
    this.rooms.leave(room, player);
    for (const p of moved) this.#send(p, { t: "hello", room: room.code, slot: p.slot });
  }

  #message(room: Room, player: Player, message: ClientMessage): void {
    switch (message.t) {
      case "kit":
        if (this.rooms.setKit(room, player, message.kit)) this.#lobby(room);
        break;
      case "ready":
        if (this.rooms.setReady(room, player, message.ready)) this.#lobby(room);
        break;
      case "start":
        this.#start(room, player);
        break;
      case "over": {
        const run = this.#runs.get(room);
        if (!run) break;
        if (message.tick > run.tick) throw new ProtocolError("over for a tick the relay has not closed");
        const slot = run.slots[player.slot];
        slot.claim ??= { tick: message.tick, outcome: message.outcome };
        this.#endIfDone(run);
        break;
      }
    }
  }

  #frame(room: Room, player: Player, data: Uint8Array): void {
    const frame = decodeClientFrame(data);
    const run = this.#runs.get(room);
    if (!run) return;
    const slot = run.slots[player.slot];
    if (frame.type === "input") {
      slot.pending = frame.record;
      return;
    }
    // One hash per tick per slot, in order, for ticks that exist: every 30th, then one last
    // tick that need not be a 30th. This also bounds what a client can make the relay store.
    if (frame.tick > run.tick || frame.tick <= slot.hashedTo || slot.hashedTo % HASH_EVERY !== 0) throw new ProtocolError("unexpected HASH tick");
    slot.hashedTo = frame.tick;
    run.hashes.push({ slot: player.slot, tick: frame.tick, hash: frame.hash });
    const first = run.firstHash.get(frame.tick);
    if (first === undefined) {
      run.firstHash.set(frame.tick, frame.hash);
    } else if (first !== frame.hash && !run.desynced) {
      // Told once: after the first split every later tick differs too.
      run.desynced = true;
      this.#broadcast(room, { t: "desync", tick: frame.tick });
    }
  }

  /** The host starts the run once everyone with an open socket is ready. Anything else is ignored. */
  #start(room: Room, by: Player): void {
    if (room.state !== "lobby" || room.host !== by) return;
    if (!room.players.every((p) => p.ready || !this.#conns.has(p))) return;
    // A player who joined over HTTP but never opened a socket is not in the party.
    for (const absent of room.players.filter((p) => !this.#conns.has(p))) this.#leave(room, absent);

    const run: Run = {
      id: randomBytes(8).toString("hex"),
      room,
      // The per-attempt HMAC derivation arrives with pools; until then the seed is fresh randomness.
      seed: randomBytes(32),
      t0: 0,
      tick: 0,
      slots: room.players.map((player) => ({ player, pending: null, last: NEUTRAL, missed: 0, claim: null, hashedTo: 0 })),
      rows: [],
      hashes: [],
      firstHash: new Map(),
      desynced: false,
      timer: undefined,
      ended: false,
    };
    const seed = run.seed.toString("hex");
    const party = room.players.map(({ slot, kit }) => ({ slot, kit }));
    this.rooms.start(room, run.id);
    this.#runs.set(room, run);
    this.#store.save({
      id: run.id,
      room: room.code,
      status: "pending",
      rift: room.rift,
      class: RUN_CLASS,
      seed,
      players: room.players.map(({ slot, name, kit }) => ({ slot, name, kit })),
      startedAt: new Date().toISOString(),
    });
    this.#broadcast(room, { t: "start", runId: run.id, simVersion: config.simVersion, seed, rift: room.rift, class: RUN_CLASS, party, lead: INPUT_LEAD });
    run.t0 = this.#clock.now();
    this.#schedule(run);
  }

  /** When the next tick closes: tick N at t0 + N * 1000 / 30 ms, so rounding never accumulates. */
  #due(run: Run): number {
    return run.t0 + Math.floor(((run.tick + 1) * 1000) / TICK_RATE);
  }

  #schedule(run: Run): void {
    run.timer = this.#clock.setTimer(() => {
      // A timer that fires late has several ticks to close: the schedule is absolute.
      while (!run.ended && this.#clock.now() >= this.#due(run)) this.#closeTick(run);
      if (!run.ended) this.#schedule(run);
    }, Math.max(0, this.#due(run) - this.#clock.now()));
  }

  #closeTick(run: Run): void {
    run.tick += 1;
    const row = Buffer.alloc(run.slots.length * RECORD_SIZE);
    let mask = 0;
    run.slots.forEach((slot, index) => {
      let record: Buffer;
      if (slot.pending) {
        record = slot.last = slot.pending;
        slot.pending = null;
        slot.missed = 0;
      } else {
        slot.missed += 1;
        record = slot.missed <= REPEAT_TICKS ? slot.last : NEUTRAL;
        mask |= 1 << index;
      }
      record.copy(row, index * RECORD_SIZE);
    });
    run.rows.push(row);
    this.#broadcast(run.room, encodeTick(run.tick, row, mask));
    if (run.tick >= MAX_TICKS) this.#end(run, "abandoned");
  }

  /** Ends the run once nobody is left to wait for: every open socket has sent `over`, or none is open. */
  #endIfDone(run: Run): void {
    if (run.slots.some((slot) => this.#conns.has(slot.player) && !slot.claim)) return;
    this.#end(run, run.slots.some((slot) => slot.claim) ? "over" : "abandoned");
  }

  #end(run: Run, reason: "over" | "abandoned"): void {
    const { room } = run;
    run.ended = true;
    this.#clock.clearTimer(run.timer);
    this.#runs.delete(room);
    this.rooms.end(room);
    this.#broadcast(room, { t: "end", runId: run.id, ticks: run.tick, reason });
    const stragglers = [...room.players];
    this.#clock.setTimer(() => {
      for (const player of stragglers) this.#disconnect(player, CLOSE_NORMAL, "run ended");
    }, END_LINGER_MS);

    const players = room.players.map(({ slot, name, kit }) => ({ slot, name, kit }));
    const log: NflLog = {
      simVersion: config.simVersion,
      seed: run.seed,
      rift: room.rift,
      runClass: RUN_CLASS,
      loadoutHashes: players.map((p) => loadoutHash(p.kit)),
      rows: Buffer.concat(run.rows),
    };
    const nflPath = this.#store.nflPath(run.id);
    const hash = inputHash(log).toString("hex");
    try {
      writeFileSync(nflPath, encode(log));
    } catch (err) {
      this.#store.update(run.id, { status: "rejected", end: reason, rows: run.tick, reason: `could not write the run log: ${(err as Error).message}` });
      return;
    }
    this.#store.update(run.id, { end: reason, rows: run.tick, inputHash: hash });
    const claims = run.slots.flatMap((slot, index) => (slot.claim ? [{ slot: index, ...slot.claim }] : []));
    this.#onEnd({ id: run.id, room: room.code, nflPath, inputHash: hash, seed: run.seed.toString("hex"), players, ticks: run.tick, reason, claims, hashes: run.hashes });
  }
}
