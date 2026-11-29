// Instruction builders for the noonfall program (contract C6). Each instruction is declared as
// data (its accounts in order, with their writable and signer flags, and its arguments) in the
// IDL's shape; `server/test/chain/idl.test.ts` checks every declaration against
// `target/idl/noonfall.json`. The fake chain decodes instructions with the same declarations.

import { PublicKey, SystemProgram, SYSVAR_SLOT_HASHES_PUBKEY, TransactionInstruction } from "@solana/web3.js";
import {
  ALL_FEATURES,
  ASSOCIATED_TOKEN_PROGRAM_ID,
  TOKEN_PROGRAM_ID,
  associatedTokenAddress,
  CORE_PROGRAM_ID,
  IDL_FEATURES,
  assetAddress,
  bellAddress,
  bloodlineAddress,
  giftAddress,
  lordFirstAddress,
  characterAddress,
  itemAddress,
  itemsCollectionAddress,
  lineageAddress,
  listingAddress,
  purseAddress,
  configAddress,
  decodeFields,
  encodeFields,
  instructionDiscriminator,
  memberAddress,
  partyAddress,
  poolAddress,
  typesFor,
  walletRecordAddress,
  type Decoded,
  type Field,
  type ProgramFeatures,
} from "./layout.ts";

export interface AccountDef {
  name: string;
  writable: boolean;
  signer: boolean;
  /** An Anchor `Option<Account>`: the program id stands in for an absent one. */
  optional?: boolean;
}

export interface InstructionDef {
  name: string;
  accounts: AccountDef[];
  args: Field[];
}

/** P7: on a wallet-rail build `ItemListed` carries its listing's rail after the M3 fields. */
export const RAIL_EVENTS: Record<string, Field[]> = {};
/** C20: on a bloodlines build `CharacterRolled` names the gift's giver (default when none) after the M3 fields. */
export const BLOOD_EVENTS: Record<string, Field[]> = {};

/** C6 M3 event payloads, following the eight-byte Anchor event discriminator. */
export const HEIR_EVENTS: Record<string, Field[]> = {
  ItemListed: [
    { name: "asset", type: "pubkey" }, { name: "seller", type: "pubkey" },
    { name: "character", type: "pubkey" }, { name: "price", type: "u64" },
    { name: "listing_id", type: "u64" },
  ],
  // P7: a SOL or USDC sale, signed by the buyer alone; and a reaped Bell, its seed kept in the log.
  ItemBought: [
    { name: "asset", type: "pubkey" }, { name: "seller", type: "pubkey" }, { name: "buyer", type: "pubkey" },
    { name: "rail", type: "u8" }, { name: "price", type: "u64" }, { name: "fee", type: "u64" },
    { name: "listing_id", type: "u64" },
  ],
  BellClosed: [{ name: "bell_id", type: "u32" }, { name: "seed", type: { array: ["u8", 32] } }],
  ItemSold: [
    { name: "asset", type: "pubkey" }, { name: "seller", type: "pubkey" },
    { name: "buyer", type: "pubkey" }, { name: "price", type: "u64" },
    { name: "listing_id", type: "u64" },
  ],
  ItemDelisted: [{ name: "asset", type: "pubkey" }, { name: "by", type: "pubkey" }],
  ItemReleased: [{ name: "asset", type: "pubkey" }, { name: "to", type: "pubkey" }],
  ItemBurnt: [{ name: "asset", type: "pubkey" }, { name: "why", type: "u8" }],
  ItemMinted: [
    { name: "item", type: "pubkey" }, { name: "character", type: "pubkey" },
    { name: "descent", type: "u16" }, { name: "place", type: "u8" },
    { name: "number", type: "u16" }, { name: "owner", type: "pubkey" },
    { name: "kind", type: "u8" }, { name: "pattern", type: "u8" }, { name: "tier", type: "u8" },
  ],
  ItemOwed: [
    { name: "item", type: "pubkey" }, { name: "character", type: "pubkey" },
    { name: "descent", type: "u16" }, { name: "place", type: "u8" },
    { name: "number", type: "u16" }, { name: "owner", type: "pubkey" },
    { name: "needed", type: "u64" }, { name: "purse", type: "u64" },
    { name: "kind", type: "u8" }, { name: "pattern", type: "u8" }, { name: "tier", type: "u8" },
  ],
  EssenceDeleted: [{ name: "asset", type: "pubkey" }, { name: "slot", type: "u8" }, { name: "id", type: "u16" }, { name: "deletions", type: "u8" }],
  CursesCured: [{ name: "asset", type: "pubkey" }, { name: "stacks", type: "u8" }, { name: "left", type: "u8" }],
  TitheRecorded: [{ name: "asset", type: "pubkey" }, { name: "year", type: "u16" }, { name: "amount", type: "u32" }, { name: "deferred", type: "bool" }],
  CharacterDied: [
    { name: "asset", type: "pubkey" }, { name: "slot", type: "u64" },
    { name: "input_hash", type: { array: ["u8", 32] } }, { name: "tick", type: "u32" },
    { name: "cause", type: "u16" }, { name: "level", type: "u8" },
  ],
  HeirNamed: [{ name: "asset", type: "pubkey" }, { name: "heir", type: "pubkey" }],
  // C20 (C6 M4)
  BloodlineOpened: [{ name: "asset", type: "pubkey" }, { name: "race", type: "u8" }, { name: "deal", type: "u8" }, { name: "clan", type: "u8" }, { name: "called", type: "bool" }],
  HeartSet: [{ name: "asset", type: "pubkey" }, { name: "set", type: "u8" }],
  LordFirstKill: [{ name: "lord", type: "u8" }, { name: "bell_id", type: "u32" }, { name: "input_hash", type: { array: ["u8", 32] } }, { name: "characters", type: { vec: "pubkey" } }],
  LastGiftMade: [{ name: "asset", type: "pubkey" }, { name: "slot", type: "u8" }, { name: "id", type: "u16" }, { name: "colour", type: "u8" }],
  BloodlineWritten: [{ name: "asset", type: "pubkey" }, { name: "op", type: "u8" }, { name: "arg", type: "u8" }, { name: "value", type: "u8" }],
  CharacterRolled: [
    { name: "asset", type: "pubkey" },
    { name: "owner", type: "pubkey" },
    { name: "index", type: "u32" },
    { name: "commit_slot", type: "u64" },
    { name: "parent", type: "pubkey" },
  ],
};
RAIL_EVENTS.ItemListed = [...HEIR_EVENTS.ItemListed, { name: "rail", type: "u8" }];
BLOOD_EVENTS.CharacterRolled = [...HEIR_EVENTS.CharacterRolled, { name: "gift", type: "pubkey" }];

const acc = (name: string, writable = false, signer = false, optional = false): AccountDef => ({ name, writable, signer, optional });

/**
 * The instructions of one build of the program (see ProgramFeatures in layout.ts): what a C6
 * amendment adds is appended to the accounts and arguments that were there, except the Core
 * program of the core-asset build's roll_character, which comes before the system program.
 */
export function instructionsFor(f: ProgramFeatures): Record<string, InstructionDef> {
  const defs: InstructionDef[] = [
    {
      name: "initialize",
      accounts: [acc("payer", true, true), acc("config", true), acc("system_program")],
      // CR-006: the treasury that receives the rake signs nothing.
      args: [{ name: "authority", type: "pubkey" }, ...(f.treasury ? [{ name: "treasury", type: "pubkey" } as Field] : [])],
    },
    {
      name: "create_pool",
      // CR-006: the config is written (last_pool_id), so pool ids only rise.
      accounts: [acc("authority", true, true), acc("config", f.treasury), acc("pool", true), acc("system_program")],
      args: [{ name: "pool_id", type: "u64" }, { name: "params", type: { defined: "PoolParams" } }],
    },
    {
      name: "enter_party",
      accounts: [
        acc("member", true, true), acc("authority", false, true), acc("config"), acc("pool", true),
        acc("party", true), acc("membership", true), acc("system_program"), acc("character"),
      ],
      args: [{ name: "party_id", type: "u64" }],
    },
    {
      name: "join_party",
      accounts: [
        acc("member", true, true), acc("authority", false, true), acc("config"), acc("pool", true),
        acc("party", true), acc("membership", true), acc("system_program"), acc("character"),
      ],
      args: [],
    },
    {
      name: "post_clear",
      accounts: [acc("authority", false, true), acc("config"), acc("pool", true), acc("party", true)],
      args: [{ name: "clear", type: { defined: "ClearParams" } }],
    },
    {
      name: "pay_out",
      // CR-006, the way out: the authority as before, or anyone a week after a refunded pool's close.
      accounts: [acc(f.treasury ? "signer" : "authority", false, true), acc("config"), acc("pool", true), acc("party", true), acc("member", true)],
      args: [{ name: "amount", type: "u64" }],
    },
    {
      name: "close_pool",
      // CR-006: the rake goes to Config.treasury.
      accounts: [acc("authority", true, true), acc("config"), acc("pool", true), ...(f.treasury ? [acc("treasury", true)] : [])],
      args: [
        { name: "results_hash", type: { array: ["u8", 32] } },
        { name: "seed", type: { array: ["u8", 32] } },
        { name: "refund", type: "bool" },
      ],
    },
    {
      name: "roll_character",
      accounts: f.coreAsset
        ? // CR-008: Core creates the asset (signed by the asset PDA), frozen to the owner.
          [acc("owner", true, true), acc("config"), acc("wallet_record", true), acc("asset", true), acc("character", true), acc("core_program"), acc("system_program")]
        : // Without the core-asset feature the asset is read-only: nothing is created there.
          [acc("owner", true, true), acc("config"), acc("wallet_record", true), acc("asset"), acc("character", true), acc("system_program")],
      args: [],
    },
    {
      name: "reveal_character",
      // The payer is the fee payer, writable as the transaction's first key; the program does not mark it mut.
      accounts: [acc("payer", false, true), acc("character", true), acc("slot_hashes")],
      args: [],
    },
    {
      name: "recommit_character",
      accounts: [acc("authority", false, true), acc("config"), acc("character", true), acc("slot_hashes")],
      args: [],
    },
    {
      name: "choose_class",
      accounts: f.coreAsset
        ? // CR-008: the owner pays the longer name's rent; Core's UpdateV1 renames the asset.
          [acc("owner", true, true), acc("character", true), acc("config"), acc("asset", true), acc("core_program"), acc("system_program")]
        : // CR-003: the config holds the class gate (max_class).
          [acc("owner", false, true), acc("character", true), ...(f.classGate ? [acc("config")] : [])],
      args: [
        { name: "class", type: "u8" },
        { name: "name", type: { array: ["u8", 24] } },
        { name: "look", type: "u8" },
      ],
    },
    {
      name: "train",
      accounts: [acc("owner", false, true), acc("character", true)],
      args: [{ name: "spend", type: { vec: { defined: "TrainPoint" } } }],
    },
    {
      name: "begin_descent",
      accounts: [
        acc("authority", false, true), acc("config"), acc("character", true),
        acc("pool", false, false, true), acc("party", false, false, true), acc("membership", false, false, true),
        ...(f.m3 && f.coreAsset ? [acc("items", true, false, true), acc("core_program", false, false, true)] : []),
      ],
      args: [{ name: "descent_id", type: "u64" }],
    },
    {
      name: "record_descent",
      accounts: [
        acc("authority", false, true), acc("config"), acc("character", true), acc("wallet_record", true),
        acc("membership", true, false, true),
        // CR-009 (T-037): the holder, its purse that pays each mint, the items collection, Core;
        // then one writable remaining account per item, at its itemAddress.
        ...(f.coreAsset ? [acc("owner"), acc("purse", true), acc("items", true), acc("core_program"), acc("system_program")] : []),
      ],
      args: [{ name: "record", type: { defined: "DescentRecord" } }],
    },
    {
      name: "abandon_descent",
      accounts: [acc("signer", false, true), acc("config"), acc("character", true),
        ...(f.m3 && f.coreAsset ? [acc("items", true, false, true), acc("core_program", false, false, true)] : [])],
      args: [],
    },
  ];
  if (f.coreAsset) {
    defs.push({
      name: "create_item_collection",
      // CR-009: once per deploy, the collection every item asset goes into (update authority Config).
      accounts: [acc("authority", true, true), acc("config"), acc("items", true), acc("core_program"), acc("system_program")],
      args: [],
    });
  }
  if (f.m3 && f.coreAsset) {
    defs.push(
      {
        name: "list_item",
        accounts: [acc("owner", true, true), acc("authority", false, true), acc("config"),
          acc("character"), acc("asset", true), acc("listing", true), acc("items", true),
          acc("core_program"), acc("system_program")],
        args: [{ name: "price", type: "u64" }, { name: "listing_id", type: "u64" }, { name: "rail", type: "u8", feature: "walletRail" }],
      },
      {
        name: "settle_sale",
        accounts: [acc("authority", false, true), acc("config"), acc("listing", true),
          acc("asset", true), acc("buyer"), acc("seller", true), acc("items", true), acc("core_program")],
        args: [],
      },
      {
        name: "delist",
        accounts: [acc("signer", false, true), acc("config"), acc("listing", true),
          acc("asset", true), acc("seller", true), acc("items", true), acc("core_program")],
        args: [],
      },
      ...(f.walletRail ? [{
        // P7: the buyer signs alone and pays; the USDC accounts are absent (the program id) on a SOL listing.
        name: "buy_item",
        accounts: [acc("buyer", true, true), acc("config"), acc("listing", true), acc("asset", true), acc("seller", true),
          acc("treasury", true), acc("items", true), acc("core_program"), acc("system_program"),
          acc("usdc_mint", false, false, true), acc("buyer_token", true, false, true), acc("seller_token", true, false, true),
          acc("treasury_token", true, false, true), acc("token_program", false, false, true)],
        args: [],
      } as InstructionDef] : []),
      { name: "release_item", accounts: [acc("authority", false, true), acc("config"), acc("asset", true), acc("to"), acc("items", true), acc("core_program")], args: [] },
      { name: "burn_item", accounts: [acc("authority", false, true), acc("owner", false, true, true), acc("config"), acc("asset", true), acc("purse", true), acc("items", true), acc("core_program")], args: [{ name: "why", type: "u8" }] },
    );
  }
  if (f.lords) {
    // C6 M4: the world's first writ kill of a lord, written once by the authority, who pays.
    defs.push({
      name: "record_lord_first",
      accounts: [acc("authority", true, true), acc("config"), acc("lord_first", true), acc("system_program")],
      args: [{ name: "lord", type: "u8" }, { name: "bell_id", type: "u32" }, { name: "input_hash", type: { array: ["u8", 32] } }, { name: "characters", type: { vec: "pubkey" } }],
    });
  }
  if (f.bloodlines) {
    // C20: the owner opens and sets the heart (free); the authority writes a paid step after the ledger's debit.
    defs.push(
      { name: "open_bloodline", accounts: [acc("owner", true, true), acc("character"), acc("bloodline", true), acc("system_program")], args: [] },
      { name: "set_heart", accounts: [acc("owner", false, true), acc("character"), acc("bloodline", true)], args: [{ name: "set", type: "u8" }] },
      { name: "write_bloodline", accounts: [acc("authority", false, true), acc("config"), acc("character"), acc("bloodline", true)], args: [{ name: "op", type: "u8" }, { name: "arg", type: "u8" }] },
      // C20: the owner pays and signs, and the authority signs after the desk's checks.
      { name: "last_gift", accounts: [acc("owner", true, true), acc("authority", false, true), acc("config"), acc("character", true), acc("wallet_record", true), acc("gift", true), acc("system_program")],
        args: [{ name: "slot", type: "u8" }] },
    );
  }
  if (f.classGate) {
    defs.push({
      name: "set_max_class",
      // CR-003: the authority opens classes up to MAX_CLASS with no upgrade (3 in M1, 5 in M2).
      accounts: [acc("authority", false, true), acc("config", true)],
      args: [{ name: "max_class", type: "u8" }],
    });
  }
  if (f.m2) {
    defs.push(
      {
        name: "commit_bell",
        // C6 M2 (T-067): the authority creates the Bell account and pays its rent, before the ring.
        accounts: [acc("authority", true, true), acc("config"), acc("bell", true), acc("system_program")],
        args: [{ name: "bell_id", type: "u32" }, { name: "commitment", type: { array: ["u8", 32] } }],
      },
      {
        name: "reveal_bell",
        // Anyone, from the ring of the next Bell; the payer only pays the fee.
        accounts: [acc("payer", false, true), acc("bell", true)],
        args: [{ name: "seed", type: { array: ["u8", 32] } }],
      },
    );
    if (f.walletRail) {
      // P7: the season's reaping; the rent goes back to the authority.
      defs.push({ name: "close_bell", accounts: [acc("authority", true, true), acc("config"), acc("bell", true)], args: [] });
    }
  }
  if (f.m3) {
    const roll = defs.find((def) => def.name === "roll_character")!;
    roll.accounts.push(acc("parent", false, false, true), acc("lineage", true, false, true));
    if (f.bloodlines) roll.accounts.push(acc("gift", true, false, true));   // C20: the waiting Last Gift
    defs.push({
      name: "name_heir",
      accounts: [acc("owner", false, true), acc("character", true)],
      args: [{ name: "heir", type: "pubkey" }],
    });
    const authorityAccounts = () => [acc("authority", false, true), acc("config"), acc("character", true)];
    defs.push(
      { name: "delete_essence", accounts: authorityAccounts(), args: [{ name: "slot", type: "u8" }] },
      { name: "cure_curses", accounts: authorityAccounts(), args: [{ name: "stacks", type: "u8" }] },
      { name: "record_tithe", accounts: authorityAccounts(), args: [
        { name: "year", type: "u16" }, { name: "amount", type: "u32" }, { name: "deferred", type: "bool" },
      ] },
      { name: "condemn_character", accounts: [
        acc("authority", false, true), acc("owner", false, true, true), acc("config"), acc("character", true), acc("wallet_record", true),
      ], args: [{ name: "cause", type: "u8" }] },
    );
  }
  // An argument a later build appends (its `feature`) is left out of a build without it.
  return Object.fromEntries(defs.map((d) => [d.name, { ...d, args: d.args.filter((x) => !x.feature || f[x.feature]) }]));
}

/** The instructions of the build the committed IDL describes. */
export const INSTRUCTIONS: Record<string, InstructionDef> = instructionsFor(IDL_FEATURES);

/** Builds one instruction from its declaration, the named accounts and the named arguments (nested structs as `features` lays them out). */
export function buildInstruction(programId: PublicKey, def: InstructionDef, accounts: Record<string, PublicKey | undefined>, args: Decoded = {}, features: ProgramFeatures = IDL_FEATURES): TransactionInstruction {
  const keys = def.accounts.map((a) => {
    const key = accounts[a.name];
    if (!key && !a.optional) throw new Error(`${def.name}: the account ${a.name} is missing`);
    // An absent optional account is passed as the program id, read-only (Anchor's convention).
    if (!key) return { pubkey: programId, isWritable: false, isSigner: false };
    return { pubkey: key, isWritable: a.writable, isSigner: a.signer };
  });
  const data = Buffer.concat([instructionDiscriminator(def.name), encodeFields(def.args, args, typesFor(features))]);
  return new TransactionInstruction({ programId, keys, data });
}

/** Finds the declaration an instruction's data belongs to (in the given build) and decodes its arguments. */
export function decodeInstruction(data: Buffer, features: ProgramFeatures = IDL_FEATURES): { def: InstructionDef; args: Decoded } | undefined {
  const disc = data.subarray(0, 8);
  for (const def of Object.values(instructionsFor(features))) {
    if (instructionDiscriminator(def.name).equals(disc)) {
      const { value, end } = decodeFields(def.args, data, 8, typesFor(features));
      if (end !== data.length) throw new Error(`${def.name}: ${data.length - end} trailing bytes`);
      return { def, args: value };
    }
  }
  return undefined;
}

// ---------------------------------------------------------------- the builders the server uses

const system = SystemProgram.programId;
const core = new PublicKey(CORE_PROGRAM_ID);

export function rollCharacterIx(programId: PublicKey, owner: PublicKey, index: number, features: ProgramFeatures = IDL_FEATURES, parent?: PublicKey, giftGiver?: PublicKey): { ix: TransactionInstruction; asset: PublicKey } {
  const asset = assetAddress(programId, owner, index);
  const ix = buildInstruction(programId, instructionsFor(features).roll_character, {
    owner,
    config: configAddress(programId),
    wallet_record: walletRecordAddress(programId, owner),
    asset,
    character: characterAddress(programId, asset),
    core_program: core,
    system_program: system,
    parent: parent ? characterAddress(programId, parent) : undefined,
    lineage: parent ? lineageAddress(programId, parent) : undefined,
    gift: giftGiver ? giftAddress(programId, giftGiver) : undefined,
  });
  return { ix, asset };
}

export function nameHeirIx(programId: PublicKey, owner: PublicKey, asset: PublicKey, heir: PublicKey): TransactionInstruction {
  const def = instructionsFor({ ...IDL_FEATURES, m3: true }).name_heir;
  return buildInstruction(programId, def, { owner, character: characterAddress(programId, asset) }, { heir });
}

function templeIx(programId: PublicKey, name: string, authority: PublicKey, asset: PublicKey, args: Decoded, owner?: PublicKey, walletOwner?: PublicKey): TransactionInstruction {
  const def = instructionsFor({ ...IDL_FEATURES, m3: true })[name];
  return buildInstruction(programId, def, {
    authority, owner, config: configAddress(programId), character: characterAddress(programId, asset),
    wallet_record: walletOwner ? walletRecordAddress(programId, walletOwner) : undefined,
  }, args);
}

export function deleteEssenceIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, slot: number): TransactionInstruction {
  return templeIx(programId, "delete_essence", authority, asset, { slot });
}

export function cureCursesIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, stacks: number): TransactionInstruction {
  return templeIx(programId, "cure_curses", authority, asset, { stacks });
}

export function recordTitheIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, year: number, amount: number, deferred: boolean): TransactionInstruction {
  return templeIx(programId, "record_tithe", authority, asset, { year, amount, deferred });
}

export function condemnCharacterIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, walletOwner: PublicKey, cause: number, owner?: PublicKey): TransactionInstruction {
  return templeIx(programId, "condemn_character", authority, asset, { cause }, owner, walletOwner);
}

export function revealCharacterIx(programId: PublicKey, payer: PublicKey, asset: PublicKey): TransactionInstruction {
  return buildInstruction(programId, INSTRUCTIONS.reveal_character, {
    payer,
    character: characterAddress(programId, asset),
    slot_hashes: SYSVAR_SLOT_HASHES_PUBKEY,
  });
}

export function recommitCharacterIx(programId: PublicKey, authority: PublicKey, asset: PublicKey): TransactionInstruction {
  return buildInstruction(programId, INSTRUCTIONS.recommit_character, {
    authority,
    config: configAddress(programId),
    character: characterAddress(programId, asset),
    slot_hashes: SYSVAR_SLOT_HASHES_PUBKEY,
  });
}

export function chooseClassIx(programId: PublicKey, owner: PublicKey, asset: PublicKey, classNumber: number, name: Buffer, look: number, features: ProgramFeatures = IDL_FEATURES): TransactionInstruction {
  return buildInstruction(
    programId,
    instructionsFor(features).choose_class,
    { owner, character: characterAddress(programId, asset), config: configAddress(programId), asset, core_program: core, system_program: system },
    { class: classNumber, name, look },
  );
}

/** `set_max_class` (CR-003): choose_class takes classes 1 to `maxClass` from now on (3 to 5). */
export function setMaxClassIx(programId: PublicKey, authority: PublicKey, maxClass: number): TransactionInstruction {
  return buildInstruction(programId, instructionsFor({ ...IDL_FEATURES, classGate: true }).set_max_class, { authority, config: configAddress(programId) }, { max_class: maxClass });
}

export function trainIx(programId: PublicKey, owner: PublicKey, asset: PublicKey, spend: { stat: number; points: number }[]): TransactionInstruction {
  return buildInstruction(programId, INSTRUCTIONS.train, { owner, character: characterAddress(programId, asset) }, { spend });
}

export function beginDescentIx(
  programId: PublicKey,
  authority: PublicKey,
  asset: PublicKey,
  descentId: bigint,
  attempt?: { pool: PublicKey; party: PublicKey; membership: PublicKey },
  features: ProgramFeatures = IDL_FEATURES,
  carried: PublicKey[] = [],
): TransactionInstruction {
  const ix = buildInstruction(programId, instructionsFor(features).begin_descent, {
    authority, config: configAddress(programId), character: characterAddress(programId, asset), ...attempt,
    items: features.m3 && features.coreAsset ? itemsCollectionAddress(programId) : undefined,
    core_program: features.m3 && features.coreAsset ? core : undefined,
  }, { descent_id: descentId }, features);
  for (const item of carried) ix.keys.push({ pubkey: item, isWritable: true, isSigner: false });
  return ix;
}

/**
 * `record_descent`. In the core-asset build it also names the holder, its purse, the items
 * collection and Core, and each item of `record.items` follows as a writable account at its
 * address (CR-009): `descents` is the character's count before this record.
 */
export function recordDescentIx(
  programId: PublicKey,
  authority: PublicKey,
  asset: PublicKey,
  owner: PublicKey,
  record: Decoded,
  membership?: PublicKey,
  features: ProgramFeatures = IDL_FEATURES,
  descents = 0,
  finders: (PublicKey | undefined)[] = [],
  carried: PublicKey[] = [],
): TransactionInstruction {
  const ix = buildInstruction(
    programId,
    instructionsFor(features).record_descent,
    {
      authority, config: configAddress(programId), character: characterAddress(programId, asset), wallet_record: walletRecordAddress(programId, owner), membership,
      owner, purse: purseAddress(programId, owner), items: itemsCollectionAddress(programId), core_program: core, system_program: system,
    },
    { record },
    features,
  );
  if (features.coreAsset) {
    let carriedIndex = 0;
    (record.items as Decoded[]).forEach((entry, place) => {
      if (features.m3 && [3, 4, 5].includes(entry.action)) {
        const item = carried[carriedIndex++];
        if (!item) throw new Error("record_descent: carried asset missing");
        ix.keys.push({ pubkey: item, isWritable: true, isSigner: false });
        return;
      }
      const finder = features.m3 && entry.action === 6 ? (finders[place] ?? asset) : asset;
      const descent = features.m3 && entry.action === 6 ? entry.descents : descents + 1;
      const originPlace = features.m3 && entry.action === 6 ? entry.place : place;
      ix.keys.push({ pubkey: itemAddress(programId, finder, descent, originPlace), isWritable: true, isSigner: false });
      if (features.m3 && entry.action === 6 && !finder.equals(asset)) {
        ix.keys.push({ pubkey: characterAddress(programId, finder), isWritable: false, isSigner: false });
      }
    });
  }
  return ix;
}

/** `create_item_collection` (CR-009, core-asset build): the items collection, once per deploy. */
export function createItemCollectionIx(programId: PublicKey, authority: PublicKey): TransactionInstruction {
  return buildInstruction(programId, instructionsFor(ALL_FEATURES).create_item_collection, {
    authority, config: configAddress(programId), items: itemsCollectionAddress(programId), core_program: core, system_program: system,
  });
}

/** C20's builds: a bloodlines build with M3 (the character's v2 layout). */
const BLOOD = { ...ALL_FEATURES, m3: true, bloodlines: true } as ProgramFeatures;

/** `open_bloodline` (C20): the owner opens the character's Bloodline and pays its rent. */
export function openBloodlineIx(programId: PublicKey, owner: PublicKey, asset: PublicKey): TransactionInstruction {
  return buildInstruction(programId, instructionsFor(BLOOD).open_bloodline, {
    owner, character: characterAddress(programId, asset), bloodline: bloodlineAddress(programId, asset), system_program: system,
  }, {}, BLOOD);
}

/** `set_heart(set)` (C20): a Dragonkin's heart set, 1 Body, 2 Mind, 3 Spirit, signed by the owner. */
export function setHeartIx(programId: PublicKey, owner: PublicKey, asset: PublicKey, set: number): TransactionInstruction {
  return buildInstruction(programId, instructionsFor(BLOOD).set_heart, {
    owner, character: characterAddress(programId, asset), bloodline: bloodlineAddress(programId, asset),
  }, { set }, BLOOD);
}

/** `write_bloodline(op, arg)` (C20): a paid race-hall step, by the authority. */
export function writeBloodlineIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, op: number, arg: number): TransactionInstruction {
  return buildInstruction(programId, instructionsFor(BLOOD).write_bloodline, {
    authority, config: configAddress(programId), character: characterAddress(programId, asset), bloodline: bloodlineAddress(programId, asset),
  }, { op, arg }, BLOOD);
}

/** `last_gift(slot)` (C20): signed by the owner (pays) and the authority. */
export function lastGiftIx(programId: PublicKey, owner: PublicKey, authority: PublicKey, asset: PublicKey, slot: number): TransactionInstruction {
  return buildInstruction(programId, instructionsFor(BLOOD).last_gift, {
    owner, authority, config: configAddress(programId), character: characterAddress(programId, asset),
    wallet_record: walletRecordAddress(programId, owner), gift: giftAddress(programId, asset), system_program: system,
  }, { slot }, BLOOD);
}

/** `record_lord_first` (C6 M4): the world's first writ kill of `lord`. */
export function recordLordFirstIx(programId: PublicKey, authority: PublicKey, lord: number, bellId: number, inputHash: Buffer, characters: PublicKey[]): TransactionInstruction {
  const features = { ...ALL_FEATURES, m3: true, lords: true } as ProgramFeatures;
  return buildInstruction(programId, instructionsFor(features).record_lord_first, {
    authority, config: configAddress(programId), lord_first: lordFirstAddress(programId, lord), system_program: system,
  }, { lord, bell_id: bellId, input_hash: inputHash, characters }, features);
}

/** `commit_bell` (C6 M2, T-067): the Bell's commitment SHA-256(bell seed), before `bellId × 1,800`. */
export function commitBellIx(programId: PublicKey, authority: PublicKey, bellId: number, commitment: Uint8Array): TransactionInstruction {
  if (commitment.length !== 32) throw new Error("commit_bell: a commitment is 32 bytes");
  return buildInstruction(
    programId,
    instructionsFor(ALL_FEATURES).commit_bell,
    { authority, config: configAddress(programId), bell: bellAddress(programId, bellId), system_program: system },
    { bell_id: bellId, commitment: Buffer.from(commitment) },
  );
}

/** `reveal_bell` (C6 M2, T-067): the Bell's seed, from `bellId × 1,800 + 1,800`; `payer` pays the fee. */
export function revealBellIx(programId: PublicKey, payer: PublicKey, bellId: number, seed: Uint8Array): TransactionInstruction {
  if (seed.length !== 32) throw new Error("reveal_bell: a seed is 32 bytes");
  return buildInstruction(programId, instructionsFor(ALL_FEATURES).reveal_bell, { payer, bell: bellAddress(programId, bellId) }, { seed: Buffer.from(seed) });
}

export function abandonDescentIx(programId: PublicKey, signer: PublicKey, asset: PublicKey, features: ProgramFeatures = IDL_FEATURES, carried: PublicKey[] = []): TransactionInstruction {
  const ix = buildInstruction(programId, instructionsFor(features).abandon_descent, {
    signer, config: configAddress(programId), character: characterAddress(programId, asset),
    items: features.m3 && features.coreAsset ? itemsCollectionAddress(programId) : undefined,
    core_program: features.m3 && features.coreAsset ? core : undefined,
  }, {}, features);
  for (const item of carried) ix.keys.push({ pubkey: item, isWritable: true, isSigner: false });
  return ix;
}

export function listItemIx(programId: PublicKey, owner: PublicKey, authority: PublicKey, character: PublicKey, asset: PublicKey, price: bigint, listingId: bigint, rail?: number): TransactionInstruction {
  // A rail is passed only to a wallet-rail build (P7); without one the M3 layout is unchanged.
  const features = { ...IDL_FEATURES, m3: true, coreAsset: true, walletRail: rail !== undefined };
  return buildInstruction(programId, instructionsFor(features).list_item, {
    owner, authority, config: configAddress(programId), character: characterAddress(programId, character),
    asset, listing: listingAddress(programId, asset), items: itemsCollectionAddress(programId),
    core_program: core, system_program: system,
  }, { price, listing_id: listingId, rail: rail ?? 0 }, features);
}

/** `buy_item` (P7): the buyer's SOL or USDC purchase; `usdcMint` names the mint for a USDC listing. */
export function buyItemIx(programId: PublicKey, buyer: PublicKey, asset: PublicKey, seller: PublicKey, treasury: PublicKey, usdcMint?: PublicKey): TransactionInstruction {
  const features = { ...IDL_FEATURES, m3: true, coreAsset: true, walletRail: true };
  const tokens = usdcMint ? {
    usdc_mint: usdcMint, buyer_token: associatedTokenAddress(buyer, usdcMint), seller_token: associatedTokenAddress(seller, usdcMint),
    treasury_token: associatedTokenAddress(treasury, usdcMint), token_program: TOKEN_PROGRAM_ID,
  } : {};
  return buildInstruction(programId, instructionsFor(features).buy_item, {
    buyer, config: configAddress(programId), listing: listingAddress(programId, asset), asset, seller, treasury,
    items: itemsCollectionAddress(programId), core_program: core, system_program: system, ...tokens,
  }, {}, features);
}

/** `close_bell` (P7): the authority reaps a revealed Bell kept at least BELL_REAP_BELLS Bells. */
export function closeBellIx(programId: PublicKey, authority: PublicKey, bellId: number): TransactionInstruction {
  const features = { ...ALL_FEATURES, m3: true, walletRail: true };
  return buildInstruction(programId, instructionsFor(features).close_bell, { authority, config: configAddress(programId), bell: bellAddress(programId, bellId) }, {}, features);
}

/** The Associated Token program's CreateIdempotent: an owner's token account for a mint, paid by `payer`, a no-op if it exists. */
export function createAssociatedTokenIdempotentIx(payer: PublicKey, owner: PublicKey, mint: PublicKey): TransactionInstruction {
  return new TransactionInstruction({
    programId: ASSOCIATED_TOKEN_PROGRAM_ID,
    keys: [
      { pubkey: payer, isSigner: true, isWritable: true },
      { pubkey: associatedTokenAddress(owner, mint), isSigner: false, isWritable: true },
      { pubkey: owner, isSigner: false, isWritable: false },
      { pubkey: mint, isSigner: false, isWritable: false },
      { pubkey: system, isSigner: false, isWritable: false },
      { pubkey: TOKEN_PROGRAM_ID, isSigner: false, isWritable: false },
    ],
    data: Buffer.from([1]),
  });
}

export function settleSaleIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, buyer: PublicKey, seller: PublicKey): TransactionInstruction {
  const features = { ...IDL_FEATURES, m3: true, coreAsset: true };
  return buildInstruction(programId, instructionsFor(features).settle_sale, {
    authority, config: configAddress(programId), listing: listingAddress(programId, asset), asset, buyer, seller,
    items: itemsCollectionAddress(programId), core_program: core,
  }, {}, features);
}

export function delistIx(programId: PublicKey, signer: PublicKey, asset: PublicKey, seller: PublicKey): TransactionInstruction {
  const features = { ...IDL_FEATURES, m3: true, coreAsset: true };
  return buildInstruction(programId, instructionsFor(features).delist, {
    signer, config: configAddress(programId), listing: listingAddress(programId, asset), asset, seller,
    items: itemsCollectionAddress(programId), core_program: core,
  }, {}, features);
}

export function releaseItemIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, to: PublicKey): TransactionInstruction {
  const features = { ...IDL_FEATURES, m3: true, coreAsset: true };
  return buildInstruction(programId, instructionsFor(features).release_item, {
    authority, config: configAddress(programId), asset, to, items: itemsCollectionAddress(programId), core_program: core,
  }, {}, features);
}

export function burnItemIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, purse: PublicKey, why: number, owner?: PublicKey): TransactionInstruction {
  const features = { ...IDL_FEATURES, m3: true, coreAsset: true };
  return buildInstruction(programId, instructionsFor(features).burn_item, {
    authority, owner, config: configAddress(programId), asset, purse, items: itemsCollectionAddress(programId), core_program: core,
  }, { why }, features);
}

/** `initialize`; a build with the treasury (CR-006) also names the key that receives the rake. */
export function initializeIx(programId: PublicKey, payer: PublicKey, authority: PublicKey, treasury?: PublicKey, features: ProgramFeatures = IDL_FEATURES): TransactionInstruction {
  if (features.treasury && !treasury) throw new Error("initialize: this build names a treasury");
  return buildInstruction(programId, instructionsFor(features).initialize, { payer, config: configAddress(programId), system_program: system }, { authority, treasury }, features);
}

/** `create_pool`; with the treasury build (CR-006) `params` carries `sim_version` and the id must be above Config.last_pool_id. */
export function createPoolIx(programId: PublicKey, authority: PublicKey, poolId: bigint, params: Decoded, features: ProgramFeatures = IDL_FEATURES): TransactionInstruction {
  return buildInstruction(
    programId,
    instructionsFor(features).create_pool,
    { authority, config: configAddress(programId), pool: poolAddress(programId, poolId), system_program: system },
    { pool_id: poolId, params },
    features,
  );
}

/** `enter_party` (a new party, slot 0) or `join_party` (a later slot), with the member's character. */
export function entryIx(programId: PublicKey, kind: "enter" | "join", authority: PublicKey, poolId: bigint, partyId: bigint, member: PublicKey, asset: PublicKey): TransactionInstruction {
  const pool = poolAddress(programId, poolId);
  const accounts = {
    member,
    authority,
    config: configAddress(programId),
    pool,
    party: partyAddress(programId, pool, partyId),
    membership: memberAddress(programId, pool, member),
    character: characterAddress(programId, asset),
    system_program: system,
  };
  return kind === "enter"
    ? buildInstruction(programId, INSTRUCTIONS.enter_party, accounts, { party_id: partyId })
    : buildInstruction(programId, INSTRUCTIONS.join_party, accounts);
}

export function postClearIx(programId: PublicKey, authority: PublicKey, poolId: bigint, partyId: bigint, clear: Decoded): TransactionInstruction {
  const pool = poolAddress(programId, poolId);
  return buildInstruction(
    programId,
    INSTRUCTIONS.post_clear,
    { authority, config: configAddress(programId), pool, party: partyAddress(programId, pool, partyId) },
    { clear },
  );
}

/**
 * `pay_out` of one member. The signer is the authority; with the treasury build (CR-006) it may
 * be anyone at all from a week after the close of a pool that paid no prize (the way out), and
 * then the amount must be the member's exact stake: see wayOutIx.
 */
export function payOutIx(programId: PublicKey, signer: PublicKey, poolId: bigint, partyId: bigint, member: PublicKey, amount: bigint, features: ProgramFeatures = IDL_FEATURES): TransactionInstruction {
  const pool = poolAddress(programId, poolId);
  return buildInstruction(
    programId,
    instructionsFor(features).pay_out,
    { authority: signer, signer, config: configAddress(programId), pool, party: partyAddress(programId, pool, partyId), member },
    { amount },
  );
}

/**
 * The way out (CR-006): a member (or anyone) gets a stake back from a pool the authority left
 * unpaid, once `closes_ts + WAY_OUT_SECONDS` has passed and while no prize has been paid. Its
 * first use makes the pool a refund for good.
 */
export function wayOutIx(programId: PublicKey, signer: PublicKey, poolId: bigint, partyId: bigint, member: PublicKey, entryLamports: bigint): TransactionInstruction {
  return payOutIx(programId, signer, poolId, partyId, member, entryLamports, { ...IDL_FEATURES, treasury: true });
}

/** `close_pool`; with the treasury build (CR-006) the rake goes to `treasury`, which must be Config.treasury. */
export function closePoolIx(programId: PublicKey, authority: PublicKey, poolId: bigint, resultsHash: Buffer, seed: Buffer, refund: boolean, treasury?: PublicKey, features: ProgramFeatures = IDL_FEATURES): TransactionInstruction {
  if (features.treasury && !treasury) throw new Error("close_pool: this build pays the rake to Config.treasury");
  return buildInstruction(
    programId,
    instructionsFor(features).close_pool,
    { authority, config: configAddress(programId), pool: poolAddress(programId, poolId), treasury },
    { results_hash: resultsHash, seed, refund },
  );
}
