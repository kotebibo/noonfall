// The relay protocol of contract C4, mirrored by game/net/protocol.gd: three binary frames
// and a handful of JSON control messages.
//
//   0x01 INPUT  client -> server  [01][tick u32 LE][4 bytes C2]                    9 bytes
//   0x02 HASH   client -> server  [02][tick u32 LE][first 8 bytes of state hash]  13 bytes
//   0x03 TICK   server -> client  [03][tick u32 LE][players * 4 bytes][mask u8]   6 + 4 * players bytes
//
// Ticks count from 1 everywhere in the protocol: tick N is the Nth row the relay closed (at
// t0 + N * 1000 / 30 ms), and a simulation that has applied it reports `tick == N`. So HASH,
// `over` and `end` all speak of the state after N rows.
//
// Everything a client sends is validated here; a frame or message that fails is a protocol
// error and the relay drops the connection.

import type { Sheet } from "./sheets.ts";
import { MAX_TICKS, RECORD_SIZE, validRecord } from "./nfl.ts";

export const FRAME_INPUT = 0x01;
export const FRAME_HASH = 0x02;
export const FRAME_TICK = 0x03;
export const INPUT_FRAME_SIZE = 9;
export const HASH_FRAME_SIZE = 13;
/** Bytes of the state hash that travel in a HASH frame. */
export const HASH_PREFIX = 8;
/** Clients report a state hash every this many ticks, and on the last tick. */
export const HASH_EVERY = 30;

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
  /** Bit N is set when slot N sent nothing and the relay filled its record in. */
  mask: number;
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

export function encodeTick(tick: number, row: Uint8Array, mask: number): Buffer {
  const out = frame(FRAME_TICK, tick, 6 + row.length);
  out.set(row, 5);
  out[5 + row.length] = mask;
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

/** Decodes a TICK frame for a run of `players` slots. */
export function decodeTick(data: Uint8Array, players: number): TickFrame {
  const bytes = view(data);
  const size = players * RECORD_SIZE;
  if (bytes[0] !== FRAME_TICK || bytes.length !== 6 + size) throw new ProtocolError(`a TICK frame for ${players} players is ${6 + size} bytes`);
  const row = Buffer.from(bytes.subarray(5, 5 + size));
  for (let slot = 0; slot < players; slot++) {
    if (!validRecord(row, slot * RECORD_SIZE)) throw new ProtocolError("invalid input record");
  }
  const mask = bytes[5 + size];
  if (mask >> players !== 0) throw new ProtocolError("substituted mask names a slot that is not in the run");
  return { tick: bytes.readUInt32LE(1), row, mask };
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

export type ClientMessage =
  | { t: "ready"; ready: boolean }
  | { t: "start" }
  | { t: "over"; tick: number; outcome: Outcome };

export type ServerMessage =
  | { t: "hello"; room: string; slot: number }
  | { t: "lobby"; players: LobbyPlayer[]; host: number }
  | { t: "refused"; reason: string }
  | { t: "start"; runId: string; simVersion: number; seed: string; rift: number; party: StartParty[]; lead: number }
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
    default:
      throw new ProtocolError("unknown control message");
  }
}

export type { Sheet };
