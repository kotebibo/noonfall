// Rooms: where a party of one to five gathers before a run (contracts C4 and C5).
// A room is created and joined over HTTP, which hands each player a token; the token then
// opens that player's WebSocket. This file knows nothing about sockets: the relay does.

import { randomBytes, randomInt } from "node:crypto";
import { defaultKit, kits, riftNumbers } from "./content.ts";
import type { LobbyPlayer } from "./protocol.ts";

export const MAX_SLOTS = 5;
/** No I or O: read aloud or typed, they are mistaken for 1 and 0. */
const CODE_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ";
const NAME_MAX = 16;
const MAX_ROOMS = 2000;
/** A lobby nobody touches for this long is forgotten. */
export const LOBBY_IDLE_MS = 30 * 60_000;
/** A finished room stays readable for this long, so clients can find its run id. */
export const ENDED_KEEP_MS = 10 * 60_000;

export type RoomState = "lobby" | "running" | "ended";

export interface Player {
  /** 0 to 4. Slots stay dense in a lobby: when a player leaves, later slots move down. */
  slot: number;
  name: string;
  kit: string;
  ready: boolean;
  token: string;
}

export interface Room {
  code: string;
  state: RoomState;
  rift: number;
  /** In slot order. */
  players: Player[];
  host: Player;
  runId: string | null;
  /** When the room last changed, on the room list's clock. */
  touched: number;
}

/** A refusal with the HTTP status that carries it. */
export class RoomError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

function cleanName(name: unknown): string {
  if (name === undefined) return "Delver";
  if (typeof name !== "string") throw new RoomError(400, "name must be a string");
  // Control characters would break lobby lists; the cut is by code point so no emoji is halved.
  const text = [...name.replace(/[\u0000-\u001f\u007f]/g, "").trim()].slice(0, NAME_MAX).join("");
  return text || "Delver";
}

export function lobbyPlayers(room: Room): LobbyPlayer[] {
  return room.players.map(({ slot, name, kit, ready }) => ({ slot, name, kit, ready }));
}

/** What `GET /api/rooms/:code` shows: never a token. */
export function roomView(room: Room) {
  return { code: room.code, state: room.state, rift: room.rift, players: lobbyPlayers(room), host: room.host.slot, runId: room.runId };
}

export class Rooms {
  #rooms = new Map<string, Room>();
  #now: () => number;

  /** `now` is a millisecond clock; tests pass their own to make rooms go stale. */
  constructor(now: () => number) {
    this.#now = now;
  }

  get size(): number {
    return this.#rooms.size;
  }

  get(code: string): Room | undefined {
    return this.#rooms.get(code.toUpperCase());
  }

  create(name: unknown, rift: unknown = 0): { room: Room; player: Player } {
    if (typeof rift !== "number" || !riftNumbers().includes(rift)) throw new RoomError(400, "unknown rift");
    if (this.#rooms.size >= MAX_ROOMS) throw new RoomError(503, "the server has no free rooms");
    let code: string;
    do {
      code = Array.from({ length: 4 }, () => CODE_LETTERS[randomInt(CODE_LETTERS.length)]).join("");
    } while (this.#rooms.has(code));
    const player = this.#player(0, name);
    const room: Room = { code, state: "lobby", rift, players: [player], host: player, runId: null, touched: this.#now() };
    this.#rooms.set(code, room);
    return { room, player };
  }

  join(code: string, name: unknown): { room: Room; player: Player } {
    const room = this.get(code);
    if (!room) throw new RoomError(404, "no such room");
    if (room.state !== "lobby") throw new RoomError(409, "the run has already started");
    if (room.players.length >= MAX_SLOTS) throw new RoomError(409, "the room is full");
    const player = this.#player(room.players.length, name);
    room.players.push(player);
    room.touched = this.#now();
    return { room, player };
  }

  /** The room and player a token opens, if any. */
  authenticate(code: string, token: string): { room: Room; player: Player } | undefined {
    const room = this.get(code);
    const player = room?.players.find((p) => p.token === token);
    return room && player ? { room, player } : undefined;
  }

  /** Changes a player's kit while the room is a lobby. False when the kit does not exist. */
  setKit(room: Room, player: Player, kit: string): boolean {
    if (room.state !== "lobby" || !Object.hasOwn(kits(), kit)) return false;
    player.kit = kit;
    room.touched = this.#now();
    return true;
  }

  setReady(room: Room, player: Player, ready: boolean): boolean {
    if (room.state !== "lobby") return false;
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
  }

  /** Lobby to running. From here on nobody can join. */
  start(room: Room, runId: string): void {
    room.state = "running";
    room.runId = runId;
    room.touched = this.#now();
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
        gone.push(room);
      }
    }
    return gone;
  }

  #player(slot: number, name: unknown): Player {
    return { slot, name: cleanName(name), kit: defaultKit(), ready: false, token: randomBytes(16).toString("hex") };
  }
}
