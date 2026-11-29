// The character side of the chain hooks (contracts C5, C6, C9, C10, C11): reading characters,
// the transactions a wallet signs for its roll, class and training, the reveal crank, the check
// a room makes before it seats a character, and the descent calls around a run.
//
// Everything reaches the chain through a ChainAdapter, so the same code runs against a cluster
// and against the fake chain of the tests.

import { createHash } from "node:crypto";
import { PublicKey, Transaction, type TransactionInstruction } from "@solana/web3.js";
import type { Sheet } from "../net/sheets.ts";
import { activeRegistry, loadoutOf } from "../city/city.ts";
import { cityHooks } from "../city/hooks.ts";
import { itemRef, registryKind } from "../city/items.ts";
import type { Registry } from "../city/registry.ts";
import { ChainTxError, isProgramError, type ChainAdapter } from "./adapter.ts";
import { catalogue, type Catalogue } from "./catalogue.ts";
import { bloodOf } from "./bloodline.ts";
import {
  abandonDescentIx,
  beginDescentIx,
  burnItemIx,
  chooseClassIx,
  condemnCharacterIx,
  cureCursesIx,
  deleteEssenceIx,
  openBloodlineIx,
  setHeartIx,
  writeBloodlineIx,
  lastGiftIx,
  recordLordFirstIx,
  nameHeirIx,
  postClearIx,
  recommitCharacterIx,
  recordDescentIx,
  recordTitheIx,
  releaseItemIx,
  revealCharacterIx,
  rollCharacterIx,
  setMaxClassIx,
  trainIx,
} from "./instructions.ts";
import {
  BAND_BEST_GRADE,
  BAND_ENTRY_LEVEL,
  BAND_LEVEL_CAP,
  CHARACTER_SIZE,
  CHARACTER_V2_SIZE,
  CHARACTER_STATE_OFFSET,
  MAX_CLASS,
  MIN_MAX_CLASS,
  NAME_BYTES,
  REVEAL_COMPUTE_UNITS,
  STATE,
  accountDiscriminator,
  assetAddress,
  characterAddress,
  configAddress,
  decodeAccount,
  descentIdOf,
  featuresOfConfig,
  memberAddress,
  lineageAddress,
  itemAddress,
  purseAddress,
  parseKey,
  poolAddress,
  walletRecordAddress,
  type Decoded,
  type ProgramFeatures,
  bloodlineAddress,
  GIFT_SIZE,
  COLOURS,
  lordFirstAddress,
} from "./layout.ts";
import { buildDescentRecord, buildM3Items, type M3ItemPlan, type DelverResult } from "./records.ts";
import { characterView, decodeCharacter, decodeWalletRecord, nameOf, sheetOf, stateName, type CharacterAccount } from "./sheet.ts";

/** A refusal with its HTTP status; the net lane reads `status` (ChainError has the same shape). */
export class ChainRefusal extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

/** The largest transaction the cluster takes, in bytes. */
export const PACKET_BYTES = 1232;

// The mint supported by CR-009. T-095 extends the programme to the other asset kinds.
const RIMESEAL_RING = { id: "rimeseal_ring", number: 9311 };

/** What the relay asks for before `start` (net's DescentLock). */
export interface DescentLock {
  runId: string;
  rift: number;
  poolId?: string;
  practice?: boolean;
  characters: string[];
}

/** What the verifier hands over for a verified or rejected run (net's VerifiedRun). */
export interface RunForChain {
  runId: string;
  room?: string;
  ranks: boolean;
  practice: boolean;
  poolId?: string;
  rift: number;
  players: { slot: number; character: string; wallet: string; name?: string }[];
  sheets?: Sheet[];
  outcome: string;
  ticks: number;
  clearTick: number;
  deaths: number;
  inputHash: string;
  stateHash: string;
  delvers?: unknown[];
  items?: unknown[];
  actions?: Record<string, unknown[]>;
}

/** What the verifier hands over for a void run (net's VoidRun). */
export interface VoidRunForChain {
  runId: string;
  practice: boolean;
  poolId?: string;
  rift?: number;
  players: { slot: number; character: string; wallet?: string }[];
  reason?: string;
}

export interface CharacterServiceOptions {
  catalogue?: Catalogue;
  registry?: Registry;
  /**
   * The build of the program on the cluster. Default: read from its Config (the class gate and the
   * treasury are appended fields), with the core-asset build when NOONFALL_CORE_ASSET=1 (a build
   * flag the Config does not show); the fake chain says which build it runs.
   */
  features?: ProgramFeatures;
  /** How long a reveal call keeps trying while the slot is not yet there. 0 tries once. */
  revealWaitMs?: number;
  /** Logs what a record left out and what the sweep did. */
  log?: (message: string) => void;
}

const sleep = (ms: number) => new Promise((done) => setTimeout(done, ms));

type RevealAttempt =
  | { kind: "revealed"; tx: string }
  | { kind: "recommitted" | "waiting" | "alreadyRevealed" };

function key(text: unknown, what: string): PublicKey {
  const parsed = parseKey(text);
  if (!parsed) throw new ChainRefusal(400, `${what} is not a base58 address`);
  return parsed;
}

/** A refusal for what the program said, or a 503 for a cluster that could not be reached. */
function refusalOf(err: unknown, what: string): ChainRefusal {
  if (err instanceof ChainRefusal) return err;
  if (err instanceof ChainTxError && err.errorName) return new ChainRefusal(409, `${what}: the program refused it (${err.errorName})`);
  return new ChainRefusal(503, `${what}: the chain could not be reached (${(err as Error).message})`);
}

export class CharacterService {
  readonly adapter: ChainAdapter;
  readonly cat: Catalogue;
  #revealWaitMs: number;
  #registry?: Registry;
  #log: (message: string) => void;
  #reveals = new Map<string, Promise<{ state: string; tx: string | null }>>();
  #revealAttempts = new Map<string, Promise<RevealAttempt>>();
  #sweeping = false;
  #crank?: ReturnType<typeof setInterval>;
  #features?: ProgramFeatures;
  #templeKeys = new Map<string, { payload: string; result: Promise<string> }>();
  #templePending = new Map<string, Promise<unknown>>();
  #titheSignatures = new Map<string, string>();

  constructor(adapter: ChainAdapter, options: CharacterServiceOptions = {}) {
    this.adapter = adapter;
    this.#features = options.features ?? (adapter as { features?: ProgramFeatures }).features;
    this.cat = options.catalogue ?? catalogue();
    this.#registry = options.registry;
    this.#revealWaitMs = options.revealWaitMs ?? 6_000;
    this.#log = options.log ?? ((message) => console.log(`chain: ${message}`));
  }

  get programId(): PublicKey {
    return this.adapter.programId;
  }

  async releaseItem(assetText: string, walletText: string): Promise<string> {
    await this.#requireItems();
    const asset = key(assetText, "the item");
    const wallet = key(walletText, "the wallet");
    return this.adapter.send([releaseItemIx(this.programId, this.adapter.authority, asset, wallet)]);
  }

  async burnItem(assetText: string, walletText: string): Promise<string> {
    await this.#requireItems();
    const asset = key(assetText, "the item");
    const wallet = key(walletText, "the wallet");
    return this.adapter.send([burnItemIx(this.programId, this.adapter.authority, asset, purseAddress(this.programId, wallet), 2)]);
  }

  async ownerBurnTx(ownerText: string, assetText: string, why: "salvage" | "assay"): Promise<string> {
    await this.#requireItems();
    const owner = key(ownerText, "the owner");
    const asset = key(assetText, "the item");
    if (why !== "salvage" && why !== "assay") throw new ChainRefusal(400, "unknown burn reason");
    const ix = burnItemIx(this.programId, this.adapter.authority, asset, purseAddress(this.programId, owner), why === "salvage" ? 1 : 3, owner);
    const tx = new Transaction({ feePayer: owner, recentBlockhash: await this.adapter.recentBlockhash() }).add(ix);
    this.adapter.cosign(tx);
    return tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64");
  }

  async #requireItems(): Promise<void> {
    const features = await this.features();
    if (!features.m3 || !features.coreAsset) throw new ChainRefusal(409, "this build has no M3 item instructions");
  }

  #carriedFor(runId: string, account: CharacterAccount, sheet?: Sheet): string[] {
    const registry = this.#registry ?? activeRegistry();
    const snapshot = registry?.carried(runId, account.asset.toBase58());
    const items = Array.isArray(sheet?.items) ? sheet.items as { asset?: string }[] : [];
    const addresses = snapshot ?? items.flatMap((item) => item.asset ? [item.asset] : []);
    if (addresses.length !== (account.carried ?? 0)) {
      throw new ChainRefusal(503, `the carried items for ${account.asset.toBase58()} are unavailable`);
    }
    if (addresses.length > 0) {
      const digest = createHash("sha256");
      for (const address of addresses) digest.update(key(address, "a carried item").toBuffer());
      if (!account.carried_hash?.equals(digest.digest().subarray(0, 16))) {
        throw new ChainRefusal(503, `the carried items for ${account.asset.toBase58()} do not match the lock`);
      }
    }
    return addresses;
  }

  // ------------------------------------------------------------ the program's build and Config

  /** The program's Config, decoded (fields a build lacks read as zero), or a 503 refusal. */
  async config(): Promise<Decoded> {
    const data = await this.adapter.getAccount(configAddress(this.programId)).catch((err) => {
      throw refusalOf(err, "reading the program's Config");
    });
    if (!data) throw new ChainRefusal(503, "the program has no Config: it was never initialized");
    this.#features ??= {
      ...featuresOfConfig(data, process.env.NOONFALL_CORE_ASSET === "1"),
      m3: process.env.NOONFALL_M3 === "1",
      walletRail: process.env.NOONFALL_WALLET_RAIL === "1",   // P7, chain T-172
    };
    return decodeAccount("Config", data);
  }

  /** Which build of the program the cluster runs (see ProgramFeatures), read once. */
  async features(): Promise<ProgramFeatures> {
    if (!this.#features) await this.config();
    return this.#features!;
  }

  /** The highest class choose_class takes now: Config.max_class with the class gate (CR-003), every class without it. */
  async maxClass(): Promise<number> {
    if (!(await this.features()).classGate) return MAX_CLASS;
    const n = (await this.config()).max_class as number;
    return n >= MIN_MAX_CLASS && n <= MAX_CLASS ? n : MIN_MAX_CLASS;
  }

  /** `set_max_class` (CR-003, authority only): classes 1 to `n` (3 to 5) may be chosen from now on. */
  async setMaxClass(n: number): Promise<string> {
    if (!Number.isInteger(n) || n < MIN_MAX_CLASS || n > MAX_CLASS) throw new ChainRefusal(400, `the class gate is ${MIN_MAX_CLASS} to ${MAX_CLASS}`);
    if (!(await this.features()).classGate) throw new ChainRefusal(409, "this build of the program has no class gate");
    return this.adapter.send([setMaxClassIx(this.programId, this.adapter.authority, n)]).catch((err) => {
      throw refusalOf(err, "set_max_class");
    });
  }

  // ------------------------------------------------------------ reads

  async account(asset: PublicKey): Promise<CharacterAccount | null> {
    const data = await this.adapter.getAccount(characterAddress(this.programId, asset));
    if (!data || (data.length !== CHARACTER_SIZE && data.length !== CHARACTER_V2_SIZE)) return null;
    const account = decodeCharacter(data);
    return account.asset.equals(asset) ? account : null;
  }

  async accounts(assets: PublicKey[]): Promise<(CharacterAccount | null)[]> {
    const data = await this.adapter.getAccounts(assets.map((a) => characterAddress(this.programId, a)));
    return data.map((d, i) => {
      if (!d || (d.length !== CHARACTER_SIZE && d.length !== CHARACTER_V2_SIZE)) return null;
      const account = decodeCharacter(d);
      return account.asset.equals(assets[i]) ? account : null;
    });
  }

  async mustAccount(asset: PublicKey): Promise<CharacterAccount> {
    const account = await this.account(asset).catch((err) => {
      throw refusalOf(err, "reading the character");
    });
    if (!account) throw new ChainRefusal(404, "no such character");
    return account;
  }

  /** `GET /api/wallets/:wallet`. */
  async walletView(walletText: string): Promise<Decoded> {
    const wallet = key(walletText, "the wallet");
    const data = await this.adapter.getAccount(walletRecordAddress(this.programId, wallet));
    if (!data) return { wallet: wallet.toBase58(), living: null, characters: [], deaths: 0 };
    const record = decodeWalletRecord(data);
    const characters = Array.from({ length: record.characters }, (_, i) => assetAddress(this.programId, wallet, i).toBase58());
    return {
      wallet: wallet.toBase58(),
      living: record.living.equals(PublicKey.default) ? null : record.living.toBase58(),
      characters,
      deaths: record.deaths,
    };
  }

  /** `GET /api/characters/:asset`. */
  async view(assetText: string): Promise<Decoded> {
    const asset = key(assetText, "the asset");
    const account = await this.mustAccount(asset);
    const { m3 } = await this.features();
    const view = characterView(account, this.cat, m3);
    if ((await this.features()).bloodlines) {
      // C5 M4: the view's blood, C9 M4's form plus rawTicks and beastBells.
      const bl = await this.bloodline(asset);
      const blood = this.#bloodOf(account, bl);
      view.blood = blood || bl ? { ...(blood ?? {}), ...(bl ? { rawTicks: Number(bl.raw_ticks), beastBells: Number(bl.beast_bells) } : {}) } : null;
      view.gift = await this.bornGift(asset);
    }
    if (!m3) return view;
    const links = await this.adapter.programAccounts(74, [
      { offset: 0, bytes: accountDiscriminator("Lineage") },
      { offset: 41, bytes: asset.toBuffer() },
    ]);
    if (links.length > 0) view.parent = new PublicKey(links[0].data.subarray(9, 41)).toBase58();
    return view;
  }

  // ------------------------------------------------------------ bloodlines (C20, T-163)

  async #requireBloodlines(): Promise<void> {
    if (!(await this.features()).bloodlines) throw new ChainRefusal(503, "this build of the program has no bloodlines (C20)");
  }

  /** The character's Bloodline account, or null before open_bloodline. */
  async bloodline(asset: PublicKey): Promise<Decoded | null> {
    if (!(await this.features()).bloodlines) return null;
    const data = await this.adapter.getAccount(bloodlineAddress(this.programId, asset));
    return data ? decodeAccount("Bloodline", data) : null;
  }

  /** True when the character was dealt by the deal v2 (C10 M4: hash_slot at or past DEAL_V2_SLOT on a dealV2 build). */
  #dealtV2(account: CharacterAccount): boolean {
    return !!this.#features?.dealV2 && BigInt(account.hash_slot) >= BigInt(process.env.NOONFALL_DEAL_V2_SLOT ?? 0);
  }

  #bloodOf(account: CharacterAccount, bl: Decoded | null, band?: number): Record<string, unknown> | undefined {
    const race = this.cat.races.get(account.race)?.id ?? "";
    return bloodOf(race, bl, { v2: this.#dealtV2(account), creationSeed: account.creation_seed }, band);
  }

  /** A descent's sheet with its blood (C9 M4): the whole mechanic, or at the pool's band for a pool attempt. */
  async #withBlood(sheet: Sheet, account: CharacterAccount, band?: number): Promise<Sheet> {
    if (!(await this.features()).bloodlines) return sheet;
    const blood = this.#bloodOf(account, await this.bloodline(account.asset), band);
    return blood ? { ...sheet, blood } : sheet;
  }

  /** `POST /api/characters/:asset/bloodline`: open_bloodline for the owner to sign; 409 when it exists. */
  async openBloodlineTx(assetText: string, walletText: string): Promise<{ transaction: string }> {
    await this.#requireBloodlines();
    const asset = key(assetText, "the asset");
    const wallet = key(walletText, "the wallet");
    const account = await this.mustAccount(asset);
    if (!account.owner.equals(wallet)) throw new ChainRefusal(403, "this wallet does not own that character");
    if (account.state === STATE.descent) throw new ChainRefusal(409, "this character is in a descent");
    if (account.state !== STATE.alive) throw new ChainRefusal(409, "only a living character opens a bloodline");
    if (await this.bloodline(asset)) throw new ChainRefusal(409, "the bloodline is already open");
    return { transaction: await this.#unsigned(wallet, openBloodlineIx(this.programId, wallet, asset)) };
  }

  /** `POST /api/characters/:asset/heart`: set_heart, after open_bloodline when the account is missing; a v2 Dragonkin only. */
  async heartTransaction(assetText: string, walletText: string, set: unknown): Promise<{ transaction: string }> {
    await this.#requireBloodlines();
    const asset = key(assetText, "the asset");
    const wallet = key(walletText, "the wallet");
    const n = ["body", "mind", "spirit"].indexOf(String(set)) + 1;
    if (n === 0) throw new ChainRefusal(400, "set is body, mind or spirit");
    const account = await this.mustAccount(asset);
    if (!account.owner.equals(wallet)) throw new ChainRefusal(403, "this wallet does not own that character");
    if (this.cat.races.get(account.race)?.id !== "dragonkin" || !this.#dealtV2(account)) throw new ChainRefusal(400, "only a Dragonkin of the deal v2 has a heart set");
    if (account.state === STATE.descent) throw new ChainRefusal(409, "this character is in a descent");
    if (account.state !== STATE.alive) throw new ChainRefusal(409, "only a living character sets its heart");
    const tx = new Transaction({ feePayer: wallet, recentBlockhash: await this.adapter.recentBlockhash() });
    if (!(await this.bloodline(asset))) tx.add(openBloodlineIx(this.programId, wallet, asset));
    tx.add(setHeartIx(this.programId, wallet, asset, n));
    return { transaction: tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64") };
  }

  /** The Gift accounts whose field at `offset` is `key` (wallet at 41, child at 82). */
  async #gifts(offset: number, k: PublicKey): Promise<Decoded[]> {
    if (!(await this.features()).bloodlines) return [];
    const found = await this.adapter.programAccounts(GIFT_SIZE, [{ offset: 0, bytes: accountDiscriminator("Gift") }, { offset, bytes: k.toBuffer() }]);
    return found.map(({ data }) => decodeAccount("Gift", data));
  }

  #giftEssence(g: Decoded): { id: string; colour: string } {
    const e = g.essence as Buffer;
    const number = e.readUInt16LE(0);
    return { id: this.cat.essences.get(number)?.id ?? `#${number}`, colour: COLOURS[e[4]] ?? "empty" };
  }

  /** C5 M4: the unclaimed Gift waiting for the wallet's next roll, or null. */
  async waitingGift(walletText: string): Promise<{ giver: string; id: string; colour: string; index: number } | null> {
    const wallet = key(walletText, "the wallet");
    const data = await this.adapter.getAccount(walletRecordAddress(this.programId, wallet));
    const next = data ? decodeWalletRecord(data).characters : 0;
    const g = (await this.#gifts(41, wallet)).find((x) => (x.child as PublicKey).equals(PublicKey.default) && Number(x.next_index) === next);
    return g ? { giver: (g.giver as PublicKey).toBase58(), ...this.#giftEssence(g), index: Number(g.next_index) } : null;
  }

  /** C5 M4: the Last Gift a character was born holding, or null. */
  async bornGift(asset: PublicKey): Promise<{ giver: string; id: string; colour: string } | null> {
    const g = (await this.#gifts(82, asset))[0];
    return g ? { giver: (g.giver as PublicKey).toBase58(), ...this.#giftEssence(g) } : null;
  }

  /**
   * The Last Gift desk's transaction (C20, C15 M4): last_gift for the owner to sign, the authority's
   * signature added only after its own checks. The desk (T-128) has already taken the typed name
   * and the second confirmation; here an essence that itself arrived by a Last Gift is refused.
   */
  async lastGiftTx(ownerText: string, assetText: string, slot: number): Promise<string> {
    await this.#requireBloodlines();
    if (!Number.isInteger(slot) || slot < 0 || slot > 10) throw new ChainRefusal(400, "slot is 0 to 10");
    const owner = key(ownerText, "the owner");
    const asset = key(assetText, "the asset");
    const account = await this.mustAccount(asset);
    if (!account.owner.equals(owner)) throw new ChainRefusal(403, "this wallet does not own that character");
    if (account.state === STATE.descent) throw new ChainRefusal(409, "this character is in a descent");
    if (account.state !== STATE.alive) throw new ChainRefusal(409, "only a living character gives its Last Gift");
    const born = await this.bornGift(asset);
    const held = account.essences[slot];
    if (born && slot === 0 && held && this.cat.essences.get(held.id)?.id === born.id) {
      throw new ChainRefusal(409, "an essence that arrived by a Last Gift is not given again");
    }
    const tx = new Transaction({ feePayer: owner, recentBlockhash: await this.adapter.recentBlockhash() }).add(lastGiftIx(this.programId, owner, this.adapter.authority, asset, slot));
    this.adapter.cosign(tx);
    return tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64");
  }

  // ------------------------------------------------------------ the world's first lord kills (C6 M4, T-171)

  /** The LordFirst record of a lord number (C5 M4's view), or null. */
  async lordFirst(lord: number): Promise<{ lord: number; bell: number; inputHash: string; characters: string[]; ts: number; tx: string | null } | null> {
    if (!(await this.features()).lords) throw new ChainRefusal(503, "this build of the program has no lord records (C6 M4)");
    const address = lordFirstAddress(this.programId, lord);
    const data = await this.adapter.getAccount(address);
    if (!data) return null;
    const r = decodeAccount("LordFirst", data);
    const first = (await this.adapter.signatures(address, { limit: 1_000 })).filter((s) => !s.failed).at(-1);
    return {
      lord: Number(r.lord), bell: Number(r.bell_id), inputHash: (r.input_hash as Buffer).toString("hex"),
      characters: (r.characters as PublicKey[]).slice(0, Number(r.count)).map((c) => c.toBase58()), ts: Number(r.ts), tx: first?.signature ?? null,
    };
  }

  /** `record_lord_first` once (C5 M4): a retry that meets the account reads as done, with the signature that wrote it. */
  async recordLordFirst(lord: number, bell: number, inputHashHex: string, characters: string[]): Promise<string> {
    if (!(await this.features()).lords) throw new ChainRefusal(503, "this build of the program has no lord records (C6 M4)");
    if (!Number.isInteger(lord) || lord < 1 || lord > 255) throw new ChainRefusal(400, "lord is 1 to 255");
    if (!/^[0-9a-f]{64}$/.test(inputHashHex)) throw new ChainRefusal(400, "the input hash is 32 bytes in hex");
    if (characters.length < 1 || characters.length > 5) throw new ChainRefusal(400, "one to five characters");
    const done = async (): Promise<string | null> => (await this.lordFirst(lord))?.tx ?? null;
    const before = await done();
    if (before) return before;
    try {
      return await this.adapter.send([recordLordFirstIx(this.programId, this.adapter.authority, lord, bell, Buffer.from(inputHashHex, "hex"), characters.map((c) => key(c, "a character")))]);
    } catch (err) {
      if (isProgramError(err, "LordAlreadyFirst")) {
        const after = await done();
        if (after) return after;
      }
      throw refusalOf(err, "record_lord_first");
    }
  }

  /** The race halls' write_bloodline (C20, C15 M4), after the ledger's debit; idempotent by its key. */
  writeBloodline(assetText: string, op: number, arg: number, operationKey: string): Promise<string> {
    if (!Number.isInteger(op) || op < 1 || op > 4 || !Number.isInteger(arg) || arg < 0 || arg > 255) return Promise.reject(new ChainRefusal(400, "op is 1 to 4 and arg a u8"));
    return this.#keyedTempleWrite(assetText, operationKey, JSON.stringify(["blood", assetText, op, arg]), async () => {
      await this.#requireBloodlines();
      const asset = key(assetText, "the asset");
      try {
        return await this.adapter.send([writeBloodlineIx(this.programId, this.adapter.authority, asset, op, arg)]);
      } catch (err) {
        throw refusalOf(err, "write_bloodline");
      }
    });
  }

  // ------------------------------------------------------------ transactions a wallet signs

  async #unsigned(feePayer: PublicKey, ix: TransactionInstruction): Promise<string> {
    const tx = new Transaction({ feePayer, recentBlockhash: await this.adapter.recentBlockhash() }).add(ix);
    return tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64");
  }

  /** `POST /api/characters/roll`: the roll for the wallet to sign, and the asset it will create. */
  async rollTransaction(walletText: unknown): Promise<{ transaction: string; asset: string }> {
    const wallet = key(walletText, "wallet");
    const data = await this.adapter.getAccount(walletRecordAddress(this.programId, wallet));
    const record = data ? decodeWalletRecord(data) : undefined;
    if (record && !record.living.equals(PublicKey.default)) throw new ChainRefusal(409, "this wallet already has a living character");
    const features = await this.features();
    if (!features.m3) {
      const { ix, asset } = rollCharacterIx(this.programId, wallet, record?.characters ?? 0, features);
      return { transaction: await this.#unsigned(wallet, ix), asset: asset.toBase58() };
    }
    const candidates = await this.adapter.programAccounts(undefined, [
      { offset: 0, bytes: accountDiscriminator("Character") },
      { offset: CHARACTER_STATE_OFFSET, bytes: Buffer.from([STATE.dead]) },
    ]);
    const eligible: CharacterAccount[] = [];
    for (const { data } of candidates) {
      if (data.length !== CHARACTER_SIZE && data.length !== CHARACTER_V2_SIZE) continue;
      const dead = decodeCharacter(data);
      const named = new PublicKey(dead.reserved);
      if (!(named.equals(PublicKey.default) ? dead.owner : named).equals(wallet)) continue;
      if (!(await this.adapter.getAccount(lineageAddress(this.programId, dead.asset)))) eligible.push(dead);
    }
    eligible.sort((a, b) => {
      if (a.died_slot !== b.died_slot) return a.died_slot < b.died_slot ? -1 : 1;
      if (a.index !== b.index) return a.index - b.index;
      const left = a.asset.toBase58();
      const right = b.asset.toBase58();
      return left < right ? -1 : left > right ? 1 : 0;
    });
    const parent = eligible[0]?.asset;
    // C20: a waiting wallet's every roll is built with its gift, or the gift is lost for ever.
    const gift = features.bloodlines ? await this.waitingGift(wallet.toBase58()) : null;
    const { ix, asset } = rollCharacterIx(this.programId, wallet, record?.characters ?? 0, features, parent, gift ? new PublicKey(gift.giver) : undefined);
    return { transaction: await this.#unsigned(wallet, ix), asset: asset.toBase58() };
  }

  async nameHeirTransaction(assetText: string, walletText: string, heirText: unknown): Promise<{ transaction: string }> {
    const asset = key(assetText, "the asset");
    const wallet = key(walletText, "the wallet");
    const heir = key(heirText, "heir");
    const account = await this.mustAccount(asset);
    if (!account.owner.equals(wallet)) throw new ChainRefusal(403, "this wallet does not own that character");
    if (!heir.equals(wallet) && process.env.HEIRS_ANY_WALLET !== "1") throw new ChainRefusal(403, "heir_wallet");
    if (account.state === STATE.descent) throw new ChainRefusal(409, "this character is in a descent");
    if (account.state !== STATE.alive) throw new ChainRefusal(409, "only a living character can name an heir");
    await this.#requireM3();             // name_heir is an M3 instruction (C10 M3)
    return { transaction: await this.#unsigned(wallet, nameHeirIx(this.programId, wallet, asset, heir)) };
  }

  /** 503 while the deployed build lacks the instruction, so the city shows "not yet available" (C14). */
  async #requireM3(): Promise<void> {
    if (!(await this.features()).m3) throw new ChainRefusal(503, "this build of the program has no M3 instructions");
  }

  /** Serialise writes to a character so concurrent retries observe the preceding write. */
  #templeWrite(asset: string, run: () => Promise<string>): Promise<string> {
    const before = this.#templePending.get(asset) ?? Promise.resolve();
    const result = before.catch(() => undefined).then(run);
    this.#templePending.set(asset, result);
    void result.finally(() => {
      if (this.#templePending.get(asset) === result) this.#templePending.delete(asset);
    }).catch(() => undefined);
    return result;
  }

  /**
   * A temple write keyed by the city's request key: a retry with the same key gets the same
   * signature. The city's `once` already makes a request run once across restarts (C14), so the
   * key only guards concurrent and in-process retries here.
   */
  #keyedTempleWrite(asset: string, operationKey: string, payload: string, run: () => Promise<string>): Promise<string> {
    if (typeof operationKey !== "string" || !operationKey) return Promise.reject(new ChainRefusal(400, "an idempotency key is required"));
    const existing = this.#templeKeys.get(operationKey);
    if (existing) {
      if (existing.payload !== payload) return Promise.reject(new ChainRefusal(409, "the idempotency key was used for another operation"));
      return existing.result;
    }
    const result = this.#templeWrite(asset, run);
    this.#templeKeys.set(operationKey, { payload, result });
    // A failed write may be retried under the same key.
    result.catch(() => {
      if (this.#templeKeys.get(operationKey)?.result === result) this.#templeKeys.delete(operationKey);
    });
    return result;
  }

  async #lastCharacterSignature(asset: PublicKey): Promise<string> {
    const signatures = await this.adapter.signatures(characterAddress(this.programId, asset), { limit: 1000 });
    const found = signatures.find((entry) => !entry.failed);
    if (!found) throw new ChainRefusal(503, "the character was written but its transaction signature is unavailable");
    return found.signature;
  }

  deleteEssence(assetText: string, slot: number, operationKey: string): Promise<string> {
    if (!Number.isInteger(slot) || slot < 0 || slot > 255) return Promise.reject(new ChainRefusal(400, "slot must be a u8"));
    return this.#keyedTempleWrite(assetText, operationKey, JSON.stringify(["delete", assetText, slot]), async () => {
      await this.#requireM3();
      const asset = key(assetText, "the asset");
      try {
        return await this.adapter.send([deleteEssenceIx(this.programId, this.adapter.authority, asset, slot)]);
      } catch (err) {
        throw refusalOf(err, "delete_essence");
      }
    });
  }

  cureCurses(assetText: string, stacks: number, operationKey: string): Promise<string> {
    if (!Number.isInteger(stacks) || stacks < 1 || stacks > 255) return Promise.reject(new ChainRefusal(400, "stacks must be a positive u8"));
    return this.#keyedTempleWrite(assetText, operationKey, JSON.stringify(["cure", assetText, stacks]), async () => {
      await this.#requireM3();
      const asset = key(assetText, "the asset");
      try {
        return await this.adapter.send([cureCursesIx(this.programId, this.adapter.authority, asset, stacks)]);
      } catch (err) {
        throw refusalOf(err, "cure_curses");
      }
    });
  }

  recordTithe(assetText: string, year: number, amount: number, deferred: boolean): Promise<string> {
    if (!Number.isInteger(year) || year < 1 || year > 65535 || !Number.isInteger(amount) || amount < 0 || amount > 0xffffffff || typeof deferred !== "boolean") {
      return Promise.reject(new ChainRefusal(400, "invalid Tithe year, amount or deferral"));
    }
    return this.#templeWrite(assetText, async () => {
      await this.#requireM3();
      const asset = key(assetText, "the asset");
      const account = await this.mustAccount(asset);
      const receiptKey = `${assetText}:${year}`;
      if ((account.tithe_year ?? 0) >= year) return this.#titheSignatures.get(receiptKey) ?? this.#lastCharacterSignature(asset);
      try {
        const signature = await this.adapter.send([recordTitheIx(this.programId, this.adapter.authority, asset, year, amount, deferred)]);
        this.#titheSignatures.set(receiptKey, signature);
        return signature;
      } catch (err) {
        const after = await this.account(asset).catch(() => null);
        if (after && (after.tithe_year ?? 0) >= year) return this.#lastCharacterSignature(asset);
        throw refusalOf(err, "record_tithe");
      }
    });
  }

  condemn(assetText: string): Promise<string> {
    return this.#templeWrite(assetText, async () => {
      await this.#requireM3();
      const asset = key(assetText, "the asset");
      const account = await this.mustAccount(asset);
      if (account.state === STATE.dead && account.death_cause === 65281) return this.#lastCharacterSignature(asset);
      try {
        return await this.adapter.send([condemnCharacterIx(this.programId, this.adapter.authority, asset, account.owner, 1)]);
      } catch (err) {
        const after = await this.account(asset).catch(() => null);
        if (after?.state === STATE.dead && after.death_cause === 65281) return this.#lastCharacterSignature(asset);
        throw refusalOf(err, "condemn_character");
      }
    });
  }

  async surrenderTransaction(assetText: string, walletText: string, name: unknown): Promise<{ transaction: string }> {
    await this.#requireM3();
    const asset = key(assetText, "the asset");
    const wallet = key(walletText, "the wallet");
    const account = await this.mustAccount(asset);
    if (!account.owner.equals(wallet)) throw new ChainRefusal(403, "this wallet does not own that character");
    if (account.state !== STATE.alive) throw new ChainRefusal(409, "only a living character outside a descent can surrender");
    if (name !== nameOf(account)) throw new ChainRefusal(400, "the name does not match the character's name");
    const ix = condemnCharacterIx(this.programId, this.adapter.authority, asset, wallet, 2, wallet);
    const tx = new Transaction({ feePayer: wallet, recentBlockhash: await this.adapter.recentBlockhash() }).add(ix);
    this.adapter.cosign(tx);
    return { transaction: tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64") };
  }

  /** `POST /api/characters/:asset/class`: `choose_class` for the owner to sign. */
  async classTransaction(assetText: string, body: Decoded): Promise<{ transaction: string }> {
    const asset = key(assetText, "the asset");
    const cls = typeof body.class === "string" ? this.cat.classById.get(body.class) : undefined;
    if (!cls) throw new ChainRefusal(400, "class must be a class id of classes.json");
    if (cls.number < 1 || cls.number > (await this.maxClass())) throw new ChainRefusal(400, `the ${cls.name} is not open yet: the program takes classes 1 to ${await this.maxClass()}`);
    const name = encodeName(body.name);
    const look = body.look;
    if (typeof look !== "number" || !Number.isInteger(look) || look < 0 || look > 3) throw new ChainRefusal(400, "look must be 0 to 3");
    const account = await this.mustAccount(asset);
    if (account.state !== STATE.dealt) throw new ChainRefusal(409, `the class is chosen once, right after the deal; this character is ${stateName(account)}`);
    return { transaction: await this.#unsigned(account.owner, chooseClassIx(this.programId, account.owner, asset, cls.number, name, look, await this.features())) };
  }

  /** `POST /api/characters/:asset/train`: `train` for the owner to sign. */
  async trainTransaction(assetText: string, body: Decoded): Promise<{ transaction: string }> {
    const asset = key(assetText, "the asset");
    const spendIn = body.spend;
    if (!spendIn || typeof spendIn !== "object" || Array.isArray(spendIn)) throw new ChainRefusal(400, 'spend must be an object of stat codes and points, as {"BON": 3}');
    const spend: { stat: number; points: number }[] = [];
    for (const [code, points] of Object.entries(spendIn as Record<string, unknown>)) {
      const stat = this.cat.statByCode.get(code);
      if (!stat) throw new ChainRefusal(400, `${code} is not a stat code`);
      if (typeof points !== "number" || !Number.isInteger(points) || points < 1 || points > 255) throw new ChainRefusal(400, `${code}: points are a whole number from 1 to 255`);
      spend.push({ stat: stat.index, points });
    }
    if (spend.length === 0) throw new ChainRefusal(400, "spend names no stat");
    spend.sort((a, b) => a.stat - b.stat);
    const account = await this.mustAccount(asset);
    if (account.state === STATE.descent) throw new ChainRefusal(409, "this character is in a descent; training waits for its return");
    if (account.state !== STATE.alive) throw new ChainRefusal(409, `only a living character trains; this one is ${stateName(account)}`);
    const race = this.cat.races.get(account.race);
    let cost = 0;
    for (const { stat, points } of spend) {
      const def = this.cat.stats[stat];
      cost += points * def.bp;
      const ceiling = race?.ceilings[def.code] ?? 255;
      if (account.stats[stat] + points > ceiling) throw new ChainRefusal(409, `${def.code} would pass the ${race?.name ?? "race"} ceiling of ${ceiling}`);
    }
    if (cost > account.training_unspent) throw new ChainRefusal(409, `this costs ${cost} bp and ${account.training_unspent} bp are unspent`);
    return { transaction: await this.#unsigned(account.owner, trainIx(this.programId, account.owner, asset, spend)) };
  }

  // ------------------------------------------------------------ the reveal crank

  /**
   * `POST /api/characters/:asset/reveal`: sends `reveal_character` as fee payer. While the slot
   * it needs is not there yet, it keeps trying for a few seconds; a roll whose window has passed
   * is re-committed first. Answers with the state after it.
   */
  async reveal(assetText: string): Promise<{ state: string; tx: string | null }> {
    const asset = key(assetText, "the asset");
    const id = asset.toBase58();
    const running = this.#reveals.get(id);
    if (running) return running;
    const attempt = this.#reveal(asset, this.#revealWaitMs).finally(() => this.#reveals.delete(id));
    this.#reveals.set(id, attempt);
    return attempt;
  }

  async #reveal(asset: PublicKey, waitMs: number): Promise<{ state: string; tx: string | null }> {
    const account = await this.mustAccount(asset);
    if (account.state !== STATE.rolled) return { state: stateName(account), tx: null };
    const deadline = Date.now() + waitMs;
    for (;;) {
      const attempt = await this.#attemptReveal(asset);
      if (attempt.kind === "revealed") return { state: "dealt", tx: attempt.tx };
      if (attempt.kind === "alreadyRevealed") {
        const now = await this.account(asset);
        return { state: now ? stateName(now) : "rolled", tx: null };
      }
      if (Date.now() >= deadline) return { state: "rolled", tx: null };
      await sleep(400);
    }
  }

  /** Share the pending transaction work between the HTTP caller and the sweep. */
  #attemptReveal(asset: PublicKey): Promise<RevealAttempt> {
    const id = asset.toBase58();
    const running = this.#revealAttempts.get(id);
    if (running) return running;
    const attempt = this.#submitReveal(asset).finally(() => this.#revealAttempts.delete(id));
    this.#revealAttempts.set(id, attempt);
    return attempt;
  }

  async #submitReveal(asset: PublicKey): Promise<RevealAttempt> {
    const id = asset.toBase58();
    try {
      const tx = await this.adapter.send([revealCharacterIx(this.programId, this.adapter.authority, asset)], { computeUnits: REVEAL_COMPUTE_UNITS });
      this.#log(`revealed ${id} in ${tx}`);
      return { kind: "revealed", tx };
    } catch (err) {
      if (isProgramError(err, "NotRolled")) return { kind: "alreadyRevealed" };
      if (isProgramError(err, "RevealTooEarly")) return { kind: "waiting" };
      if (!isProgramError(err, "RevealExpired")) throw refusalOf(err, "the reveal");
    }

    try {
      await this.adapter.send([recommitCharacterIx(this.programId, this.adapter.authority, asset)]);
      this.#log(`re-committed ${id}: its reveal window had passed`);
      return { kind: "recommitted" };
    } catch (err) {
      if (isProgramError(err, "NotRolled")) return { kind: "alreadyRevealed" };
      if (isProgramError(err, "NotExpired")) return { kind: "waiting" };
      throw refusalOf(err, "recommitting the roll");
    }
  }

  /**
   * The sweep (every 10 s): every character still rolled is revealed, or re-committed when its
   * window has passed. Returns what it did.
   */
  async sweep(): Promise<{ revealed: string[]; recommitted: string[]; waiting: string[] }> {
    const done = { revealed: [] as string[], recommitted: [] as string[], waiting: [] as string[] };
    if (this.#sweeping) return done;
    this.#sweeping = true;
    try {
      const rolled = await this.adapter.programAccounts(undefined, [
        { offset: 0, bytes: accountDiscriminator("Character") },
        { offset: CHARACTER_STATE_OFFSET, bytes: Buffer.from([STATE.rolled]) },
      ]);
      for (const { data } of rolled) {
        let account: CharacterAccount;
        try {
          account = decodeCharacter(data);
        } catch {
          continue;
        }
        const asset = account.asset;
        const id = asset.toBase58();
        if (this.#reveals.has(id)) continue;
        try {
          const attempt = await this.#attemptReveal(asset);
          if (attempt.kind === "revealed") done.revealed.push(id);
          else if (attempt.kind === "recommitted") done.recommitted.push(id);
          else if (attempt.kind === "waiting") done.waiting.push(id);
        } catch (err) {
          this.#log(`could not reveal ${id}: ${(err as Error).message}`);
        }
      }
    } finally {
      this.#sweeping = false;
    }
    return done;
  }

  /** Starts the 10-second sweep. The timer does not keep the process alive. */
  startCrank(intervalMs = 10_000): void {
    if (this.#crank) return;
    this.#crank = setInterval(() => void this.sweep().catch((err) => this.#log(`the sweep failed: ${(err as Error).message}`)), intervalMs);
    this.#crank.unref();
  }

  stopCrank(): void {
    if (this.#crank) clearInterval(this.#crank);
    this.#crank = undefined;
  }

  // ------------------------------------------------------------ rooms and descents

  /**
   * The check a room makes before it seats a character (C5): the view when `wallet` owns a
   * living character outside any descent, in `band` when one is given. Throws a refusal with its
   * HTTP status otherwise: 404 no such character, 403 another wallet's, 409 not playable now.
   */
  async checkCharacter(walletText: string, assetText: string, band?: number): Promise<Decoded> {
    const wallet = key(walletText, "the wallet");
    const account = await this.mustAccount(key(assetText, "the character"));
    if (!account.owner.equals(wallet)) throw new ChainRefusal(403, "this wallet does not own that character");
    this.#playable(account);
    if (band !== undefined) this.#inBand(account, band);
    return characterView(account, this.cat, (await this.features()).m3);
  }

  #playable(account: CharacterAccount): void {
    if (account.state === STATE.descent) throw new ChainRefusal(409, "this character is already in a descent");
    if (account.state === STATE.dead) throw new ChainRefusal(409, "this character has fallen");
    if (account.state !== STATE.alive) throw new ChainRefusal(409, `this character is ${stateName(account)}: it plays once its class is chosen`);
  }

  #inBand(account: CharacterAccount, band: number): void {
    const b = band - 1;
    if (!(b >= 0 && b < BAND_ENTRY_LEVEL.length)) throw new ChainRefusal(400, `band ${band} does not exist`);
    if (account.level < BAND_ENTRY_LEVEL[b]) throw new ChainRefusal(409, `band ${band} starts at level ${BAND_ENTRY_LEVEL[b]}; this character is level ${account.level}`);
    if (account.level > BAND_LEVEL_CAP[b]) throw new ChainRefusal(409, `band ${band} ends at level ${BAND_LEVEL_CAP[b]}; this character is level ${account.level}`);
    if (account.essences.some((e) => e.id !== 0 && e.rated < BAND_BEST_GRADE[b])) throw new ChainRefusal(409, `an essence is above band ${band}'s best grade ${BAND_BEST_GRADE[b]}`);
  }

  /** The party a character's owner entered in a pool, from its Membership. */
  async #partyOf(poolId: bigint, owner: PublicKey): Promise<{ pool: PublicKey; party: PublicKey; partyEntry: Decoded; poolAccount: Decoded; membership: Decoded }> {
    const pool = poolAddress(this.programId, poolId);
    const [poolData, memberData] = await this.adapter.getAccounts([pool, memberAddress(this.programId, pool, owner)]);
    if (!poolData) throw new ChainRefusal(404, `pool ${poolId} does not exist`);
    if (!memberData) throw new ChainRefusal(409, `${owner.toBase58()} has not entered pool ${poolId}`);
    const membership = decodeAccount("Membership", memberData);
    const partyData = await this.adapter.getAccount(membership.party);
    if (!partyData) throw new ChainRefusal(409, "the party of this entry does not exist");
    return { pool, party: membership.party, partyEntry: decodeAccount("PartyEntry", partyData), poolAccount: decodeAccount("RiftPool", poolData), membership };
  }

  /**
   * Before `start` (C4, C5): locks every character with `begin_descent` in one transaction, so
   * they are all locked or none is, and returns the sheets read after the lock, in slot order.
   * A character already locked by this same run (a retry) is not locked again.
   */
  async beginDescent(lock: DescentLock): Promise<Sheet[]> {
    const assets = lock.characters.map((c, slot) => key(c, `the character of slot ${slot}`));
    const read = async () => {
      const found = await this.accounts(assets).catch((err) => {
        throw refusalOf(err, "reading the characters");
      });
      return found.map((account, slot) => {
        if (!account) throw new ChainRefusal(409, `the character of slot ${slot} does not exist`);
        return account;
      });
    };
    const before = await read();
    const features = await this.features();
    const m3Items = !!(features.m3 && features.coreAsset);
    const registry = this.#registry ?? activeRegistry();
    const loadouts = await Promise.all(before.map(async (account) => {
      if (!m3Items || !activeRegistry()) return undefined;
      return loadoutOf(account.asset.toBase58(), lock.poolId !== undefined ? { pool: lock.rift } : {});
    }));
    if (lock.practice) return Promise.all(before.map((account, slot) => this.#withBlood(sheetOf(account, this.cat, loadouts[slot]?.items), account)));
    let poolBand: number | undefined;
    const descentId = descentIdOf(lock.runId);
    const attempts: { pool: PublicKey; party: PublicKey; membership: PublicKey }[] = [];
    if (lock.poolId !== undefined) {
      const poolId = BigInt(lock.poolId);
      const { pool, party, poolAccount, partyEntry, membership: firstMember } = await this.#partyOf(poolId, before[0].owner);
      if (poolAccount.rift_id !== lock.rift) throw new ChainRefusal(409, `pool ${poolId} is for rift ${poolAccount.rift_id}, not ${lock.rift}`);
      poolBand = Number(poolAccount.band);
      const membershipKeys = before.map((account) => memberAddress(this.programId, pool, account.owner));
      const otherMembers = before.length > 1 ? await this.adapter.getAccounts(membershipKeys.slice(1)) : [];
      for (const [slot, account] of before.entries()) {
        const data = otherMembers[slot - 1];
        const member = slot === 0 ? firstMember : data && decodeAccount("Membership", data);
        if (!member || !member.party.equals(party) || !member.character.equals(account.asset) ||
            member.index >= partyEntry.member_count || !partyEntry.characters[member.index].equals(account.asset)) {
          throw new ChainRefusal(409, `the character of slot ${slot} is not in this party's entry`);
        }
        const membership = membershipKeys[slot];
        const retry = account.state === STATE.descent && account.descent_id === descentId;
        if (!retry && account.descents !== member.descents_at_entry + member.recorded_pool_descents) {
          this.#inBand(account, poolAccount.band);
        }
        attempts.push({ pool, party, membership });
      }
    }
    const instructions: TransactionInstruction[] = [];
    for (const [slot, account] of before.entries()) {
      if (account.state === STATE.descent && account.descent_id === descentId) {
        if (!features.m3 && !new PublicKey(account.reserved).equals(attempts[slot]?.membership ?? PublicKey.default)) {
          throw new ChainRefusal(409, `slot ${slot} is locked for another membership`);
        }
        continue;
      }
      try {
        this.#playable(account);
      } catch (err) {
        throw new ChainRefusal((err as ChainRefusal).status, `slot ${slot}: ${(err as Error).message}`);
      }
      const carried = loadouts[slot]?.assets ?? [];
      if (m3Items && carried.length && !registry) throw new ChainRefusal(503, "the item registry is required to lock carried assets");
      if (m3Items) registry?.saveCarried(lock.runId, account.asset.toBase58(), carried);
      instructions.push(beginDescentIx(this.programId, this.adapter.authority, account.asset, descentId, attempts[slot], features,
        carried.map((address) => key(address, "a carried item"))));
    }
    if (instructions.length > 0) {
      await this.adapter.send(instructions).catch((err) => {
        throw refusalOf(err, "locking the party");
      });
    }
    const after = await read();
    return Promise.all(after.map((account, slot) => {
      if (account.state !== STATE.descent || account.descent_id !== descentId ||
          (!features.m3 && !new PublicKey(account.reserved).equals(attempts[slot]?.membership ?? PublicKey.default))) {
        throw new ChainRefusal(503, `slot ${slot} did not lock`);
      }
      if (m3Items) {
        for (const address of this.#carriedFor(lock.runId, account)) {
          const row = registry?.get(address);
          if (row && row.state !== "carried") registry!.update(address, { state: "carried" }, "descent lock", lock.runId);
        }
      }
      return this.#withBlood(sheetOf(account, this.cat, loadouts[slot]?.items), account, poolBand);
    }));
  }

  /**
   * After the verdict of a verified or rejected run (C5, C11): `post_clear` for a pool run that
   * ranks, then `record_descent` for every delver still locked by this run. A character this run
   * no longer holds (recorded or abandoned already) is skipped, which makes a retry safe. The
   * clear goes in one transaction with slot 0's record, so once it has landed slot 0 is no
   * longer locked and a retry never posts the clear twice. A delver the re-run did not report is
   * abandoned: nothing gained, nothing lost.
   *
   * `clear` builds the `post_clear` instruction (pools.ts); it is called only while slot 0 is
   * still locked by this run.
   */
  async onRunVerified(run: RunForChain, clear?: () => Promise<TransactionInstruction | undefined>): Promise<string[]> {
    if (run.practice) return [];
    const descentId = descentIdOf(run.runId);
    const players = [...run.players].sort((a, b) => a.slot - b.slot);
    const assets = players.map((p) => key(p.character, `the character of slot ${p.slot}`));
    const accounts = await this.accounts(assets).catch((err) => {
      throw refusalOf(err, "reading the characters");
    });
    const delvers = new Map<number, DelverResult>();
    for (const d of (run.delvers ?? []) as DelverResult[]) if (d && typeof d === "object" && Number.isInteger(d.slot)) delvers.set(d.slot, d);
    const finds = run.ranks && run.outcome === "clear" && this.cat.rifts.get(run.rift)?.id === "rimehollow"
      ? run.items ?? []
      : [];
    const steps: TransactionInstruction[] = [];
    const itemPlans = new Map<TransactionInstruction, { plan: M3ItemPlan; account: CharacterAccount }>();
    const settlements = new Map<TransactionInstruction, { address: string; action: number; releaseTo?: string }[]>();
    const registry = this.#registry ?? activeRegistry();
    const features = await this.features();
    const m3Items = !!(features.m3 && features.coreAsset);
    let partner: TransactionInstruction | undefined;
    for (const [i, player] of players.entries()) {
      const account = accounts[i];
      if (!account || account.state !== STATE.descent || account.descent_id !== descentId) continue;
      const delver = delvers.get(player.slot);
      const carried = m3Items ? this.#carriedFor(run.runId, account, run.sheets?.[player.slot]) : [];
      let step: TransactionInstruction;
      let carriedActions: { address: string; action: number; releaseTo?: string }[] = [];
      if (!delver || (delver.asset !== undefined && delver.asset !== player.character)) {
        this.#log(`run ${run.runId}: no result for slot ${player.slot}; abandoning its descent so nothing changes`);
        step = abandonDescentIx(this.programId, this.adapter.authority, account.asset, features,
          carried.map((address) => key(address, "a carried item")));
        settlements.set(step, carried.map((address) => ({ address, action: 3 })));
      } else {
        const { record, dropped } = buildDescentRecord(run.runId, run.inputHash, run.rift, delver, account, this.cat);
        let plan: M3ItemPlan | undefined;
        if (features.coreAsset && features.m3) {
          const ownFinds = ((delver as DelverResult & { items?: Decoded[] }).items ?? [])
            .map((entry) => ({ ...entry, holder: entry.holder ?? player.slot }));
          const entries = [...(run.items ?? []), ...ownFinds];
          if (registry) {
            for (const row of registry.where("wallet", account.owner.toBase58(), ["owed"])) {
              const address = parseKey(row.key);
              if (address && await this.adapter.balance(address) > 0n) registry.update(row.key, { state: "free" }, "minted", run.runId);
            }
          }
          const purseHook = cityHooks().purseLamports;
          const balance = purseHook
            ? BigInt(await purseHook(account.owner.toBase58()))
            : await this.adapter.balance(purseAddress(this.programId, account.owner));
          const sheetItems = Array.isArray(run.sheets?.[player.slot]?.items)
            ? run.sheets![player.slot].items as { asset?: string }[] : [];
          const carriedDecisions = ((run.actions?.[player.character] ?? []) as Decoded[])
            .filter((item) => [3, 4, 5].includes(item.action));
          carriedActions = carried.map((address, index) => {
            const sheetIndex = sheetItems.findIndex((item) => item.asset === address);
            const result = (run.items ?? []).find((value) => {
              const item = value as { from?: number; index?: number; asset?: string };
              return item.from === player.slot && (item.asset === address || (sheetIndex >= 0 && item.index === sheetIndex));
            }) as import("../city/items.ts").ItemEntry | undefined;
            const decision = carriedDecisions[index];
            if (!result && !decision) throw new ChainRefusal(503, `run ${run.runId}: no result for carried item ${address}`);
            const row = registry?.get(address);
            let action: number;
            if (decision) action = decision.action;
            else if (!delver.alive && this.cat.rifts.get(run.rift)?.kind === "sealed") action = 4;
            else if (result!.holder < 0) action = 5;
            else if (!delver.alive) action = result!.taken >= 0 ? 4 : 5;
            else action = result!.wear === 0 && (row?.repairs ?? 0) >= 3 ? 5 : 3;
            return { address, action, releaseTo: typeof decision?.releaseTo === "string" ? decision.releaseTo : undefined };
          });
          const carriedEntries = carriedActions.map(({ action }) => ({
            action, item: { kind: 0, number: 0, pattern: 0, tier: 0 }, descents: 0, place: 0, name: "",
          }));
          plan = buildM3Items(entries as import("../city/items.ts").ItemEntry[], player.slot, delver.alive,
            account.owner.toBase58(), balance, registry, (run.actions?.[player.character] ?? []) as Decoded[],
            { runId: run.runId, character: account.asset.toBase58() }, carriedEntries);
          record.items = plan.items;
          if (plan.finds.length > 8 && !registry) throw new ChainRefusal(503, "the item registry is required to preserve overflow finds");
        } else if (features.coreAsset && delver.alive && finds.some((entry) => {
          const item = entry as { id?: unknown; asset?: unknown; holder?: unknown } | null;
          return item?.id === RIMESEAL_RING.id && item.asset === null && item.holder === player.slot;
        })) {
          record.items = [{ id: RIMESEAL_RING.number, asset: null }];
        }
        for (const why of dropped) this.#log(`run ${run.runId} slot ${player.slot}: ${why}`);
        const membership = new PublicKey(account.reserved);
        step = recordDescentIx(this.programId, this.adapter.authority, account.asset, account.owner, record,
          features.m3 || membership.equals(PublicKey.default) ? undefined : membership, features, account.descents, plan?.finders,
          carried.map((address) => key(address, "a carried item")));
        if (plan) {
          settlements.set(step, carriedActions);
        }
        if (plan) itemPlans.set(step, { plan, account });
      }
      if (i === 0) partner = step;
      steps.push(step);
    }
    const signatures: string[] = [];
    let rest = steps;
    const sendRecords = async (batch: TransactionInstruction[], clearInstruction?: TransactionInstruction): Promise<string | undefined> => {
      try {
        return await this.adapter.send(batch);
      } catch (err) {
        if (!isProgramError(err, "AlreadyMinted")) throw err;
        const plans = batch.map((ix) => itemPlans.get(ix)).filter((plan) => !!plan);
        if (plans.length !== batch.length - (clearInstruction && batch.includes(clearInstruction) ? 1 : 0)) throw err;
        if (plans.length === 0) throw err;
        const after = await this.accounts(plans.map(({ account }) => account.asset));
        if (after.every((account, i) => account && account.descents > plans[i].account.descents && account.descent_id !== descentId)) return undefined;
        throw err;
      }
    };
    const finishSettlements = async (batch: TransactionInstruction[]): Promise<void> => {
      for (const instruction of batch) {
        for (const item of settlements.get(instruction) ?? []) {
          const row = registry?.get(item.address);
          const state = item.action === 3 ? "free" : item.action === 4 ? "guild" : "burnt";
          if (row && row.state !== state) registry!.update(item.address, { state }, "descent settlement", run.runId);
          if (item.action === 4 && item.releaseTo) {
            const signature = await this.releaseItem(item.address, item.releaseTo);
            signatures.push(signature);
            if (row) registry!.update(item.address, { state: "free", wallet: item.releaseTo }, "released", run.runId, signature);
          }
        }
      }
    };
    const clearIx = partner && clear ? await clear() : undefined;
    if (partner && clearIx) {
      const signature = await sendRecords([clearIx, partner], clearIx);
      if (signature) signatures.push(signature);
      await finishSettlements([partner]);
      rest = steps.filter((ix) => ix !== partner);
    }
    for (const batch of this.pack(rest)) {
      const signature = await sendRecords(batch);
      if (signature) signatures.push(signature);
      await finishSettlements(batch);
    }
    if (registry) {
      for (const { plan, account } of itemPlans.values()) {
        for (const find of plan.finds) {
          const address = itemAddress(this.programId, account.asset, account.descents + 1, find.place).toBase58();
          const provisional = `find:${run.runId}:${account.asset.toBase58()}:${find.index}`;
          const source = find.source;
          if (registry.get(provisional)) registry.rekey(provisional, address);
          const state = find.index >= 8 || find.action === 2 || await this.adapter.balance(new PublicKey(address)) === 0n ? "owed" : "free";
          const ref = itemRef(source);
          registry.add({ key: address, asset: true, kind: registryKind(source.id), id: source.id,
            pattern: source.pattern ?? null, tier: ref?.tier ?? source.tier ?? 0, number: ref?.number ?? 0,
            wear: source.wear ?? 0, durability: source.wear ?? 0, state,
            character: account.asset.toBase58(), wallet: account.owner.toBase58(),
            extra: { essence: source.essence, colour: source.colour, rift: source.rift },
            origin: { character: account.asset.toBase58(), descent: account.descents + 1, place: find.place, runId: run.runId },
          }, "found", run.runId);
          registry.setOrigin(address, { character: account.asset.toBase58(), descent: account.descents + 1, place: find.place });
          if (registry.get(address)?.state !== state) registry.update(address, { state }, state, run.runId);
        }
        for (const [index, item] of plan.items.entries()) {
          if (item.action !== 6) continue;
          const finder = plan.finders[index] ?? account.asset;
          const address = itemAddress(this.programId, finder, item.descents, item.place).toBase58();
          if (registry.get(address) && await this.adapter.balance(new PublicKey(address)) > 0n) registry.update(address, { state: "free" }, "minted", run.runId);
        }
      }
    }
    return signatures;
  }

  /**
   * The `post_clear` of a pool run that ranks (C5, C6): the clear tick as `ticks`, the party's
   * next attempt number, the run's hashes and its descent id. Undefined, with a log line, when the
   * run does not rank or the program would refuse the clear (a party that never filled, three
   * clears posted, the posting window over): the records are written either way.
   */
  async clearInstruction(run: RunForChain): Promise<TransactionInstruction | undefined> {
    if (!run.ranks || run.poolId === undefined || run.outcome !== "clear" || !(run.clearTick > 0)) return undefined;
    const poolId = BigInt(run.poolId);
    const slot0 = [...run.players].sort((a, b) => a.slot - b.slot)[0];
    const account = slot0 ? await this.account(key(slot0.character, "the character of slot 0")) : null;
    if (!account) return undefined;
    const skip = (why: string) => {
      this.#log(`run ${run.runId}: no clear posted to pool ${poolId}: ${why}`);
      return undefined;
    };
    const pool = poolAddress(this.programId, poolId);
    if (!new PublicKey(account.reserved).equals(memberAddress(this.programId, pool, account.owner))) {
      return skip("the descent is not locked to this pool");
    }
    const { partyEntry, poolAccount } = await this.#partyOf(poolId, account.owner);
    if (partyEntry.member_count !== poolAccount.party_size) return skip("the party never filled");
    if (partyEntry.clears >= 3) return skip("the party has three clears posted");
    const now = await this.adapter.now();
    if (BigInt(now) >= poolAccount.closes_ts + 600n || poolAccount.paid_lamports > 0n) return skip("the posting window is over");
    return postClearIx(this.programId, this.adapter.authority, poolId, partyEntry.party_id, {
      ticks: run.clearTick,
      deaths: Math.min(255, Math.max(0, run.deaths)),
      attempt: partyEntry.clears + 1,
      input_hash: Buffer.from(run.inputHash, "hex"),
      state_hash: Buffer.from(run.stateHash, "hex"),
      descent_id: descentIdOf(run.runId),
    });
  }

  /** For a void run (C5): `abandon_descent` for every character this run still holds. */
  async onRunVoid(run: VoidRunForChain): Promise<string[]> {
    if (run.practice) return [];
    const descentId = descentIdOf(run.runId);
    const assets = run.players.map((p) => parseKey(p.character)).filter((a): a is PublicKey => !!a);
    const accounts = await this.accounts(assets);
    const features = await this.features();
    const registry = this.#registry ?? activeRegistry();
    const abandoned: string[] = [];
    const steps = accounts.flatMap((account) => {
      if (!account || account.state !== STATE.descent || account.descent_id !== descentId) return [];
      const carried = features.m3 && features.coreAsset ? this.#carriedFor(run.runId, account) : [];
      abandoned.push(...carried);
      return [abandonDescentIx(this.programId, this.adapter.authority, account.asset, features,
        carried.map((address) => key(address, "a carried item")))];
    });
    const signatures: string[] = [];
    for (const batch of this.pack(steps)) signatures.push(await this.adapter.send(batch));
    for (const address of abandoned) {
      const row = registry?.get(address);
      if (row && row.state !== "free") registry!.update(address, { state: "free" }, "void descent", run.runId);
    }
    return signatures;
  }

  /** Splits instructions into transactions the authority can send, each under the packet size. */
  pack(instructions: TransactionInstruction[]): TransactionInstruction[][] {
    const batches: TransactionInstruction[][] = [];
    let current: TransactionInstruction[] = [];
    for (const ix of instructions) {
      if (current.length > 0 && transactionSize(this.adapter.authority, [...current, ix]) > PACKET_BYTES) {
        batches.push(current);
        current = [];
      }
      current.push(ix);
    }
    if (current.length > 0) batches.push(current);
    return batches;
  }
}

/** The serialized size of a transaction the authority alone signs. */
export function transactionSize(feePayer: PublicKey, instructions: TransactionInstruction[]): number {
  const tx = new Transaction({ feePayer, recentBlockhash: PublicKey.default.toBase58() }).add(...instructions);
  const message = tx.compileMessage();
  const signers = message.header.numRequiredSignatures;
  return 1 + 64 * signers + message.serialize().length;
}

/** The 24 name bytes `choose_class` takes: 1 to 24 bytes of UTF-8, no control character. */
export function encodeName(name: unknown): Buffer {
  if (typeof name !== "string") throw new ChainRefusal(400, "name is required");
  const trimmed = name.trim();
  // eslint-disable-next-line no-control-regex
  if (/[\u0000-\u001f\u007f-\u009f]/.test(trimmed)) throw new ChainRefusal(400, "a name holds no control character");
  const bytes = Buffer.from(trimmed, "utf8");
  if (bytes.length < 1 || bytes.length > NAME_BYTES) throw new ChainRefusal(400, `a name is 1 to ${NAME_BYTES} bytes of UTF-8`);
  const out = Buffer.alloc(NAME_BYTES);
  bytes.copy(out);
  return out;
}
