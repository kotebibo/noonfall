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
//
// A Bell room (C4 and C12 as amended for M2) starts only while its Bell's gate is open. The
// relay reads the wall clock once, when it sends `start`: that Bell tick is the party's
// `bell_offset`, and the run ends at the floor's close tick, `close_tick - bell_offset` ticks
// later, on the relay's own monotonic schedule. Its seed is the entry floor's, shared by every
// party of the Bell, and its party seed is its own (C12).
//
// The relay stamps server facts onto exact ticks (C13): on every tick of a salted run the TICK
// frame carries that tick's salt (never written: the re-run derives it); a client's first
// `claim` for a rift and opening becomes a `warden_roll` on the next tick the relay closes; and
// a slot that crosses 90 silent ticks is stamped `absent`, then back on the tick that carries
// its first INPUT since. Written stamps go into the TICK frame and the log's body, so every
// client, the catch-up and the re-run step exactly the same records. The relay never checks a
// claim against the game: a stamp the simulation refuses changes nothing but its count.
//
// M4 (C4, C13 as amended): on the first tick of a Bell descent the relay stamps a `lord_wake`
// for each floor lord the party can reach that wakes this Bell (the same lords for every party
// of the Bell, the LordBook's reading), in lord-number order, each with the room's writ byte;
// and a war camp chief's `claim` gets one warden_roll per floor, drawn from
// child(bell seed, "chief:<floor>:<party>"), followed by its relic_pick.

import { writeFileSync } from "node:fs";
import { randomBytes as crand } from "node:crypto";
import { deriveAttemptSeed, seedCommitment } from "./attempt.ts";
import { bellTick, closeTick, gateClosed, gateOpen, nextBell } from "./bell.ts";
import type { BellBook } from "./bells.ts";
import type { Database } from "../db/db.ts";
import type { ChainQueue } from "./chainQueue.ts";
import { campRelics, floorsBelow, riftByNumber, riftRelics, type LordInfo } from "./content.ts";
import { LordBook } from "./lords.ts";
import { config } from "../config.ts";
import { seam as currentSeam, type ChainSeam, type VoidRun } from "./descent.ts";
import { encode, FLAG_BELL, FLAG_SALTED, FLAG_TETHERED, inputHash, MAX_TICKS, RECORD_SIZE, TICK_RATE, type NflLog } from "./nfl.ts";
import { absentStamp, chiefPickStamp, chiefRollStamp, lordWakeStamp, relicPickStamp, wardenRollStamp } from "./stamps.ts";
import { decodeClientFrame, encodeMessage, encodeTick, HASH_EVERY, parseClientMessage, ProtocolError } from "./protocol.ts";
import type { ClientMessage, Outcome, ServerMessage, StartMessage, StartParty } from "./protocol.ts";
import { lobbyBell, lobbyPlayers, Rooms, tethered, writsOf, type Player, type Room } from "./rooms.ts";
import { floorSeed, partySeed, salt as tickSalt, saltKey, serverBellSeed } from "./seeds.ts";
import type { RunStore } from "./runs.ts";
import { sheetHash, type Sheet } from "./sheets.ts";

export interface Clock {
  /** Milliseconds on a clock that never goes backwards. */
  now(): number;
  setTimer(fn: () => void, ms: number): unknown;
  clearTimer(timer: unknown): void;
}

/** Unix milliseconds: the wall clock the relay reads once per Bell party, at `start` (C12). */
export type WallClock = () => number;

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
/** Silence this many consecutive closed ticks and the slot is absent: the relay stops streaming to it (design "Desync and Disconnect Rules"). */
export const ABSENT_TICKS = 90;
/** Silence this many and the slot is dropped: the socket is forced closed and the slot stays reserved. */
export const DROPPED_TICKS = 300;
/** Catch-up budget: this many rows per interval. CATCHUP_BATCH / CATCHUP_INTERVAL_MS ≈ 480 ticks a second, as the design states. */
export const CATCHUP_BATCH = 16;
export const CATCHUP_INTERVAL_MS = 33;
/**
 * How long sockets stay open after `end`. Godot's WebSocketPeer drops every frame that arrives
 * in the same poll as a close frame, so the relay lets each client read `end` and close first.
 */
export const SPOILS_TICKS = 900;
export const END_LINGER_MS = 2000;
/** The scheduled input lead announced in `start`. Advisory in version 1: the latest input wins. */
export const INPUT_LEAD = 3;
/** Close code for a slot the relay dropped after 300 silent ticks. */
export const CLOSE_DROPPED = 4003;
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
  seedCommit?: string;
  liveTicks?: number;
  elapsedMs?: number;
  rift: number;
  practice: boolean;
  /** The pool this room's party staked in (CR-004); absent outside a pool. */
  poolId?: string;
  /** The Bell of a Bell descent, 0 or absent for a rift run; the rest of the Bell keys are 0 or absent then (C12). */
  bell?: number;
  bellOffset?: number;
  /** The entry floor of a Bell descent, 0 for a rift run. */
  floor?: number;
  riftCooldown?: number;
  /** The party seed of a Bell descent, 64 hex. */
  partySeed?: string;
  salted?: boolean;
  /** A Bell party that starts Tethered (C1 M3); absent on a record before M3, which was always Tethered. */
  tether?: boolean;
  /** In slot order. The wallet is "" for a practice slot. */
  players: { slot: number; name: string; character: string; wallet: string }[];
  /** The C9 sheets in slot order, exactly what the verifier re-runs against. */
  sheets: Sheet[];
  /** Ticks in the log. */
  ticks: number;
  reason: "over" | "abandoned";
  /** What each client said its simulation ended with. */
  claims: { slot: number; tick: number; outcome: Outcome }[];
  /** Every warden claim the relay stamped (C13): who sent it first, the tick it saw, and the tick of its stamp. */
  wardenClaims?: { slot: number; rift: number; opening: number; seen: number; stamped: number }[];
  /** The lords stamped awake on the first tick (C13 M4), in lord-number order, with the party's writ for each. */
  lords?: { lord: string; number: number; writ: boolean }[];
  /** Every chief claim the relay stamped (C4 M4): who sent it, the floor, the tick it saw and the tick of its stamp. */
  chiefClaims?: { slot: number; floor: number; seen: number; stamped: number }[];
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
  /** The first hash per checkpoint, or null once conflicting evidence has also been kept. */
  checkpoints: Map<number, string | null>;
  /** The newest tick the current socket has been streamed. Reset to 0 on a fresh open; advanced on every live or catch-up TICK sent. */
  streamedTo: number;
  /** True after ABSENT_TICKS silent closes: the relay stops streaming to the slot. Cleared by an INPUT or a fresh open. */
  absent: boolean;
  /** True after DROPPED_TICKS silent closes: the slot's socket was forced closed. The slot stays reserved and its records are substituted. */
  dropped: boolean;
  /** Non-null while a reconnected socket is being caught up; TICK broadcasts skip the slot and the batch timer sends the missing rows. */
  catchup: { timer: unknown } | null;
  /** True between the tick the relay stamped this slot `absent` and the tick that carries its first INPUT since (C13). */
  stampedAbsent: boolean;
}

interface Run {
  id: string;
  room: Room;
  /** The pool the party staked in, read once before the lock (CR-004). */
  poolId?: string;
  /** The run seed, or the entry floor's seed for a Bell descent. */
  seed: Buffer;
  /** The Bell keys of a Bell descent (C1, C12); bell is 0 for a rift run. */
  bell: number;
  bellOffset: number;
  floor: number;
  partySeed?: Buffer;
  /** The seeds of the floors below the entry floor, child(bell seed, "floor:<n>") in floor order (C12 M3); [] for a rift run. */
  nextSeeds: Buffer[];
  riftCooldown: number;
  tether: boolean;
  salted: boolean;
  /** The Bell seed and the party's salt key, kept on the server (C12); absent for a rift run. */
  bellSeed?: Buffer;
  saltKey?: Buffer;
  /** Written stamp records by row index, each tick's in the order the relay made them (C13). */
  stamps: Map<number, Buffer[]>;
  /** Stamps the relay holds for the next tick it closes: a claim's roll. */
  pendingStamps: Buffer[];
  /** "rift:opening" of every claim already stamped: later claims for it are ignored. */
  claimed: Set<string>;
  wardenClaims: NonNullable<FinishedRun["wardenClaims"]>;
  /** The floors the party can reach this Bell: its entry floor, then next_seeds' (C12 M3). */
  floors: number[];
  lords: NonNullable<FinishedRun["lords"]>;
  chiefClaims: NonNullable<FinishedRun["chiefClaims"]>;
  seedCommit?: string;
  maxTicks: number;
  liveTicks?: number;
  elapsedMs?: number;
  /** When `start` was sent, on the relay's clock. */
  t0: number;
  /** Ticks closed so far. */
  tick: number;
  slots: Slot[];
  rows: Buffer[];
  /** The substituted mask of every closed tick, parallel to `rows`. Catch-up re-sends the mask of each row so a reconnected client sees the same TICK frame that was broadcast live. */
  masks: number[];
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
  #wall: WallClock;
  #bells?: BellBook;
  /** The registry's mask of a rift's capped relics for relic_pick (C13 M3); 0 without a registry. */
  #relicMask: (rift: number) => number;
  /** The same for a floor's war camp list (C13 M4). */
  #campMask: (floor: number) => number;
  /** The lords that wake in a Bell for the floors a party reaches (C13 M4): the server's LordBook. */
  #lordWakes: (bell: number, floors: number[]) => LordInfo[];
  #store: RunStore;
  #onEnd: (run: FinishedRun) => void;
  #seam: () => ChainSeam;
  #chain?: ChainQueue;
  #conns = new Map<Player, Conn>();
  #sessions = new Map<Conn, { room: Room; player: Player }>();
  #runs = new Map<Room, Run>();
  /** Rooms whose `start` is waiting on the chain lock: the host cannot start them again. */
  #starting = new Set<Room>();
  /** "code:bell" of every post the gate has started once: a refused one is left to its host. */
  #gateTried = new Set<string>();

  constructor(options: {
    store: RunStore;
    onEnd: (run: FinishedRun) => void;
    clock?: Clock;
    wall?: WallClock;
    bells?: BellBook;
    seam?: ChainSeam | (() => ChainSeam);
    chain?: ChainQueue;
    db?: Database;
    relicMask?: (rift: number) => number;
    campMask?: (floor: number) => number;
    lordWakes?: (bell: number, floors: number[]) => LordInfo[];
  }) {
    this.#clock = options.clock ?? realClock;
    this.#wall = options.wall ?? Date.now;
    this.#bells = options.bells;
    this.#relicMask = options.relicMask ?? (() => 0);
    this.#campMask = options.campMask ?? (() => 0);
    if (options.lordWakes) this.#lordWakes = options.lordWakes;
    else {
      const book = new LordBook(options.db);
      this.#lordWakes = (bell, floors) => book.wakings(bell, floors);
    }
    this.#store = options.store;
    this.#onEnd = options.onEnd;
    this.#chain = options.chain;
    if (!options.seam) this.#seam = currentSeam;
    else if (typeof options.seam === "function") this.#seam = options.seam;
    else {
      const fixed = options.seam;
      this.#seam = () => fixed;
    }
    // With a database, lobbies (party posts above all) outlive a restart (T-060).
    this.rooms = new Rooms(() => this.#clock.now(), { db: options.db, wall: this.#wall });
  }

  /** True when this token may open a socket now: a lobby for a first join, or a running room for a reconnect. */
  admits(code: string, token: string): boolean {
    const state = this.rooms.authenticate(code, token)?.room.state;
    return state === "lobby" || state === "running";
  }

  /**
   * Attaches a player's socket to their room. In a lobby this is a first join; in a running room it is a
   * reconnect that replays every closed tick so the client's simulation catches up to the live tick
   * (contract C4 and the design note "Desync and Disconnect Rules"). The same token opening twice
   * replaces the earlier socket.
   */
  open(code: string, token: string, conn: Conn): boolean {
    const session = this.rooms.authenticate(code, token);
    if (!session || session.room.state === "ended") {
      conn.close(CLOSE_VIOLATION, "no room for this token");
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
    if (room.state === "lobby") {
      this.#lobby(room);
      return true;
    }
    const run = this.#runs.get(room);
    if (run) this.#reconnect(run, player);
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

  /**
   * A socket closed. In a lobby the player leaves; in a run the slot stays reserved (dropped,
   * contract C4: pulling the plug is not an exit), its records are substituted and it may still
   * reconnect with the same token until the run ends.
   */
  closed(conn: Conn): void {
    const session = this.#sessions.get(conn);
    if (!session) return;
    const { room, player } = session;
    this.#sessions.delete(conn);
    // The conn map may already point at a replacement socket; only clear it if this close belongs to the current one.
    if (this.#conns.get(player) === conn) this.#conns.delete(player);
    const run = this.#runs.get(room);
    if (run) {
      const slot = run.slots[player.slot];
      if (slot.catchup) {
        this.#clock.clearTimer(slot.catchup.timer);
        slot.catchup = null;
      }
      slot.dropped = true;
      this.#endIfDone(run);
    } else if (room.state === "lobby") {
      this.#leave(room, player);
      this.#lobby(room);
    }
  }

  /**
   * The gate's clock (C4 as amended for M2, T-062); call it every second. While a Bell's gate is
   * open, every post bound to it whose players are all connected and ready is started, in the
   * order the posts were made, once (a refused start is left to its host). When the gate has
   * closed, the posts still waiting carry over to the next Bell.
   */
  gateTick(): void {
    const now = this.#wall();
    for (const room of this.rooms.all()) {
      if (room.state !== "lobby" || room.bell === null || this.#starting.has(room)) continue;
      if (gateClosed(now, room.bell)) {
        this.rooms.rebind(room, nextBell(now));
        this.#lobby(room);
        continue;
      }
      const key = `${room.code}:${room.bell}`;
      if (!gateOpen(now, room.bell) || this.#gateTried.has(key)) continue;
      if (room.players.length === 0 || !room.players.every((p) => p.ready && this.#conns.has(p))) continue;
      this.#gateTried.add(key);
      void this.#start(room, room.host);
    }
  }

  /** The party board of a Bell (C5 `GET /api/bells/:id/parties`): its open posts, oldest first. */
  parties(bell: number): { code: string; leader: string; level: number; players: number; ready: boolean }[] {
    return this.rooms
      .all()
      .filter((room) => room.state === "lobby" && room.bell === bell && !room.solo)
      .map((room) => {
        const players = lobbyPlayers(room);
        return { code: room.code, leader: players[0]?.name ?? "", level: players[0]?.level ?? 0, players: players.length, ready: room.players.every((p) => p.ready) };
      });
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
    if (room.state === "lobby") this.#broadcast(room, { t: "lobby", players: lobbyPlayers(room), host: room.host.slot, ...lobbyBell(room) });
  }

  #disconnect(player: Player, code: number, reason: string): void {
    const conn = this.#conns.get(player);
    if (!conn) return;
    this.#conns.delete(player);
    this.#sessions.delete(conn);
    conn.close(code, reason);
  }

  /** The leader bought the Tether (C15): the room's party starts Tethered, and the lobby says so. */
  tether(room: Room): void {
    this.rooms.setTether(room);
    this.#lobby(room);
  }

  /** The party filed a writ for `lord` on its Bell (C15 M4): its waking stamp carries writ 1, and the lobby says so. */
  writ(room: Room, lord: string): void {
    this.rooms.addWrit(room, lord);
    this.#lobby(room);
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
      case "claim": {
        // C4 and C13: only a Bell descent rolls by claim (a practice room or a pool attempt keeps
        // its rolls on the loot stream), and only the first claim for a rift and opening counts.
        const run = this.#runs.get(room);
        if (!run || !run.bellSeed || run.room.practice) break;
        if (message.kind === "chief") {
          // C4 M4, C13 M4: one chief roll per floor the party can reach; later claims are ignored.
          // A floor without a war camp (floors.json `camp`, T-120) has no chief to roll for.
          const key = `chief:${message.floor}`;
          if (!run.floors.includes(message.floor) || run.claimed.has(key) || campRelics(message.floor) === undefined) break;
          run.claimed.add(key);
          const party = run.slots[0].player.character;
          run.pendingStamps.push(chiefRollStamp(run.bellSeed, message.floor, party));
          if (campRelics(message.floor)!.length) {
            const pick = chiefPickStamp(run.bellSeed, message.floor, party, this.#campMask(message.floor));
            if (pick) run.pendingStamps.push(pick);
          }
          run.chiefClaims.push({ slot: player.slot, floor: message.floor, seen: message.tick, stamped: run.tick + 1 });
          break;
        }
        const key = `${message.rift}:${message.opening}`;
        if (run.claimed.has(key)) break;
        run.claimed.add(key);
        run.pendingStamps.push(wardenRollStamp(run.bellSeed, message.rift, message.opening, run.slots[0].player.character));
        // C13 M3: a relic that drops is picked right after, once the rift lists its relics (T-085).
        if (riftRelics(message.rift)) {
          const pick = relicPickStamp(run.bellSeed, message.rift, message.opening, run.slots[0].player.character, this.#relicMask(message.rift));
          if (pick) run.pendingStamps.push(pick);
        }
        run.wardenClaims.push({ slot: player.slot, rift: message.rift, opening: message.opening, seen: message.tick, stamped: run.tick + 1 });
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
      // An input from an absent slot wakes it up. The TICK stream was stopped during absence;
      // the catch-up timer brings its socket back to the live tick before live TICKs resume.
      if (slot.absent && !slot.catchup && slot.streamedTo < run.tick) this.#startCatchup(run, slot);
      slot.absent = false;
      return;
    }
    // One hash per tick per slot, in order, for ticks that exist: every 30th, then one last
    // tick that need not be a 30th. This also bounds what a client can make the relay store.
    if (frame.tick > run.tick || frame.tick <= slot.hashedTo || slot.hashedTo % HASH_EVERY !== 0) throw new ProtocolError("unexpected HASH tick");
    slot.hashedTo = frame.tick;
    const previous = slot.checkpoints.get(frame.tick);
    if (previous === frame.hash || previous === null) return;
    slot.checkpoints.set(frame.tick, previous === undefined ? frame.hash : null);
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
    // A Bell room starts only while its gate is open (C4, C12). Past the gate the party carries
    // over to the next Bell; before it, it waits for its own.
    const bell = room.bell;
    if (bell !== null && !gateOpen(this.#wall(), bell)) {
      if (gateClosed(this.#wall(), bell)) {
        this.rooms.rebind(room, nextBell(this.#wall()));
        this.#lobby(room);
      }
      this.#send(by, { t: "refused", reason: "gate" });
      return;
    }
    // A player who joined over HTTP but never opened a socket is not in the party.
    for (const absent of room.players.filter((p) => !this.#conns.has(p))) this.#leave(room, absent);
    if (room.players.length === 0) return;

    if (!room.practice && !config.seedSecret) {
      this.#send(by, { t: "refused", reason: "descent service unavailable: SEED_SECRET is not set" });
      return;
    }
    this.#starting.add(room);
    const runId = crand(8).toString("hex");
    // Fix the roster through the lock so a leaver after the chain call does not change who the
    // sheets are for and who to unlock on a failure (contract C5, T-040).
    const roster = room.players.slice();
    // A Bell descent plays its entry floor's seed, shared by every party of the Bell, with its
    // own party seed; its commitment is the Bell's (C12), so the run keeps no attempt commitment.
    const bellBytes = bell !== null ? serverBellSeed(bell) : undefined;
    const seedBytes = bellBytes ? floorSeed(bellBytes, room.floor) : room.practice ? crand(32) : deriveAttemptSeed(config.seedSecret, runId);
    const partySeedBytes = bellBytes ? partySeed(bellBytes, roster[0].character) : undefined;
    const seedCommit = room.practice || bellBytes ? undefined : seedCommitment(seedBytes).toString("hex");
    const riftCooldown = bell !== null ? this.#riftCooldown(bell) : 0;
    const characters = roster.map((p) => p.character);
    let poolId: string | undefined;

    try {
      // A pool room's lock names its pool, so the program checks the party and the band (CR-004).
      // Read once, before the lock; a seam that cannot answer refuses the start.
      try {
        poolId = room.practice || room.ladder || bell !== null ? undefined : this.#seam().roomPool?.(room.code)?.poolId;
      } catch (err) {
        this.#send(by, { t: "refused", reason: `the room's pool could not be read: ${(err as Error).message}` });
        return;
      }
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
            ...(bell !== null ? { bell, floor: room.floor } : {}),
            ...(poolId ? { poolId } : {}),
            practice: false,
            seed: "",
            seedCommit,
            players: roster.map((player, slot) => ({ slot, name: "Delver", character: player.character, wallet: player.wallet })),
            sheets: [],
            startedAt: new Date().toISOString(),
          });
        } catch (err) {
          this.#send(by, { t: "refused", reason: `could not persist the run: ${(err as Error).message}` });
          return;
        }
        try {
          const where = bell !== null ? { bell, floor: room.floor } : { rift: room.rift };
          sheets = await this.#seam().beginDescent({ runId, ...where, poolId, practice: false, characters });
        } catch (err) {
          this.#send(by, { t: "refused", reason: (err as Error).message });
          void this.#abandonLocks(runId, room, roster, `the descent lock failed: ${(err as Error).message}`, poolId);
          return;
        }
        if (room.state !== "lobby" || roster.length !== room.players.length ||
            roster.some((player, i) => player !== room.players[i] || !player.ready)) {
          this.#send(by, { t: "refused", reason: "the party changed while locking the descent" });
          void this.#abandonLocks(runId, room, roster, "the room ended before start could send", poolId);
          return;
        }
        if (sheets.length !== roster.length) {
          this.#send(by, { t: "refused", reason: "the chain hook returned the wrong number of sheets" });
          void this.#abandonLocks(runId, room, roster, "the chain hook returned the wrong number of sheets", poolId);
          return;
        }
        for (let i = 0; i < roster.length; i++) {
          if (!sheets[i] || typeof sheets[i] !== "object") {
            this.#send(by, { t: "refused", reason: `the chain hook returned no sheet for slot ${i}` });
            void this.#abandonLocks(runId, room, roster, "the chain hook returned a bad sheet", poolId);
            return;
          }
        }
      }

      // The party's Bell tick when `start` goes out is its offset; the floor closes at its close
      // tick, so the run is close_tick - offset ticks long (C12). A lock that confirms in the
      // gate's last seconds may give an offset a little past 8,999; the gate was checked above.
      const bellOffset = bell !== null ? Math.max(0, bellTick(this.#wall(), bell)) : 0;
      let maxTicks: number;
      if (bell !== null) {
        maxTicks = closeTick(room.floor) - bellOffset;
        if (maxTicks < 1) {
          this.#send(by, { t: "refused", reason: "gate" });
          void this.#abandonLocks(runId, room, roster, "the floor closed before the descent could start", poolId);
          return;
        }
      } else {
        const rift = riftByNumber(room.rift);
        maxTicks = Math.min(MAX_TICKS, rift ? rift.timeLimit + (rift.kind === "sealed" ? SPOILS_TICKS : 0) : MAX_TICKS);
      }
      // C13 M4: the lords that wake this Bell on the floors the party reaches, each with the
      // party's writ byte, stamped on the first tick before any other written stamp.
      const floors = bell !== null ? [room.floor, ...floorsBelow(room.floor)] : [];
      const writs = writsOf(room);
      const lords = bell !== null ? this.#lordWakes(bell, floors).map((l) => ({ lord: l.id, number: l.number, writ: writs.includes(l.id) })) : [];
      const run: Run = {
        maxTicks,
        id: runId,
        room,
        poolId,
        seed: seedBytes,
        bell: bell ?? 0,
        bellOffset,
        floor: bell !== null ? room.floor : 0,
        partySeed: partySeedBytes,
        nextSeeds: bellBytes ? floorsBelow(room.floor).map((n) => floorSeed(bellBytes, n)) : [],
        riftCooldown,
        // C1 M3: the party's Tether for this Bell (bought by its leader, C15), always for a solo delver.
        tether: bell !== null && tethered(room),
        // A Bell descent is salted (C3 flag bit 2, C12); pool attempts and practice are not in M2.
        salted: bell !== null,
        bellSeed: bellBytes,
        saltKey: bellBytes ? saltKey(bellBytes, roster[0].character) : undefined,
        stamps: new Map(),
        pendingStamps: lords.map((l) => lordWakeStamp(l.number, l.writ)),
        claimed: new Set(),
        wardenClaims: [],
        floors,
        lords,
        chiefClaims: [],
        seedCommit,
        t0: 0,
        tick: 0,
        slots: roster.map((player, slot) => ({
          player,
          sheet: sheets[slot],
          pending: null,
          last: NEUTRAL,
          missed: 0,
          claim: null,
          hashedTo: 0,
          checkpoints: new Map(),
          streamedTo: 0,
          absent: false,
          dropped: false,
          catchup: null,
          stampedAbsent: false,
        })),
        rows: [],
        masks: [],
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
          ...(bell !== null ? { bell, bellOffset, floor: room.floor, riftCooldown, salted: run.salted, tether: run.tether, partySeed: partySeedBytes!.toString("hex") } : {}),
          ...(poolId ? { poolId } : {}),
          practice: room.practice,
          ...(room.ladder ? { ladder: true } : {}),
          seed,
          seedCommit,
          players: roster.map((player, slot) => ({
            slot,
            name: String((sheets[slot] as { name?: string })?.name ?? "Delver"),
            character: player.character,
            wallet: player.wallet,
          })),
          sheets,
          startedAt: new Date(this.#wall()).toISOString(),
        });
      } catch (err) {
        this.#send(by, { t: "refused", reason: `could not persist the run: ${(err as Error).message}` });
        void this.#abandonLocks(runId, room, roster, `the server could not persist the run: ${(err as Error).message}`, poolId);
        return;
      }
      this.rooms.start(room, run.id);
      this.#runs.set(room, run);
      this.#broadcast(room, this.#startMessage(run, party));
      run.t0 = this.#clock.now();
      this.#schedule(run);
    } finally {
      this.#starting.delete(room);
    }
  }

  /** The `start` message of a run (C4): a rift run's, or a Bell descent's with its Bell keys. */
  #startMessage(run: Run, party: StartParty[]): StartMessage {
    const common = { t: "start" as const, runId: run.id, simVersion: config.simVersion, seed: run.seed.toString("hex") };
    if (!run.bell) return { ...common, rift: run.room.rift, party, lead: INPUT_LEAD };
    return {
      ...common,
      partySeed: run.partySeed!.toString("hex"),
      nextSeeds: run.nextSeeds.map((s) => s.toString("hex")),
      floor: run.floor,
      bell: run.bell,
      bellOffset: run.bellOffset,
      tether: run.tether,
      riftCooldown: run.riftCooldown,
      salted: run.salted,
      party,
      lead: INPUT_LEAD,
    };
  }

  /**
   * The mask of the rifts that opened in the three Bells before `bell` (C12), from the Bell
   * record; every party of the Bell gets the same. A relay without a record (tests) sends 0.
   */
  #riftCooldown(bell: number): number {
    return this.#bells?.riftCooldown(bell) ?? 0;
  }

  /**
   * Every failed start path — the seam threw, the room ended under the lock, the hook returned
   * the wrong shape, the server could not persist the run — funnels here. The pre-persisted
   * pending record is marked void with the reason AND an outbox, in one atomic write; the chain
   * queue retries `abandon_descent` for every character in the frozen roster (contract C6). When
   * no chain queue is wired (tests without durability) the seam is called directly so the test
   * can still assert the call landed.
   */
  async #abandonLocks(runId: string, room: Room, roster: Player[], reason: string, poolId?: string): Promise<void> {
    if (room.practice) return;
    const voidRun: VoidRun = {
      runId,
      room: room.code,
      practice: false,
      poolId,
      rift: room.rift,
      ...(room.bell !== null ? { bell: room.bell, floor: room.floor } : {}),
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
    if (run.tick >= run.maxTicks) {
      run.timer = this.#clock.setTimer(() => this.#end(run, "abandoned"), END_LINGER_MS);
      return;
    }
    run.timer = this.#clock.setTimer(() => {
      // A timer that fires late has several ticks to close: the schedule is absolute.
      while (!run.ended && run.tick < run.maxTicks && this.#clock.now() >= this.#due(run)) this.#closeTick(run);
      if (!run.ended) this.#schedule(run);
    }, Math.max(0, this.#due(run) - this.#clock.now()));
  }

  /** The salt of TICK n of a salted run (C12), or undefined. */
  #salt(run: Run, tick: number): Buffer | undefined {
    return run.saltKey ? tickSalt(run.saltKey, tick) : undefined;
  }

  /** The TICK frame of row index i, exactly as it was broadcast: catch-up replays it (C4, T-012). */
  #frameOf(run: Run, i: number): Buffer {
    return encodeTick(i + 1, run.rows[i], run.masks[i], this.#salt(run, i + 1), run.stamps.get(i));
  }

  /**
   * Closes one tick: merges each slot's latest INPUT (or its substitute) into the row, and makes
   * the tick's stamps: the claims' rolls first, then each slot's `absent` mark, in slot order.
   * Shared by the live clock and the neutral fill of an abandoned descent, so both stamp alike.
   */
  #mergeTick(run: Run, live: boolean): { row: Buffer; mask: number } {
    run.tick += 1;
    const row = Buffer.alloc(run.slots.length * RECORD_SIZE);
    const stamps = run.pendingStamps.splice(0);
    let mask = 0;
    run.slots.forEach((slot, index) => {
      let record: Buffer;
      if (live && slot.pending) {
        record = slot.last = slot.pending;
        slot.pending = null;
        slot.missed = 0;
        if (slot.stampedAbsent) {
          slot.stampedAbsent = false;
          stamps.push(absentStamp(index, false));
        }
      } else {
        slot.missed += 1;
        record = live && slot.missed <= REPEAT_TICKS ? slot.last : NEUTRAL;
        mask |= 1 << index;
        if (!slot.stampedAbsent && slot.missed >= ABSENT_TICKS) {
          slot.stampedAbsent = true;
          stamps.push(absentStamp(index, true));
        }
      }
      record.copy(row, index * RECORD_SIZE);
      if (!live) return;
      // Cross the 90-tick line: the slot is absent, the relay stops streaming to it.
      if (!slot.absent && slot.missed >= ABSENT_TICKS) slot.absent = true;
      // Cross the 300-tick line: force the socket closed. The slot stays reserved and dropped.
      if (!slot.dropped && slot.missed >= DROPPED_TICKS) {
        slot.dropped = true;
        this.#forceDrop(slot.player);
      }
    });
    run.rows.push(row);
    run.masks.push(mask);
    if (stamps.length > 0) run.stamps.set(run.tick - 1, stamps);
    return { row, mask };
  }

  #closeTick(run: Run): void {
    this.#mergeTick(run, true);
    const frame = this.#frameOf(run, run.tick - 1);
    for (const slot of run.slots) {
      if (slot.catchup || slot.absent || slot.dropped) continue;
      const conn = this.#conns.get(slot.player);
      if (!conn) continue;
      conn.send(frame);
      slot.streamedTo = run.tick;
    }
    if (this.#finishDisconnected(run)) return;
  }

  /** Forces the socket of a slot that has been silent for DROPPED_TICKS ticks closed. The slot stays in the run. */
  #forceDrop(player: Player): void {
    const conn = this.#conns.get(player);
    if (!conn) return;
    this.#conns.delete(player);
    this.#sessions.delete(conn);
    conn.close(CLOSE_DROPPED, "silent for 300 ticks");
  }

  /** Begins (or restarts) catch-up for a slot whose socket is newly open or back from absence. */
  #reconnect(run: Run, player: Player): void {
    const slot = run.slots[player.slot];
    if (slot.catchup) {
      this.#clock.clearTimer(slot.catchup.timer);
      slot.catchup = null;
    }
    // A fresh socket has no sim: it will start again from tick 0 (the design's reload rule).
    slot.streamedTo = 0;
    slot.hashedTo = 0;
    slot.pending = null;
    slot.last = NEUTRAL;
    slot.missed = 0;
    slot.absent = false;
    slot.dropped = false;
    const party: StartParty[] = run.slots.map((s, i) => ({ slot: i, character: s.player.character, sheet: s.sheet }));
    this.#send(player, this.#startMessage(run, party));
    if (run.tick > 0) this.#startCatchup(run, slot);
  }

  #startCatchup(run: Run, slot: Slot): void {
    slot.catchup = { timer: this.#clock.setTimer(() => this.#catchupStep(run, slot), CATCHUP_INTERVAL_MS) };
  }

  /** One catch-up burst. Sends up to CATCHUP_BATCH TICK frames in order, then reschedules or closes. */
  #catchupStep(run: Run, slot: Slot): void {
    if (!slot.catchup) return;
    const conn = this.#conns.get(slot.player);
    if (!conn || run.ended) {
      slot.catchup = null;
      return;
    }
    const target = Math.min(slot.streamedTo + CATCHUP_BATCH, run.tick);
    for (let i = slot.streamedTo; i < target; i++) {
      conn.send(this.#frameOf(run, i));
    }
    slot.streamedTo = target;
    if (slot.streamedTo >= run.tick) {
      slot.catchup = null;
      return;
    }
    slot.catchup.timer = this.#clock.setTimer(() => this.#catchupStep(run, slot), CATCHUP_INTERVAL_MS);
  }

  /**
   * Ends the run when at least one slot has reported `over` and every slot still connected has.
   * A run with no open sockets and no claims keeps going: pulling the plug is not an exit (C4),
   * and the slot stays reserved until it reconnects or the clock reaches the run's time limit.
   */
  #finishDisconnected(run: Run): boolean {
    if (run.room.practice || run.slots.some((slot) => this.#conns.has(slot.player))) return false;
    run.liveTicks = run.tick;
    run.elapsedMs = this.#clock.now() - run.t0;
    // The neutral fill to the end: every slot substituted, and stamped absent as it crosses 90
    // silent ticks, as the live clock would have (C13).
    while (run.tick < run.maxTicks) this.#mergeTick(run, false);
    this.#end(run, "abandoned");
    return true;
  }

  #endIfDone(run: Run): void {
    if (this.#finishDisconnected(run)) return;
    if (!run.slots.some((slot) => slot.claim)) return;
    if (run.slots.some((slot) => this.#conns.has(slot.player) && !slot.claim)) return;
    this.#end(run, "over");
  }

  #end(run: Run, reason: "over" | "abandoned"): void {
    if (run.ended) return;
    const { room } = run;
    run.ended = true;
    this.#clock.clearTimer(run.timer);
    for (const slot of run.slots) {
      if (slot.catchup) {
        this.#clock.clearTimer(slot.catchup.timer);
        slot.catchup = null;
      }
    }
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
    const stamps = new Map<number, Buffer>();
    for (const [index, records] of run.stamps) stamps.set(index, Buffer.concat(records));
    const log: NflLog = {
      version: 2,
      simVersion: config.simVersion,
      seed: run.seed,
      rift: run.bell ? run.floor : room.rift,
      flags: run.bell ? FLAG_BELL | (run.tether ? FLAG_TETHERED : 0) | (run.salted ? FLAG_SALTED : 0) : 0,
      bell: run.bell,
      bellOffset: run.bellOffset,
      partySeed: run.partySeed,
      riftCooldown: run.riftCooldown,
      sheetHashes: sheets.map((sheet) => sheetHash(sheet)),
      rows: Buffer.concat(run.rows),
      stamps,
    };
    const bellKeys = {
      bell: run.bell,
      bellOffset: run.bellOffset,
      floor: run.floor,
      riftCooldown: run.riftCooldown,
      partySeed: run.partySeed?.toString("hex"),
      salted: run.salted,
      tether: run.tether,
      wardenClaims: run.wardenClaims,
      ...(run.lords.length ? { lords: run.lords } : {}),
      ...(run.chiefClaims.length ? { chiefClaims: run.chiefClaims } : {}),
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
        rift: room.rift, ...bellKeys, practice: room.practice, poolId: run.poolId, players, sheets, ticks: run.tick, reason,
        claims: [], hashes: [],
      });
      return;
    }
    const span = {
      seedCommit: run.seedCommit,
      liveTicks: run.liveTicks ?? run.tick,
      elapsedMs: run.elapsedMs ?? this.#clock.now() - run.t0,
    };
    this.#store.update(run.id, {
      end: reason,
      rows: run.tick,
      inputHash: hash,
      ...span,
      ...(run.wardenClaims.length ? { wardenClaims: run.wardenClaims } : {}),
      ...(run.lords.length ? { lords: run.lords } : {}),
      ...(run.chiefClaims.length ? { chiefClaims: run.chiefClaims } : {}),
    });
    const claims = run.slots.flatMap((slot, index) => (slot.claim ? [{ slot: index, ...slot.claim }] : []));
    this.#onEnd({
      id: run.id,
      room: room.code,
      nflPath,
      sheetsPath,
      inputHash: hash,
      seed: run.seed.toString("hex"),
      ...span,
      rift: room.rift,
      ...bellKeys,
      practice: room.practice,
      poolId: run.poolId,
      players,
      sheets,
      ticks: run.tick,
      reason,
      claims,
      hashes: run.hashes,
    });
  }
}
