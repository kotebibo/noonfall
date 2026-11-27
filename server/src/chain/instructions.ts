// Instruction builders for the noonfall program (contract C6). Each instruction is declared as
// data (its accounts in order, with their writable and signer flags, and its arguments) in the
// IDL's shape; `server/test/chain/idl.test.ts` checks every declaration against
// `target/idl/noonfall.json`. The fake chain decodes instructions with the same declarations.

import { PublicKey, SystemProgram, SYSVAR_SLOT_HASHES_PUBKEY, TransactionInstruction } from "@solana/web3.js";
import {
  assetAddress,
  characterAddress,
  configAddress,
  decodeFields,
  encodeFields,
  instructionDiscriminator,
  memberAddress,
  partyAddress,
  poolAddress,
  walletRecordAddress,
  type Decoded,
  type Field,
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

const acc = (name: string, writable = false, signer = false, optional = false): AccountDef => ({ name, writable, signer, optional });

export const INSTRUCTIONS: Record<string, InstructionDef> = {
  initialize: {
    name: "initialize",
    accounts: [acc("payer", true, true), acc("config", true), acc("system_program")],
    args: [{ name: "authority", type: "pubkey" }],
  },
  create_pool: {
    name: "create_pool",
    accounts: [acc("authority", true, true), acc("config"), acc("pool", true), acc("system_program")],
    args: [{ name: "pool_id", type: "u64" }, { name: "params", type: { defined: "PoolParams" } }],
  },
  enter_party: {
    name: "enter_party",
    accounts: [
      acc("member", true, true), acc("authority", false, true), acc("config"), acc("pool", true),
      acc("party", true), acc("membership", true), acc("system_program"), acc("character"),
    ],
    args: [{ name: "party_id", type: "u64" }],
  },
  join_party: {
    name: "join_party",
    accounts: [
      acc("member", true, true), acc("authority", false, true), acc("config"), acc("pool", true),
      acc("party", true), acc("membership", true), acc("system_program"), acc("character"),
    ],
    args: [],
  },
  post_clear: {
    name: "post_clear",
    accounts: [acc("authority", false, true), acc("config"), acc("pool", true), acc("party", true)],
    args: [{ name: "clear", type: { defined: "ClearParams" } }],
  },
  pay_out: {
    name: "pay_out",
    accounts: [acc("authority", false, true), acc("config"), acc("pool", true), acc("party", true), acc("member", true)],
    args: [{ name: "amount", type: "u64" }],
  },
  close_pool: {
    name: "close_pool",
    accounts: [acc("authority", true, true), acc("config"), acc("pool", true)],
    args: [
      { name: "results_hash", type: { array: ["u8", 32] } },
      { name: "seed", type: { array: ["u8", 32] } },
      { name: "refund", type: "bool" },
    ],
  },
  roll_character: {
    name: "roll_character",
    accounts: [
      // The asset is read-only without the `core-asset` feature (nothing is created there).
      acc("owner", true, true), acc("config"), acc("wallet_record", true), acc("asset"),
      acc("character", true), acc("system_program"),
    ],
    args: [],
  },
  reveal_character: {
    name: "reveal_character",
    // The payer is the fee payer, writable as the transaction's first key; the program does not mark it mut.
    accounts: [acc("payer", false, true), acc("character", true), acc("slot_hashes")],
    args: [],
  },
  recommit_character: {
    name: "recommit_character",
    accounts: [acc("authority", false, true), acc("config"), acc("character", true), acc("slot_hashes")],
    args: [],
  },
  choose_class: {
    name: "choose_class",
    accounts: [acc("owner", false, true), acc("character", true)],
    args: [
      { name: "class", type: "u8" },
      { name: "name", type: { array: ["u8", 24] } },
      { name: "look", type: "u8" },
    ],
  },
  train: {
    name: "train",
    accounts: [acc("owner", false, true), acc("character", true)],
    args: [{ name: "spend", type: { vec: { defined: "TrainPoint" } } }],
  },
  begin_descent: {
    name: "begin_descent",
    accounts: [
      acc("authority", false, true), acc("config"), acc("character", true),
      acc("pool", false, false, true), acc("party", true, false, true), acc("membership", false, false, true),
    ],
    args: [{ name: "descent_id", type: "u64" }],
  },
  record_descent: {
    name: "record_descent",
    accounts: [acc("authority", false, true), acc("config"), acc("character", true), acc("wallet_record", true)],
    args: [{ name: "record", type: { defined: "DescentRecord" } }],
  },
  abandon_descent: {
    name: "abandon_descent",
    accounts: [acc("signer", false, true), acc("config"), acc("character", true)],
    args: [],
  },
};

/** Builds one instruction from its declaration, the named accounts and the named arguments. */
export function buildInstruction(programId: PublicKey, def: InstructionDef, accounts: Record<string, PublicKey | undefined>, args: Decoded = {}): TransactionInstruction {
  const keys = def.accounts.map((a) => {
    const key = accounts[a.name];
    if (!key && !a.optional) throw new Error(`${def.name}: the account ${a.name} is missing`);
    // An absent optional account is passed as the program id, read-only (Anchor's convention).
    if (!key) return { pubkey: programId, isWritable: false, isSigner: false };
    return { pubkey: key, isWritable: a.writable, isSigner: a.signer };
  });
  const data = Buffer.concat([instructionDiscriminator(def.name), encodeFields(def.args, args)]);
  return new TransactionInstruction({ programId, keys, data });
}

/** Finds the declaration an instruction's data belongs to and decodes its arguments. */
export function decodeInstruction(data: Buffer): { def: InstructionDef; args: Decoded } | undefined {
  const disc = data.subarray(0, 8);
  for (const def of Object.values(INSTRUCTIONS)) {
    if (instructionDiscriminator(def.name).equals(disc)) {
      const { value, end } = decodeFields(def.args, data, 8);
      if (end !== data.length) throw new Error(`${def.name}: ${data.length - end} trailing bytes`);
      return { def, args: value };
    }
  }
  return undefined;
}

// ---------------------------------------------------------------- the builders the server uses

const system = SystemProgram.programId;

export function rollCharacterIx(programId: PublicKey, owner: PublicKey, index: number): { ix: TransactionInstruction; asset: PublicKey } {
  const asset = assetAddress(programId, owner, index);
  const ix = buildInstruction(programId, INSTRUCTIONS.roll_character, {
    owner,
    config: configAddress(programId),
    wallet_record: walletRecordAddress(programId, owner),
    asset,
    character: characterAddress(programId, asset),
    system_program: system,
  });
  return { ix, asset };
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

export function chooseClassIx(programId: PublicKey, owner: PublicKey, asset: PublicKey, classNumber: number, name: Buffer, look: number): TransactionInstruction {
  return buildInstruction(programId, INSTRUCTIONS.choose_class, { owner, character: characterAddress(programId, asset) }, { class: classNumber, name, look });
}

export function trainIx(programId: PublicKey, owner: PublicKey, asset: PublicKey, spend: { stat: number; points: number }[]): TransactionInstruction {
  return buildInstruction(programId, INSTRUCTIONS.train, { owner, character: characterAddress(programId, asset) }, { spend });
}

/** `begin_descent`; a pool attempt also names the pool, the party and the member's Membership (CR-005). */
export function beginDescentIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, descentId: bigint, pool?: PublicKey, party?: PublicKey, owner?: PublicKey): TransactionInstruction {
  const membership = pool && owner ? memberAddress(programId, pool, owner) : undefined;
  return buildInstruction(
    programId,
    INSTRUCTIONS.begin_descent,
    { authority, config: configAddress(programId), character: characterAddress(programId, asset), pool, party, membership },
    { descent_id: descentId },
  );
}

export function recordDescentIx(programId: PublicKey, authority: PublicKey, asset: PublicKey, owner: PublicKey, record: Decoded): TransactionInstruction {
  return buildInstruction(
    programId,
    INSTRUCTIONS.record_descent,
    { authority, config: configAddress(programId), character: characterAddress(programId, asset), wallet_record: walletRecordAddress(programId, owner) },
    { record },
  );
}

export function abandonDescentIx(programId: PublicKey, signer: PublicKey, asset: PublicKey): TransactionInstruction {
  return buildInstruction(programId, INSTRUCTIONS.abandon_descent, { signer, config: configAddress(programId), character: characterAddress(programId, asset) });
}

export function initializeIx(programId: PublicKey, payer: PublicKey, authority: PublicKey): TransactionInstruction {
  return buildInstruction(programId, INSTRUCTIONS.initialize, { payer, config: configAddress(programId), system_program: system }, { authority });
}

export function createPoolIx(programId: PublicKey, authority: PublicKey, poolId: bigint, params: Decoded): TransactionInstruction {
  return buildInstruction(
    programId,
    INSTRUCTIONS.create_pool,
    { authority, config: configAddress(programId), pool: poolAddress(programId, poolId), system_program: system },
    { pool_id: poolId, params },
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

export function payOutIx(programId: PublicKey, authority: PublicKey, poolId: bigint, partyId: bigint, member: PublicKey, amount: bigint): TransactionInstruction {
  const pool = poolAddress(programId, poolId);
  return buildInstruction(
    programId,
    INSTRUCTIONS.pay_out,
    { authority, config: configAddress(programId), pool, party: partyAddress(programId, pool, partyId), member },
    { amount },
  );
}

export function closePoolIx(programId: PublicKey, authority: PublicKey, poolId: bigint, resultsHash: Buffer, seed: Buffer, refund: boolean): TransactionInstruction {
  return buildInstruction(
    programId,
    INSTRUCTIONS.close_pool,
    { authority, config: configAddress(programId), pool: poolAddress(programId, poolId) },
    { results_hash: resultsHash, seed, refund },
  );
}
