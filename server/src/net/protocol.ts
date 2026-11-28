// The relay protocol of contract C4, mirrored by game/net/protocol.gd: three binary frames
// and a handful of JSON control messages.
//
//   0x01 INPUT  client -> server  [01][tick u32 LE][4 bytes C2]                    9 bytes
//   0x02 HASH   client -> server  [02][tick u32 LE][first 8 bytes of state hash]  13 bytes
//   0x03 TICK   server -> client  [03][tick u32 LE][players * 4 bytes][mask u8]   6 + 4 * players bytes
//                                 then [salt 4 bytes] if mask bit 6, then [n u8][n stamp records] if bit 7
//
// Mask bits 0 to 4 are the substituted slots and bit 5 is zero, so a frame with bits 5 to 7
// clear is exactly the M1 frame (C4 as amended for M2, C13).
//
// Ticks count from 1 everywhere in the protocol: tick N is the Nth row the relay closed (at
// t0 + N * 1000 / 30 ms), and a simulation that has applied it reports `tick == N`. So HASH,
// `over` and `end` all speak of the state after N rows.
//
// Everything a client sends is validated here; a frame or message that fails is a protocol
// error and the relay drops the connection.

import type { Sheet } from "./sheets.ts";
import { MAX_TICKS, NflError, RECORD_SIZE, splitStamps, validRecord } from "./nfl.ts";

export const FRAME_INPUT = 0x01;
export const FRAME_HASH = 0x02;
export const FRAME_TICK = 0x03;
export const INPUT_FRAME_SIZE = 9;
export const HASH_FRAME_SIZE = 13;
/** Bytes of the state hash that travel in a HASH frame. */
export const HASH_PREFIX = 8;
/** Clients report a state hash every this many ticks, and on the last tick. */
export const HASH_EVERY = 30;
/** TICK mask bits beside the substituted slots (C4 as amended for M2). */
export const MASK_SUBSTITUTED = 0x1f;
export const MASK_SALT = 0x40;
export const MASK_STAMPS = 0x80;
export const SALT_SIZE = 4;

export const OUTCOMES = ["clear", "wipe", "enrage", "timeout"] as const;
export type Outcome = (typeof OUTCOMES)[number];

export class ProtocolError extends Error {}

export interface InputFrame {
  type: "input";
  /** The tick the client was aiming at. Version 1 of the relay ignores it: the latest input wins. */
  tick: number;
  record: Buffer;
}

export interface HashFrame {
  type: "hash";
  tick: number;
  /** The first 8 bytes of the state hash, as 16 hex characters. */
  hash: string;
}

export interface TickFrame {
  tick: number;
  /** The C2 records of every slot, in slot order. */
  row: Buffer;
  /** Bit N is set when slot N sent nothing and the relay filled its record in (bits 0 to 4 only). */
  mask: number;
  /** The tick's salt (C12, C13) when mask bit 6 was set. */
  salt?: Buffer;
  /** The tick's written stamp records (C13), concatenated in order; empty when none. */
  stamps: Buffer;
}

function view(data: Uint8Array): Buffer {
  return Buffer.from(data.buffer, data.byteOffset, data.byteLength);
}

function frame(type: number, tick: number, size: number): Buffer {
  const out = Buffer.alloc(size);
  out[0] = type;
  out.writeUInt32LE(tick, 1);
  return out;
}

export function encodeInput(tick: number, record: Uint8Array): Buffer {
  const out = frame(FRAME_INPUT, tick, INPUT_FRAME_SIZE);
  out.set(record, 5);
  return out;
}

export function encodeHash(tick: number, hashHex: string): Buffer {
  const out = frame(FRAME_HASH, tick, HASH_FRAME_SIZE);
  out.write(hashHex.slice(0, HASH_PREFIX * 2), 5, "hex");
  return out;
}

/**
 * A TICK frame. `mask` holds the substituted slots; the salt and the stamp records (each
 * [kind][len][payload], C13) set bits 6 and 7 when present.
 */
export function encodeTick(tick: number, row: Uint8Array, mask: number, salt?: Uint8Array, stamps: Uint8Array[] = []): Buffer {
  const extra = (salt ? SALT_SIZE : 0) + (stamps.length > 0 ? 1 + stamps.reduce((n, r) => n + r.length, 0) : 0);
  const out = frame(FRAME_TICK, tick, 6 + row.length + extra);
  out.set(row, 5);
  let at = 5 + row.length;
  out[at++] = (mask & MASK_SUBSTITUTED) | (salt ? MASK_SALT : 0) | (stamps.length > 0 ? MASK_STAMPS : 0);
  if (salt) {
    out.set(salt.subarray(0, SALT_SIZE), at);
    at += SALT_SIZE;
  }
  if (stamps.length > 0) {
    out[at++] = stamps.length;
    for (const record of stamps) {
      out.set(record, at);
      at += record.length;
    }
  }
  return out;
}

/** Decodes a binary frame a client may send: INPUT or HASH. */
export function decodeClientFrame(data: Uint8Array): InputFrame | HashFrame {
  const bytes = view(data);
  if (bytes[0] === FRAME_INPUT) {
    if (bytes.length !== INPUT_FRAME_SIZE) throw new ProtocolError("an INPUT frame is 9 bytes");
    const record = Buffer.from(bytes.subarray(5));
    if (!validRecord(record)) throw new ProtocolError("invalid input record");
    return { type: "input", tick: bytes.readUInt32LE(1), record };
  }
  if (bytes[0] === FRAME_HASH) {
    if (bytes.length !== HASH_FRAME_SIZE) throw new ProtocolError("a HASH frame is 13 bytes");
    const tick = bytes.readUInt32LE(1);
    if (tick < 1 || tick > MAX_TICKS) throw new ProtocolError("HASH tick out of range");
    return { type: "hash", tick, hash: bytes.toString("hex", 5) };
  }
  throw new ProtocolError("unknown frame type");
}

/** Decodes a TICK frame for a run of `players` slots, salt and stamps included. */
export function decodeTick(data: Uint8Array, players: number): TickFrame {
  const bytes = view(data);
  const size = players * RECORD_SIZE;
  if (bytes[0] !== FRAME_TICK || bytes.length < 6 + size) throw new ProtocolError(`a TICK frame for ${players} players is at least ${6 + size} bytes`);
  const row = Buffer.from(bytes.subarray(5, 5 + size));
  for (let slot = 0; slot < players; slot++) {
    if (!validRecord(row, slot * RECORD_SIZE)) throw new ProtocolError("invalid input record");
  }
  const full = bytes[5 + size];
  const mask = full & MASK_SUBSTITUTED;
  if (mask >> players !== 0 || (full & 0x20) !== 0) throw new ProtocolError("substituted mask names a slot that is not in the run");
  let at = 6 + size;
  let salt: Buffer | undefined;
  if (full & MASK_SALT) {
    if (bytes.length < at + SALT_SIZE) throw new ProtocolError("a salted TICK frame is cut short");
    salt = Buffer.from(bytes.subarray(at, at + SALT_SIZE));
    at += SALT_SIZE;
  }
  let stamps = Buffer.alloc(0);
  if (full & MASK_STAMPS) {
    if (bytes.length < at + 1) throw new ProtocolError("a stamped TICK frame is cut short");
    const n = bytes[at++];
    const start = at;
    for (let k = 0; k < n; k++) {
      if (bytes.length < at + 2) throw new ProtocolError("a stamp record is cut short");
      at += 2 + bytes[at + 1];
    }
    if (n === 0 || at > bytes.length) throw new ProtocolError("a stamped TICK frame is cut short");
    stamps = Buffer.from(bytes.subarray(start, at));
    try {
      splitStamps(stamps);
    } catch (err) {
      throw new ProtocolError((err as NflError).message);
    }
  }
  if (at !== bytes.length) throw new ProtocolError(`a TICK frame for ${players} players has trailing bytes`);
  return { tick: bytes.readUInt32LE(1), row, mask, salt, stamps };
}

/** A row of the lobby message (C4): the character and its visible fields. */
export interface LobbyPlayer {
  slot: number;
  name: string;
  /** The C10 asset the player joined with; "" for a practice slot that has no character. */
  character: string;
  race: string;
  class: string;
  level: number;
  ready: boolean;
}

/** A member of the party in the `start` message: slot, character asset and the C9 sheet. */
export interface StartParty {
  slot: number;
  character: string;
  sheet: Record<string, unknown>;
}

/** The kinds of claim a client may send (C4 as amended for M2 and M4). */
export const CLAIM_KINDS = ["warden", "chief"] as const;

export type ClientMessage =
  | { t: "ready"; ready: boolean }
  | { t: "start" }
  | { t: "over"; tick: number; outcome: Outcome }
  | { t: "claim"; kind: "warden"; rift: number; opening: number; tick: number }
  | { t: "claim"; kind: "chief"; floor: number; tick: number };

/** A rift run's `start` (C4): the training yard, a practice room, rift 2, a sealed pool attempt. */
export interface RiftStart {
  t: "start";
  runId: string;
  simVersion: number;
  seed: string;
  rift: number;
  party: StartParty[];
  lead: number;
}

/** A Bell descent's `start` (C4 as amended for M2): no `rift`; the floor seed and the party's own. */
export interface BellStart {
  t: "start";
  runId: string;
  simVersion: number;
  /** The entry floor's seed, child(bell seed, "floor:<n>"), 64 hex. */
  seed: string;
  partySeed: string;
  /** The seeds of the floors below, child(bell seed, "floor:<n>"), 64 hex each in floor order; [] when the portal is shut (C12 M3). */
  nextSeeds: string[];
  floor: number;
  bell: number;
  bellOffset: number;
  tether: boolean;
  riftCooldown: number;
  salted: boolean;
  party: StartParty[];
  lead: number;
}

export type StartMessage = RiftStart | BellStart;

export type ServerMessage =
  | { t: "hello"; room: string; slot: number }
  | { t: "lobby"; players: LobbyPlayer[]; host: number; bell: number | null; gate: { opens: number; closes: number } | null; tether: boolean; writs: string[] }
  | { t: "refused"; reason: string }
  | StartMessage
  | { t: "desync"; tick: number }
  | { t: "end"; runId: string; ticks: number; reason: "over" | "abandoned" };

export function encodeMessage(message: ClientMessage | ServerMessage): string {
  return JSON.stringify(message);
}

/** Parses a control message from a client, keeping only the fields contract C4 names. */
export function parseClientMessage(text: string): ClientMessage {
  let parsed: unknown;
  try {
    parsed = JSON.parse(text);
  } catch {
    throw new ProtocolError("a control message must be JSON");
  }
  if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) throw new ProtocolError("a control message must be a JSON object");
  const message = parsed as Record<string, unknown>;
  switch (message.t) {
    case "ready":
      if (typeof message.ready !== "boolean") throw new ProtocolError("ready must be true or false");
      return { t: "ready", ready: message.ready };
    case "start":
      return { t: "start" };
    case "over": {
      const { tick, outcome } = message;
      if (typeof tick !== "number" || !Number.isInteger(tick) || tick < 1 || tick > MAX_TICKS) throw new ProtocolError("over.tick out of range");
      if (!OUTCOMES.includes(outcome as Outcome)) throw new ProtocolError("over.outcome is not a final outcome");
      return { t: "over", tick, outcome: outcome as Outcome };
    }
    case "claim": {
      const { kind, rift, opening, tick } = message;
      if (!CLAIM_KINDS.includes(kind as "warden")) throw new ProtocolError("claim.kind is not a known claim");
      if (kind === "chief") {
        // C4 M4: a hidden boss's claim names its floor, not a rift.
        const floor = message.floor;
        if (typeof floor !== "number" || !Number.isInteger(floor) || floor < 1 || floor > 0xff) throw new ProtocolError("claim.floor out of range");
        if (typeof tick !== "number" || !Number.isInteger(tick) || tick < 0 || tick > MAX_TICKS) throw new ProtocolError("claim.tick out of range");
        return { t: "claim", kind: "chief", floor, tick };
      }
      if (typeof rift !== "number" || !Number.isInteger(rift) || rift < 1 || rift > 0xffff) throw new ProtocolError("claim.rift out of range");
      if (typeof opening !== "number" || !Number.isInteger(opening) || opening < 0 || opening > 0xff) throw new ProtocolError("claim.opening out of range");
      if (typeof tick !== "number" || !Number.isInteger(tick) || tick < 0 || tick > MAX_TICKS) throw new ProtocolError("claim.tick out of range");
      return { t: "claim", kind: "warden", rift, opening, tick };
    }
    default:
      throw new ProtocolError("unknown control message");
  }
}

export type { Sheet };
