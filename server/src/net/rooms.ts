// Rooms: where a party of one to five gathers before a run (contracts C4 and C5).
// A room is created and joined over HTTP, which hands each player a token; the token then
// opens that player's WebSocket. This file knows nothing about sockets: the relay does.
//
// After the 2026-11-27 redesign a room row carries a wallet and a character asset instead of
// a kit. The character's C9 sheet is fetched through the chain seam (server/src/chain/hooks.ts)
// when the player joins; a "practice" room reads the sheet unlocked and skips the chain lock.
//
// A Bell room (C4 and C5 as amended for M2) is a party post for one Bell: it has no rift, its
// party enters the Bell's entry floor, and its `start` goes ahead only while that Bell's gate is
// open. The relay checks the gate; the room only remembers which Bell it is bound to.
//
// Lobbies are kept in the server database when one is given (T-060), so a party post made for
// the next Bell outlives a restart: its players reopen their sockets with the same tokens. A
// room that starts leaves the table; a run cut by a restart is void anyway.

import { randomBytes, randomInt } from "node:crypto";
import type { Database } from "../db/db.ts";
import { gate } from "./bell.ts";
import { riftNumbers } from "./content.ts";
import type { LobbyPlayer } from "./protocol.ts";
import type { Sheet } from "./sheets.ts";

export const MAX_SLOTS = 5;
/** No I or O: read aloud or typed, they are mistaken for 1 and 0. */
const CODE_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ";
const MAX_ROOMS = 2000;
/** A lobby nobody touches for this long is forgotten. */
export const LOBBY_IDLE_MS = 30 * 60_000;
/** A finished room stays readable for this long, so clients can find its run id. */
export const ENDED_KEEP_MS = 10 * 60_000;

export type RoomState = "lobby" | "running" | "ended";

export interface Player {
  /** 0 to 4. Slots stay dense in a lobby: when a player leaves, later slots move down. */
  slot: number;
  /** The wallet on behalf of which this slot was taken; "" for a practice room. */
  wallet: string;
  /** The C10 asset address of the character in this slot; "" for a practice room. */
  character: string;
  /** The C9 sheet the chain hook returned when the player joined. */
  sheet: Sheet;
  ready: boolean;
  token: string;
}

export interface Room {
  code: string;
  state: RoomState;
  /** The rift of a rift room; 0 for a Bell room, which has none. */
  rift: number;
  /** The Bell a party post is bound to, or null for a rift room (C4, C12). */
  bell: number | null;
  /** The entry floor of a Bell room (floors.json number); 0 for a rift room. */
  floor: number;
  /** A solo descent (T-062): a Bell room that takes nobody else and is not on the party board. */
  solo: boolean;
  /** True for a room whose descents do not lock the characters and do not write on chain. */
  practice: boolean;
  ladder?: boolean;
  /** In slot order. */
  players: Player[];
  host: Player;
  runId: string | null;
  /** When the room last changed, on the room list's clock. */
  touched: number;
  /** When it was made, on the wall clock (ms): the gate starts ready posts in this order (C4). */
  made: number;
  /** The leader bought the Tether for this Bell (C15, C4 M3); see `tethered` for what the start uses. */
  tether?: boolean;
  /** The writs the party filed (C15 M4), each for one lord on one Bell; only the room's Bell's count. */
  writs?: { lord: string; bell: number }[];
}

/** The lords the room holds a writ for on its Bell (C4 M4 `writs`); [] for a rift room. */
export function writsOf(room: Room): string[] {
  if (room.bell === null) return [];
  return (room.writs ?? []).filter((w) => w.bell === room.bell).map((w) => w.lord);
}

/**
 * Whether a room's party starts Tethered (C1 M3, C4 M3): a Bell party once its leader has bought
 * the Tether, and always a solo delver; a rift run (a pool attempt, practice, the training yard)
 * starts together at its rift's entrance.
 */
export function tethered(room: Room): boolean {
  return room.bell === null || room.solo || room.players.length === 1 || room.tether === true;
}

/** A refusal with the HTTP status that carries it. */
export class RoomError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

/** The name shown in the lobby and in the run record: the sheet's name, falling back to Delver. */
function sheetName(sheet: Sheet): string {
  const name = typeof sheet?.name === "string" ? sheet.name : "";
  return name || "Delver";
}

export function lobbyPlayers(room: Room): LobbyPlayer[] {
  return room.players.map(({ slot, character, sheet, ready }) => ({
    slot,
    name: sheetName(sheet),
    character,
    race: typeof sheet?.race === "string" ? sheet.race : "",
    class: typeof sheet?.class === "string" ? sheet.class : "",
    level: Number.isInteger(sheet?.level) ? (sheet.level as number) : 0,
    ready,
  }));
}

/** What `GET /api/rooms/:code` shows: never a token, never a wallet (owner-specific). */
export function roomView(room: Room) {
  return {
    code: room.code,
    state: room.state,
    rift: room.rift,
    bell: room.bell,
    practice: room.practice,
    ...(room.ladder ? { ladder: true } : {}),
    tether: tethered(room),
    writs: writsOf(room),
    players: lobbyPlayers(room),
    host: room.host.slot,
    runId: room.runId,
  };
}

/** The `lobby` message's Bell keys (C4): the Bell and its gate, or null for a rift room; the Tether and the writs. */
export function lobbyBell(room: Room): { bell: number | null; gate: { opens: number; closes: number } | null; tether: boolean; writs: string[] } {
  return room.bell === null ? { bell: null, gate: null, tether: tethered(room), writs: [] } : { bell: room.bell, gate: gate(room.bell), tether: tethered(room), writs: writsOf(room) };
}

export interface JoinRequest {
  wallet: string;
  character: string;
  sheet: Sheet;
}

/** A lobby as the rooms table keeps it: everything but the ready flags, which a restart clears. */
interface StoredRoom {
  code: string;
  rift: number;
  bell: number | null;
  floor: number;
  solo?: boolean;
  practice: boolean;
  ladder?: boolean;
  host: number;
  made: number;
  players: Omit<Player, "ready">[];
  tether?: boolean;
  writs?: { lord: string; bell: number }[];
}

export class Rooms {
  #rooms = new Map<string, Room>();
  #now: () => number;
  #wall: () => number;
  #db?: Database;

  /**
   * `now` is a millisecond clock; tests pass their own to make rooms go stale. With `db` the
   * lobbies are kept in its rooms table and read back here.
   */
  constructor(now: () => number, options: { db?: Database; wall?: () => number } = {}) {
    this.#now = now;
    this.#wall = options.wall ?? Date.now;
    this.#db = options.db;
    if (this.#db) this.#load();
  }

  #load(): void {
    const rows = this.#db!.prepare("SELECT room FROM rooms ORDER BY made_at, code").all() as { room: string }[];
    for (const row of rows) {
      try {
        const stored = JSON.parse(row.room) as StoredRoom;
        const players: Player[] = stored.players.map((p) => ({ ...p, ready: false }));
        if (players.length === 0) continue;
        const room: Room = {
          code: stored.code,
          state: "lobby",
          rift: stored.rift,
          bell: stored.bell,
          floor: stored.floor,
          solo: stored.solo ?? false,
          practice: stored.practice,
          ladder: stored.ladder === true,
          players,
          host: players[Math.min(stored.host, players.length - 1)],
          runId: null,
          touched: this.#now(),
          made: stored.made,
          tether: stored.tether === true,
          writs: stored.writs ?? [],
        };
        this.#rooms.set(room.code, room);
      } catch (err) {
        console.error("rooms: cannot read a stored lobby:", err);
      }
    }
  }

  /** Writes a lobby to the table, or takes it off once it is running, ended or gone. */
  #store(room: Room): void {
    if (!this.#db) return;
    if (room.state !== "lobby" || room.players.length === 0 || this.#rooms.get(room.code) !== room) {
      this.#db.prepare("DELETE FROM rooms WHERE code = ?").run(room.code);
      return;
    }
    const stored: StoredRoom = {
      code: room.code,
      rift: room.rift,
      bell: room.bell,
      floor: room.floor,
      solo: room.solo,
      practice: room.practice,
      ladder: room.ladder === true,
      host: room.host.slot,
      made: room.made,
      players: room.players.map(({ ready: _ready, ...p }) => p),
      ...(room.tether ? { tether: true } : {}),
      ...(room.writs?.length ? { writs: room.writs } : {}),
    };
    this.#db
      .prepare("INSERT INTO rooms (code, bell, made_at, room) VALUES (?, ?, ?, ?) ON CONFLICT (code) DO UPDATE SET bell = excluded.bell, room = excluded.room")
      .run(room.code, room.bell, room.made, JSON.stringify(stored));
  }

  /** The leader bought the Tether for the room's Bell (C15): kept with the lobby. */
  setTether(room: Room): void {
    room.tether = true;
    room.touched = this.#now();
    this.#store(room);
  }

  /** A writ filed for the room's Bell (C15 M4): kept with the lobby. */
  addWrit(room: Room, lord: string): void {
    if (room.bell === null) return;
    room.writs = [...(room.writs ?? []).filter((w) => w.bell === room.bell && w.lord !== lord), { lord, bell: room.bell }];
    room.touched = this.#now();
    this.#store(room);
  }

  /** Every room, in the order they were made. */
  all(): Room[] {
    return [...this.#rooms.values()].sort((a, b) => a.made - b.made || a.code.localeCompare(b.code));
  }

  get size(): number {
    return this.#rooms.size;
  }

  get(code: string): Room | undefined {
    return this.#rooms.get(code.toUpperCase());
  }

  /**
   * Opens a room with its creator in slot 0: a rift room, or with `bell` a party post for that
   * Bell's entry floor (whether the Bell may be posted for is the caller's check, C5).
   */
  create(join: JoinRequest, rift: unknown = 0, practice: boolean = false, bell: { bell: number; floor: number; solo?: boolean } | null = null, ladder: boolean = false): { room: Room; player: Player } {
    if (bell) {
      if (practice) throw new RoomError(400, "a Bell room is never practice");
    } else if (typeof rift !== "number" || !riftNumbers().includes(rift)) throw new RoomError(400, "unknown rift");
    if (this.#rooms.size >= MAX_ROOMS) throw new RoomError(503, "the server has no free rooms");
    let code: string;
    do {
      code = Array.from({ length: 4 }, () => CODE_LETTERS[randomInt(CODE_LETTERS.length)]).join("");
    } while (this.#rooms.has(code));
    const player = this.#player(0, join);
    const room: Room = {
      code,
      state: "lobby",
      rift: bell ? 0 : (rift as number),
      bell: bell ? bell.bell : null,
      floor: bell ? bell.floor : 0,
      solo: bell?.solo === true,
      practice,
      ladder,
      players: [player],
      host: player,
      runId: null,
      touched: this.#now(),
      made: this.#wall(),
    };
    this.#rooms.set(code, room);
    this.#store(room);
    return { room, player };
  }

  join(code: string, join: JoinRequest): { room: Room; player: Player } {
    const room = this.get(code);
    if (!room) throw new RoomError(404, "no such room");
    if (room.state !== "lobby") throw new RoomError(409, "the run has already started");
    if (room.players.length >= MAX_SLOTS) throw new RoomError(409, "the room is full");
    if (room.solo) throw new RoomError(409, "a solo descent takes nobody else");
    // One wallet, one slot in a room: the second slot would play the same character.
    if (join.wallet && room.players.some((p) => p.wallet === join.wallet)) throw new RoomError(409, "wallet already in the room");
    if (join.character && room.players.some((p) => p.character === join.character)) throw new RoomError(409, "character already in the room");
    const player = this.#player(room.players.length, join);
    room.players.push(player);
    room.touched = this.#now();
    this.#store(room);
    return { room, player };
  }

  /** The room and player a token opens, if any. */
  authenticate(code: string, token: string): { room: Room; player: Player } | undefined {
    const room = this.get(code);
    const player = room?.players.find((p) => p.token === token);
    return room && player ? { room, player } : undefined;
  }

  /** True when the ready flag changed (the relay then tells the room); a repeat changes nothing. */
  setReady(room: Room, player: Player, ready: boolean): boolean {
    if (room.state !== "lobby" || player.ready === ready) return false;
    player.ready = ready;
    room.touched = this.#now();
    return true;
  }

  /**
   * Removes a player from a lobby. Later slots move down so the party stays dense (the
   * simulation needs slots 0..n-1), the host role passes to the lowest slot, and an empty
   * room is forgotten. A started run keeps its slots: there the relay substitutes inputs.
   */
  leave(room: Room, player: Player): void {
    if (room.state !== "lobby" || !room.players.includes(player)) return;
    room.players = room.players.filter((p) => p !== player);
    room.players.forEach((p, slot) => (p.slot = slot));
    room.touched = this.#now();
    if (room.players.length === 0) this.#rooms.delete(room.code);
    else if (room.host === player) room.host = room.players[0];
    this.#store(room);
  }

  /**
   * Binds a lobby to another Bell: a party that missed its gate carries over (C4 `refused`
   * "gate", T-062). It does not count as the party touching its room, so a post nobody tends
   * still expires.
   */
  rebind(room: Room, bell: number): void {
    if (room.state !== "lobby" || room.bell === null) return;
    room.bell = bell;
    this.#store(room);
  }

  /** Lobby to running. From here on nobody can join. */
  start(room: Room, runId: string): void {
    room.state = "running";
    room.runId = runId;
    room.touched = this.#now();
    this.#store(room);
  }

  /** Running to ended. The room stays readable for a while, then expires. */
  end(room: Room): void {
    room.state = "ended";
    room.touched = this.#now();
  }

  /** Forgets idle lobbies and old finished rooms, and returns them. A running room never expires: its run has its own time limit. */
  sweep(): Room[] {
    const now = this.#now();
    const gone: Room[] = [];
    for (const room of this.#rooms.values()) {
      const keep = room.state === "lobby" ? LOBBY_IDLE_MS : room.state === "ended" ? ENDED_KEEP_MS : Infinity;
      if (now - room.touched >= keep) {
        this.#rooms.delete(room.code);
        this.#store(room);
        gone.push(room);
      }
    }
    return gone;
  }

  #player(slot: number, { wallet, character, sheet }: JoinRequest): Player {
    return { slot, wallet, character, sheet, ready: false, token: randomBytes(16).toString("hex") };
  }
}
