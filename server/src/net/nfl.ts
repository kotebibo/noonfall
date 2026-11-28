// The merged input log of one run (contract C3 in docs/CONTRACTS.md, with its M2 amendment),
// mirrored by game/sim/nfl.gd.
//
// Header v1 (44 + 32 * players bytes):
//   0  "NFL1"   4  sim version u16   6  tick rate u8   7  players u8
//   8  seed[32]   40  rift id u16   42  class u8 (always 1, OPEN)   43  reserved   44  sheet hash[32] per slot
// Header v2 (88 + 32 * players bytes), written for every run since T-057:
//   0  "NFL2"   4 to 42 as v1, 40 being the place (the entry floor's number for a Bell descent)
//   43 flags (bit 0 Bell descent, bit 1 Tethered, bit 2 salted)   44 bell id u32   48 bell offset u32
//   52 party seed[32]   84 rift cooldown u32   88 sheet hash[32] per slot
// Body: groups of [count u8 1..255][row = players * 4 bytes]. v2 adds stamp groups [0][stamp
// record] (C13), each belonging to the first tick of the next row group; a writer starts a new
// row group at every stamped tick. Salts are never written.
// Input hash chain: h0 = SHA-256(header), hn = SHA-256(h(n-1) + row n + tick n's written stamps).
//
// Both implementations must reproduce docs/vectors/vectors.json.

import { createHash } from "node:crypto";

export const MAGIC = "NFL1";
export const MAGIC_V2 = "NFL2";
export const HEADER_FIXED = 44;
export const HEADER_FIXED_V2 = 88;
export const DIGEST_SIZE = 32;
/** One player's input for one tick (contract C2). */
export const RECORD_SIZE = 4;
export const TICK_RATE = 30;
export const MAX_PLAYERS = 5;
/** Thirty minutes: no run may be longer (C3 keeps 54,000 until floors 6 and deeper). */
export const MAX_TICKS = 30 * 60 * TICK_RATE;
/** The only class byte. The field survives the SPEC cut; any other value is a refused log. */
export const CLASS_OPEN = 1;

/** Header v2 flags (C3 as amended for M2). */
export const FLAG_BELL = 1;
export const FLAG_TETHERED = 2;
export const FLAG_SALTED = 4;
const FLAGS_KNOWN = FLAG_BELL | FLAG_TETHERED | FLAG_SALTED;

/** Stamp kinds (C13). */
export const STAMP_SALT = 1;
export const STAMP_WARDEN_ROLL = 2;
export const STAMP_ABSENT = 3;
/** C13 M3: the relic pick, stamped right after a warden_roll whose relic draw is below 33. */
export const STAMP_RELIC_PICK = 4;
/** C13 M4: a floor lord's waking on the run's first tick, with the party's writ byte. */
export const STAMP_LORD_WAKE = 5;
/** The kinds that may be written into a log's body or carried in a TICK frame's list, and their payload sizes. */
export const WRITTEN_STAMPS: Readonly<Record<number, number>> = { [STAMP_WARDEN_ROLL]: 6, [STAMP_ABSENT]: 2, [STAMP_RELIC_PICK]: 6, [STAMP_LORD_WAKE]: 2 };
const U32_MAX = 0xffffffff;

export interface NflLog {
  /** The file format: 2 (NFL2) unless set to 1. Every writer writes v2 since T-057; readers read both. */
  version?: 1 | 2;
  simVersion: number;
  /** The run seed, or the entry floor's seed for a Bell descent. */
  seed: Uint8Array;
  /** The place: the rift id, or the entry floor's number when the Bell flag is set. */
  rift: number;
  /** Header v2 flags; 0 when absent. */
  flags?: number;
  bell?: number;
  bellOffset?: number;
  /** 32 bytes for a Bell descent; zero (or absent) otherwise. */
  partySeed?: Uint8Array;
  riftCooldown?: number;
  /** One 32-byte sheet hash per slot (C9); its length is the number of players. */
  sheetHashes: Uint8Array[];
  /** Expanded rows, one per tick, each players * 4 bytes, concatenated. */
  rows: Uint8Array;
  /** Written stamp records by tick index (0 for the first row): that tick's records concatenated, in order (C13). */
  stamps?: Map<number, Uint8Array>;
}

/** A log or a value that does not follow contract C3. */
export class NflError extends Error {}

/** True when a C2 record is well formed: move in range and the reserved bits clear. */
export function validRecord(bytes: Uint8Array, offset = 0): boolean {
  return bytes[offset] <= 16 && (bytes[offset + 3] & 0xf0) === 0;
}

export function rowSize(log: NflLog): number {
  return log.sheetHashes.length * RECORD_SIZE;
}

export function tickCount(log: NflLog): number {
  return log.rows.length / rowSize(log);
}

export function isBellDescent(log: NflLog): boolean {
  return ((log.flags ?? 0) & FLAG_BELL) !== 0;
}

function sha256(...parts: Uint8Array[]): Buffer {
  const hash = createHash("sha256");
  for (const part of parts) hash.update(part);
  return hash.digest();
}

/** A stamp record: [kind u8][len u8][payload]. */
export function stampRecord(kind: number, payload: Uint8Array): Buffer {
  const out = Buffer.alloc(2 + payload.length);
  out[0] = kind;
  out[1] = payload.length;
  out.set(payload, 2);
  return out;
}

/**
 * Splits concatenated written stamp records, refusing an unknown kind, a wrong length or a
 * record cut short (C13: a malformed log or frame). Returns each record's kind and payload.
 */
export function splitStamps(records: Uint8Array): { kind: number; payload: Buffer }[] {
  const bytes = Buffer.from(records.buffer, records.byteOffset, records.byteLength);
  const out: { kind: number; payload: Buffer }[] = [];
  for (let at = 0; at < bytes.length; ) {
    if (at + 2 > bytes.length) throw new NflError("truncated stamp record");
    const kind = bytes[at];
    const size = bytes[at + 1];
    if (WRITTEN_STAMPS[kind] !== size) throw new NflError(`unknown stamp kind ${kind} or wrong length`);
    if (at + 2 + size > bytes.length) throw new NflError("truncated stamp record");
    out.push({ kind, payload: bytes.subarray(at + 2, at + 2 + size) });
    at += 2 + size;
  }
  return out;
}

function u32(value: number | undefined, what: string): number {
  const n = value ?? 0;
  if (!Number.isInteger(n) || n < 0 || n > U32_MAX) throw new NflError(`${what} is not a u32`);
  return n;
}

/** Refuses a log the header cannot describe, so the relay can never write a file the verifier cannot read. */
function check(log: NflLog): void {
  const players = log.sheetHashes.length;
  if (players < 1 || players > MAX_PLAYERS) throw new NflError("bad player count");
  if (log.seed.length !== DIGEST_SIZE || log.sheetHashes.some((h) => h.length !== DIGEST_SIZE)) throw new NflError("seed and sheet hashes are 32 bytes each");
  if (!Number.isInteger(log.simVersion) || log.simVersion < 0 || log.simVersion > 0xffff) throw new NflError("bad sim version");
  if (!Number.isInteger(log.rift) || log.rift < 0 || log.rift > 0xffff) throw new NflError("bad rift id");
  if (log.rows.length % rowSize(log) !== 0) throw new NflError("rows are not a whole number of ticks");
  const ticks = tickCount(log);
  if (ticks > MAX_TICKS) throw new NflError("run too long");
  const flags = log.flags ?? 0;
  const bellFields = [log.bell ?? 0, log.bellOffset ?? 0, log.riftCooldown ?? 0];
  const partySeed = log.partySeed ?? Buffer.alloc(0);
  if ((log.version ?? 2) === 1) {
    if (flags !== 0 || bellFields.some((v) => v !== 0) || partySeed.some((b) => b !== 0) || (log.stamps?.size ?? 0) > 0) {
      throw new NflError("an NFL1 log has no flags, Bell fields or stamps");
    }
    return;
  }
  if (!Number.isInteger(flags) || (flags & ~FLAGS_KNOWN) !== 0) throw new NflError("flag bits 3 to 7 must be zero");
  u32(log.bell, "bell id");
  u32(log.bellOffset, "bell offset");
  u32(log.riftCooldown, "rift cooldown");
  if (partySeed.length !== 0 && partySeed.length !== DIGEST_SIZE) throw new NflError("the party seed is 32 bytes");
  if (!(flags & FLAG_BELL) && (bellFields.some((v) => v !== 0) || partySeed.some((b) => b !== 0))) {
    throw new NflError("Bell fields are set on a run that is not a Bell descent");
  }
  for (const [tick, records] of log.stamps ?? []) {
    if (!Number.isInteger(tick) || tick < 0 || tick >= ticks) throw new NflError("stamp records with no tick after them");
    splitStamps(records);
  }
}

export function headerBytes(log: NflLog): Buffer {
  check(log);
  const v2 = (log.version ?? 2) === 2;
  const fixed = v2 ? HEADER_FIXED_V2 : HEADER_FIXED;
  const header = Buffer.alloc(fixed + DIGEST_SIZE * log.sheetHashes.length);
  header.write(v2 ? MAGIC_V2 : MAGIC, 0, "ascii");
  header.writeUInt16LE(log.simVersion, 4);
  header[6] = TICK_RATE;
  header[7] = log.sheetHashes.length;
  header.set(log.seed, 8);
  header.writeUInt16LE(log.rift, 40);
  header[42] = CLASS_OPEN;
  if (v2) {
    header[43] = log.flags ?? 0;
    header.writeUInt32LE(log.bell ?? 0, 44);
    header.writeUInt32LE(log.bellOffset ?? 0, 48);
    if (log.partySeed && log.partySeed.length === DIGEST_SIZE) header.set(log.partySeed, 52);
    header.writeUInt32LE(log.riftCooldown ?? 0, 84);
  }
  log.sheetHashes.forEach((hash, slot) => header.set(hash, fixed + DIGEST_SIZE * slot));
  return header;
}

/** The whole file: header, then the run-length encoded body. A stamped tick starts a new group, its stamp groups just before it. */
export function encode(log: NflLog): Buffer {
  const header = headerBytes(log);
  const size = rowSize(log);
  const total = tickCount(log);
  const stamps = log.stamps ?? new Map<number, Uint8Array>();
  const chunks: Buffer[] = [header];
  for (let t = 0; t < total; ) {
    const records = stamps.get(t);
    if (records) for (const { kind, payload } of splitStamps(records)) chunks.push(Buffer.from([0]), stampRecord(kind, payload));
    const row = log.rows.subarray(t * size, (t + 1) * size);
    let run = 1;
    while (run < 255 && t + run < total && !stamps.has(t + run) && row.every((byte, k) => byte === log.rows[(t + run) * size + k])) run++;
    const group = Buffer.alloc(1 + size);
    group[0] = run;
    group.set(row, 1);
    chunks.push(group);
    t += run;
  }
  return Buffer.concat(chunks);
}

/** Parses a file (NFL1 or NFL2), rejecting anything game/sim/nfl.gd would reject. */
export function decode(data: Uint8Array): NflLog {
  const file = Buffer.from(data.buffer, data.byteOffset, data.byteLength);
  const magic = file.length >= 4 ? file.toString("ascii", 0, 4) : "";
  const version: 1 | 2 = magic === MAGIC_V2 ? 2 : 1;
  if (magic !== MAGIC && magic !== MAGIC_V2) throw new NflError("not an NFL1 or NFL2 file");
  const fixed = version === 2 ? HEADER_FIXED_V2 : HEADER_FIXED;
  if (file.length < fixed) throw new NflError("truncated header");
  const players = file[7];
  if (players < 1 || players > MAX_PLAYERS || file[6] !== TICK_RATE) throw new NflError("bad player count or tick rate");
  if (file[42] !== CLASS_OPEN) throw new NflError("bad class: only 1 (OPEN) is accepted");
  const log: NflLog = { version, simVersion: file.readUInt16LE(4), seed: file.subarray(8, 40), rift: file.readUInt16LE(40), sheetHashes: [], rows: Buffer.alloc(0) };
  if (version === 1) {
    if (file[43] !== 0) throw new NflError("reserved byte must be zero");
  } else {
    log.flags = file[43];
    if ((log.flags & ~FLAGS_KNOWN) !== 0) throw new NflError("flag bits 3 to 7 must be zero");
    log.bell = file.readUInt32LE(44);
    log.bellOffset = file.readUInt32LE(48);
    log.partySeed = file.subarray(52, 84);
    log.riftCooldown = file.readUInt32LE(84);
    if (!(log.flags & FLAG_BELL) && (log.bell !== 0 || log.bellOffset !== 0 || log.riftCooldown !== 0 || log.partySeed.some((b) => b !== 0))) {
      throw new NflError("Bell fields are set on a run that is not a Bell descent");
    }
  }
  let at = fixed;
  if (file.length < at + DIGEST_SIZE * players) throw new NflError("truncated header");
  for (let slot = 0; slot < players; slot++, at += DIGEST_SIZE) log.sheetHashes.push(file.subarray(at, at + DIGEST_SIZE));

  const size = players * RECORD_SIZE;
  const groups: { count: number; row: Buffer }[] = [];
  const stamps = new Map<number, Uint8Array>();
  let pending: Buffer[] = [];
  let total = 0;
  while (at < file.length) {
    if (file[at] === 0) {
      if (version === 1) throw new NflError("truncated or empty group");
      if (at + 3 > file.length) throw new NflError("truncated stamp record");
      const kind = file[at + 1];
      const length = file[at + 2];
      if (WRITTEN_STAMPS[kind] !== length || at + 3 + length > file.length) throw new NflError(`unknown stamp kind ${kind} or wrong length`);
      pending.push(file.subarray(at + 1, at + 3 + length));
      at += 3 + length;
      continue;
    }
    const count = file[at];
    if (at + 1 + size > file.length) throw new NflError("truncated or empty group");
    if (pending.length > 0) {
      stamps.set(total, Buffer.concat(pending));
      pending = [];
    }
    total += count;
    if (total > MAX_TICKS) throw new NflError("run too long");
    const row = file.subarray(at + 1, at + 1 + size);
    for (let slot = 0; slot < players; slot++) {
      if (!validRecord(row, slot * RECORD_SIZE)) throw new NflError("invalid input record");
    }
    groups.push({ count, row });
    at += 1 + size;
  }
  if (pending.length > 0) throw new NflError("stamp records with no tick after them");
  const rows = Buffer.alloc(total * size);
  let tick = 0;
  for (const { count, row } of groups) {
    for (let c = 0; c < count; c++, tick++) rows.set(row, tick * size);
  }
  log.rows = rows;
  if (version === 2) log.stamps = stamps;
  return log;
}

/** The input hash chain's final value. An empty run's input hash is the header's hash. */
export function inputHash(log: NflLog): Buffer {
  let hash = sha256(headerBytes(log));
  const size = rowSize(log);
  const stamps = log.stamps;
  for (let at = 0, t = 0; at < log.rows.length; at += size, t++) {
    const records = stamps?.get(t);
    hash = records ? sha256(hash, log.rows.subarray(at, at + size), records) : sha256(hash, log.rows.subarray(at, at + size));
  }
  return hash;
}

/**
 * The input hash, one tick at a time, for a writer that appends as it goes (the relay): the
 * same chain as inputHash() over the finished log.
 */
export class InputHashChain {
  #hash: Buffer;
  constructor(header: Uint8Array) {
    this.#hash = sha256(header);
  }
  add(row: Uint8Array, stamps?: Uint8Array): void {
    this.#hash = stamps && stamps.length > 0 ? sha256(this.#hash, row, stamps) : sha256(this.#hash, row);
  }
  get value(): Buffer {
    return this.#hash;
  }
}

function quote(text: string): string {
  return `"${text.replaceAll("\\", "\\\\").replaceAll('"', '\\"')}"`;
}

/**
 * Canonical JSON: keys sorted, no whitespace, integers and strings only (booleans and arrays
 * pass through). Sheet hashes are taken over this text, so it must match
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
