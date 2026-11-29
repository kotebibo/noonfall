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
/** Every class the program knows (classes.json: Mender and Caster too). */
export const MAX_CLASS = 5;
/** `choose_class` takes 1 to `Config.max_class`, which `initialize` sets to this and `set_max_class` raises to MAX_CLASS (C6, CR-003). */
export const MIN_MAX_CLASS = 3;
/** Anyone may send a refunded pool's payouts this long after its close (the way out, CR-006). */
export const WAY_OUT_SECONDS = 604_800;
/** The Metaplex Core program, which holds each character's asset in the core-asset build (CR-008). */
export const CORE_PROGRAM_ID = "CoREENxT6tW1HoK8ypY1SxRMZTcVPm7R94rH4PZNhX7d";
/** The seeds of the item assets of the core-asset build (T-037, CR-009). */
export const ITEM_SEED = "item";
export const ITEMS_SEED = "items";
export const PURSE_SEED = "purse";
/** At most this many items in one DescentRecord (C11). */
export const MAX_ITEMS_OUT = 8;
/** `reveal_character` asks for this many compute units (C6). */
export const REVEAL_COMPUTE_UNITS = 400_000;
/** `Bell` accounts: `["bell", bell_id u32 LE]` (C6 M2, C12). */
export const BELL_SEED = "bell";
/** Bell b rings at b × BELL_SECONDS; `commit_bell` is refused from then on (C12). */
export const BELL_SECONDS = 1_800;
/** Bell b's seed may be revealed from b × BELL_SECONDS + BELL_REVEAL_SECONDS (the ring of b + 1). */
export const BELL_REVEAL_SECONDS = 1_800;
export const BELL_SIZE = 94;

/** P7: the wallet rail. A listing's rail, the 5% fee on SOL and USDC, their minimum prices, and the
 * Bells kept at least a week before the season's reaping. */
export const RAIL = { shards: 0, sol: 1, usdc: 2 } as const;
export type RailName = keyof typeof RAIL;
export const WALLET_FEE_PCT = 5n;
export const MIN_PRICE_LAMPORTS = 1_000_000n;
export const USDC_CENT = 10_000n;
export const BELL_REAP_BELLS = 336;
/** The SPL Token and Associated Token Account programs (USDC on the wallet rail). */
export const TOKEN_PROGRAM_ID = new PublicKey("TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA");
export const ASSOCIATED_TOKEN_PROGRAM_ID = new PublicKey("ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL");
/** The fee a wallet-rail sale pays the treasury: price x 5 / 100, rounded down, at least 1 (P7). */
export function walletFee(price: bigint): bigint {
  const fee = (price * WALLET_FEE_PCT) / 100n;
  return fee < 1n ? 1n : fee;
}
/** An owner's associated token account for a mint. */
export function associatedTokenAddress(owner: PublicKey, mint: PublicKey): PublicKey {
  return PublicKey.findProgramAddressSync([owner.toBuffer(), TOKEN_PROGRAM_ID.toBuffer(), mint.toBuffer()], ASSOCIATED_TOKEN_PROGRAM_ID)[0];
}

export const CHARACTER_SIZE = 440;
export const CHARACTER_V2_SIZE = 600;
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
  // 6054, T-022 (CR-006); 6056, T-037 (CR-009)
  "PoolIdUsed", "WrongTreasury", "InvalidItem",
  // 6057, M2 (C6 as amended): the Bell (T-067), then Character v2 and DescentRecord v2 (T-066).
  // C6 calls 6060 `SeedMismatch`; the program names it BellSeedMismatch because 6015 is SeedMismatch.
  "BellStarted", "TooEarlyToReveal", "AlreadyRevealed", "BellSeedMismatch", "StaleBell", "PortalTwice",
  "InvalidCurses", "InvalidRift", "RiftTooSoon", "NeedsMigration", "AlreadyMigrated",
  "NotAnItem", "ItemHeld", "CarriedMismatch", "AlreadyMinted", "NotRecorded", "PurseBelowRent",
  "NotInCustody", "ItemAboveBand", "RelicsAboveBand", "SlotEmpty", "TitheOutOfOrder", "TitheNotDue",
  "NoDeferral", "TitheNotOverdue", "NotDead", "NotHeir", "InvalidCause",
  // 6085, M4 (C6 M4, fixed by P3)
  "WrongRace", "StageMax", "RawMark", "NotCalled", "PactTaken", "NoPact", "TooSoonToGrow", "LevelTooLow", "WordKnown",
  "NoHeart", "NoMark", "TitheUnpaid", "LordEssence", "LordEssenceHeld", "RiteTwice", "BloodlineMissing", "NotGiftee",
  "GiftClaimed", "LordAlreadyFirst", "InvalidLord",
  // 6105, the wallet rail and the season's Bell reaping (P7)
  "WrongRail", "PriceTooLow", "WrongMint", "BellNotRevealed", "BellTooRecent",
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
  | "u8" | "u16" | "u32" | "u64" | "i64" | "bool" | "pubkey" | "string"
  | { array: [BorshType, number] }
  | { vec: BorshType }
  | { option: BorshType }
  | { defined: string };

export interface Field {
  name: string;
  type: BorshType;
  /** A field a later program change appends (see ProgramFeatures); absent from a build without it. */
  feature?: keyof ProgramFeatures;
  /** A field a later program change removes: present only in a build without that feature. */
  until?: keyof ProgramFeatures;
  /** A second build that also has the field (WalletRecord.version: M3, and P4's version bytes). */
  alsoWith?: keyof ProgramFeatures;
}

/** True when the build has the field (its `feature`, or `alsoWith`, and not its `until`). */
export function hasField(features: ProgramFeatures, f: Field): boolean {
  return (!f.feature || !!features[f.feature] || (!!f.alsoWith && !!features[f.alsoWith])) && (!f.until || !features[f.until]);
}

/**
 * What the deployed build of the program has beyond PR #26's, as the C6 amendments land one by
 * one. Every addition is appended after the fields and accounts that were there, so one set of
 * declarations covers every build: `typesFor` and `instructionsFor` (instructions.ts) leave out
 * what a build lacks, and accounts decode whichever build wrote them (see decodeAccount).
 */
export interface ProgramFeatures {
  /** CR-003: Config.max_class and set_max_class; choose_class takes the config. */
  classGate: boolean;
  /** CR-006 (T-022): Config.treasury and last_pool_id, the pool's sim_version and way out, close_pool's treasury. */
  treasury: boolean;
  /**
   * The core-asset build: the Core asset's accounts in roll_character and choose_class (CR-008,
   * T-036) and the item assets record_descent mints (CR-009, T-037). A build flag: the Config
   * does not show it, so the server takes it from NOONFALL_CORE_ASSET=1.
   */
  coreAsset: boolean;
  /**
   * Milestone 2 (C6 as amended): the Bell account with commit_bell and reveal_bell (T-067), and
   * Character v2 with migrate_character and DescentRecord v2 (T-066). The M1 build that had the
   * gate and the treasury was never deployed, so a Config of 82 bytes means this build.
   */
  m2: boolean;
  /** C6 M3 heir instructions; the deployed IDL predates them. */
  m3?: boolean;
  /** P7: list_item's rail, Listing.rail, buy_item and close_bell (chain T-172); not yet deployed. */
  walletRail?: boolean;
  /**
   * P4 (chain T-150): `version` u8 appended to Config, WalletRecord, RiftPool, PartyEntry and
   * Membership, 1 on the accounts this build creates. An account without it is version 0 and
   * keeps working; the server tells them apart by data length (decodeAccount reads 0).
   */
  versionBytes?: boolean;
  /** C10 M4 (chain T-164): reveal_character deals v2 from DEAL_V2_SLOT (P5). */
  dealV2?: boolean;
  /** C20 (chain T-162): the Bloodline account, open_bloodline, set_heart and write_bloodline. */
  bloodlines?: boolean;
  /** C6 M4 (chain T-170): LordFirst and record_lord_first. */
  lords?: boolean;
}

/** The build target/idl/noonfall.json describes: milestone 2's (the Bell and Character v2) on top of T-022 and the class gate. */
export const IDL_FEATURES: ProgramFeatures = { classGate: true, treasury: true, coreAsset: false, m2: true };
export const ALL_FEATURES: ProgramFeatures = { classGate: true, treasury: true, coreAsset: true, m2: true };
/** PR #26's build (chain/T-030-characters), before T-022 and the gate. */
export const FIRST_FEATURES: ProgramFeatures = { classGate: false, treasury: false, coreAsset: false, m2: false };

/**
 * The features of the build that wrote this Config, from its length: 41 bytes for PR #26's, 82
 * once T-022 and the class gate are in (treasury and last_pool_id, then max_class), which is
 * the milestone 2 build: the M1 build with the same Config was never deployed.
 */
export function featuresOfConfig(data: Buffer, coreAsset = false): ProgramFeatures {
  const finished = data.length >= 8 + 32 + 1 + 32 + 8 + 1;
  return { classGate: finished, treasury: finished, coreAsset, m2: finished };
}

/** The structs the accounts and instructions use, by IDL name: every field of every build. */
export const ALL_TYPES: Record<string, Field[]> = {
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
    // CR-006: the simulation version that judges the pool (Sim.SIM_VERSION, above 0).
    { name: "sim_version", type: "u16", feature: "treasury" },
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
    // Appended after bump, so the offsets above stay: T-022's two (CR-006), then the gate (CR-003).
    { name: "treasury", type: "pubkey", feature: "treasury" },
    { name: "last_pool_id", type: "u64", feature: "treasury" },
    { name: "max_class", type: "u8", feature: "classGate" },
    { name: "version", type: "u8", feature: "versionBytes" },   // P4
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
    { name: "version", type: "u8", feature: "m3", alsoWith: "versionBytes" },   // C10 M3, P4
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
    // CR-006, appended after bump.
    { name: "sim_version", type: "u16", feature: "treasury" },
    { name: "way_out", type: "bool", feature: "treasury" },
    { name: "version", type: "u8", feature: "versionBytes" },   // P4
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
    { name: "version", type: "u8", feature: "versionBytes" },   // P4
  ],
  Membership: [
    { name: "party", type: "pubkey" },
    { name: "index", type: "u8" },
    { name: "bump", type: "u8" },
    { name: "character", type: "pubkey" },
    { name: "descents_at_entry", type: "u16" },
    { name: "recorded_pool_descents", type: "u16" },
    { name: "version", type: "u8", feature: "versionBytes" },   // P4
  ],
  // C6 M2 (T-067): one per Bell, 94 bytes, never closed in M2.
  Bell: [
    { name: "version", type: "u8" },
    { name: "bell_id", type: "u32" },
    { name: "commitment", type: { array: ["u8", 32] } },
    { name: "seed", type: { array: ["u8", 32] } },
    { name: "committed_ts", type: "i64" },
    { name: "revealed_ts", type: "i64" },
    { name: "bump", type: "u8" },
  ],
};

/** The structs of one build: the fields of the features it lacks left out. */
export function typesFor(features: ProgramFeatures): Record<string, Field[]> {
  const types = Object.fromEntries(
    Object.entries(ALL_TYPES).map(([name, fields]) => [name, fields.filter((f) => hasField(features, f))]),
  );
  if (features.lords) types.LordFirst = LORD_FIRST_FIELDS;
  if (features.bloodlines) {
    types.Bloodline = BLOODLINE_FIELDS;
    types.Gift = GIFT_FIELDS;
  }
  if (features.m3) {
    types.Lineage = LINEAGE_FIELDS;
    if (features.coreAsset) {
      types.Listing = LISTING_FIELDS.filter((f) => !f.feature || features[f.feature]);
      types.ItemRef = [
        { name: "kind", type: "u8" }, { name: "number", type: "u16" },
        { name: "pattern", type: "u8" }, { name: "tier", type: "u8" },
      ];
      types.ItemOut = [
        { name: "action", type: "u8" }, { name: "item", type: { defined: "ItemRef" } },
        { name: "descents", type: "u16" }, { name: "place", type: "u8" },
        { name: "name", type: "string" },
      ];
    }
  }
  return types;
}

export const LISTING_FIELDS: Field[] = [
  { name: "version", type: "u8" },
  { name: "asset", type: "pubkey" },
  { name: "seller", type: "pubkey" },
  { name: "character", type: "pubkey" },
  { name: "price", type: "u64" },
  { name: "listing_id", type: "u64" },
  { name: "listed_ts", type: "i64" },
  { name: "bump", type: "u8" },
  // P7: 0 shards, 1 SOL, 2 USDC; a listing written before the wallet rail reads 0.
  { name: "rail", type: "u8", feature: "walletRail" },
];

/** C20: the race mechanic's account, 128 bytes, at ["bloodline", asset]. */
export const BLOODLINE_FIELDS: Field[] = [
  { name: "version", type: "u8" },
  { name: "asset", type: "pubkey" },
  { name: "race", type: "u8" },
  { name: "deal", type: "u8" },
  { name: "clan", type: "u8" },
  { name: "called", type: "u8" },
  { name: "marks", type: "u8" },
  { name: "branch", type: "u8" },
  { name: "raw_ticks", type: "u32" },
  { name: "pact", type: "u8" },
  { name: "beast", type: "u8" },
  { name: "beast_bells", type: "u16" },
  { name: "heart", type: "u8" },
  { name: "words", type: "u8" },
  { name: "words_learned", type: "u8" },
  { name: "heart_silent_until", type: "u16" },
  { name: "skysteel_year", type: "u16" },
  { name: "bump", type: "u8" },
  { name: "reserved", type: { array: ["u8", 65] } },
];
export const BLOODLINE_SEED = "bloodline";

/** C20: the Last Gift, 115 bytes, at ["gift", giver asset]; `essence` is the giver's EssenceSlot (id u16, grade, rated, colour). */
export const GIFT_FIELDS: Field[] = [
  { name: "version", type: "u8" },
  { name: "giver", type: "pubkey" },
  { name: "wallet", type: "pubkey" },
  { name: "next_index", type: "u32" },
  { name: "essence", type: { array: ["u8", 5] } },
  { name: "child", type: "pubkey" },
  { name: "bump", type: "u8" },
];
export const GIFT_SEED = "gift";

/** C6 M4: the world's first writ kill of a lord, 216 bytes, at ["lord", lord u8]. */
export const LORD_FIRST_FIELDS: Field[] = [
  { name: "version", type: "u8" },
  { name: "lord", type: "u8" },
  { name: "bell_id", type: "u32" },
  { name: "input_hash", type: { array: ["u8", 32] } },
  { name: "count", type: "u8" },
  { name: "characters", type: { array: ["pubkey", 5] } },
  { name: "ts", type: "i64" },
  { name: "bump", type: "u8" },
];
export const LORD_SEED = "lord";
export const LORD_FIRST_SIZE = 216;
export const GIFT_SIZE = 115;
export const GIFT_LEVEL = 4;
export const LORD_ESSENCE_MIN = 1_000;
/** C10 M3's cause of a death by the Last Gift. */
export const CAUSE_LAST_GIFT = 65_283;
export const BLOODLINE_SIZE = 128;

export const LINEAGE_FIELDS: Field[] = [
  { name: "version", type: "u8" },
  { name: "parent", type: "pubkey" },
  { name: "child", type: "pubkey" },
  { name: "bump", type: "u8" },
];

/** The structs of the build the committed IDL describes. */
export const TYPES: Record<string, Field[]> = typesFor(IDL_FEATURES);

/** The accounts the server decodes, by IDL name. */
export const ACCOUNTS = ["Config", "Character", "WalletRecord", "RiftPool", "PartyEntry", "Membership", "Bell", "Lineage", "Listing", "Bloodline", "Gift", "LordFirst"] as const;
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

function read(r: Reader, type: BorshType, types: Record<string, Field[]>): unknown {
  if (typeof type === "string") {
    switch (type) {
      case "u8": return r.take(1).readUInt8(0);
      case "u16": return r.take(2).readUInt16LE(0);
      case "u32": return r.take(4).readUInt32LE(0);
      case "u64": return r.take(8).readBigUInt64LE(0);
      case "i64": return r.take(8).readBigInt64LE(0);
      case "bool": return r.take(1)[0] !== 0;
      case "pubkey": return new PublicKey(Buffer.from(r.take(32)));
      case "string": return r.take(r.take(4).readUInt32LE(0)).toString("utf8");
    }
  }
  if ("array" in type) {
    const [inner, n] = type.array;
    if (inner === "u8") return Buffer.from(r.take(n));
    return Array.from({ length: n }, () => read(r, inner, types));
  }
  if ("vec" in type) {
    const n = r.take(4).readUInt32LE(0);
    if (type.vec === "u8") return Buffer.from(r.take(n));
    return Array.from({ length: n }, () => read(r, type.vec, types));
  }
  if ("option" in type) return r.take(1)[0] === 0 ? null : read(r, type.option, types);
  return readStruct(r, types[type.defined] ?? fail(`unknown type ${type.defined}`), types);
}

/**
 * Reads the fields in order. With `tolerant`, the data may end before the fields a later build
 * appends (those with a `feature`): they read as zero, so an account of any build decodes.
 */
function readStruct(r: Reader, fields: Field[], types: Record<string, Field[]>, tolerant = false): Decoded {
  const out: Decoded = {};
  let ended = false;
  for (const field of fields) {
    if (tolerant && field.feature) {
      const at = r.at;
      try {
        if (!ended) {
          out[field.name] = read(r, field.type, types);
          continue;
        }
      } catch (err) {
        if (!(err instanceof RangeError)) throw err;
        r.at = at;
      }
      // The build that wrote this account ends before this field: it reads as zero.
      ended = true;
      out[field.name] = zeroValue(field.type);
      continue;
    }
    out[field.name] = read(r, field.type, types);
  }
  return out;
}

function fail(message: string): never {
  throw new Error(message);
}

function write(parts: Buffer[], type: BorshType, value: unknown, types: Record<string, Field[]>): void {
  if (typeof type === "string") {
    if (type === "string") {
      const bytes = Buffer.from(value as string, "utf8");
      const length = Buffer.alloc(4);
      length.writeUInt32LE(bytes.length);
      parts.push(length, bytes);
      return;
    }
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
    for (const item of items) write(parts, inner, item, types);
    return;
  }
  if ("vec" in type) {
    const items = type.vec === "u8" ? [...(value as Uint8Array)] : (value as unknown[]);
    const len = Buffer.alloc(4);
    len.writeUInt32LE(items.length);
    parts.push(len);
    for (const item of items) write(parts, type.vec, item, types);
    return;
  }
  if ("option" in type) {
    if (value === null || value === undefined) {
      parts.push(Buffer.from([0]));
      return;
    }
    parts.push(Buffer.from([1]));
    write(parts, type.option, value, types);
    return;
  }
  writeStruct(parts, types[type.defined] ?? fail(`unknown type ${type.defined}`), value as Decoded, types);
}

function writeStruct(parts: Buffer[], fields: Field[], value: Decoded, types: Record<string, Field[]>): void {
  for (const field of fields) {
    if (!(field.name in value)) throw new Error(`missing field ${field.name}`);
    write(parts, field.type, value[field.name], types);
  }
}

/** Borsh-encodes `values` field by field (nested structs from `types`, default the IDL's build). */
export function encodeFields(fields: Field[], values: Decoded, types: Record<string, Field[]> = TYPES): Buffer {
  const parts: Buffer[] = [];
  writeStruct(parts, fields, values, types);
  return Buffer.concat(parts);
}

/** Reads `fields` from `data` starting at `at`; returns the values and where reading stopped. */
export function decodeFields(fields: Field[], data: Buffer, at = 0, types: Record<string, Field[]> = TYPES): { value: Decoded; end: number } {
  const r = new Reader(data, at);
  const value = readStruct(r, fields, types);
  return { value, end: r.at };
}

/**
 * Decodes an account, checking its discriminator, whichever build wrote it: fields a later build
 * appends read as zero when the account is shorter (a Config from before the class gate has
 * max_class 0). Throws on a wrong discriminator or data shorter than the first build's.
 */
export function decodeAccount(name: AccountName, data: Buffer): Decoded {
  if (!data.subarray(0, 8).equals(accountDiscriminator(name))) throw new Error(`not a ${name} account`);
  return readStruct(new Reader(data, 8), name === "Lineage" ? LINEAGE_FIELDS : name === "Listing" ? LISTING_FIELDS : name === "Bloodline" ? BLOODLINE_FIELDS : name === "Gift" ? GIFT_FIELDS : name === "LordFirst" ? LORD_FIRST_FIELDS : ALL_TYPES[name], ALL_TYPES, true);
}

/** Encodes an account with its discriminator, as the given build lays it out (the fake chain writes accounts this way). */
export function encodeAccount(name: AccountName, value: Decoded, features: ProgramFeatures = IDL_FEATURES): Buffer {
  const types = typesFor(features);
  return Buffer.concat([accountDiscriminator(name), encodeFields(types[name], value, types)]);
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
  for (const field of ALL_TYPES[type.defined]) out[field.name] = zeroValue(field.type);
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

export function lineageAddress(programId: PublicKey, parent: PublicKey): PublicKey {
  return pda(programId, [Buffer.from("lineage"), parent.toBuffer()]);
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

/** A wallet's purse (CR-009): a system-owned address that pays for its item assets. */
export function purseAddress(programId: PublicKey, wallet: PublicKey): PublicKey {
  return pda(programId, [Buffer.from(PURSE_SEED), wallet.toBuffer()]);
}

/** The Noonfall items collection (CR-009). */
export function lordFirstAddress(programId: PublicKey, lord: number): PublicKey {
  return PublicKey.findProgramAddressSync([Buffer.from(LORD_SEED), Buffer.from([lord])], programId)[0];
}

export function giftAddress(programId: PublicKey, giver: PublicKey): PublicKey {
  return PublicKey.findProgramAddressSync([Buffer.from(GIFT_SEED), giver.toBuffer()], programId)[0];
}

export function bloodlineAddress(programId: PublicKey, asset: PublicKey): PublicKey {
  return PublicKey.findProgramAddressSync([Buffer.from(BLOODLINE_SEED), asset.toBuffer()], programId)[0];
}

export function listingAddress(programId: PublicKey, asset: PublicKey): PublicKey {
  return pda(programId, [Buffer.from("listing"), asset.toBuffer()]);
}

export function itemsCollectionAddress(programId: PublicKey): PublicKey {
  return pda(programId, [Buffer.from(ITEMS_SEED)]);
}

/**
 * An item asset (CR-009): `["item", the finder's character asset, descents u16, place u8]`, where
 * `descents` is the character's count after the record (the descent's number, from 1) and
 * `place` the item's index in the record.
 */
export function itemAddress(programId: PublicKey, asset: PublicKey, descents: number, place: number): PublicKey {
  const d = Buffer.alloc(2);
  d.writeUInt16LE(descents);
  return pda(programId, [Buffer.from(ITEM_SEED), asset.toBuffer(), d, Buffer.from([place])]);
}

/** A Bell's account (C6 M2): `["bell", bell_id u32 LE]`. */
export function bellAddress(programId: PublicKey, bellId: number): PublicKey {
  return pda(programId, [Buffer.from(BELL_SEED), u32le(bellId)]);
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
