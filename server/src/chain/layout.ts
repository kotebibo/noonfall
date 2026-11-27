// The program's accounts, instructions, constants and errors, as the server sees them (contracts
// C6 and C10). Every layout is declared once, as data, in the same shape as the Anchor IDL's
// types, so one small Borsh codec both decodes what the program wrote and (for the fake chain in
// tests) encodes what it would write. `server/test/chain/idl.test.ts` holds these declarations
// against `target/idl/noonfall.json`, so a drift between the program and the server fails a test
// rather than a transaction.

import { createHash } from "node:crypto";
import { PublicKey } from "@solana/web3.js";

// ---------------------------------------------------------------- constants (C6, C10)

export const CONFIG_SEED = "config";
export const POOL_SEED = "pool";
export const PARTY_SEED = "party";
export const MEMBER_SEED = "member";
export const CHARACTER_SEED = "character";
export const ASSET_SEED = "asset";
export const WALLET_SEED = "wallet";

export const CLASS_OPEN = 1;
export const MAX_PARTY_SIZE = 5;
/** Bands indexed from band I (index 0). */
export const BAND_ENTRY_LEVEL = [2, 4, 6, 7, 9] as const;
export const BAND_LEVEL_CAP = [3, 5, 6, 8, 10] as const;
export const BAND_BEST_GRADE = [7, 5, 4, 3, 1] as const;
/** Cumulative XP needed for levels 1 to 10. */
export const XP_FOR_LEVEL = [0, 3, 9, 22, 50, 90, 150, 240, 370, 550] as const;
export const MAX_LEVEL = 10;
export const ESSENCE_SLOTS = 11;
export const TRAINING_BP_PER_LEVEL = 30;
export const REVEAL_DELAY_SLOTS = 2;
export const ABANDON_SECONDS = 7_200;
export const STAT_COUNT = 37;
export const STAT_BYTES = 48;
export const NAME_BYTES = 24;
/** `choose_class` takes classes 1 to MAX_CLASS, every class of classes.json (CR-003: Mender and Caster too). */
export const MAX_CLASS = 5;
/** `reveal_character` asks for this many compute units (C6). */
export const REVEAL_COMPUTE_UNITS = 400_000;

export const CHARACTER_SIZE = 440;
export const WALLET_RECORD_SIZE = 81;
/** The offset of `Character.state`, which the reveal sweep filters on (C5, C10). */
export const CHARACTER_STATE_OFFSET = 76;

/** C10 enumerations. The index is the number the program stores. */
export const STATES = ["rolled", "dealt", "alive", "descent", "dead"] as const;
export type CharacterState = (typeof STATES)[number];
export const STATE = { rolled: 0, dealt: 1, alive: 2, descent: 3, dead: 4 } as const;
export const ELEMENTS = ["fire", "cold", "lightning", "earth", "poison", "holy", "dark"] as const;
export const ZONES = ["north", "east", "south", "west"] as const;
export const COLOURS = ["empty", "red", "orange", "gold", "yellow", "green", "blue", "navy", "violet", "white", "grey", "brown", "black", "rainbow"] as const;
/** Hazard death causes are 32,768 + n (C10); 0 is an unknown cause. */
export const HAZARD_BASE = 32_768;

/** The level the program computes from cumulative XP (`XP_FOR_LEVEL`). */
export function levelForXp(xp: number): number {
  let level = 1;
  for (let i = 1; i < XP_FOR_LEVEL.length; i++) if (xp >= XP_FOR_LEVEL[i]) level = i + 1;
  return level;
}

// ---------------------------------------------------------------- errors (C6)

/** The program's error names from 6000, in order. Anchor numbers them by position. */
export const PROGRAM_ERRORS = [
  "Unauthorized", "InvalidPool", "CloseInPast", "EntriesClosed", "PoolStillOpen", "PoolClosed", "PartyFull",
  "PartyNotFull", "InvalidClear", "InvalidMember", "WrongMember", "AlreadyPaid", "InvalidAmount", "WrongAmount",
  "Overpaid", "SeedMismatch", "RefundRequired", "PayoutMismatch", "MathOverflow", "NotARefund", "ClearsClosed",
  "TooManyClears", "NotSettled", "NotBestParty", "TooManyPaid", "BelowFloor", "AboveFirstPrize", "UnevenSplit",
  // 6028, the character redesign (C6)
  "NotOwner", "HasLivingCharacter", "NotRolled", "RevealTooEarly", "RevealExpired", "NotExpired", "NotDealt",
  "ClassNotAvailable", "InvalidChoice", "NotAlive", "InDescent", "NotInDescent", "WrongDescent", "TooEarlyToAbandon",
  "InvalidStat", "AboveCeiling", "NotEnoughTraining", "LevelMismatch", "AlreadyKilled", "InvalidEssence", "SlotTaken",
  "BelowBand", "AboveBand", "EssenceAboveBand", "NotPartyCharacter", "ItemsNotEnabled",
] as const;
export type ProgramErrorName = (typeof PROGRAM_ERRORS)[number];
export const ERROR_BASE = 6000;

export function errorCode(name: ProgramErrorName): number {
  return ERROR_BASE + PROGRAM_ERRORS.indexOf(name);
}

export function errorName(code: number): string | undefined {
  return PROGRAM_ERRORS[code - ERROR_BASE];
}

// ---------------------------------------------------------------- the codec

/**
 * A Borsh type, in the IDL's own spelling: a primitive, `{array: [T, n]}`, `{vec: T}`,
 * `{option: T}` or `{defined: name}` (a struct in `TYPES`). `[u8; n]` reads as a Buffer,
 * u64 and i64 as bigint, every other integer as number, pubkey as PublicKey.
 */
export type BorshType =
  | "u8" | "u16" | "u32" | "u64" | "i64" | "bool" | "pubkey"
  | { array: [BorshType, number] }
  | { vec: BorshType }
  | { option: BorshType }
  | { defined: string };

export interface Field {
  name: string;
  type: BorshType;
}

/** The structs the accounts and instructions use, by IDL name. */
export const TYPES: Record<string, Field[]> = {
  EssenceSlot: [
    { name: "id", type: "u16" },
    { name: "grade", type: "u8" },
    { name: "rated", type: "u8" },
    { name: "colour", type: "u8" },
  ],
  TrainPoint: [
    { name: "stat", type: "u8" },
    { name: "points", type: "u8" },
  ],
  EssenceIn: [
    { name: "slot", type: "u8" },
    { name: "id", type: "u16" },
    { name: "grade", type: "u8" },
    { name: "rated", type: "u8" },
    { name: "colour", type: "u8" },
  ],
  DeathIn: [
    { name: "tick", type: "u32" },
    { name: "cause", type: "u16" },
  ],
  ItemOut: [
    { name: "id", type: "u16" },
    { name: "asset", type: { option: "pubkey" } },
  ],
  DescentRecord: [
    { name: "descent_id", type: "u64" },
    { name: "input_hash", type: { array: ["u8", 32] } },
    { name: "xp_gained", type: "u32" },
    { name: "level", type: "u8" },
    { name: "first_kills", type: { vec: "u16" } },
    { name: "essences", type: { vec: { defined: "EssenceIn" } } },
    { name: "bells", type: "u8" },
    { name: "floor", type: "u8" },
    { name: "death", type: { option: { defined: "DeathIn" } } },
    { name: "items", type: { vec: { defined: "ItemOut" } } },
  ],
  PoolParams: [
    { name: "rift_id", type: "u16" },
    { name: "class", type: "u8" },
    { name: "band", type: "u8" },
    { name: "party_size", type: "u8" },
    { name: "entry_lamports", type: "u64" },
    { name: "closes_ts", type: "i64" },
    { name: "rake_bps", type: "u16" },
    { name: "min_parties", type: "u8" },
    { name: "seed_commitment", type: { array: ["u8", 32] } },
  ],
  ClearParams: [
    { name: "ticks", type: "u32" },
    { name: "deaths", type: "u8" },
    { name: "attempt", type: "u8" },
    { name: "input_hash", type: { array: ["u8", 32] } },
    { name: "state_hash", type: { array: ["u8", 32] } },
    { name: "descent_id", type: "u64" },
  ],
  // ---- accounts
  Config: [
    { name: "authority", type: "pubkey" },
    { name: "bump", type: "u8" },
  ],
  Character: [
    { name: "asset", type: "pubkey" },
    { name: "owner", type: "pubkey" },
    { name: "index", type: "u32" },
    { name: "state", type: "u8" },
    { name: "race", type: "u8" },
    { name: "class", type: "u8" },
    { name: "level", type: "u8" },
    { name: "xp", type: "u32" },
    { name: "training_unspent", type: "u16" },
    { name: "training_spent", type: "u16" },
    { name: "attuned", type: "u8" },
    { name: "warded", type: "u8" },
    { name: "zone", type: "u8" },
    { name: "look", type: "u8" },
    { name: "name", type: { array: ["u8", NAME_BYTES] } },
    { name: "stats", type: { array: ["u8", STAT_BYTES] } },
    { name: "essences", type: { array: [{ defined: "EssenceSlot" }, ESSENCE_SLOTS] } },
    { name: "first_kills", type: { array: ["u8", 64] } },
    { name: "commit_slot", type: "u64" },
    { name: "recommits", type: "u8" },
    { name: "hash_slot", type: "u64" },
    { name: "creation_seed", type: { array: ["u8", 32] } },
    { name: "rolled_ts", type: "i64" },
    { name: "bells_entered", type: "u16" },
    { name: "descents", type: "u16" },
    { name: "deepest_floor", type: "u8" },
    { name: "descent_id", type: "u64" },
    { name: "descent_ts", type: "i64" },
    { name: "died_slot", type: "u64" },
    { name: "death_input_hash", type: { array: ["u8", 32] } },
    { name: "death_tick", type: "u32" },
    { name: "death_cause", type: "u16" },
    { name: "bump", type: "u8" },
    { name: "reserved", type: { array: ["u8", 32] } },
  ],
  WalletRecord: [
    { name: "wallet", type: "pubkey" },
    { name: "living", type: "pubkey" },
    { name: "characters", type: "u32" },
    { name: "deaths", type: "u32" },
    { name: "bump", type: "u8" },
  ],
  RiftPool: [
    { name: "pool_id", type: "u64" },
    { name: "rift_id", type: "u16" },
    { name: "class", type: "u8" },
    { name: "band", type: "u8" },
    { name: "party_size", type: "u8" },
    { name: "entry_lamports", type: "u64" },
    { name: "closes_ts", type: "i64" },
    { name: "rake_bps", type: "u16" },
    { name: "min_parties", type: "u8" },
    { name: "seed_commitment", type: { array: ["u8", 32] } },
    { name: "seed", type: { array: ["u8", 32] } },
    { name: "parties", type: "u32" },
    { name: "full_parties", type: "u32" },
    { name: "clears_posted", type: "u32" },
    { name: "prize_parties", type: "u32" },
    { name: "parties_in_payment", type: "u32" },
    { name: "total_lamports", type: "u64" },
    { name: "paid_lamports", type: "u64" },
    { name: "refunded_lamports", type: "u64" },
    { name: "top_payout", type: "u64" },
    { name: "best_party", type: "pubkey" },
    { name: "best_ticks", type: "u32" },
    { name: "best_deaths", type: "u8" },
    { name: "results_hash", type: { array: ["u8", 32] } },
    { name: "closed", type: "bool" },
    { name: "bump", type: "u8" },
  ],
  PartyEntry: [
    { name: "pool", type: "pubkey" },
    { name: "party_id", type: "u64" },
    { name: "members", type: { array: ["pubkey", MAX_PARTY_SIZE] } },
    { name: "member_count", type: "u8" },
    { name: "paid", type: { array: ["bool", MAX_PARTY_SIZE] } },
    { name: "payouts", type: { array: ["u64", MAX_PARTY_SIZE] } },
    { name: "clears", type: "u8" },
    { name: "best_ticks", type: "u32" },
    { name: "best_deaths", type: "u8" },
    { name: "best_attempt", type: "u8" },
    { name: "best_seq", type: "u32" },
    { name: "best_input_hash", type: { array: ["u8", 32] } },
    { name: "best_state_hash", type: { array: ["u8", 32] } },
    { name: "bump", type: "u8" },
    // Appended after bump by the program (T-034), so no earlier offset moved.
    { name: "characters", type: { array: ["pubkey", MAX_PARTY_SIZE] } },
    { name: "best_descent_id", type: "u64" },
    // Per member slot: the pool attempts each member has begun (CR-005).
    { name: "attempts_begun", type: { array: ["u8", MAX_PARTY_SIZE] } },
  ],
  Membership: [
    { name: "party", type: "pubkey" },
    { name: "index", type: "u8" },
    { name: "bump", type: "u8" },
    // Appended after bump by the program (T-034).
    { name: "character", type: "pubkey" },
    { name: "descents_at_entry", type: "u16" },
  ],
};

/** The accounts the server decodes, by IDL name. */
export const ACCOUNTS = ["Config", "Character", "WalletRecord", "RiftPool", "PartyEntry", "Membership"] as const;
export type AccountName = (typeof ACCOUNTS)[number];

/** A decoded struct: field name to value (see BorshType for the value types). */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export type Decoded = Record<string, any>;

function sha256(text: string): Buffer {
  return createHash("sha256").update(text, "utf8").digest();
}

/** Anchor's account discriminator: the first 8 bytes of SHA-256("account:<Name>"). */
export function accountDiscriminator(name: string): Buffer {
  return sha256(`account:${name}`).subarray(0, 8);
}

/** Anchor's instruction discriminator: the first 8 bytes of SHA-256("global:<snake_name>"). */
export function instructionDiscriminator(name: string): Buffer {
  return sha256(`global:${name}`).subarray(0, 8);
}

class Reader {
  buf: Buffer;
  at: number;
  constructor(buf: Buffer, at = 0) {
    this.buf = buf;
    this.at = at;
  }
  take(n: number): Buffer {
    if (this.at + n > this.buf.length) throw new RangeError(`account data ends at ${this.buf.length}, wanted ${this.at + n}`);
    const out = this.buf.subarray(this.at, this.at + n);
    this.at += n;
    return out;
  }
}

function read(r: Reader, type: BorshType): unknown {
  if (typeof type === "string") {
    switch (type) {
      case "u8": return r.take(1).readUInt8(0);
      case "u16": return r.take(2).readUInt16LE(0);
      case "u32": return r.take(4).readUInt32LE(0);
      case "u64": return r.take(8).readBigUInt64LE(0);
      case "i64": return r.take(8).readBigInt64LE(0);
      case "bool": return r.take(1)[0] !== 0;
      case "pubkey": return new PublicKey(Buffer.from(r.take(32)));
    }
  }
  if ("array" in type) {
    const [inner, n] = type.array;
    if (inner === "u8") return Buffer.from(r.take(n));
    return Array.from({ length: n }, () => read(r, inner));
  }
  if ("vec" in type) {
    const n = r.take(4).readUInt32LE(0);
    if (type.vec === "u8") return Buffer.from(r.take(n));
    return Array.from({ length: n }, () => read(r, type.vec));
  }
  if ("option" in type) return r.take(1)[0] === 0 ? null : read(r, type.option);
  return readStruct(r, TYPES[type.defined] ?? fail(`unknown type ${type.defined}`));
}

function readStruct(r: Reader, fields: Field[]): Decoded {
  const out: Decoded = {};
  for (const field of fields) out[field.name] = read(r, field.type);
  return out;
}

function fail(message: string): never {
  throw new Error(message);
}

function write(parts: Buffer[], type: BorshType, value: unknown): void {
  if (typeof type === "string") {
    const b = Buffer.alloc(type === "u8" || type === "bool" ? 1 : type === "u16" ? 2 : type === "u32" ? 4 : type === "pubkey" ? 32 : 8);
    switch (type) {
      case "u8": b.writeUInt8(Number(value)); break;
      case "u16": b.writeUInt16LE(Number(value)); break;
      case "u32": b.writeUInt32LE(Number(value)); break;
      case "u64": b.writeBigUInt64LE(BigInt(value as bigint)); break;
      case "i64": b.writeBigInt64LE(BigInt(value as bigint)); break;
      case "bool": b.writeUInt8(value ? 1 : 0); break;
      case "pubkey": (value as PublicKey).toBuffer().copy(b); break;
    }
    parts.push(b);
    return;
  }
  if ("array" in type) {
    const [inner, n] = type.array;
    if (inner === "u8") {
      const bytes = Buffer.alloc(n);
      Buffer.from(value as Uint8Array).copy(bytes, 0, 0, n);
      parts.push(bytes);
      return;
    }
    const items = value as unknown[];
    if (items.length !== n) throw new Error(`an array of ${n} expected, got ${items.length}`);
    for (const item of items) write(parts, inner, item);
    return;
  }
  if ("vec" in type) {
    const items = type.vec === "u8" ? [...(value as Uint8Array)] : (value as unknown[]);
    const len = Buffer.alloc(4);
    len.writeUInt32LE(items.length);
    parts.push(len);
    for (const item of items) write(parts, type.vec, item);
    return;
  }
  if ("option" in type) {
    if (value === null || value === undefined) {
      parts.push(Buffer.from([0]));
      return;
    }
    parts.push(Buffer.from([1]));
    write(parts, type.option, value);
    return;
  }
  writeStruct(parts, TYPES[type.defined] ?? fail(`unknown type ${type.defined}`), value as Decoded);
}

function writeStruct(parts: Buffer[], fields: Field[], value: Decoded): void {
  for (const field of fields) {
    if (!(field.name in value)) throw new Error(`missing field ${field.name}`);
    write(parts, field.type, value[field.name]);
  }
}

/** Borsh-encodes `values` field by field. */
export function encodeFields(fields: Field[], values: Decoded): Buffer {
  const parts: Buffer[] = [];
  writeStruct(parts, fields, values);
  return Buffer.concat(parts);
}

/** Reads `fields` from `data` starting at `at`; returns the values and where reading stopped. */
export function decodeFields(fields: Field[], data: Buffer, at = 0): { value: Decoded; end: number } {
  const r = new Reader(data, at);
  const value = readStruct(r, fields);
  return { value, end: r.at };
}

/** Decodes an account, checking its discriminator. Throws on a wrong discriminator or short data. */
export function decodeAccount(name: AccountName, data: Buffer): Decoded {
  if (!data.subarray(0, 8).equals(accountDiscriminator(name))) throw new Error(`not a ${name} account`);
  return decodeFields(TYPES[name], data, 8).value;
}

/** Encodes an account with its discriminator (the fake chain writes accounts this way). */
export function encodeAccount(name: AccountName, value: Decoded): Buffer {
  return Buffer.concat([accountDiscriminator(name), encodeFields(TYPES[name], value)]);
}

/** A zeroed value of a struct, for building accounts in the fake chain and in tests. */
export function zeroValue(type: BorshType): unknown {
  if (typeof type === "string") {
    if (type === "u64" || type === "i64") return 0n;
    if (type === "bool") return false;
    if (type === "pubkey") return PublicKey.default;
    return 0;
  }
  if ("array" in type) {
    const [inner, n] = type.array;
    return inner === "u8" ? Buffer.alloc(n) : Array.from({ length: n }, () => zeroValue(inner));
  }
  if ("vec" in type) return [];
  if ("option" in type) return null;
  const out: Decoded = {};
  for (const field of TYPES[type.defined]) out[field.name] = zeroValue(field.type);
  return out;
}

export function zeroAccount(name: AccountName): Decoded {
  return zeroValue({ defined: name }) as Decoded;
}

// ---------------------------------------------------------------- addresses (C6, C10)

function u32le(n: number): Buffer {
  const b = Buffer.alloc(4);
  b.writeUInt32LE(n);
  return b;
}

function u64le(n: bigint): Buffer {
  const b = Buffer.alloc(8);
  b.writeBigUInt64LE(n);
  return b;
}

export function pda(programId: PublicKey, seeds: (Buffer | Uint8Array)[]): PublicKey {
  return PublicKey.findProgramAddressSync(seeds, programId)[0];
}

export function configAddress(programId: PublicKey): PublicKey {
  return pda(programId, [Buffer.from(CONFIG_SEED)]);
}

export function walletRecordAddress(programId: PublicKey, wallet: PublicKey): PublicKey {
  return pda(programId, [Buffer.from(WALLET_SEED), wallet.toBuffer()]);
}

/** The asset of a wallet's n-th character, from 0. */
export function assetAddress(programId: PublicKey, wallet: PublicKey, index: number): PublicKey {
  return pda(programId, [Buffer.from(ASSET_SEED), wallet.toBuffer(), u32le(index)]);
}

export function characterAddress(programId: PublicKey, asset: PublicKey): PublicKey {
  return pda(programId, [Buffer.from(CHARACTER_SEED), asset.toBuffer()]);
}

export function poolAddress(programId: PublicKey, poolId: bigint): PublicKey {
  return pda(programId, [Buffer.from(POOL_SEED), u64le(poolId)]);
}

export function partyAddress(programId: PublicKey, pool: PublicKey, partyId: bigint): PublicKey {
  return pda(programId, [Buffer.from(PARTY_SEED), pool.toBuffer(), u64le(partyId)]);
}

export function memberAddress(programId: PublicKey, pool: PublicKey, wallet: PublicKey): PublicKey {
  return pda(programId, [Buffer.from(MEMBER_SEED), pool.toBuffer(), wallet.toBuffer()]);
}

/** The run id (16 hex, 8 bytes) as the u64 `descent_id`: its 8 bytes read little-endian (C11). */
export function descentIdOf(runId: string): bigint {
  if (!/^[0-9a-f]{16}$/.test(runId)) throw new Error(`a run id is 16 hex characters, not ${JSON.stringify(runId)}`);
  return Buffer.from(runId, "hex").readBigUInt64LE(0);
}

/** The inverse of descentIdOf: the run id a `descent_id` was made from. */
export function runIdOf(descentId: bigint): string {
  return u64le(descentId).toString("hex");
}

/** A base58 public key, or undefined when the text is not one. */
export function parseKey(text: unknown): PublicKey | undefined {
  if (typeof text !== "string" || text.length < 32 || text.length > 44) return undefined;
  try {
    return new PublicKey(text);
  } catch {
    return undefined;
  }
}
