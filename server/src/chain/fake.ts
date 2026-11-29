// An in-memory stand-in for a cluster running the noonfall program, for the server's tests.
//
// It takes real transactions (web3.js `Transaction`s, signatures checked), decodes each
// instruction with the same declarations the builders use (instructions.ts), applies the
// program's rules of contract C6 to accounts stored in their real byte layouts (layout.ts), and
// raises the program's own error names. So a test of a route or hook runs the server's whole
// path, from the builder to the decoder, and a refusal arrives as it would from the program.
//
// It runs one build of the program (FakeChainOptions.features, default the build the committed
// IDL describes): the class gate of CR-003, the treasury, pool sim version and way out of CR-006,
// and the Core asset accounts of CR-008 (Core itself is not run: the asset is only an address).
//
// What it simplifies: one block per transaction (every transaction moves the slot on by one),
// SlotHashes lists every one of the last 512 slots (each slot's hash is made up), fees are not
// charged and rent is a fixed debit. The deal is the real one, by the TypeScript port (deal.ts). The program's own tests (programs/noonfall/tests, LiteSVM) are what hold the real
// rules; this is a test double for the server.

import { createHash, randomBytes } from "node:crypto";
import { Keypair, PublicKey, SystemInstruction, SystemProgram, Transaction, type TransactionInstruction } from "@solana/web3.js";
import { ChainTxError, type ChainAdapter, type Memcmp, type ProgramAccount, type SendOptions, type SignatureInfo, type SignatureQuery } from "./adapter.ts";
import { catalogue, type Catalogue } from "./catalogue.ts";
import { BEAST_STAGE_BELLS, BEAST_STAGES, BRANCH_STAGE, dealtBlood, MARK_STAGES, OP, PACT_LEVEL, RAW_MARK_TICKS, WORD_LEVELS } from "./bloodline.ts";
import { creationSeed, dealCharacter, dealCharacterV2, dealNumbers, loadTables, type Tables } from "./deal.ts";
import { BLOOD_EVENTS, decodeInstruction, HEIR_EVENTS, RAIL_EVENTS, type InstructionDef } from "./instructions.ts";
import {
  ABANDON_SECONDS,
  BAND_BEST_GRADE,
  BELL_REVEAL_SECONDS,
  BELL_SECONDS,
  BELL_REAP_BELLS,
  ASSOCIATED_TOKEN_PROGRAM_ID,
  MIN_PRICE_LAMPORTS,
  RAIL,
  TOKEN_PROGRAM_ID,
  USDC_CENT,
  associatedTokenAddress,
  walletFee,
  CHARACTER_V2_SIZE,
  CORE_PROGRAM_ID,
  itemAddress,
  itemsCollectionAddress,
  purseAddress,
  IDL_FEATURES,
  MIN_MAX_CLASS,
  WAY_OUT_SECONDS,
  BAND_ENTRY_LEVEL,
  BAND_LEVEL_CAP,
  MAX_CLASS,
  CLASS_OPEN,
  ESSENCE_SLOTS,
  MAX_PARTY_SIZE,
  NAME_BYTES,
  REVEAL_DELAY_SLOTS,
  STAT_COUNT,
  TRAINING_BP_PER_LEVEL,
  assetAddress,
  bellAddress,
  bloodlineAddress,
  giftAddress,
  lordFirstAddress,
  CAUSE_LAST_GIFT,
  GIFT_LEVEL,
  LORD_ESSENCE_MIN,
  characterAddress,
  configAddress,
  decodeAccount,
  encodeAccount,
  encodeFields,
  errorCode,
  levelForXp,
  lineageAddress,
  listingAddress,
  memberAddress,
  partyAddress,
  poolAddress,
  walletRecordAddress,
  zeroAccount,
  type AccountName,
  type Decoded,
  type ProgramErrorName,
  type ProgramFeatures,
} from "./layout.ts";

interface Stored {
  lamports: bigint;
  owner: PublicKey;
  data: Buffer;
  item?: { kind: number; tier: number };
}

const RENT_PER_BYTE = 6_960n;
const rent = (size: number): bigint => (128n + BigInt(size)) * RENT_PER_BYTE;
const SLOT_HASHES_HELD = 512;
const MIN_PARTIES = 4;
const MIN_ENTRY_LAMPORTS = 1_000_000n;
const MAX_RAKE_BPS = 2_000;
const MAX_ATTEMPTS = 3;
const CLEAR_WINDOW_SECONDS = 600n;

class Refusal extends Error {
  name_: ProgramErrorName;
  constructor(name: ProgramErrorName) {
    super(name);
    this.name_ = name;
  }
}

function refuse(name: ProgramErrorName): never {
  throw new Refusal(name);
}

function require_(ok: boolean, name: ProgramErrorName): void {
  if (!ok) refuse(name);
}

/** A failure that is not a program error code (a missing signature, a missing account). */
class Fault extends Error {}

function sha256(...parts: (Buffer | Uint8Array | string)[]): Buffer {
  const h = createHash("sha256");
  for (const part of parts) h.update(part);
  return h.digest();
}

export interface FakeState {
  slot: number;
  clock: number;
  authority: number[];
  accounts: { address: string; lamports: string; owner: string; data: string; item?: { kind: number; tier: number } }[];
  signatures: string[];
  /** The build the accounts were written by (absent: the IDL's). */
  features?: ProgramFeatures;
  /** The wallet rail's USDC mint (P7). */
  usdcMint?: string;
}

export interface FakeChainOptions {
  programId?: PublicKey;
  authority?: Keypair;
  catalogue?: Catalogue;
  /** Unix seconds the clock starts at. */
  now?: number;
  /** Creates the Config account naming the authority (the program's `initialize`). Default true. */
  initialize?: boolean;
  /** The build it runs; default the one target/idl/noonfall.json describes. */
  features?: ProgramFeatures;
  /** The treasury the Config names in a build with one (CR-006); default a fresh key. */
  treasury?: PublicKey;
  /** The USDC mint a wallet-rail build checks (P7's USDC_MINT); default a fresh key. */
  usdcMint?: PublicKey;
}

export class FakeChain implements ChainAdapter {
  readonly programId: PublicKey;
  readonly cluster = "fake";
  readonly authorityKeypair: Keypair;
  readonly features: ProgramFeatures;
  /** The USDC mint the wallet rail checks (P7). */
  readonly usdcMint: PublicKey;
  slot = 1_000;
  clock: number;
  /** Every transaction processed, in order: its signature, the instruction names, its signers and every account it named. */
  readonly history: { signature: string; instructions: string[]; signers: string[]; accounts?: string[]; slot?: number; events?: string[]; ts?: number }[] = [];
  #events: string[] = [];
  #remaining: PublicKey[] = [];
  /** When set, the next `send` or `sendRaw` throws this before touching anything (an outage). */
  failNext?: Error;
  #accounts = new Map<string, Stored>();
  #cat: Catalogue;
  #tables?: Tables;

  constructor(options: FakeChainOptions = {}) {
    this.programId = options.programId ?? Keypair.generate().publicKey;
    this.authorityKeypair = options.authority ?? Keypair.generate();
    this.features = options.features ?? IDL_FEATURES;
    this.usdcMint = options.usdcMint ?? Keypair.generate().publicKey;
    this.#cat = options.catalogue ?? catalogue();
    this.clock = options.now ?? 1_800_000_000;
    this.airdrop(this.authorityKeypair.publicKey, 1_000_000_000_000n);
    if (options.initialize !== false) {
      this.#put(configAddress(this.programId), "Config", {
        authority: this.authorityKeypair.publicKey, bump: 255, max_class: MIN_MAX_CLASS, treasury: options.treasury ?? Keypair.generate().publicKey, last_pool_id: 0n,
      });
    }
  }

  get authority(): PublicKey {
    return this.authorityKeypair.publicKey;
  }

  // ------------------------------------------------------------ ChainAdapter

  async getAccount(address: PublicKey): Promise<Buffer | null> {
    const a = this.#accounts.get(address.toBase58());
    return a && a.owner.equals(this.programId) ? Buffer.from(a.data) : null;
  }

  async getAccounts(addresses: PublicKey[]): Promise<(Buffer | null)[]> {
    return Promise.all(addresses.map((a) => this.getAccount(a)));
  }

  async programAccounts(dataSize: number | undefined, filters: Memcmp[]): Promise<ProgramAccount[]> {
    const out: ProgramAccount[] = [];
    for (const [key, a] of this.#accounts) {
      if (!a.owner.equals(this.programId) || (dataSize !== undefined && a.data.length !== dataSize)) continue;
      if (filters.every((f) => a.data.subarray(f.offset, f.offset + f.bytes.length).equals(f.bytes))) out.push({ address: new PublicKey(key), data: Buffer.from(a.data) });
    }
    return out;
  }

  async balance(address: PublicKey): Promise<bigint> {
    return this.#accounts.get(address.toBase58())?.lamports ?? 0n;
  }

  async recentBlockhash(): Promise<string> {
    return Keypair.generate().publicKey.toBase58();
  }

  async send(instructions: TransactionInstruction[], _options: SendOptions = {}): Promise<string> {
    const tx = new Transaction();
    tx.add(...instructions);
    tx.recentBlockhash = await this.recentBlockhash();
    tx.feePayer = this.authority;
    tx.sign(this.authorityKeypair);
    return this.#process(tx);
  }

  cosign(tx: Transaction): void {
    tx.partialSign(this.authorityKeypair);
  }

  async now(): Promise<number> {
    return this.clock;
  }

  async signatures(address: PublicKey, query: SignatureQuery = {}): Promise<SignatureInfo[]> {
    const key = address.toBase58();
    const out: SignatureInfo[] = [];
    let started = query.before === undefined;
    for (let i = this.history.length - 1; i >= 0; i--) {
      const h = this.history[i];
      if (!started) {
        started = h.signature === query.before;
        continue;
      }
      if (h.signature === query.until) break;
      if (!h.accounts?.includes(key)) continue;
      out.push({ signature: h.signature, slot: h.slot ?? 0, failed: false });
      if (out.length >= (query.limit ?? 1_000)) break;
    }
    return out;
  }
  async transactionEvents(signature: string): Promise<{ slot: number; blockTime: number | null; events: string[] } | null> {
    const h = this.history.find((x) => x.signature === signature);
    return h ? { slot: h.slot ?? 0, blockTime: h.ts ?? null, events: h.events ?? [] } : null;
  }


  // ------------------------------------------------------------ what a wallet and a test do

  /** What the RPC does with a transaction a wallet signed. */
  async sendRaw(serialized: Buffer | Uint8Array): Promise<string> {
    return this.#process(Transaction.from(serialized));
  }

  airdrop(address: PublicKey, lamports: bigint): void {
    const a = this.#accounts.get(address.toBase58());
    if (a) a.lamports += lamports;
    else this.#accounts.set(address.toBase58(), { lamports, owner: SystemProgram.programId, data: Buffer.alloc(0) });
  }

  advanceSlots(n: number): void {
    this.slot += n;
  }

  advanceClock(seconds: number): void {
    this.clock += seconds;
  }

  /** Everything the fake holds, so a local chain outlives its process (the demo scripts of T-021). */
  exportState(): FakeState {
    return {
      slot: this.slot,
      clock: this.clock,
      authority: Array.from(this.authorityKeypair.secretKey),
      accounts: [...this.#accounts].map(([address, a]) => ({ address, lamports: String(a.lamports), owner: a.owner.toBase58(), data: a.data.toString("base64"), item: a.item })),
      signatures: this.history.slice(-2_000).map((h) => h.signature),
      features: this.features,
      usdcMint: this.usdcMint.toBase58(),
    };
  }

  /** A fake holding what `exportState` returned. */
  static fromState(state: FakeState, options: FakeChainOptions = {}): FakeChain {
    const fake = new FakeChain({ features: state.features, ...(state.usdcMint ? { usdcMint: new PublicKey(state.usdcMint) } : {}), ...options, authority: Keypair.fromSecretKey(Uint8Array.from(state.authority)), now: state.clock, initialize: false });
    fake.slot = state.slot;
    fake.#accounts = new Map(state.accounts.map((a) => [a.address, { lamports: BigInt(a.lamports), owner: new PublicKey(a.owner), data: Buffer.from(a.data, "base64"), item: a.item }]));
    for (const signature of state.signatures) fake.history.push({ signature, instructions: [], signers: [] });
    return fake;
  }

  /** Decodes one of the program's accounts (tests). */
  read(name: AccountName, address: PublicKey): Decoded | undefined {
    const a = this.#accounts.get(address.toBase58());
    return a && a.owner.equals(this.programId) ? this.#decode(name, a.data) : undefined;
  }

  /** Writes one of the program's accounts directly (tests that need a state the rules take long to reach). */
  write(name: AccountName, address: PublicKey, value: Decoded): void {
    this.#put(address, name, value);
  }

  /** The fake's slot hash: anything fixed per slot will do. */
  slotHash(slot: number): Buffer {
    return sha256("fake slot hash", Buffer.from(BigInt(slot).toString(16).padStart(16, "0"), "hex"));
  }

  // ------------------------------------------------------------ processing

  async #process(tx: Transaction): Promise<string> {
    if (this.failNext) {
      const err = this.failNext;
      this.failNext = undefined;
      throw err;
    }
    if (!tx.verifySignatures(true)) throw new ChainTxError("signature verification failed");
    const signers = new Set(tx.signatures.filter((s) => s.signature).map((s) => s.publicKey.toBase58()));
    const snapshot = new Map([...this.#accounts].map(([k, v]) => [k, { ...v, data: Buffer.from(v.data) }]));
    this.#events = [];
    const names: string[] = [];
    try {
      for (const ix of tx.instructions) names.push(this.#execute(ix, signers));
    } catch (err) {
      this.#accounts = snapshot;
      if (err instanceof Refusal) throw new ChainTxError("the program refused the transaction", errorCode(err.name_));
      throw new ChainTxError((err as Error).message);
    }
    const slot = this.slot;
    this.slot += 1;
    const signature = randomBytes(64).toString("hex");
    // The program ids too, as getSignaturesForAddress(program) lists every transaction that ran it.
    const accounts = [...new Set(tx.instructions.flatMap((ix) => [...ix.keys.map((k) => k.pubkey.toBase58()), ix.programId.toBase58()]))];
    this.history.push({ signature, instructions: names, signers: [...signers], accounts, slot, events: this.#events.slice(), ts: this.clock });
    return signature;
  }

  #execute(ix: TransactionInstruction, signers: Set<string>): string {
    if (ix.programId.equals(SystemProgram.programId)) {
      const kind = SystemInstruction.decodeInstructionType(ix);
      if (kind !== "Transfer") throw new Fault(`the fake runs only system transfers, not ${kind}`);
      const t = SystemInstruction.decodeTransfer(ix);
      if (!signers.has(t.fromPubkey.toBase58())) throw new Fault("a transfer needs its sender's signature");
      this.#move(t.fromPubkey, t.toPubkey, t.lamports);
      return "system_transfer";
    }
    if (ix.programId.toBase58() === "ComputeBudget111111111111111111111111111111") return "compute_budget";
    if (ix.programId.equals(ASSOCIATED_TOKEN_PROGRAM_ID)) {
      // CreateIdempotent (1) or Create (0): payer, account, owner, mint, system, token program.
      const [payer, ata, owner, mint] = ix.keys.map((k) => k.pubkey);
      if (!signers.has(payer.toBase58())) throw new Fault("the token account's payer must sign");
      if (!ata.equals(associatedTokenAddress(owner, mint))) throw new Fault("not the owner's associated token account");
      if (this.#accounts.has(ata.toBase58())) {
        if (ix.data[0] === 0) throw new Fault("the associated token account already exists");
        return "create_token_account";
      }
      this.#debit(payer, TOKEN_ACCOUNT_RENT);
      this.#accounts.set(ata.toBase58(), { lamports: TOKEN_ACCOUNT_RENT, owner: TOKEN_PROGRAM_ID, data: tokenData(mint, owner, 0n) });
      return "create_token_account";
    }
    if (!ix.programId.equals(this.programId)) throw new Fault(`unknown program ${ix.programId.toBase58()}`);
    const decoded = decodeInstruction(ix.data, this.features);
    if (!decoded) throw new Fault("unknown instruction");
    const { def, args } = decoded;
    const keys = this.#accountsOf(def, ix, signers);
    if (ix.keys.length > def.accounts.length && !(["record_descent", "begin_descent", "abandon_descent"].includes(def.name) && this.features.coreAsset && (def.name === "record_descent" || this.features.m3))) throw new Fault(`${def.name}: ${ix.keys.length - def.accounts.length} accounts too many`);
    const handler = HANDLERS[def.name];
    if (!handler) throw new Fault(`the fake does not run ${def.name}`);
    this.#remaining = ix.keys.slice(def.accounts.length).map((meta) => meta.pubkey);
    handler.call(this, keys, args, signers);
    return def.name;
  }

  /** Names an instruction's accounts and checks the signer and writable flags the program declares. */
  #accountsOf(def: InstructionDef, ix: TransactionInstruction, signers: Set<string>): Record<string, PublicKey | undefined> {
    // Remaining accounts may follow (the item assets of record_descent in the core-asset build).
    if (ix.keys.length < def.accounts.length) throw new Fault(`${def.name}: ${def.accounts.length} accounts expected, got ${ix.keys.length}`);
    const out: Record<string, PublicKey | undefined> = {};
    def.accounts.forEach((a, i) => {
      const meta = ix.keys[i];
      if (a.optional && meta.pubkey.equals(this.programId)) {
        out[a.name] = undefined;
        return;
      }
      if (a.signer && !signers.has(meta.pubkey.toBase58())) throw new Fault(`${def.name}: ${a.name} must sign (Anchor 3010)`);
      if (a.writable && !meta.isWritable) throw new Fault(`${def.name}: ${a.name} must be writable (Anchor 2000)`);
      out[a.name] = meta.pubkey;
    });
    return out;
  }

  // ------------------------------------------------------------ account helpers for the handlers

  #get(name: AccountName, address: PublicKey | undefined): Decoded {
    if (!address) throw new Fault(`${name}: missing account`);
    const a = this.#accounts.get(address.toBase58());
    if (!a || !a.owner.equals(this.programId)) throw new Fault(`${name} ${address.toBase58()} does not exist (Anchor 3012)`);
    return this.#decode(name, a.data);
  }

  #decode(name: AccountName, data: Buffer): Decoded {
    const value = decodeAccount(name, data);
    if (name === "Character" && data.length === CHARACTER_V2_SIZE) {
      Object.assign(value, {
        curse_stacks: data[443], deletions: data[576], tithe_year: data.readUInt16LE(577),
        tithe_flags: data[579], tithe_deferrals: data[580], carried: data[581], carried_hash: Buffer.from(data.subarray(582, 598)),
      });
    }
    return value;
  }

  #exists(address: PublicKey): boolean {
    const a = this.#accounts.get(address.toBase58());
    return !!a && a.owner.equals(this.programId);
  }

  #put(address: PublicKey, name: AccountName, value: Decoded, grow = false): void {
    const a = this.#accounts.get(address.toBase58());
    // P4: a new account of a versioned type is version 1; a rewrite keeps the length and version it had.
    if (VERSIONED.has(name) && !a) value = { ...value, version: 1 };
    else if (VERSIONED.has(name) && value.version === undefined) value = { ...value, version: Number(this.#decode(name, a!.data).version ?? 0) };
    let data = encodeAccount(name, value, this.features);
    if (name === "Character" && this.features.m3 && !a) data = Buffer.concat([data, Buffer.alloc(CHARACTER_V2_SIZE - data.length)]);
    if (name === "Character" && a?.data.length === CHARACTER_V2_SIZE) {
      data = Buffer.concat([data, a.data.subarray(data.length)]);
      if (value.curse_stacks !== undefined) data[443] = value.curse_stacks;
      if (value.deletions !== undefined) data[576] = value.deletions;
      if (value.tithe_year !== undefined) data.writeUInt16LE(value.tithe_year, 577);
      if (value.tithe_flags !== undefined) data[579] = value.tithe_flags;
      if (value.tithe_deferrals !== undefined) data[580] = value.tithe_deferrals;
      if (value.carried !== undefined) data[581] = value.carried;
      if (value.carried_hash !== undefined) Buffer.from(value.carried_hash).copy(data, 582, 0, 16);
    }
    if (VERSIONED.has(name) && a && a.data.length < data.length && !grow) data = data.subarray(0, a.data.length);
    if (a) {
      a.data = data;
      a.owner = this.programId;
    } else {
      this.#accounts.set(address.toBase58(), { lamports: rent(data.length), owner: this.programId, data });
    }
  }

  /** `init`: the account must not exist; the payer pays its rent. */
  #create(address: PublicKey, name: AccountName, value: Decoded, payer: PublicKey): void {
    if (this.#exists(address)) throw new Fault(`${name} ${address.toBase58()} already in use (system 0)`);
    if (VERSIONED.has(name)) value = { ...value, version: 1 };   // P4: the instruction that creates it writes 1
    let data = encodeAccount(name, value, this.features);
    if (name === "Character" && this.features.m3) {
      data = Buffer.concat([data, Buffer.alloc(CHARACTER_V2_SIZE - data.length)]);
      data[440] = 2;
    }
    const cost = rent(data.length);
    this.#debit(payer, cost);
    const previous = this.#accounts.get(address.toBase58())?.lamports ?? 0n;
    this.#accounts.set(address.toBase58(), { lamports: previous + cost, owner: this.programId, data });
  }

  #debit(address: PublicKey, lamports: bigint): void {
    const a = this.#accounts.get(address.toBase58());
    if (!a || a.lamports < lamports) throw new Fault(`${address.toBase58()} cannot pay ${lamports} lamports`);
    a.lamports -= lamports;
  }

  #credit(address: PublicKey, lamports: bigint): void {
    const a = this.#accounts.get(address.toBase58());
    if (a) a.lamports += lamports;
    else this.#accounts.set(address.toBase58(), { lamports, owner: SystemProgram.programId, data: Buffer.alloc(0) });
  }

  #move(from: PublicKey, to: PublicKey, lamports: bigint): void {
    this.#debit(from, lamports);
    this.#credit(to, lamports);
  }

  #authorityOf(signer: PublicKey | undefined): void {
    const config = this.#get("Config", configAddress(this.programId));
    require_(!!signer && (config.authority as PublicKey).equals(signer), "Unauthorized");
  }

  #seeds(actual: PublicKey | undefined, expected: PublicKey, what: string): void {
    if (!actual || !actual.equals(expected)) throw new Fault(`${what}: seeds constraint (Anchor 2006)`);
  }

  #emit(name: string, fields: Decoded): void {
    const discriminator = sha256(`event:${name}`).subarray(0, 8);
    const declared = (this.features.walletRail ? RAIL_EVENTS[name] : undefined) ?? (this.features.bloodlines ? BLOOD_EVENTS[name] : undefined) ?? HEIR_EVENTS[name];
    this.#events.push(Buffer.concat([discriminator, encodeFields(declared, fields)]).toString("base64"));
  }

  // ------------------------------------------------------------ the deal

  /** The Character Creation deal, by the TypeScript port the program's test vectors check (deal.ts). */
  #deal(seed: Buffer): { race: number; stats: Buffer; attuned: number; warded: number; zone: number } {
    this.#tables ??= loadTables();
    // C10 M4: a dealV2 build deals v2 (P5); the reveal's DEAL_V2_SLOT gate is the program's, every fake reveal is past it.
    const numbers = dealNumbers(this.features.dealV2 ? dealCharacterV2(seed, this.#tables) : dealCharacter(seed, this.#tables), this.#tables);
    const stats = Buffer.alloc(48);
    numbers.stats.forEach((points, i) => (stats[i] = points));
    return { race: numbers.race, stats, attuned: numbers.attuned, warded: numbers.warded, zone: numbers.zone };
  }

  /** The reveal rule of C10 over the fake SlotHashes (every slot from slot − 512 to slot − 1 listed). */
  #revealWindow(commitSlot: bigint): "early" | "expired" | number {
    const target = Number(commitSlot) + REVEAL_DELAY_SLOTS;
    const newest = this.slot - 1;
    const oldest = Math.max(0, this.slot - SLOT_HASHES_HELD);
    if (newest < target) return "early";
    if (oldest > target) return "expired";
    return target;
  }

  /** The band checks 3 and 4 of the entry check (C6). */
  #bandCheck(character: Decoded, band: number): void {
    const b = band - 1;
    require_(BAND_ENTRY_LEVEL[b] <= character.level, "BelowBand");
    require_(character.level <= BAND_LEVEL_CAP[b], "AboveBand");
    for (const slot of character.essences as Decoded[]) if (slot.id !== 0) require_(slot.rated >= BAND_BEST_GRADE[b], "EssenceAboveBand");
  }

  #playable(character: Decoded): void {
    require_(character.state !== 3, "InDescent");
    require_(character.state === 2, "NotAlive");
  }

  // ------------------------------------------------------------ handlers

  h_initialize(k: Keys, args: Decoded): void {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#create(k.config!, "Config", { authority: args.authority, bump: 255, max_class: MIN_MAX_CLASS, treasury: args.treasury ?? PublicKey.default, last_pool_id: 0n }, k.payer!);
  }

  h_set_max_class(k: Keys, args: Decoded): void {
    this.#authorityOf(k.authority);
    require_(args.max_class >= MIN_MAX_CLASS && args.max_class <= MAX_CLASS, "InvalidChoice");
    const config = this.#get("Config", configAddress(this.programId));
    // P4: on the version-bytes build set_max_class reallocs an older Config by one byte and writes 1.
    if (this.features.versionBytes) this.#put(configAddress(this.programId), "Config", { ...config, max_class: args.max_class, version: 1 }, true);
    else this.#put(configAddress(this.programId), "Config", { ...config, max_class: args.max_class });
  }

  h_roll_character(k: Keys): void {
    const owner = k.owner!;
    this.#get("Config", k.config);
    this.#seeds(k.wallet_record, walletRecordAddress(this.programId, owner), "wallet_record");
    const exists = this.#exists(k.wallet_record!);
    const record = exists ? this.#get("WalletRecord", k.wallet_record) : { ...zeroAccount("WalletRecord"), wallet: owner, bump: 255, version: 1 };
    require_((record.living as PublicKey).equals(PublicKey.default), "HasLivingCharacter");
    const asset = assetAddress(this.programId, owner, record.characters);
    this.#seeds(k.asset, asset, "asset");
    this.#seeds(k.character, characterAddress(this.programId, asset), "character");
    if (!!k.parent !== !!k.lineage) throw new Fault("parent and lineage must be supplied together");
    if (k.parent && k.lineage) {
      const parent = this.#get("Character", k.parent);
      this.#seeds(k.parent, characterAddress(this.programId, parent.asset), "parent");
      this.#seeds(k.lineage, lineageAddress(this.programId, parent.asset), "lineage");
      require_(parent.state === 4, "NotDead");
      const named = new PublicKey(parent.reserved);
      require_((named.equals(PublicKey.default) ? parent.owner : named).equals(owner), "NotHeir");
      const [, bump] = PublicKey.findProgramAddressSync([Buffer.from("lineage"), parent.asset.toBuffer()], this.programId);
      this.#create(k.lineage, "Lineage", { version: 1, parent: parent.asset, child: asset, bump }, owner);
    }
    // C20: a waiting Last Gift is written into slot 0; the gift must be this wallet's next roll's, unclaimed.
    let giver = PublicKey.default;
    const base = zeroAccount("Character");
    const essences = (base.essences as Decoded[]).map((e) => ({ ...e }));
    if (k.gift) {
      const gift = this.#get("Gift", k.gift);
      this.#seeds(k.gift, giftAddress(this.programId, gift.giver), "gift");
      require_((gift.wallet as PublicKey).equals(owner) && gift.next_index === record.characters, "NotGiftee");
      require_((gift.child as PublicKey).equals(PublicKey.default), "GiftClaimed");
      const e = gift.essence as Buffer;
      essences[0] = { id: e.readUInt16LE(0), grade: e[2], rated: e[3], colour: e[4] };
      giver = gift.giver;
      this.#put(k.gift, "Gift", { ...gift, child: asset });
    }
    this.#create(k.character!, "Character", {
      ...base,
      asset, owner, index: record.characters, state: 0, level: 1,
      commit_slot: BigInt(this.slot), rolled_ts: BigInt(this.clock), bump: 255,
      ...(k.gift ? { essences } : {}),
    }, owner);
    record.living = asset;
    record.characters += 1;
    if (exists) this.#put(k.wallet_record!, "WalletRecord", record);
    else this.#create(k.wallet_record!, "WalletRecord", record, owner);
    if (this.features.m3) {
      const parent = k.parent ? this.#get("Character", k.parent).asset : PublicKey.default;
      this.#emit("CharacterRolled", { asset, owner, index: record.characters - 1, commit_slot: BigInt(this.slot), parent, gift: giver });
    }
  }

  // ------------------------------------------------------------ bloodlines (C20)

  /** The character a bloodline instruction names: alive and not in a descent (NotAlive, InDescent). */
  #livingFor(k: Keys): Decoded {
    const c = this.#get("Character", k.character);
    this.#seeds(k.character, characterAddress(this.programId, c.asset), "character");
    this.#seeds(k.bloodline, bloodlineAddress(this.programId, c.asset), "bloodline");
    require_(c.state !== 3, "InDescent");
    require_(c.state === 2, "NotAlive");
    return c;
  }

  #raceId(c: Decoded): string {
    return this.#cat.races.get(c.race)?.id ?? "";
  }

  h_open_bloodline(k: Keys): void {
    const c = this.#get("Character", k.character);
    require_((c.owner as PublicKey).equals(k.owner!), "NotOwner");
    this.#livingFor(k);
    const race = this.#raceId(c);
    const v2 = !!this.features.dealV2;            // every fake reveal is past DEAL_V2_SLOT
    const blood = race === "beastfolk" ? dealtBlood(c.creation_seed as Buffer, v2) : { clan: 0, called: false };
    const bump = PublicKey.findProgramAddressSync([Buffer.from("bloodline"), (c.asset as PublicKey).toBuffer()], this.programId)[1];
    this.#create(k.bloodline!, "Bloodline", {
      version: 1, asset: c.asset, race: c.race, deal: v2 ? 2 : 1, clan: blood.clan, called: blood.called ? 1 : 0, marks: 0, branch: 0,
      raw_ticks: 0, pact: 0, beast: 0, beast_bells: 0, heart: v2 && race === "dragonkin" ? 1 : 0, words: 0, words_learned: 0,
      heart_silent_until: 0, skysteel_year: 0, bump, reserved: Buffer.alloc(65),
    }, k.owner!);
    this.#emit("BloodlineOpened", { asset: c.asset, race: c.race, deal: v2 ? 2 : 1, clan: blood.clan, called: blood.called });
  }

  h_set_heart(k: Keys, args: Decoded): void {
    const c = this.#get("Character", k.character);
    require_((c.owner as PublicKey).equals(k.owner!), "NotOwner");
    require_(this.#raceId(c) === "dragonkin", "WrongRace");
    this.#livingFor(k);
    const b = this.#get("Bloodline", k.bloodline);
    require_(Number(b.deal) === 2, "NoHeart");
    require_(args.set >= 1 && args.set <= 3, "InvalidChoice");
    this.#put(k.bloodline!, "Bloodline", { ...b, heart: args.set });
    this.#emit("HeartSet", { asset: c.asset, set: args.set });
  }

  h_record_lord_first(k: Keys, args: Decoded): void {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#authorityOf(k.authority);
    const lord = Number(args.lord);
    const characters = args.characters as PublicKey[];
    require_(lord >= 1 && lord <= 255 && characters.length >= 1 && characters.length <= 5, "InvalidLord");
    this.#seeds(k.lord_first, lordFirstAddress(this.programId, lord), "lord_first");
    require_(!this.#exists(k.lord_first!), "LordAlreadyFirst");
    const padded = [...characters, ...Array.from({ length: 5 - characters.length }, () => PublicKey.default)];
    const bump = PublicKey.findProgramAddressSync([Buffer.from("lord"), Buffer.from([lord])], this.programId)[1];
    this.#create(k.lord_first!, "LordFirst", { version: 1, lord, bell_id: args.bell_id, input_hash: args.input_hash, count: characters.length, characters: padded, ts: BigInt(this.clock), bump }, k.authority!);
    this.#emit("LordFirstKill", { lord, bell_id: args.bell_id, input_hash: args.input_hash, characters });
  }

  h_last_gift(k: Keys, args: Decoded): void {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#authorityOf(k.authority);
    const c = this.#get("Character", k.character);
    this.#seeds(k.character, characterAddress(this.programId, c.asset), "character");
    require_((c.owner as PublicKey).equals(k.owner!), "NotOwner");
    require_(c.state !== 3, "InDescent");
    require_(c.state === 2, "NotAlive");
    require_(this.#raceId(c) === "barbarian", "WrongRace");
    require_(c.level >= GIFT_LEVEL, "LevelTooLow");
    require_((c.tithe_year ?? 0) >= 1 && ((c.tithe_flags ?? 0) & 1) === 0, "TitheUnpaid");
    const slot = Number(args.slot);
    const held = (c.essences as { id: number; grade: number; rated: number; colour: number }[])[slot];
    require_(!!held && held.id !== 0, "SlotEmpty");
    require_(held.id < LORD_ESSENCE_MIN, "LordEssence");
    this.#seeds(k.wallet_record, walletRecordAddress(this.programId, c.owner), "wallet_record");
    this.#seeds(k.gift, giftAddress(this.programId, c.asset), "gift");
    const wallet = this.#get("WalletRecord", k.wallet_record);
    const essence = Buffer.alloc(5);
    essence.writeUInt16LE(held.id, 0);
    essence[2] = held.grade;
    essence[3] = held.rated;
    essence[4] = held.colour;
    const bump = PublicKey.findProgramAddressSync([Buffer.from("gift"), (c.asset as PublicKey).toBuffer()], this.programId)[1];
    this.#create(k.gift!, "Gift", { version: 1, giver: c.asset, wallet: c.owner, next_index: wallet.characters, essence, child: PublicKey.default, bump }, k.owner!);
    const inputHash = Buffer.alloc(32);
    Object.assign(c, { state: 4, died_slot: BigInt(this.slot), death_input_hash: inputHash, death_tick: 0, death_cause: CAUSE_LAST_GIFT });
    wallet.living = PublicKey.default;
    wallet.deaths += 1;
    this.#put(k.wallet_record!, "WalletRecord", wallet);
    this.#put(k.character!, "Character", c);
    this.#emit("LastGiftMade", { asset: c.asset, slot, id: held.id, colour: held.colour });
    this.#emit("CharacterDied", { asset: c.asset, slot: BigInt(this.slot), input_hash: inputHash, tick: 0, cause: CAUSE_LAST_GIFT, level: c.level });
  }

  h_write_bloodline(k: Keys, args: Decoded): void {
    this.#authorityOf(k.authority);
    this.#seeds(k.config, configAddress(this.programId), "config");
    const c = this.#livingFor(k);
    const b = this.#get("Bloodline", k.bloodline);
    const race = this.#raceId(c);
    const op = Number(args.op);
    const arg = Number(args.arg);
    let value = 0;
    if (op === OP.mark) {
      require_(race === "barbarian", "WrongRace");
      require_(b.marks < MARK_STAGES, "StageMax");
      require_(b.raw_ticks === 0, "RawMark");
      const stage = b.marks + 1;
      require_(stage === BRANCH_STAGE ? arg >= 1 && arg <= 3 : arg === 0, "InvalidChoice");
      Object.assign(b, { marks: stage, raw_ticks: RAW_MARK_TICKS[stage - 1], ...(stage === BRANCH_STAGE ? { branch: arg } : {}) });
      value = stage;
    } else if (op === OP.pact) {
      require_(race === "beastfolk", "WrongRace");
      require_(b.called === 1, "NotCalled");
      require_(b.pact === 0, "PactTaken");
      require_(c.level >= PACT_LEVEL, "LevelTooLow");
      Object.assign(b, { pact: dealtBlood(c.creation_seed as Buffer, true).pact, beast: 1, beast_bells: c.bells_entered });
      value = b.pact;
    } else if (op === OP.feed) {
      require_(race === "beastfolk", "WrongRace");
      require_(b.pact > 0, "NoPact");
      require_(b.beast < BEAST_STAGES, "StageMax");
      require_(c.bells_entered >= b.beast_bells + BEAST_STAGE_BELLS, "TooSoonToGrow");
      Object.assign(b, { beast: b.beast + 1, beast_bells: c.bells_entered });
      value = b.beast;
    } else if (op === OP.word) {
      require_(race === "dragonkin", "WrongRace");
      require_(arg >= 1 && arg <= 4, "InvalidChoice");
      const known = Array.from({ length: b.words_learned }, (_, i) => ((b.words >> (2 * i)) & 3) + 1);
      require_(!known.includes(arg), "WordKnown");
      require_(b.words_learned < 4, "StageMax");
      require_(c.level >= WORD_LEVELS[b.words_learned], "LevelTooLow");
      Object.assign(b, { words: b.words | ((arg - 1) << (2 * b.words_learned)), words_learned: b.words_learned + 1 });
      value = b.words_learned;
    } else {
      require_(false, "InvalidChoice");
    }
    this.#put(k.bloodline!, "Bloodline", b);
    this.#emit("BloodlineWritten", { asset: c.asset, op, arg, value });
  }

  h_name_heir(k: Keys, args: Decoded): void {
    const c = this.#get("Character", k.character);
    require_(c.owner.equals(k.owner), "NotOwner");
    require_(c.state !== 3, "InDescent");
    require_(c.state === 2, "NotAlive");
    c.reserved = args.heir.equals(c.owner) ? Buffer.alloc(32) : args.heir.toBuffer();
    this.#put(k.character!, "Character", c);
    this.#emit("HeirNamed", { asset: c.asset, heir: args.heir });
  }

  h_delete_essence(k: Keys, args: Decoded): void {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#authorityOf(k.authority);
    const c = this.#get("Character", k.character);
    this.#playable(c);
    const essence = c.essences[args.slot] as Decoded | undefined;
    require_(!!essence && essence.id !== 0, "SlotEmpty");
    require_(c.deletions < 255, "MathOverflow");
    const id = essence!.id;
    c.essences[args.slot] = { id: 0, grade: 0, rated: 0, colour: 0 };
    c.deletions += 1;
    this.#put(k.character!, "Character", c);
    this.#emit("EssenceDeleted", { asset: c.asset, slot: args.slot, id, deletions: c.deletions });
  }

  h_cure_curses(k: Keys, args: Decoded): void {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#authorityOf(k.authority);
    const c = this.#get("Character", k.character);
    this.#playable(c);
    require_(args.stacks >= 1 && args.stacks <= c.curse_stacks, "InvalidCurses");
    const remainder = c.curse_stacks - args.stacks;
    c.curse_stacks = remainder < 15 ? 0 : remainder;
    this.#put(k.character!, "Character", c);
    this.#emit("CursesCured", { asset: c.asset, stacks: args.stacks, left: c.curse_stacks });
  }

  h_record_tithe(k: Keys, args: Decoded): void {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#authorityOf(k.authority);
    const c = this.#get("Character", k.character);
    require_(c.state === 2 || c.state === 3, "NotAlive");
    require_(args.year === c.tithe_year + 1, "TitheOutOfOrder");
    require_(c.bells_entered >= 12 * args.year, "TitheNotDue");
    // TITHE_DEFERRALS by race number (races.json numbers from 1: Human 1 … Beastfolk 4, Elf 5).
    const deferrals = [0, 0, 0, 2, 3, 0];
    if (args.deferred) require_((deferrals[c.race - 1] ?? 0) > c.tithe_deferrals, "NoDeferral");
    c.tithe_year = args.year;
    c.tithe_flags = (c.tithe_flags & ~1) | (args.deferred ? 1 : 0);
    if (args.deferred) c.tithe_deferrals += 1;
    this.#put(k.character!, "Character", c);
    this.#emit("TitheRecorded", { asset: c.asset, year: args.year, amount: args.amount, deferred: args.deferred });
  }

  h_condemn_character(k: Keys, args: Decoded): void {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#authorityOf(k.authority);
    const c = this.#get("Character", k.character);
    this.#playable(c);
    require_(args.cause === 1 || args.cause === 2, "InvalidCause");
    if (args.cause === 1) require_(c.bells_entered >= 12 * (c.tithe_year + 1) + 2, "TitheNotOverdue");
    else require_(!!k.owner && c.owner.equals(k.owner), "NotOwner");
    this.#seeds(k.wallet_record, walletRecordAddress(this.programId, c.owner), "wallet_record");
    const wallet = this.#get("WalletRecord", k.wallet_record);
    require_(wallet.deaths < 0xffffffff, "MathOverflow");
    const inputHash = Buffer.alloc(32);
    const cause = args.cause === 1 ? 65281 : 65282;
    Object.assign(c, { state: 4, died_slot: BigInt(this.slot), death_input_hash: inputHash, death_tick: 0, death_cause: cause });
    wallet.living = PublicKey.default;
    wallet.deaths += 1;
    this.#put(k.wallet_record!, "WalletRecord", wallet);
    this.#put(k.character!, "Character", c);
    this.#emit("CharacterDied", { asset: c.asset, slot: BigInt(this.slot), input_hash: inputHash, tick: 0, cause, level: c.level });
  }

  h_reveal_character(k: Keys): void {
    const c = this.#get("Character", k.character);
    require_(c.state === 0, "NotRolled");
    const window = this.#revealWindow(c.commit_slot);
    require_(window !== "early", "RevealTooEarly");
    require_(window !== "expired", "RevealExpired");
    const hashSlot = window as number;
    const seed = creationSeed((c.asset as PublicKey).toBuffer(), this.slotHash(hashSlot));
    const deal = this.#deal(seed);
    Object.assign(c, { state: 1, race: deal.race, stats: deal.stats, attuned: deal.attuned, warded: deal.warded, zone: deal.zone, hash_slot: BigInt(hashSlot), creation_seed: seed });
    this.#put(k.character!, "Character", c);
  }

  h_recommit_character(k: Keys): void {
    this.#authorityOf(k.authority);
    const c = this.#get("Character", k.character);
    require_(c.state === 0, "NotRolled");
    require_(this.#revealWindow(c.commit_slot) === "expired", "NotExpired");
    c.commit_slot = BigInt(this.slot);
    c.recommits += 1;
    this.#put(k.character!, "Character", c);
  }

  h_choose_class(k: Keys, args: Decoded): void {
    const c = this.#get("Character", k.character);
    require_((c.owner as PublicKey).equals(k.owner!), "NotOwner");
    require_(c.state === 1, "NotDealt");
    let maxClass = MAX_CLASS;
    if (this.features.classGate || this.features.coreAsset) {
      this.#seeds(k.config, configAddress(this.programId), "config");
      if (this.features.classGate) maxClass = this.#get("Config", k.config).max_class;
    }
    if (this.features.coreAsset) this.#seeds(k.asset, c.asset, "asset");
    require_(args.class >= 1 && args.class <= maxClass, "ClassNotAvailable");
    const name = args.name as Buffer;
    const end = name.indexOf(0) < 0 ? NAME_BYTES : name.indexOf(0);
    const text = name.subarray(0, end);
    const valid = end >= 1 && name.subarray(end).every((b) => b === 0) && Buffer.from(text.toString("utf8"), "utf8").equals(text) && !/[\u0000-\u001f\u007f]/.test(text.toString("utf8"));
    require_(valid && args.look <= 3, "InvalidChoice");
    Object.assign(c, { state: 2, class: args.class, name, look: args.look });
    this.#put(k.character!, "Character", c);
  }

  h_train(k: Keys, args: Decoded): void {
    const c = this.#get("Character", k.character);
    require_((c.owner as PublicKey).equals(k.owner!), "NotOwner");
    this.#playable(c);
    const race = this.#cat.races.get(c.race);
    const spend = args.spend as Decoded[];
    require_(spend.length > 0 && spend.length <= STAT_COUNT &&
      spend.every(({ stat, points }) => stat < STAT_COUNT && points > 0), "InvalidStat");
    const cost = spend.reduce((total, { stat, points }) => total + points * this.#cat.stats[stat].bp, 0);
    require_(cost <= c.training_unspent, "NotEnoughTraining");
    const stats = Buffer.from(c.stats as Buffer);
    for (const { stat, points } of spend) {
      const value = stats[stat] + points;
      require_(value <= (race?.ceilings[this.#cat.stats[stat].code] ?? 255), "AboveCeiling");
      stats[stat] = value;
    }
    Object.assign(c, { stats, training_unspent: c.training_unspent - cost, training_spent: c.training_spent + cost });
    this.#put(k.character!, "Character", c);
  }

  h_begin_descent(k: Keys, args: Decoded): void {
    this.#authorityOf(k.authority);
    const c = this.#get("Character", k.character);
    this.#playable(c);
    let band: number | undefined;
    if (k.pool || k.party || k.membership) {
      require_(!!(k.pool && k.party && k.membership), "NotPartyCharacter");
      const pool = this.#get("RiftPool", k.pool);
      band = pool.band;
      const party = this.#get("PartyEntry", k.party);
      const membership = this.#get("Membership", k.membership);
      const slot = (party.characters as PublicKey[]).findIndex((a, i) => i < party.member_count && a.equals(c.asset));
      require_(party.pool.equals(k.pool) && slot >= 0 && k.membership!.equals(memberAddress(this.programId, k.pool!, c.owner)) &&
        membership.party.equals(k.party) && membership.character.equals(c.asset) && membership.index === slot, "NotPartyCharacter");
      if (c.descents !== membership.descents_at_entry + membership.recorded_pool_descents) this.#bandCheck(c, pool.band);
    }
    if (this.features.m3 && this.features.coreAsset) {
      this.#itemAccounts(k);
      require_(this.#remaining.length <= 8, "InvalidItem");
      let relics = 0;
      for (const address of this.#remaining) {
        const item = this.#item(address);
        require_(item.owner.equals(c.owner), "NotOwner");
        require_(!item.frozen, "ItemHeld");
        const stored = this.#accounts.get(address.toBase58())!;
        if (band !== undefined && stored.item) {
          if (stored.item.kind === 1) require_(stored.item.tier <= band, "ItemAboveBand");
          if (stored.item.kind === 2) {
            relics++;
            require_(relics <= [1, 2, 2, 3, 3][band - 1] && stored.item.tier >= [4, 4, 3, 2, 1][band - 1], "RelicsAboveBand");
          }
        }
        stored.data[32] = 1;
      }
      c.carried = this.#remaining.length;
      c.carried_hash = this.#remaining.length ? sha256(...this.#remaining.map((a) => a.toBuffer())).subarray(0, 16) : Buffer.alloc(16);
    }
    Object.assign(c, { state: 3, descent_id: args.descent_id, descent_ts: BigInt(this.clock) });
    if (!this.features.m3) c.reserved = (k.membership ?? PublicKey.default).toBuffer();
    this.#put(k.character!, "Character", c);
  }

  h_create_item_collection(k: Keys): void {
    this.#authorityOf(k.authority);
    this.#seeds(k.items, itemsCollectionAddress(this.programId), "items");
    if (this.#accounts.has(k.items!.toBase58())) throw new Fault("collection already exists");
    const lamports = rent(128);
    this.#debit(k.authority!, lamports);
    this.#accounts.set(k.items!.toBase58(), { lamports, owner: new PublicKey(CORE_PROGRAM_ID), data: Buffer.from("collection") });
  }

  /** The Core fields represented by the fake, as in P2. */
  coreAsset(address: PublicKey): { owner: PublicKey; frozen: boolean } | null {
    const account = this.#accounts.get(address.toBase58());
    if (!account || !account.owner.equals(new PublicKey(CORE_PROGRAM_ID)) || account.data.length !== 33) return null;
    return { owner: new PublicKey(account.data.subarray(0, 32)), frozen: account.data[32] !== 0 };
  }

  #itemAccounts(k: Keys): void {
    this.#seeds(k.items, itemsCollectionAddress(this.programId), "items");
    this.#seeds(k.core_program, new PublicKey(CORE_PROGRAM_ID), "core_program");
    const collection = this.#accounts.get(k.items!.toBase58());
    if (!collection || !collection.owner.equals(new PublicKey(CORE_PROGRAM_ID))) throw new Fault("items collection does not exist");
  }

  #item(address: PublicKey): { owner: PublicKey; frozen: boolean } {
    const item = this.coreAsset(address);
    require_(!!item && !!this.#accounts.get(address.toBase58())?.item, "NotAnItem");
    return item!;
  }

  #matchCarried(c: Decoded, addresses: PublicKey[]): void {
    const count = c.carried ?? 0;
    require_(addresses.length === count, "CarriedMismatch");
    if (count) require_(sha256(...addresses.map((a) => a.toBuffer())).subarray(0, 16).equals(c.carried_hash), "CarriedMismatch");
  }

  #burn(address: PublicKey, purse: PublicKey): void {
    const account = this.#accounts.get(address.toBase58())!;
    this.#credit(purse, account.lamports);
    this.#accounts.delete(address.toBase58());
  }

  #recordItems(k: Keys, c: Decoded, r: Decoded): void {
    const entries = r.items as Decoded[];
    const carriedCount = entries.findIndex((entry) => ![3, 4, 5].includes(entry.action));
    const count = carriedCount < 0 ? entries.length : carriedCount;
    require_(entries.length - count <= 8 && (!r.death || entries.length === count), "InvalidItem");
    require_(!entries.slice(count).some((entry) => [3, 4, 5].includes(entry.action)), "CarriedMismatch");
    this.#matchCarried(c, this.#remaining.slice(0, count));
    require_(count === (c.carried ?? 0), "CarriedMismatch");
    this.#seeds(k.purse, purseAddress(this.programId, c.owner), "purse");
    this.#seeds(k.items, itemsCollectionAddress(this.programId), "items");
    this.#seeds(k.core_program, new PublicKey(CORE_PROGRAM_ID), "core_program");
    if (entries.length > 0) {
      const collection = this.#accounts.get(k.items!.toBase58());
      if (!collection || !collection.owner.equals(new PublicKey(CORE_PROGRAM_ID))) throw new Fault("items collection does not exist");
    }
    let cursor = 0;
    for (let place = 0; place < entries.length; place++) {
      const entry = entries[place];
      if ([3, 4, 5].includes(entry.action)) {
        const address = this.#remaining[cursor++];
        const account = this.#accounts.get(address.toBase58())!;
        this.#item(address);
        if (entry.action === 3) account.data[32] = 0;
        if (entry.action === 4) configAddress(this.programId).toBuffer().copy(account.data, 0);
        if (entry.action === 5) this.#burn(address, k.purse!);
        continue;
      }
      require_([1, 2, 6].includes(entry.action), "InvalidItem");
      const item = entry.item;
      const valid = item.kind === 1 ? item.number >= 1 && item.number <= 4095 && item.pattern >= 1 && item.pattern <= 15 && item.tier >= 2 && item.tier <= 5
        : item.kind === 2 ? item.number >= 1 && item.number <= 9999 && item.pattern === 0 && item.tier === String(item.number).length
        : item.kind === 3 || item.kind === 5 ? item.number >= 1 && item.number <= 255 && item.pattern === 0 && item.tier === 0
        : item.kind === 4 ? item.number >= 1 && item.pattern >= 1 && item.pattern <= 13 && item.tier === 0
        : item.kind === 6 ? item.number >= 1 && item.number <= 10 && item.pattern === 0 && item.tier === 0 : false;
      const bytes = Buffer.from(entry.name, "utf8");
      const validName = bytes.length >= 1 && bytes.length <= 32 && !/[\u0000-\u001f\u007f-\u009f]/u.test(entry.name);
      require_(valid && (entry.action === 2 ? entry.name === "" : validName), "InvalidItem");
      require_(entry.action === 6 || (entry.descents === 0 && entry.place === 0), "InvalidItem");
      let finder = c;
      const account = this.#remaining[cursor++];
      if (entry.action === 6 && account && !account.equals(itemAddress(this.programId, c.asset, entry.descents, entry.place))) {
        const finderKey = this.#remaining[cursor++];
        finder = this.#get("Character", finderKey);
        require_(!!finderKey && finderKey.equals(characterAddress(this.programId, finder.asset)), "InvalidItem");
      }
      const descent = entry.action === 6 ? entry.descents : c.descents + 1;
      const originPlace = entry.action === 6 ? entry.place : place;
      require_(!!account && account.equals(itemAddress(this.programId, finder.asset, descent, originPlace)), "InvalidItem");
      if (entry.action === 6) {
        require_(finder.descents >= descent && descent > 0, "NotRecorded");
        require_(finder.owner.equals(c.owner), "NotOwner");
        require_(!this.#accounts.has(account!.toBase58()), "AlreadyMinted");
      }
      const purse = this.#accounts.get(k.purse!.toBase58())?.lamports ?? 0n;
      const needed = rent(640) + 1_500_000n + rent(0);
      const fields = { item: account!, character: finder.asset, descent, place: originPlace, number: item.number, owner: c.owner, kind: item.kind, pattern: item.pattern, tier: item.tier };
      if (entry.action === 2 || purse < needed) {
        if (entry.action !== 6) this.#emit("ItemOwed", { ...fields, needed, purse });
      } else {
        require_(!this.#accounts.has(account!.toBase58()), "AlreadyMinted");
        const assetRent = rent(577);
        this.#debit(k.purse!, assetRent + 1_500_000n);
        this.#accounts.set(account!.toBase58(), { lamports: assetRent, owner: new PublicKey(CORE_PROGRAM_ID), data: Buffer.concat([c.owner.toBuffer(), Buffer.from([0])]), item: { kind: item.kind, tier: item.tier } });
        this.#emit("ItemMinted", fields);
      }
    }
    require_(cursor === this.#remaining.length, count ? "CarriedMismatch" : "InvalidItem");
    c.carried = 0;
    c.carried_hash = Buffer.alloc(16);
  }

  h_record_descent(k: Keys, args: Decoded): void {
    this.#authorityOf(k.authority);
    const c = this.#get("Character", k.character);
    const r = args.record as Decoded;
    require_(c.state === 3, "NotInDescent");
    require_(c.descent_id === r.descent_id, "WrongDescent");
    if (!this.features.m3) require_(new PublicKey(c.reserved).equals(k.membership ?? PublicKey.default), "NotPartyCharacter");
    const membership = k.membership ? this.#get("Membership", k.membership) : undefined;
    if (membership) require_(membership.character.equals(c.asset), "NotPartyCharacter");
    this.#seeds(k.wallet_record, walletRecordAddress(this.programId, c.owner), "wallet_record");
    const xp = c.xp + r.xp_gained;
    require_(xp <= 0xffffffff, "MathOverflow");
    const level = levelForXp(xp);
    require_(level === r.level, "LevelMismatch");
    const kills = Buffer.from(c.first_kills as Buffer);
    for (const n of r.first_kills as number[]) {
      require_(n >= 1 && n <= 511 && !(kills[n >> 3] & (1 << (n & 7))), "AlreadyKilled");
      kills[n >> 3] |= 1 << (n & 7);
    }
    const essences = (c.essences as Decoded[]).map((e) => ({ ...e }));
    for (const e of r.essences as Decoded[]) {
      require_(e.slot < ESSENCE_SLOTS && e.slot < level, "InvalidEssence");
      require_(essences[e.slot].id === 0, "SlotTaken");
      require_(e.id > 0 && e.grade >= 1 && e.grade <= 9 && e.rated >= 1 && e.rated <= e.grade && e.colour >= 1 && e.colour <= 13, "InvalidEssence");
      essences[e.slot] = { id: e.id, grade: e.grade, rated: e.rated, colour: e.colour };
    }
    // The fake mints no item asset: the core-asset build's items are not run here (records send none yet).
    if (this.features.coreAsset) require_(!!k.owner && k.owner.equals(c.owner), "NotOwner");
    if (this.features.m3 && this.features.coreAsset) this.#recordItems(k, c, r);
    else require_((r.items as unknown[]).length === 0, "ItemsNotEnabled");
    if (membership) {
      require_(membership.recorded_pool_descents < 0xffff, "MathOverflow");
      membership.recorded_pool_descents += 1;
      this.#put(k.membership!, "Membership", membership);
    }
    Object.assign(c, {
      xp, level, training_unspent: c.training_unspent + TRAINING_BP_PER_LEVEL * (level - c.level),
      first_kills: kills, essences, bells_entered: c.bells_entered + r.bells, descents: c.descents + 1,
      deepest_floor: Math.max(c.deepest_floor, r.floor), descent_id: 0n, state: 2,
    });
    if (!this.features.m3) c.reserved = Buffer.alloc(32);
    if (r.death) {
      const wallet = this.#get("WalletRecord", k.wallet_record);
      Object.assign(c, { state: 4, died_slot: BigInt(this.slot), death_input_hash: r.input_hash, death_tick: r.death.tick, death_cause: r.death.cause });
      wallet.living = PublicKey.default;
      wallet.deaths += 1;
      this.#put(k.wallet_record!, "WalletRecord", wallet);
    }
    this.#put(k.character!, "Character", c);
  }

  h_abandon_descent(k: Keys): void {
    const c = this.#get("Character", k.character);
    require_(c.state === 3, "NotInDescent");
    const config = this.#get("Config", k.config);
    const byAuthority = (config.authority as PublicKey).equals(k.signer!);
    require_(byAuthority || BigInt(this.clock) >= c.descent_ts + BigInt(ABANDON_SECONDS), "TooEarlyToAbandon");
    if (this.features.m3 && this.features.coreAsset) {
      this.#itemAccounts(k);
      this.#matchCarried(c, this.#remaining);
      for (const address of this.#remaining) {
        this.#item(address);
        this.#accounts.get(address.toBase58())!.data[32] = 0;
      }
      c.carried = 0;
      c.carried_hash = Buffer.alloc(16);
    }
    Object.assign(c, { state: 2, descent_id: 0n });
    if (!this.features.m3) c.reserved = Buffer.alloc(32);
    this.#put(k.character!, "Character", c);
  }

  // ------------------------------------------------------------ the wallet rail (P7)

  /** Test helper: gives `owner` USDC base units in its associated account, creating it. */
  mintUsdc(owner: PublicKey, amount: bigint): void {
    const ata = associatedTokenAddress(owner, this.usdcMint);
    const a = this.#accounts.get(ata.toBase58());
    const before = a ? a.data.readBigUInt64LE(64) : 0n;
    this.#accounts.set(ata.toBase58(), { lamports: TOKEN_ACCOUNT_RENT, owner: TOKEN_PROGRAM_ID, data: tokenData(this.usdcMint, owner, before + amount) });
  }

  /** An owner's USDC base units, or null without an associated account. */
  usdcBalance(owner: PublicKey): bigint | null {
    const a = this.#accounts.get(associatedTokenAddress(owner, this.usdcMint).toBase58());
    return a ? a.data.readBigUInt64LE(64) : null;
  }

  #tokenAccount(address: PublicKey | undefined, owner: PublicKey, mint: PublicKey): Buffer {
    require_(!!address && address.equals(associatedTokenAddress(owner, mint)), "WrongMint");
    const a = this.#accounts.get(address!.toBase58());
    if (!a || !a.owner.equals(TOKEN_PROGRAM_ID)) throw new Fault(`token account ${address!.toBase58()} does not exist (AccountNotInitialized)`);
    return a.data;
  }

  h_buy_item(k: Keys): void {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#itemAccounts(k);
    this.#seeds(k.listing, listingAddress(this.programId, k.asset!), "listing");
    const listing = this.#get("Listing", k.listing);
    this.#seeds(k.asset, listing.asset, "listing asset");
    this.#seeds(k.seller, listing.seller, "listing seller");
    this.#item(k.asset!);
    const rail = Number(listing.rail ?? 0);
    require_(rail === RAIL.sol || rail === RAIL.usdc, "WrongRail");
    const config = this.#get("Config", k.config);
    require_(!!k.treasury && (config.treasury as PublicKey).equals(k.treasury), "WrongTreasury");
    const price = listing.price as bigint;
    const fee = walletFee(price);
    if (rail === RAIL.sol) {
      this.#move(k.buyer!, k.seller!, price - fee);
      this.#move(k.buyer!, k.treasury!, fee);
    } else {
      require_(!!k.usdc_mint && k.usdc_mint.equals(this.usdcMint), "WrongMint");
      require_(!!k.token_program && k.token_program.equals(TOKEN_PROGRAM_ID), "WrongMint");
      const from = this.#tokenAccount(k.buyer_token, k.buyer!, this.usdcMint);
      const toSeller = this.#tokenAccount(k.seller_token, k.seller!, this.usdcMint);
      const toTreasury = this.#tokenAccount(k.treasury_token, k.treasury!, this.usdcMint);
      const held = from.readBigUInt64LE(64);
      if (held < price) throw new Fault(`the buyer holds ${held} USDC units, not ${price} (insufficient funds)`);
      from.writeBigUInt64LE(held - price, 64);
      toSeller.writeBigUInt64LE(toSeller.readBigUInt64LE(64) + price - fee, 64);
      toTreasury.writeBigUInt64LE(toTreasury.readBigUInt64LE(64) + fee, 64);
    }
    const data = this.#accounts.get(k.asset!.toBase58())!.data;
    k.buyer!.toBuffer().copy(data, 0);
    data[32] = 0;
    this.#closeListing(k);
    this.#emit("ItemBought", { asset: k.asset!, seller: listing.seller, buyer: k.buyer!, rail, price, fee, listing_id: listing.listing_id });
  }

  h_close_bell(k: Keys): void {
    this.#authorityOf(k.authority);
    this.#seeds(k.config, configAddress(this.programId), "config");
    const bell = this.#get("Bell", k.bell);
    this.#seeds(k.bell, bellAddress(this.programId, bell.bell_id), "bell");
    require_(bell.revealed_ts !== 0n, "BellNotRevealed");
    require_(Number(bell.bell_id) + BELL_REAP_BELLS <= Math.floor(this.clock / BELL_SECONDS), "BellTooRecent");
    const account = this.#accounts.get(k.bell!.toBase58())!;
    this.#credit(k.authority!, account.lamports);
    this.#accounts.delete(k.bell!.toBase58());
    this.#emit("BellClosed", { bell_id: bell.bell_id, seed: bell.seed });
  }

  h_list_item(k: Keys, args: Decoded): void {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#authorityOf(k.authority);
    this.#itemAccounts(k);
    const character = this.#get("Character", k.character);
    this.#seeds(k.character, characterAddress(this.programId, character.asset), "character");
    require_((character.owner as PublicKey).equals(k.owner!), "NotOwner");
    this.#playable(character);
    const item = this.#item(k.asset!);
    require_(item.owner.equals(k.owner!), "NotOwner");
    require_(!item.frozen, "ItemHeld");
    this.#seeds(k.listing, listingAddress(this.programId, k.asset!), "listing");
    // P7: the rail; SOL at least MIN_PRICE_LAMPORTS, USDC a whole number of cents and at least one.
    const rail = this.features.walletRail ? Number(args.rail) : RAIL.shards;
    require_(rail === RAIL.shards || rail === RAIL.sol || rail === RAIL.usdc, "WrongRail");
    const price = args.price as bigint;
    if (rail === RAIL.sol) require_(price >= MIN_PRICE_LAMPORTS, "PriceTooLow");
    if (rail === RAIL.usdc) require_(price >= USDC_CENT && price % USDC_CENT === 0n, "PriceTooLow");
    const bump = PublicKey.findProgramAddressSync([Buffer.from("listing"), k.asset!.toBuffer()], this.programId)[1];
    this.#create(k.listing!, "Listing", {
      version: 1, asset: k.asset!, seller: k.owner!, character: character.asset,
      price: args.price, listing_id: args.listing_id, listed_ts: BigInt(this.clock), bump, rail,
    }, k.owner!);
    this.#accounts.get(k.asset!.toBase58())!.data[32] = 1;
    this.#emit("ItemListed", { asset: k.asset!, seller: k.owner!, character: character.asset, price: args.price, listing_id: args.listing_id, rail });
  }

  #marketListing(k: Keys): Decoded {
    this.#seeds(k.config, configAddress(this.programId), "config");
    this.#itemAccounts(k);
    this.#seeds(k.listing, listingAddress(this.programId, k.asset!), "listing");
    const listing = this.#get("Listing", k.listing);
    this.#seeds(k.asset, listing.asset, "listing asset");
    this.#seeds(k.seller, listing.seller, "listing seller");
    this.#item(k.asset!);
    return listing;
  }

  #closeListing(k: Keys): void {
    const account = this.#accounts.get(k.listing!.toBase58())!;
    this.#credit(k.seller!, account.lamports);
    this.#accounts.delete(k.listing!.toBase58());
  }

  h_settle_sale(k: Keys): void {
    this.#authorityOf(k.authority);
    const listing = this.#marketListing(k);
    require_(Number(listing.rail ?? 0) === RAIL.shards, "WrongRail");   // P7: a SOL or USDC listing sells only by buy_item
    const data = this.#accounts.get(k.asset!.toBase58())!.data;
    k.buyer!.toBuffer().copy(data, 0);
    data[32] = 0;
    this.#closeListing(k);
    this.#emit("ItemSold", { asset: k.asset!, seller: listing.seller, buyer: k.buyer!, price: listing.price, listing_id: listing.listing_id });
  }

  h_delist(k: Keys): void {
    const listing = this.#marketListing(k);
    const config = this.#get("Config", k.config);
    require_(k.signer!.equals(listing.seller) || k.signer!.equals(config.authority), "Unauthorized");
    this.#accounts.get(k.asset!.toBase58())!.data[32] = 0;
    this.#closeListing(k);
    this.#emit("ItemDelisted", { asset: k.asset!, by: k.signer! });
  }

  h_release_item(k: Keys): void {
    this.#authorityOf(k.authority);
    this.#itemAccounts(k);
    const item = this.#item(k.asset!);
    require_(item.owner.equals(configAddress(this.programId)), "NotInCustody");
    const data = this.#accounts.get(k.asset!.toBase58())!.data;
    k.to!.toBuffer().copy(data, 0);
    data[32] = 0;
    this.#emit("ItemReleased", { asset: k.asset!, to: k.to! });
  }

  h_burn_item(k: Keys, args: Decoded): void {
    this.#authorityOf(k.authority);
    this.#itemAccounts(k);
    const item = this.#item(k.asset!);
    require_([1, 2, 3].includes(args.why), "InvalidItem");
    if (args.why === 2) {
      require_(item.owner.equals(configAddress(this.programId)), "NotInCustody");
    } else {
      require_(!!k.owner && item.owner.equals(k.owner), "NotOwner");
      require_(!item.frozen, "ItemHeld");
      this.#seeds(k.purse, purseAddress(this.programId, k.owner!), "purse");
    }
    this.#burn(k.asset!, k.purse!);
    this.#emit("ItemBurnt", { asset: k.asset!, why: args.why });
  }

  // ------------------------------------------------------------ the Bell (C6 M2, T-067)

  h_commit_bell(k: Keys, args: Decoded): void {
    this.#authorityOf(k.authority);
    this.#seeds(k.bell, bellAddress(this.programId, args.bell_id), "bell");
    // As in the program, `init` comes first: a second commit fails on the account, not the clock.
    this.#create(k.bell!, "Bell", {
      version: 1, bell_id: args.bell_id, commitment: args.commitment, seed: Buffer.alloc(32), committed_ts: BigInt(this.clock), revealed_ts: 0n, bump: 255,
    }, k.authority!);
    require_(BigInt(this.clock) < BigInt(args.bell_id) * BigInt(BELL_SECONDS), "BellStarted");
  }

  h_reveal_bell(k: Keys, args: Decoded): void {
    const bell = this.#get("Bell", k.bell);
    this.#seeds(k.bell, bellAddress(this.programId, bell.bell_id), "bell");
    require_(BigInt(this.clock) >= BigInt(bell.bell_id) * BigInt(BELL_SECONDS) + BigInt(BELL_REVEAL_SECONDS), "TooEarlyToReveal");
    require_(bell.revealed_ts === 0n, "AlreadyRevealed");
    require_(sha256(args.seed as Buffer).equals(bell.commitment as Buffer), "BellSeedMismatch");
    this.#put(k.bell!, "Bell", { ...bell, seed: args.seed, revealed_ts: BigInt(this.clock) });
  }

  h_create_pool(k: Keys, args: Decoded): void {
    this.#authorityOf(k.authority);
    const p = args.params as Decoded;
    const valid = p.class === CLASS_OPEN && p.band >= 1 && p.band <= 5 && p.party_size >= 1 && p.party_size <= MAX_PARTY_SIZE &&
      p.entry_lamports >= MIN_ENTRY_LAMPORTS && p.rake_bps <= MAX_RAKE_BPS && p.min_parties >= MIN_PARTIES && !(p.seed_commitment as Buffer).equals(Buffer.alloc(32));
    require_(valid, "InvalidPool");
    require_(p.closes_ts > BigInt(this.clock), "CloseInPast");
    this.#seeds(k.pool, poolAddress(this.programId, args.pool_id), "pool");
    if (this.features.treasury) {
      // CR-006: a pool carries the simulation version that judges it, and ids only rise.
      require_(p.sim_version > 0, "InvalidPool");
      const config = this.#get("Config", k.config);
      require_(args.pool_id > config.last_pool_id, "PoolIdUsed");
      this.#put(k.config!, "Config", { ...config, last_pool_id: args.pool_id });
    }
    this.#create(k.pool!, "RiftPool", { ...zeroAccount("RiftPool"), ...p, pool_id: args.pool_id, bump: 255 }, k.authority!);
  }

  #seat(k: Keys, partyId: bigint, isNew: boolean): void {
    this.#authorityOf(k.authority);
    const pool = this.#get("RiftPool", k.pool);
    require_(!pool.closed, "PoolClosed");
    require_(BigInt(this.clock) < pool.closes_ts, "EntriesClosed");
    const member = k.member!;
    const c = this.#get("Character", k.character);
    require_((c.owner as PublicKey).equals(member), "NotOwner");
    this.#playable(c);
    this.#bandCheck(c, pool.band);
    let party: Decoded;
    if (isNew) {
      this.#seeds(k.party, partyAddress(this.programId, k.pool!, partyId), "party");
      party = { ...zeroAccount("PartyEntry"), pool: k.pool!, party_id: partyId, bump: 255 };
    } else {
      party = this.#get("PartyEntry", k.party);
    }
    require_(party.member_count < pool.party_size, "PartyFull");
    const index = party.member_count;
    party.members[index] = member;
    party.characters[index] = c.asset;
    party.member_count += 1;
    pool.total_lamports += pool.entry_lamports;
    if (party.member_count === pool.party_size) pool.full_parties += 1;
    if (isNew) pool.parties += 1;
    this.#seeds(k.membership, memberAddress(this.programId, k.pool!, member), "membership");
    if (isNew) this.#create(k.party!, "PartyEntry", party, member);
    else this.#put(k.party!, "PartyEntry", party);
    this.#create(k.membership!, "Membership", {
      party: k.party!, index, bump: 255, character: c.asset, descents_at_entry: c.descents, recorded_pool_descents: 0,
    }, member);
    this.#put(k.pool!, "RiftPool", pool);
    this.#move(member, k.pool!, pool.entry_lamports);
  }

  h_enter_party(k: Keys, args: Decoded): void {
    this.#seat(k, args.party_id, true);
  }

  h_join_party(k: Keys): void {
    this.#seat(k, 0n, false);
  }

  h_post_clear(k: Keys, args: Decoded): void {
    this.#authorityOf(k.authority);
    const pool = this.#get("RiftPool", k.pool);
    const party = this.#get("PartyEntry", k.party);
    const clear = args.clear as Decoded;
    require_(!pool.closed, "PoolClosed");
    require_(BigInt(this.clock) < pool.closes_ts + CLEAR_WINDOW_SECONDS && pool.paid_lamports === 0n, "ClearsClosed");
    require_(party.member_count === pool.party_size, "PartyNotFull");
    require_(party.clears < MAX_ATTEMPTS, "TooManyClears");
    require_(clear.ticks > 0 && clear.attempt >= 1 && clear.attempt <= MAX_ATTEMPTS, "InvalidClear");
    pool.clears_posted += 1;
    const seq = pool.clears_posted;
    party.clears += 1;
    const better = (t: number, d: number, bt: number, bd: number) => t < bt || (t === bt && d < bd);
    if (party.clears === 1 || better(clear.ticks, clear.deaths, party.best_ticks, party.best_deaths)) {
      Object.assign(party, { best_ticks: clear.ticks, best_deaths: clear.deaths, best_attempt: clear.attempt, best_seq: seq, best_input_hash: clear.input_hash, best_state_hash: clear.state_hash, best_descent_id: clear.descent_id });
    }
    if (seq === 1 || better(clear.ticks, clear.deaths, pool.best_ticks, pool.best_deaths)) {
      Object.assign(pool, { best_party: k.party!, best_ticks: clear.ticks, best_deaths: clear.deaths });
    }
    this.#put(k.pool!, "RiftPool", pool);
    this.#put(k.party!, "PartyEntry", party);
  }

  #isRefund(pool: Decoded): boolean {
    return pool.full_parties < pool.min_parties || pool.clears_posted === 0 || !!pool.way_out;
  }

  #fullStakes(pool: Decoded): bigint {
    return BigInt(pool.full_parties) * BigInt(pool.party_size) * pool.entry_lamports;
  }

  #rake(pool: Decoded): bigint {
    return this.#isRefund(pool) ? 0n : (this.#fullStakes(pool) * BigInt(pool.rake_bps)) / 10_000n;
  }

  h_pay_out(k: Keys, args: Decoded): void {
    const signer = k.signer ?? k.authority;
    const config = this.#get("Config", configAddress(this.programId));
    const byAuthority = !!signer && (config.authority as PublicKey).equals(signer);
    const pool = this.#get("RiftPool", k.pool);
    const party = this.#get("PartyEntry", k.party);
    const amount = args.amount as bigint;
    require_(!pool.closed, "PoolClosed");
    require_(BigInt(this.clock) >= pool.closes_ts, "PoolStillOpen");
    if (!byAuthority) {
      // The way out (CR-006): anyone, a week after the close, while no prize has been paid, the exact stake.
      require_(this.features.treasury && BigInt(this.clock) >= pool.closes_ts + BigInt(WAY_OUT_SECONDS), "Unauthorized");
      require_(pool.paid_lamports === pool.refunded_lamports, "NotARefund");
      require_(amount === pool.entry_lamports, "WrongAmount");
      pool.way_out = true;
    }
    const slot = (party.members as PublicKey[]).slice(0, party.member_count).findIndex((m) => m.equals(k.member!));
    require_(slot >= 0, "WrongMember");
    require_(!party.paid[slot], "AlreadyPaid");
    require_(amount > 0n, "InvalidAmount");
    const full = party.member_count === pool.party_size;
    const refund = this.#isRefund(pool) || !full;
    if (refund) require_(amount === pool.entry_lamports, "WrongAmount");
    else {
      require_(party.clears > 0, "InvalidClear");
      const n = BigInt(party.member_count);
      const fits = (party.paid as boolean[]).every((paid, other) => {
        if (other === slot || other >= party.member_count || !paid) return true;
        const theirs = party.payouts[other] as bigint;
        if (slot === 0) return amount >= theirs && amount - theirs < n;
        if (other === 0) return theirs >= amount && theirs - amount < n;
        return amount === theirs;
      });
      require_(fits, "UnevenSplit");
    }
    require_(pool.paid_lamports + amount <= pool.total_lamports, "Overpaid");
    const firstOfParty = (party.paid as boolean[]).every((p) => !p);
    pool.paid_lamports += amount;
    if (refund) pool.refunded_lamports += amount;
    party.paid[slot] = true;
    party.payouts[slot] = amount;
    const complete = (party.paid as boolean[]).slice(0, party.member_count).every((p) => p);
    if (firstOfParty) pool.parties_in_payment += 1;
    if (complete) pool.parties_in_payment -= 1;
    if (complete && !refund) {
      const prize = (party.payouts as bigint[]).reduce((a, b) => a + b, 0n);
      const stake = BigInt(pool.party_size) * pool.entry_lamports;
      require_(prize * 2n >= stake * 3n, "BelowFloor");
      require_(pool.prize_parties < Math.max(1, Math.floor((pool.full_parties + 2) / 5)), "TooManyPaid");
      if (pool.prize_parties === 0) {
        require_((pool.best_party as PublicKey).equals(k.party!), "NotBestParty");
        pool.top_payout = prize;
      } else require_(prize <= pool.top_payout, "AboveFirstPrize");
      pool.prize_parties += 1;
    }
    this.#put(k.pool!, "RiftPool", pool);
    this.#put(k.party!, "PartyEntry", party);
    this.#move(k.pool!, k.member!, amount);
  }

  h_close_pool(k: Keys, args: Decoded): void {
    this.#authorityOf(k.authority);
    const config = this.#get("Config", configAddress(this.programId));
    // CR-006: an account constraint, so Anchor checks it before the handler runs.
    if (this.features.treasury) require_(!!k.treasury && (config.treasury as PublicKey).equals(k.treasury), "WrongTreasury");
    const pool = this.#get("RiftPool", k.pool);
    require_(!pool.closed, "PoolClosed");
    require_(BigInt(this.clock) >= pool.closes_ts, "PoolStillOpen");
    require_(pool.parties_in_payment === 0, "NotSettled");
    require_(sha256(args.seed as Buffer).equals(pool.seed_commitment), "SeedMismatch");
    const derived = this.#isRefund(pool);
    require_(args.refund || !derived, "RefundRequired");
    require_(derived || !args.refund, "NotARefund");
    if (!derived) require_(pool.refunded_lamports === pool.total_lamports - this.#fullStakes(pool), "NotSettled");
    const rake = this.#rake(pool);
    require_(pool.paid_lamports + rake === pool.total_lamports, "PayoutMismatch");
    Object.assign(pool, { closed: true, seed: args.seed, results_hash: args.results_hash });
    if (!this.features.treasury) {
      this.#put(k.pool!, "RiftPool", pool);
      if (rake > 0n) this.#move(k.pool!, k.authority!, rake);
      return;
    }
    // CR-006: the rake goes to the treasury; a refunded pool's account is closed, its rent to the authority.
    if (rake > 0n) this.#move(k.pool!, k.treasury!, rake);
    if (derived) {
      const left = this.#accounts.get(k.pool!.toBase58())!.lamports;
      this.#accounts.delete(k.pool!.toBase58());
      this.#credit(k.authority!, left);
    } else {
      this.#put(k.pool!, "RiftPool", pool);
    }
  }
}

type Keys = Record<string, PublicKey | undefined>;
type Handler = (this: FakeChain, keys: Keys, args: Decoded, signers: Set<string>) => void;

/** P7's token accounts in the fake: the SPL layout's first 72 bytes (mint, owner, amount). */
const TOKEN_ACCOUNT_RENT = 2_039_280n;
function tokenData(mint: PublicKey, owner: PublicKey, amount: bigint): Buffer {
  const data = Buffer.alloc(72);
  mint.toBuffer().copy(data, 0);
  owner.toBuffer().copy(data, 32);
  data.writeBigUInt64LE(amount, 64);
  return data;
}

/** P4: the account types that carry a version byte. */
const VERSIONED: ReadonlySet<string> = new Set(["Config", "WalletRecord", "RiftPool", "PartyEntry", "Membership"]);

const HANDLERS: Record<string, Handler> = Object.fromEntries(
  Object.getOwnPropertyNames(FakeChain.prototype)
    .filter((name) => name.startsWith("h_"))
    .map((name) => [name.slice(2), (FakeChain.prototype as unknown as Record<string, Handler>)[name]]),
);
