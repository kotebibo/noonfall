// The merged input log of one run (contract C3 in docs/CONTRACTS.md), mirrored by game/sim/nfl.gd.
//
// Header (44 + 32 * players bytes):
//   0  "NFL1"   4  sim version u16   6  tick rate u8   7  players u8
//   8  seed[32]   40  rift id u16   42  class u8   43  reserved   44  loadout hash[32] per slot
// Body: groups of [count u8 1..255][row = players * 4 bytes].
// Input hash chain: h0 = SHA-256(header), hn = SHA-256(h(n-1) + row n).
//
// Both implementations must reproduce docs/vectors/vectors.json.

import { createHash } from "node:crypto";
import { config } from "../config.ts";
import { kits } from "./content.ts";

export const MAGIC = "NFL1";
export const HEADER_FIXED = 44;
export const DIGEST_SIZE = 32;
/** One player's input for one tick (contract C2). */
export const RECORD_SIZE = 4;
export const TICK_RATE = 30;
export const MAX_PLAYERS = 5;
/** Thirty minutes: no run may be longer. */
export const MAX_TICKS = 30 * 60 * TICK_RATE;

export interface NflLog {
  simVersion: number;
  seed: Uint8Array;
  rift: number;
  /** 0 SPEC, 1 OPEN. */
  runClass: number;
  /** One 32-byte hash per slot; its length is the number of players. */
  loadoutHashes: Uint8Array[];
  /** Expanded rows, one per tick, each players * 4 bytes, concatenated. */
  rows: Uint8Array;
}

/** A log or a value that does not follow contract C3. */
export class NflError extends Error {}

/** True when a C2 record is well formed: move in range and the reserved bits clear. */
export function validRecord(bytes: Uint8Array, offset = 0): boolean {
  return bytes[offset] <= 16 && (bytes[offset + 3] & 0xf0) === 0;
}

export function rowSize(log: NflLog): number {
  return log.loadoutHashes.length * RECORD_SIZE;
}

export function tickCount(log: NflLog): number {
  return log.rows.length / rowSize(log);
}

function sha256(...parts: Uint8Array[]): Buffer {
  const hash = createHash("sha256");
  for (const part of parts) hash.update(part);
  return hash.digest();
}

/** Refuses a log the header cannot describe, so the relay can never write a file the verifier cannot read. */
function check(log: NflLog): void {
  const players = log.loadoutHashes.length;
  if (players < 1 || players > MAX_PLAYERS) throw new NflError("bad player count");
  if (log.seed.length !== DIGEST_SIZE || log.loadoutHashes.some((h) => h.length !== DIGEST_SIZE)) throw new NflError("seed and loadout hashes are 32 bytes each");
  if (log.runClass !== 0 && log.runClass !== 1) throw new NflError("bad class");
  if (!Number.isInteger(log.simVersion) || log.simVersion < 0 || log.simVersion > 0xffff) throw new NflError("bad sim version");
  if (!Number.isInteger(log.rift) || log.rift < 0 || log.rift > 0xffff) throw new NflError("bad rift id");
  if (log.rows.length % rowSize(log) !== 0) throw new NflError("rows are not a whole number of ticks");
  if (tickCount(log) > MAX_TICKS) throw new NflError("run too long");
}

export function headerBytes(log: NflLog): Buffer {
  check(log);
  const header = Buffer.alloc(HEADER_FIXED + DIGEST_SIZE * log.loadoutHashes.length);
  header.write(MAGIC, 0, "ascii");
  header.writeUInt16LE(log.simVersion, 4);
  header[6] = TICK_RATE;
  header[7] = log.loadoutHashes.length;
  header.set(log.seed, 8);
  header.writeUInt16LE(log.rift, 40);
  header[42] = log.runClass;
  log.loadoutHashes.forEach((hash, slot) => header.set(hash, HEADER_FIXED + DIGEST_SIZE * slot));
  return header;
}

/** The whole file: header, then the run-length encoded body. */
export function encode(log: NflLog): Buffer {
  const header = headerBytes(log);
  const size = rowSize(log);
  const total = tickCount(log);
  const out = Buffer.alloc(header.length + total * (1 + size));
  let at = header.copy(out);
  for (let t = 0; t < total; ) {
    const row = log.rows.subarray(t * size, (t + 1) * size);
    let run = 1;
    while (run < 255 && t + run < total && row.every((byte, k) => byte === log.rows[(t + run) * size + k])) run++;
    out[at] = run;
    out.set(row, at + 1);
    at += 1 + size;
    t += run;
  }
  return out.subarray(0, at);
}

/** Parses a file, rejecting anything game/sim/nfl.gd would reject. */
export function decode(data: Uint8Array): NflLog {
  const file = Buffer.from(data.buffer, data.byteOffset, data.byteLength);
  if (file.length < HEADER_FIXED || file.toString("ascii", 0, 4) !== MAGIC) throw new NflError("not an NFL1 file");
  const players = file[7];
  if (players < 1 || players > MAX_PLAYERS || file[6] !== TICK_RATE) throw new NflError("bad player count or tick rate");
  if (file[42] > 1 || file[43] !== 0) throw new NflError("bad class or reserved byte");
  let at = HEADER_FIXED;
  if (file.length < at + DIGEST_SIZE * players) throw new NflError("truncated header");
  const loadoutHashes: Buffer[] = [];
  for (let slot = 0; slot < players; slot++, at += DIGEST_SIZE) loadoutHashes.push(file.subarray(at, at + DIGEST_SIZE));

  const size = players * RECORD_SIZE;
  const groups: { count: number; row: Buffer }[] = [];
  let total = 0;
  for (; at < file.length; at += 1 + size) {
    const count = file[at];
    if (count === 0 || at + 1 + size > file.length) throw new NflError("truncated or empty group");
    total += count;
    if (total > MAX_TICKS) throw new NflError("run too long");
    const row = file.subarray(at + 1, at + 1 + size);
    for (let slot = 0; slot < players; slot++) {
      if (!validRecord(row, slot * RECORD_SIZE)) throw new NflError("invalid input record");
    }
    groups.push({ count, row });
  }
  const rows = Buffer.alloc(total * size);
  let tick = 0;
  for (const { count, row } of groups) {
    for (let c = 0; c < count; c++, tick++) rows.set(row, tick * size);
  }
  return { simVersion: file.readUInt16LE(4), seed: file.subarray(8, 40), rift: file.readUInt16LE(40), runClass: file[42], loadoutHashes, rows };
}

/** The input hash chain's final value. An empty run's input hash is the header's hash. */
export function inputHash(log: NflLog): Buffer {
  let hash = sha256(headerBytes(log));
  const size = rowSize(log);
  for (let at = 0; at < log.rows.length; at += size) hash = sha256(hash, log.rows.subarray(at, at + size));
  return hash;
}

function quote(text: string): string {
  return `"${text.replaceAll("\\", "\\\\").replaceAll('"', '\\"')}"`;
}

/**
 * Canonical JSON: keys sorted, no whitespace, integers and strings only (booleans and arrays
 * pass through). Loadout hashes are taken over this text, so it must match
 * Content.canonical_json in game/sim/content.gd byte for byte. Content ids are ASCII, so
 * sorting by UTF-16 code unit here and by code point there give the same order.
 */
export function canonicalJson(value: unknown): string {
  if (typeof value === "string") return quote(value);
  if (typeof value === "boolean") return value ? "true" : "false";
  if (typeof value === "number" && Number.isSafeInteger(value)) return String(value);
  if (Array.isArray(value)) return `[${value.map(canonicalJson).join(",")}]`;
  if (typeof value === "object" && value !== null) {
    const object = value as Record<string, unknown>;
    const members = Object.keys(object)
      .sort()
      .map((key) => `${quote(key)}:${canonicalJson(object[key])}`);
    return `{${members.join(",")}}`;
  }
  throw new NflError("canonical JSON holds integers, strings, booleans, arrays and objects only");
}

/** SHA-256 of canonical_json(kit) + "#" + sim version (contract C3). */
export function loadoutHash(kitId: string, simVersion: number = config.simVersion): Buffer {
  if (!Object.hasOwn(kits(), kitId)) throw new NflError(`unknown kit ${kitId}`);
  return sha256(Buffer.from(`${canonicalJson(kits()[kitId])}#${simVersion}`, "utf8"));
}
