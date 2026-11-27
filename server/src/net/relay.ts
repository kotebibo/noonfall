// The lockstep relay of contract C4. It owns each run's clock: every 1/30 s it closes a tick,
// merges the latest input of every slot into one row, appends the row to the run's log and
// broadcasts it. It never waits for a client and it never simulates: when the run is over it
// writes the log as a `.nfl` file and hands it on to be re-run headless, the only judge.
//
// The clock is injected, so tests close ticks without real time passing.
//
// Before `start` the relay asks the chain seam to lock every character for the descent
// (contract C5): a failed lock becomes `refused` and the room stays a lobby. A practice room
// skips the lock: the sheets each player joined with are what the run uses.

import { writeFileSync } from "node:fs";
import { randomBytes as crand } from "node:crypto";
import { config } from "../config.ts";
import type { ChainQueue } from "./chainQueue.ts";
import { riftByNumber } from "./content.ts";
import { seam as currentSeam, type ChainSeam, type VoidRun } from "./descent.ts";
import { encode, inputHash, MAX_TICKS, RECORD_SIZE, TICK_RATE, type NflLog } from "./nfl.ts";
import { decodeClientFrame, encodeMessage, encodeTick, HASH_EVERY, parseClientMessage, ProtocolError } from "./protocol.ts";
import type { ClientMessage, Outcome, ServerMessage, StartParty } from "./protocol.ts";
import { lobbyPlayers, Rooms, type Player, type Room } from "./rooms.ts";
import type { RunStore } from "./runs.ts";
import { sheetHash, type Sheet } from "./sheets.ts";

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
/** The spoils window of a sealed rift (contract C1). Added to the rift's time limit on an abandoned sealed run. */
export const SPOILS_TICKS = 900;
const NEUTRAL = Buffer.alloc(RECORD_SIZE);

/** A closed run, as handed to the verifier. */
export interface FinishedRun {
  id: string;
  room: string;
  nflPath: string;
  sheetsPath: string;
  /** The log's input hash as the relay computed it. */
  inputHash: string;
  seed: string;
  rift: number;
  practice: boolean;
  /** In slot order. The wallet is "" for a practice slot. */
  players: { slot: number; name: string; character: string; wallet: string }[];
  /** The C9 sheets in slot order, exactly what the verifier re-runs against. */
  sheets: Sheet[];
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
  /** The sheet used for this slot's run (from the chain lock, or the player's own in practice). */
  sheet: Sheet;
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
  #seam: () => ChainSeam;
  #chain?: ChainQueue;
  #conns = new Map<Player, Conn>();
  #sessions = new Map<Conn, { room: Room; player: Player }>();
  #runs = new Map<Room, Run>();
  /** Rooms whose `start` is waiting on the chain lock: the host cannot start them again. */
  #starting = new Set<Room>();

  constructor(options: { store: RunStore; onEnd: (run: FinishedRun) => void; clock?: Clock; seam?: ChainSeam | (() => ChainSeam); chain?: ChainQueue }) {
    this.#clock = options.clock ?? realClock;
    this.#store = options.store;
    this.#onEnd = options.onEnd;
    this.#chain = options.chain;
    if (!options.seam) this.#seam = currentSeam;
    else if (typeof options.seam === "function") this.#seam = options.seam;
    else {
      const fixed = options.seam;
      this.#seam = () => fixed;
    }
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
      // Pulling the plug is not an exit (contract C4): when no slot of a descent is still
      // connected, fill every remaining tick up to the rift's time limit (plus the spoils
      // window for a sealed rift) at once with neutral rows, then close the log as abandoned.
      if (run.slots.every((slot) => !this.#conns.has(slot.player))) {
        this.#neutralTail(run);
      } else {
        this.#endIfDone(run);
      }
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
      case "ready":
        if (this.rooms.setReady(room, player, message.ready)) this.#lobby(room);
        break;
      case "start":
        void this.#start(room, player);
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
  async #start(room: Room, by: Player): Promise<void> {
    if (room.state !== "lobby" || room.host !== by) return;
    // Serialize start per room: a second `start` during an in-flight lock would race the roster
    // and could leave characters locked without a run (contract C5, T-040).
    if (this.#starting.has(room)) return;
    if (!room.players.every((p) => p.ready || !this.#conns.has(p))) return;
    // A player who joined over HTTP but never opened a socket is not in the party.
    for (const absent of room.players.filter((p) => !this.#conns.has(p))) this.#leave(room, absent);
    if (room.players.length === 0) return;

    this.#starting.add(room);
    const runId = crand(8).toString("hex");
    // Fix the roster through the lock so a leaver after the chain call does not change who the
    // sheets are for and who to unlock on a failure (contract C5, T-040).
    const roster = room.players.slice();
    const characters = roster.map((p) => p.character);

    try {
      let sheets: Sheet[];
      // A practice room never locks and never writes on chain (contract C4, T-040): the sheets
      // are the ones each player joined with, read unlocked.
      if (room.practice) {
        sheets = roster.map((p) => p.sheet);
      } else {
        // Persist the intent BEFORE the lock, so a crash between the chain call and the run
        // record is picked up by recoverPending and the characters are unlocked by abandon_descent.
        try {
          this.#store.save({
            id: runId,
            room: room.code,
            status: "pending",
            rift: room.rift,
            practice: false,
            seed: "",
            players: roster.map((player, slot) => ({ slot, name: "Delver", character: player.character, wallet: player.wallet })),
            sheets: [],
            startedAt: new Date().toISOString(),
          });
        } catch (err) {
          this.#send(by, { t: "refused", reason: `could not persist the run: ${(err as Error).message}` });
          return;
        }
        try {
          sheets = await this.#seam().beginDescent({ runId, rift: room.rift, practice: false, characters });
        } catch (err) {
          this.#send(by, { t: "refused", reason: (err as Error).message });
          void this.#abandonLocks(runId, room, roster, `the descent lock failed: ${(err as Error).message}`);
          return;
        }
        if (room.state !== "lobby") {
          void this.#abandonLocks(runId, room, roster, "the room ended before start could send");
          return;
        }
        if (sheets.length !== roster.length) {
          this.#send(by, { t: "refused", reason: "the chain hook returned the wrong number of sheets" });
          void this.#abandonLocks(runId, room, roster, "the chain hook returned the wrong number of sheets");
          return;
        }
        for (let i = 0; i < roster.length; i++) {
          if (!sheets[i] || typeof sheets[i] !== "object") {
            this.#send(by, { t: "refused", reason: `the chain hook returned no sheet for slot ${i}` });
            void this.#abandonLocks(runId, room, roster, "the chain hook returned a bad sheet");
            return;
          }
        }
      }

      const run: Run = {
        id: runId,
        room,
        // The per-attempt HMAC derivation arrives with T-013; until then the seed is fresh randomness.
        seed: crand(32),
        t0: 0,
        tick: 0,
        slots: roster.map((player, slot) => ({ player, sheet: sheets[slot], pending: null, last: NEUTRAL, missed: 0, claim: null, hashedTo: 0 })),
        rows: [],
        hashes: [],
        firstHash: new Map(),
        desynced: false,
        timer: undefined,
        ended: false,
      };
      const seed = run.seed.toString("hex");
      const party: StartParty[] = roster.map((player, slot) => ({ slot, character: player.character, sheet: sheets[slot] }));
      try {
        this.#store.save({
          id: run.id,
          room: room.code,
          status: "pending",
          rift: room.rift,
          practice: room.practice,
          seed,
          players: roster.map((player, slot) => ({
            slot,
            name: String((sheets[slot] as { name?: string })?.name ?? "Delver"),
            character: player.character,
            wallet: player.wallet,
          })),
          sheets,
          startedAt: new Date().toISOString(),
        });
      } catch (err) {
        this.#send(by, { t: "refused", reason: `could not persist the run: ${(err as Error).message}` });
        void this.#abandonLocks(runId, room, roster, `the server could not persist the run: ${(err as Error).message}`);
        return;
      }
      this.rooms.start(room, run.id);
      this.#runs.set(room, run);
      this.#broadcast(room, { t: "start", runId: run.id, simVersion: config.simVersion, seed, rift: room.rift, party, lead: INPUT_LEAD });
      run.t0 = this.#clock.now();
      this.#schedule(run);
    } finally {
      this.#starting.delete(room);
    }
  }

  /**
   * Every failed start path — the seam threw, the room ended under the lock, the hook returned
   * the wrong shape, the server could not persist the run — funnels here. The pre-persisted
   * pending record is marked void with the reason AND an outbox, in one atomic write; the chain
   * queue retries `abandon_descent` for every character in the frozen roster (contract C6). When
   * no chain queue is wired (tests without durability) the seam is called directly so the test
   * can still assert the call landed.
   */
  async #abandonLocks(runId: string, room: Room, roster: Player[], reason: string): Promise<void> {
    if (room.practice) return;
    const voidRun: VoidRun = {
      runId,
      room: room.code,
      practice: false,
      rift: room.rift,
      players: roster.map((p, slot) => ({ slot, character: p.character, wallet: p.wallet })),
      reason,
    };
    try {
      this.#store.update(runId, { status: "void", reason, outbox: { kind: "void", run: voidRun } });
    } catch (err) {
      console.error(`relay: cannot mark run ${runId} void:`, err);
    }
    if (this.#chain) {
      this.#chain.submit({ kind: "void", run: voidRun });
      return;
    }
    try {
      await this.#seam().onRunVoid(voidRun);
    } catch (err) {
      console.error(`relay: abandon_descent failed for run ${runId}:`, err);
    }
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

  /**
   * No slot of the run is still connected (contract C4). Close every remaining tick up to the
   * rift's time limit (plus the spoils window for a sealed rift) at once with neutral rows, so
   * the re-run that follows is the descent's result (C11) and the rift's clock is the authority.
   */
  #neutralTail(run: Run): void {
    if (run.ended) return;
    const info = riftByNumber(run.room.rift);
    const limit = info ? info.timeLimit + (info.kind === "sealed" ? SPOILS_TICKS : 0) : MAX_TICKS;
    const until = Math.min(limit, MAX_TICKS);
    while (!run.ended && run.tick < until) this.#closeTick(run);
    if (!run.ended) this.#end(run, "abandoned");
  }

  /** Ends the run once nobody is left to wait for: every open socket has sent `over`, or none is open. */
  #endIfDone(run: Run): void {
    if (run.slots.some((slot) => this.#conns.has(slot.player) && !slot.claim)) return;
    this.#end(run, run.slots.some((slot) => slot.claim) ? "over" : "abandoned");
  }

  #end(run: Run, reason: "over" | "abandoned"): void {
    if (run.ended) return;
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

    const sheets = run.slots.map((slot) => slot.sheet);
    const players = run.slots.map((slot, index) => ({
      slot: index,
      name: String((slot.sheet as { name?: string })?.name ?? "Delver"),
      character: slot.player.character,
      wallet: slot.player.wallet,
    }));
    const log: NflLog = {
      simVersion: config.simVersion,
      seed: run.seed,
      rift: room.rift,
      sheetHashes: sheets.map((sheet) => sheetHash(sheet)),
      rows: Buffer.concat(run.rows),
    };
    const nflPath = this.#store.nflPath(run.id);
    const sheetsPath = this.#store.sheetsPath(run.id);
    const hash = inputHash(log).toString("hex");
    try {
      writeFileSync(nflPath, encode(log));
      writeFileSync(sheetsPath, JSON.stringify(sheets));
    } catch (err) {
      // The relay could not even write the log; the run is void. Hand it to the verifier anyway
      // so the chain queue is told to unlock every character (contract C5, T-040).
      const message = `could not write the run log: ${(err as Error).message}`;
      this.#store.update(run.id, { status: "void", end: reason, rows: run.tick, reason: message });
      this.#onEnd({
        id: run.id, room: room.code, nflPath, sheetsPath, inputHash: hash, seed: run.seed.toString("hex"),
        rift: room.rift, practice: room.practice, players, sheets, ticks: run.tick, reason,
        claims: [], hashes: [],
      });
      return;
    }
    this.#store.update(run.id, { end: reason, rows: run.tick, inputHash: hash });
    const claims = run.slots.flatMap((slot, index) => (slot.claim ? [{ slot: index, ...slot.claim }] : []));
    this.#onEnd({
      id: run.id,
      room: room.code,
      nflPath,
      sheetsPath,
      inputHash: hash,
      seed: run.seed.toString("hex"),
      rift: room.rift,
      practice: room.practice,
      players,
      sheets,
      ticks: run.tick,
      reason,
      claims,
      hashes: run.hashes,
    });
  }
}
