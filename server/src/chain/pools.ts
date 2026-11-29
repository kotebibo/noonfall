// Rift-pass pools on chain, driven by the server (contracts C5 and C6): the server's authority
// opens a pool (`create_pool`, class 1), co-signs each member's stake (`enter_party` for a room's
// first member, `join_party` for the rest, with the member's Character), posts verified clears
// (`post_clear`, characters.ts), and settles: `pay_out` per member in the order the program
// accepts, then `close_pool`, which fails unless paid + rake equals the stakes exactly.
//
// Everything a standing or a payout is computed from is read from the chain (`RiftPool` and
// `PartyEntry`), with the published rule of payout.ts, so anyone can recompute them. The server
// keeps two things of its own, in <data dir>/chain/pools.json: which room plays which party, and
// each pool's seed until it is revealed at the close.

import { createHash, createHmac, randomBytes } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import type { IncomingMessage, ServerResponse } from "node:http";
import { dirname, join } from "node:path";
import { PublicKey, Transaction, type TransactionInstruction } from "@solana/web3.js";
import { config } from "../config.ts";
import { canonicalJson } from "../net/nfl.ts";
import { ChainRefusal, type CharacterService } from "./characters.ts";
import { closePoolIx, createPoolIx, entryIx, payOutIx, wayOutIx } from "./instructions.ts";
import {
  BAND_BEST_GRADE,
  BAND_ENTRY_LEVEL,
  BAND_LEVEL_CAP,
  CLASS_OPEN,
  MAX_PARTY_SIZE,
  WAY_OUT_SECONDS,
  accountDiscriminator,
  decodeAccount,
  memberAddress,
  parseKey,
  partyAddress,
  poolAddress,
  type Decoded,
} from "./layout.ts";
import { computePayouts, payoutOrder, type PartyStanding, type Payouts } from "./payout.ts";
import { readJson, sendJson } from "./routes.ts";

/** A party may post three clears; the best counts. */
export const MAX_ATTEMPTS = 3;
/** The program's limits for a new pool (programs/noonfall/src/constants.rs). */
export const MIN_PARTIES = 4;
export const MIN_ENTRY_LAMPORTS = 1_000_000n;
export const MAX_RAKE_BPS = 2_000;
/** Clears may still be posted this long after entries stop, so settlement waits for it. */
export const CLEAR_WINDOW_SECONDS = 600;

export interface PoolAccount extends Decoded {
  address: PublicKey;
  pool_id: bigint;
  rift_id: number;
  class: number;
  band: number;
  party_size: number;
  entry_lamports: bigint;
  closes_ts: bigint;
  rake_bps: number;
  min_parties: number;
  seed_commitment: Buffer;
  parties: number;
  full_parties: number;
  clears_posted: number;
  paid_lamports: bigint;
  total_lamports: bigint;
  closed: boolean;
}

export interface PartyAccount extends Decoded {
  address: PublicKey;
  pool: PublicKey;
  party_id: bigint;
  members: PublicKey[];
  member_count: number;
  paid: boolean[];
  payouts: bigint[];
  clears: number;
  best_ticks: number;
  best_deaths: number;
  best_seq: number;
  characters: PublicKey[];
}

export interface PoolSpec {
  /** A u64; default one above Config.last_pool_id (CR-006) and above every pool on chain. */
  poolId?: bigint;
  rift: number;
  band: number;
  partySize: number;
  entryLamports: bigint;
  /** Unix seconds: entries stop here. */
  closesTs: number;
  rakeBps?: number;
  minParties?: number;
  /** The simulation version that judges the pool (CR-006); default the server's (game/sim/sim.gd). */
  simVersion?: number;
}

interface RoomEntry {
  poolId: string;
  partyId: string;
  band: number;
  /** The wallet handed the `enter_party` that creates the party, until the party exists. */
  first: string;
}

interface State {
  rooms: Record<string, RoomEntry>;
  seeds: Record<string, string>;
}

export interface SettleResult {
  poolId: string;
  state: "open" | "posting" | "closed";
  signatures: string[];
  paid: { partyId: string; memberIndex: number; wallet: string; lamports: string }[];
  refund?: boolean;
  reason?: string;
}

export interface PoolServiceOptions {
  /** T-174 (Rift Passes): refuse entries to a pool whose sim_version is no longer the server's. Default NOONFALL_POOL_SERIES=1. */
  refuseMovedSim?: boolean;
  /** Where the room map and the seeds are kept. Default <data dir>/chain/pools.json. */
  stateFile?: string;
  /** Pool seeds are HMAC(secret, pool id) when set (NOONFALL_POOL_SECRET, hex); random otherwise. */
  secret?: Buffer;
  log?: (message: string) => void;
}

const ROOM = /^[A-Z0-9]{4,8}$/;

function lamportsNumber(value: bigint): number {
  if (value > BigInt(Number.MAX_SAFE_INTEGER)) throw new Error("too many lamports for a JSON number");
  return Number(value);
}

export class PoolService {
  readonly characters: CharacterService;
  #stateFile: string;
  #secret?: Buffer;
  #log: (message: string) => void;
  #state: State = { rooms: {}, seeds: {} };
  #reserved = new Map<string, bigint>();
  #settling = new Set<string>();
  #timer?: ReturnType<typeof setInterval>;
  #refuseMovedSim: boolean;

  constructor(characters: CharacterService, options: PoolServiceOptions = {}) {
    this.characters = characters;
    this.#refuseMovedSim = options.refuseMovedSim ?? process.env.NOONFALL_POOL_SERIES === "1";
    this.#stateFile = options.stateFile ?? join(config.dataDir, "chain", "pools.json");
    const secret = options.secret ?? (process.env.NOONFALL_POOL_SECRET ? Buffer.from(process.env.NOONFALL_POOL_SECRET, "hex") : undefined);
    this.#secret = secret && secret.length > 0 ? secret : undefined;
    this.#log = options.log ?? ((message) => console.log(`pools: ${message}`));
    if (existsSync(this.#stateFile)) {
      const saved = JSON.parse(readFileSync(this.#stateFile, "utf8")) as Partial<State>;
      this.#state = { rooms: saved.rooms ?? {}, seeds: saved.seeds ?? {} };
    }
  }

  get #adapter() {
    return this.characters.adapter;
  }

  get #programId() {
    return this.characters.adapter.programId;
  }

  #save(): void {
    mkdirSync(dirname(this.#stateFile), { recursive: true });
    const tmp = `${this.#stateFile}.${randomBytes(4).toString("hex")}.tmp`;
    writeFileSync(tmp, JSON.stringify(this.#state, null, 1));
    renameSync(tmp, this.#stateFile);
  }

  // ------------------------------------------------------------ reads

  async pool(poolId: bigint): Promise<PoolAccount | null> {
    const address = poolAddress(this.#programId, poolId);
    const data = await this.#adapter.getAccount(address);
    return data ? { ...(decodeAccount("RiftPool", data) as PoolAccount), address } : null;
  }

  async pools(): Promise<PoolAccount[]> {
    const found = await this.#adapter.programAccounts(undefined, [{ offset: 0, bytes: accountDiscriminator("RiftPool") }]);
    return found
      .map(({ address, data }) => ({ ...(decodeAccount("RiftPool", data) as PoolAccount), address }))
      .sort((a, b) => (a.pool_id < b.pool_id ? -1 : a.pool_id > b.pool_id ? 1 : 0));
  }

  async parties(pool: PoolAccount): Promise<PartyAccount[]> {
    const found = await this.#adapter.programAccounts(undefined, [
      { offset: 0, bytes: accountDiscriminator("PartyEntry") },
      { offset: 8, bytes: pool.address.toBuffer() },
    ]);
    return found
      .map(({ address, data }) => ({ ...(decodeAccount("PartyEntry", data) as PartyAccount), address }))
      .sort((a, b) => (a.party_id < b.party_id ? -1 : a.party_id > b.party_id ? 1 : 0));
  }

  /** The pool a room's party entered (CR-004), or undefined for a room outside every pool. */
  roomPool(code: string): { poolId: string; band: number; partyId: string } | undefined {
    const entry = this.#state.rooms[code];
    return entry ? { poolId: entry.poolId, band: entry.band, partyId: entry.partyId } : undefined;
  }

  /**
   * Forgets which room played which party for every pool that is closed (or gone), and returns
   * how many rooms it forgot. Room codes are four letters and come round again: a new room must
   * not be taken for a party of a settled pool (the demo reset of T-021 calls this).
   */
  async forgetClosedRooms(): Promise<number> {
    const poolIds = [...new Set(Object.values(this.#state.rooms).map((e) => e.poolId))];
    const closed = new Set<string>();
    for (const id of poolIds) {
      const pool = await this.pool(BigInt(id));
      if (!pool || pool.closed) closed.add(id);
    }
    let forgotten = 0;
    for (const [room, entry] of Object.entries(this.#state.rooms)) {
      if (closed.has(entry.poolId)) {
        delete this.#state.rooms[room];
        forgotten++;
      }
    }
    if (forgotten > 0) this.#save();
    return forgotten;
  }

  #roomOf(poolId: bigint, partyId: bigint): string | null {
    for (const [room, entry] of Object.entries(this.#state.rooms)) if (entry.poolId === String(poolId) && entry.partyId === String(partyId)) return room;
    return null;
  }

  // ------------------------------------------------------------ opening a pool

  /** The pool's layout seed: HMAC of the secret when there is one, else random and kept. */
  seedOf(poolId: bigint): Buffer {
    const kept = this.#state.seeds[String(poolId)];
    if (kept) return Buffer.from(kept, "hex");
    return this.#secret ? createHmac("sha256", this.#secret).update(`noonfall pool seed ${poolId}`).digest() : randomBytes(32);
  }

  /** `create_pool` (class 1, the band's rules). Returns the pool id and the signature. */
  async create(spec: PoolSpec): Promise<{ poolId: string; signature: string; seedCommitment: string }> {
    const features = await this.characters.features();
    let poolId = spec.poolId;
    if (poolId === undefined) {
      // Ids only rise (CR-006): a refunded pool's account is closed, so the chain's list is not enough.
      const existing = await this.pools();
      const last = features.treasury ? ((await this.characters.config()).last_pool_id as bigint) : 0n;
      poolId = [last, ...existing.map((p) => p.pool_id), ...Object.keys(this.#state.seeds).map((id) => BigInt(id))].reduce((a, b) => (a > b ? a : b), 0n) + 1n;
    }
    const valid =
      Number.isInteger(spec.band) && spec.band >= 1 && spec.band <= BAND_ENTRY_LEVEL.length &&
      Number.isInteger(spec.partySize) && spec.partySize >= 1 && spec.partySize <= MAX_PARTY_SIZE &&
      spec.entryLamports >= MIN_ENTRY_LAMPORTS && (spec.rakeBps ?? 1_000) <= MAX_RAKE_BPS && (spec.minParties ?? MIN_PARTIES) >= MIN_PARTIES;
    if (!valid) throw new ChainRefusal(400, "invalid pool parameters");
    const seed = this.seedOf(poolId);
    // The seed is kept before the pool exists, so a crash after create_pool cannot lose it.
    this.#state.seeds[String(poolId)] = seed.toString("hex");
    this.#save();
    const commitment = createHash("sha256").update(seed).digest();
    const signature = await this.#adapter.send([
      createPoolIx(this.#programId, this.#adapter.authority, poolId, {
        rift_id: spec.rift, class: CLASS_OPEN, band: spec.band, party_size: spec.partySize, entry_lamports: spec.entryLamports,
        closes_ts: BigInt(spec.closesTs), rake_bps: spec.rakeBps ?? 1_000, min_parties: spec.minParties ?? MIN_PARTIES, seed_commitment: commitment,
        sim_version: spec.simVersion ?? config.simVersion,
      }, features),
    ]);
    this.#log(`opened pool ${poolId} (rift ${spec.rift}, band ${spec.band}, ${spec.partySize} a party) in ${signature}`);
    return { poolId: String(poolId), signature, seedCommitment: commitment.toString("hex") };
  }

  // ------------------------------------------------------------ entries

  /**
   * `POST /api/pools/:id/enter`: the stake for the wallet to sign, already co-signed by the
   * authority. A room's first member gets `enter_party` (a new party), the others `join_party`.
   * Refused with 409 where the program would refuse it: entries closed, a character that is not
   * the wallet's or not playable or outside the band, a wallet already in the pool, a full party.
   */
  async entryTransaction(poolIdText: string, body: Decoded): Promise<{ transaction: string; partyId: string; kind: "enter" | "join" }> {
    if (!/^\d{1,20}$/.test(poolIdText)) throw new ChainRefusal(400, "a pool id is a u64");
    const poolId = BigInt(poolIdText);
    const room = typeof body.room === "string" ? body.room.toUpperCase() : "";
    if (!ROOM.test(room)) throw new ChainRefusal(400, "room must be a room code");
    if (typeof body.wallet !== "string" || typeof body.character !== "string") throw new ChainRefusal(400, "wallet and character are required");
    const pool = await this.pool(poolId);
    if (!pool) throw new ChainRefusal(404, "no such pool");
    const now = await this.#adapter.now();
    if (pool.closed || BigInt(now) >= pool.closes_ts) throw new ChainRefusal(409, "entries for this pool have closed");
    if (this.#refuseMovedSim && (await this.characters.features()).treasury && Number(pool.sim_version) !== config.simVersion) {
      throw new ChainRefusal(409, `this pool is judged by simulation ${pool.sim_version}, and the server now runs ${config.simVersion}: its entries have closed`);
    }
    const view = await this.characters.checkCharacter(body.wallet, body.character, pool.band);
    const wallet = new PublicKey(view.owner);
    const asset = new PublicKey(view.asset);
    if (await this.#adapter.getAccount(memberAddress(this.#programId, pool.address, wallet))) throw new ChainRefusal(409, "this wallet is already in a party of this pool");

    let known: RoomEntry | undefined = this.#state.rooms[room];
    if (known && known.poolId !== String(poolId)) {
      // Room codes come round again: one that played a pool now settled is a new room.
      const before = await this.pool(BigInt(known.poolId));
      if (before && !before.closed) throw new ChainRefusal(409, `room ${room} plays pool ${known.poolId}`);
      delete this.#state.rooms[room];
      known = undefined;
    }
    let kind: "enter" | "join";
    let partyId: bigint;
    if (known) {
      partyId = BigInt(known.partyId);
      const data = await this.#adapter.getAccount(partyAddress(this.#programId, pool.address, partyId));
      if (data) {
        const party = decodeAccount("PartyEntry", data) as PartyAccount;
        if (party.member_count >= pool.party_size) throw new ChainRefusal(409, "this party is already full");
        kind = "join";
      } else if (known.first === wallet.toBase58()) {
        kind = "enter"; // the first member asks again before its stake landed
      } else {
        throw new ChainRefusal(409, "the party's first member has not staked yet");
      }
    } else {
      const last = this.#reserved.get(String(poolId)) ?? 0n;
      const taken = Object.values(this.#state.rooms).filter((e) => e.poolId === String(poolId)).map((e) => BigInt(e.partyId));
      partyId = [BigInt(pool.parties), last, ...taken].reduce((a, b) => (a > b ? a : b), 0n) + 1n;
      this.#reserved.set(String(poolId), partyId);
      this.#state.rooms[room] = { poolId: String(poolId), partyId: String(partyId), band: pool.band, first: wallet.toBase58() };
      this.#save();
      kind = "enter";
    }
    const tx = new Transaction({ feePayer: wallet, recentBlockhash: await this.#adapter.recentBlockhash() }).add(
      entryIx(this.#programId, kind, this.#adapter.authority, poolId, partyId, wallet, asset),
    );
    this.#adapter.cosign(tx);
    return { transaction: tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64"), partyId: String(partyId), kind };
  }

  // ------------------------------------------------------------ views

  #standings(pool: PoolAccount, parties: PartyAccount[]): PartyStanding[] {
    return parties.map((p) => ({
      partyId: p.party_id,
      members: p.members.slice(0, p.member_count).map((m) => m.toBase58()),
      // A pool someone took the way out of (CR-006) is a refund for good: no clear counts.
      clear: p.clears > 0 && !pool.way_out ? { ticks: p.best_ticks, deaths: p.best_deaths, seq: p.best_seq } : undefined,
    }));
  }

  payouts(pool: PoolAccount, parties: PartyAccount[]): Payouts {
    return computePayouts(
      { partySize: pool.party_size, entryLamports: pool.entry_lamports, rakeBps: pool.rake_bps, minParties: pool.min_parties },
      this.#standings(pool, parties),
    );
  }

  /** One entry of `GET /api/pools` (C5). */
  summary(pool: PoolAccount, now: number): Decoded {
    const b = pool.band - 1;
    return {
      id: String(pool.pool_id),
      rift: pool.rift_id,
      class: pool.class,
      band: pool.band,
      entryLevel: BAND_ENTRY_LEVEL[b] ?? null,
      levelCap: BAND_LEVEL_CAP[b] ?? null,
      bestGrade: BAND_BEST_GRADE[b] ?? null,
      partySize: pool.party_size,
      entryLamports: lamportsNumber(pool.entry_lamports),
      closesTs: Number(pool.closes_ts),
      parties: pool.parties,
      state: pool.closed ? "closed" : BigInt(now) < pool.closes_ts ? "open" : "settling",
    };
  }

  /** `GET /api/pools/:id` (C5): the pool, its standings and the payouts as they stand. */
  async detail(pool: PoolAccount, now: number): Promise<Decoded> {
    const parties = await this.parties(pool);
    const payouts = this.payouts(pool, parties);
    const lineOf = new Map(payouts.parties.map((line) => [line.partyId, line]));
    const standings = parties
      .map((party) => {
        const line = lineOf.get(party.party_id)!;
        return {
          partyId: String(party.party_id),
          room: this.#roomOf(pool.pool_id, party.party_id),
          members: party.members.slice(0, party.member_count).map((m) => m.toBase58()),
          characters: party.characters.slice(0, party.member_count).map((c) => c.toBase58()),
          full: line.full,
          rank: line.rank,
          ticks: party.clears > 0 ? party.best_ticks : null,
          deaths: party.clears > 0 ? party.best_deaths : null,
          attempts: party.clears,
          lamports: lamportsNumber(line.lamports),
          paid: party.paid.slice(0, party.member_count),
        };
      })
      .sort((a, b) => (a.rank || Infinity) - (b.rank || Infinity) || Number(BigInt(a.partyId) - BigInt(b.partyId)));
    return {
      ...this.summary(pool, now),
      rakeBps: pool.rake_bps,
      minParties: pool.min_parties,
      fullParties: pool.full_parties,
      clearsPosted: pool.clears_posted,
      standings,
      payouts: {
        refund: payouts.refund,
        totalLamports: lamportsNumber(payouts.totalLamports),
        rakeLamports: lamportsNumber(payouts.rakeLamports),
        potLamports: lamportsNumber(payouts.potLamports),
        paidPlaces: payouts.paidPlaces,
        paidLamports: lamportsNumber(pool.paid_lamports),
        members: payouts.members.map((m) => ({ partyId: String(m.partyId), memberIndex: m.memberIndex, wallet: m.wallet, lamports: lamportsNumber(m.lamports) })),
      },
      seed: pool.closed ? (pool.seed as Buffer).toString("hex") : null,
      resultsHash: pool.closed ? (pool.results_hash as Buffer).toString("hex") : null,
    };
  }

  // ------------------------------------------------------------ settlement

  /** SHA-256 of the published standings and payouts, which `close_pool` records. */
  resultsHash(pool: PoolAccount, payouts: Payouts): Buffer {
    const published = {
      pool: String(pool.pool_id),
      refund: payouts.refund,
      rake: String(payouts.rakeLamports),
      parties: payouts.parties.map((p) => ({ partyId: String(p.partyId), rank: p.rank, full: p.full, lamports: String(p.lamports) })),
      members: payouts.members.map((m) => ({ partyId: String(m.partyId), memberIndex: m.memberIndex, wallet: m.wallet, lamports: String(m.lamports) })),
    };
    return createHash("sha256").update(canonicalJson(published), "utf8").digest();
  }

  /**
   * Settles a pool once its posting window is over (or at once with `force`, as soon as entries
   * have stopped): every member owed something and not yet paid is paid, first place in full
   * first, then the pool is closed with its seed. Safe to run any number of times: a member the
   * chain shows as paid is never paid again, and a closed pool is left alone.
   */
  async settle(poolIdText: string, options: { force?: boolean } = {}): Promise<SettleResult> {
    const poolId = BigInt(poolIdText);
    const result: SettleResult = { poolId: String(poolId), state: "open", signatures: [], paid: [] };
    if (this.#settling.has(result.poolId)) return { ...result, reason: "a settlement of this pool is running" };
    this.#settling.add(result.poolId);
    try {
      const pool = await this.pool(poolId);
      // A refunded pool's account is closed at its close (CR-006); its kept seed says it existed.
      if (!pool && this.#state.seeds[result.poolId] && (await this.characters.features()).treasury) return { ...result, state: "closed", refund: true, reason: "refunded and closed: its account is gone" };
      if (!pool) throw new ChainRefusal(404, "no such pool");
      if (pool.closed) return { ...result, state: "closed", reason: "already closed" };
      const features = await this.characters.features();
      const now = BigInt(await this.#adapter.now());
      if (now < pool.closes_ts) return { ...result, reason: "entries are still open" };
      if (!options.force && now < pool.closes_ts + BigInt(CLEAR_WINDOW_SECONDS) && pool.paid_lamports === 0n) {
        return { ...result, state: "posting", reason: "clears may still be posted" };
      }
      const parties = await this.parties(pool);
      const payouts = this.payouts(pool, parties);
      const partyOf = new Map(parties.map((p) => [p.party_id, p]));
      const steps: TransactionInstruction[] = [];
      for (const line of payoutOrder(payouts)) {
        const party = partyOf.get(line.partyId)!;
        if (party.paid[line.memberIndex]) {
          if (party.payouts[line.memberIndex] !== line.lamports) {
            throw new Error(`pool ${poolId} party ${line.partyId} slot ${line.memberIndex} was paid ${party.payouts[line.memberIndex]}, the rule gives ${line.lamports}`);
          }
          continue;
        }
        steps.push(payOutIx(this.#programId, this.#adapter.authority, poolId, line.partyId, new PublicKey(line.wallet), line.lamports, features));
        result.paid.push({ partyId: String(line.partyId), memberIndex: line.memberIndex, wallet: line.wallet, lamports: String(line.lamports) });
      }
      // Payouts are sent in order; a batch never splits first place from what must follow it.
      for (const batch of this.characters.pack(steps)) result.signatures.push(await this.#adapter.send(batch));
      const seed = this.seedOf(poolId);
      if (!createHash("sha256").update(seed).digest().equals(pool.seed_commitment)) throw new Error(`pool ${poolId}: the kept seed does not match the commitment; it cannot be closed`);
      const treasury = features.treasury ? ((await this.characters.config()).treasury as PublicKey) : undefined;
      result.signatures.push(await this.#adapter.send([closePoolIx(this.#programId, this.#adapter.authority, poolId, this.resultsHash(pool, payouts), seed, payouts.refund, treasury, features)]));
      this.#log(`settled pool ${poolId}: ${result.paid.length} payouts, ${payouts.refund ? "refunded" : `rake ${payouts.rakeLamports}`}`);
      return { ...result, state: "closed", refund: payouts.refund };
    } finally {
      this.#settling.delete(result.poolId);
    }
  }

  /**
   * The way out (CR-006): the stake back, for the member to sign and pay the fee of, from a pool
   * the server never settled, a week after its close and while no prize has been paid. Refused
   * with 409 where the program would refuse it.
   */
  async wayOutTransaction(poolIdText: string, walletText: unknown): Promise<{ transaction: string; lamports: string }> {
    if (!/^\d{1,20}$/.test(poolIdText)) throw new ChainRefusal(400, "a pool id is a u64");
    if (!(await this.characters.features()).treasury) throw new ChainRefusal(409, "this build of the program has no way out");
    const wallet = parseKey(walletText);
    if (!wallet) throw new ChainRefusal(400, "wallet is not a base58 address");
    const pool = await this.pool(BigInt(poolIdText));
    if (!pool || pool.closed) throw new ChainRefusal(404, "no open pool with this id");
    if (BigInt(await this.#adapter.now()) < pool.closes_ts + BigInt(WAY_OUT_SECONDS)) throw new ChainRefusal(409, "the way out opens a week after the pool's close");
    if (pool.paid_lamports !== (pool.refunded_lamports as bigint)) throw new ChainRefusal(409, "a prize has been paid: this pool is settled by the server");
    const data = await this.#adapter.getAccount(memberAddress(this.#programId, pool.address, wallet));
    if (!data) throw new ChainRefusal(404, "this wallet has no stake in the pool");
    const party = decodeAccount("PartyEntry", (await this.#adapter.getAccount(decodeAccount("Membership", data).party))!) as PartyAccount;
    const slot = party.members.slice(0, party.member_count).findIndex((m) => m.equals(wallet));
    if (slot < 0 || party.paid[slot]) throw new ChainRefusal(409, "this stake has been paid back already");
    const tx = new Transaction({ feePayer: wallet, recentBlockhash: await this.#adapter.recentBlockhash() }).add(wayOutIx(this.#programId, wallet, pool.pool_id, party.party_id, wallet, pool.entry_lamports));
    return { transaction: tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64"), lamports: String(pool.entry_lamports) };
  }

  /** Settles every pool whose posting window has passed. Returns what each settlement did. */
  async settleDue(): Promise<SettleResult[]> {
    const now = BigInt(await this.#adapter.now());
    const due = (await this.pools()).filter((p) => !p.closed && now >= p.closes_ts + BigInt(CLEAR_WINDOW_SECONDS));
    const results: SettleResult[] = [];
    for (const pool of due) {
      try {
        results.push(await this.settle(String(pool.pool_id)));
      } catch (err) {
        this.#log(`settling pool ${pool.pool_id} failed, retrying on the next round: ${(err as Error).message}`);
      }
    }
    return results;
  }

  /** The settlement timer (every 30 s). It does not keep the process alive. */
  startSettlement(intervalMs = 30_000): void {
    if (this.#timer) return;
    this.#timer = setInterval(() => void this.settleDue().catch((err) => this.#log(`settlement round failed: ${(err as Error).message}`)), intervalMs);
    this.#timer.unref();
  }

  stopSettlement(): void {
    if (this.#timer) clearInterval(this.#timer);
    this.#timer = undefined;
  }

  // ------------------------------------------------------------ HTTP

  /** `GET /api/pools`, `GET /api/pools/:id`, `POST /api/pools/:id/enter`. */
  async handle(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
    const parts = url.pathname.split("/").filter(Boolean);
    if (parts[0] !== "api" || parts[1] !== "pools") return false;
    try {
      if (req.method === "GET" && parts.length === 2) {
        const now = await this.#adapter.now();
        return sendJson(res, 200, (await this.pools()).map((pool) => this.summary(pool, now)));
      }
      if (req.method === "GET" && parts.length === 3 && /^\d{1,20}$/.test(parts[2])) {
        const pool = await this.pool(BigInt(parts[2]));
        if (!pool) return sendJson(res, 404, { error: "no such pool" });
        return sendJson(res, 200, await this.detail(pool, await this.#adapter.now()));
      }
      if (req.method === "POST" && parts.length === 4 && parts[3] === "enter") {
        return sendJson(res, 200, await this.entryTransaction(parts[2], await readJson(req)));
      }
      return false;
    } catch (err) {
      const status = (err as { status?: unknown }).status;
      if (typeof status === "number") return sendJson(res, status, { error: (err as Error).message });
      console.error("pool route failed:", err);
      return sendJson(res, 500, { error: "internal error" });
    }
  }
}
