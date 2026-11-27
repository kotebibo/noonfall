// The server's own picture of the rift-pass pools: who is in which party, and each party's best
// verified clear. It lives in memory and sends nothing to the chain; building, signing and sending
// the transactions is a later task. The rules it applies are the program's (programs/noonfall), so
// whatever is accepted here would also be accepted on-chain, and the standings it reports come
// from the same `computePayouts` that will settle the pool.

import { computePayouts, MAX_PARTY_SIZE, MAX_RAKE_BPS, type Payouts, type PoolRules } from "./payout.ts";

/** A party may make three attempts while the pool is open; the best one counts. */
export const MAX_ATTEMPTS = 3;
/** The program's limits for a new pool (programs/noonfall/src/constants.rs). */
export const MIN_PARTIES = 4;
export const MIN_ENTRY_LAMPORTS = 1_000_000n;
export const MAX_BAND = 5;
/** Clears may still be posted this long after entries stop, as on-chain. */
export const CLEAR_WINDOW_SECONDS = 600;

export interface PoolSpec extends PoolRules {
  /** The on-chain pool id (a u64), as decimal text. */
  id: string;
  rift: number;
  /** 0 = SPEC, 1 = OPEN. */
  class: number;
  /** 1 to 5. */
  band: number;
  /** Unix seconds: entries stop here. */
  closesTs: number;
}

export interface BestClear {
  ticks: number;
  deaths: number;
  /** Which of the party's attempts this was, 1 to 3. */
  attempt: number;
  inputHash: string;
  stateHash: string;
  /** The clear's place in the pool's order of verification, from 1 (`best_seq` on-chain). */
  seq: number;
}

export interface Party {
  partyId: bigint;
  /** The room the party plays from. */
  room: string;
  /** Wallets in the order they staked: the program's member order. */
  members: string[];
  /** Verified clears recorded so far. */
  attempts: number;
  clear?: BestClear;
}

export interface Pool extends PoolSpec {
  /** By room code, in the order the parties were created. */
  parties: Map<string, Party>;
  /** Clears counted so far; the next one gets this plus one as its sequence number. */
  clearsPosted: number;
}

const pools = new Map<string, Pool>();
const nowSeconds = () => Math.floor(Date.now() / 1000);
const HASH = /^[0-9a-f]{64}$/;

/** Registers a pool. The checks are those of the program's `create_pool` (bar the seed commitment). */
export function openPool(spec: PoolSpec, now = nowSeconds()): Pool {
  if (!/^\d+$/.test(spec.id) || BigInt(spec.id) >= 1n << 64n) throw new Error("the pool id must be a u64 in decimal");
  if (pools.has(spec.id)) throw new Error(`pool ${spec.id} already exists`);
  const valid =
    (spec.class === 0 || spec.class === 1) &&
    Number.isInteger(spec.band) && spec.band >= 1 && spec.band <= MAX_BAND &&
    Number.isInteger(spec.partySize) && spec.partySize >= 1 && spec.partySize <= MAX_PARTY_SIZE &&
    spec.entryLamports >= MIN_ENTRY_LAMPORTS &&
    Number.isInteger(spec.rakeBps) && spec.rakeBps >= 0 && spec.rakeBps <= MAX_RAKE_BPS &&
    Number.isInteger(spec.minParties) && spec.minParties >= MIN_PARTIES && spec.minParties <= 255;
  if (!valid) throw new Error("invalid pool parameters");
  if (!(spec.closesTs > now)) throw new Error("the closing time must be in the future");
  const pool: Pool = { ...spec, parties: new Map(), clearsPosted: 0 };
  pools.set(pool.id, pool);
  return pool;
}

export const listPools = (): Pool[] => [...pools.values()];
export const findPool = (id: string): Pool | undefined => pools.get(id);
/** For tests. */
export const resetPools = (): void => pools.clear();

/**
 * Seats a wallet in the party of a room, creating the party for its first member
 * (the program's `enter_party` and `join_party`). Throws when the program would refuse.
 */
export function seatMember(poolId: string, room: string, wallet: string, now = nowSeconds()): Party {
  const pool = pools.get(poolId);
  if (!pool) throw new Error("no such pool");
  if (now >= pool.closesTs) throw new Error("entries for this pool have closed");
  for (const other of pool.parties.values()) {
    if (other.members.includes(wallet)) throw new Error("this wallet is already in a party of this pool");
  }
  let party = pool.parties.get(room);
  if (!party) {
    party = { partyId: BigInt(pool.parties.size + 1), room, members: [], attempts: 0 };
    pool.parties.set(room, party);
  }
  if (party.members.length >= pool.partySize) throw new Error("this party is already full");
  party.members.push(wallet);
  return party;
}

export interface ClearReport {
  ticks: number;
  deaths: number;
  inputHash: string;
  stateHash: string;
  /** The wallets that played the run; they must be exactly the party's members. */
  wallets: string[];
}

/**
 * Records a verified clear for the party of a room and keeps its best (the program's `post_clear`).
 * Returns why a clear was not counted instead of throwing: a run that does not belong to a pool
 * is an ordinary thing, not an error.
 */
export function recordClear(poolId: string, room: string, report: ClearReport, now = nowSeconds()): { counted: boolean; best: boolean; reason?: string } {
  const skip = (reason: string) => ({ counted: false, best: false, reason });
  const pool = pools.get(poolId);
  if (!pool) return skip("no such pool");
  if (now >= pool.closesTs + CLEAR_WINDOW_SECONDS) return skip("the posting window has closed");
  const party = pool.parties.get(room);
  if (!party) return skip("this room has no party in the pool");
  if (party.members.length !== pool.partySize) return skip("the party never filled");
  const played = new Set(report.wallets);
  if (played.size !== party.members.length || !party.members.every((wallet) => played.has(wallet))) return skip("the run was not played by the party's members");
  if (!Number.isSafeInteger(report.ticks) || report.ticks <= 0 || !Number.isInteger(report.deaths) || report.deaths < 0 || report.deaths > 255) return skip("invalid clear");
  if (!HASH.test(report.inputHash) || !HASH.test(report.stateHash)) return skip("invalid hash");
  if (party.attempts >= MAX_ATTEMPTS) return skip("the party has used its three attempts");

  party.attempts += 1;
  // Every counted clear takes the pool's next sequence number, whether or not it is the best.
  pool.clearsPosted += 1;
  // Better means fewer ticks, then fewer deaths; an equal clear leaves the earlier one in place.
  const old = party.clear;
  const best = !old || report.ticks < old.ticks || (report.ticks === old.ticks && report.deaths < old.deaths);
  if (best) {
    party.clear = { ticks: report.ticks, deaths: report.deaths, attempt: party.attempts, inputHash: report.inputHash, stateHash: report.stateHash, seq: pool.clearsPosted };
  }
  return { counted: true, best };
}

/** What the pool would pay if it closed now. */
export function poolPayouts(pool: Pool): Payouts {
  return computePayouts(pool, [...pool.parties.values()]);
}

/** Lamports as a JSON number. Exact up to 2^53 lamports, about nine million SOL. */
function lamports(value: bigint): number {
  if (value > BigInt(Number.MAX_SAFE_INTEGER)) throw new Error("too many lamports for a JSON number");
  return Number(value);
}

/** One entry of `GET /api/pools` (contract C5). */
export function poolSummary(pool: Pool, now = nowSeconds()) {
  return {
    id: pool.id,
    rift: pool.rift,
    class: pool.class,
    band: pool.band,
    partySize: pool.partySize,
    entryLamports: lamports(pool.entryLamports),
    closesTs: pool.closesTs,
    parties: pool.parties.size,
    // "closed" will follow once pools are settled on-chain.
    state: now < pool.closesTs ? "open" : "settling",
  };
}

/** `GET /api/pools/:id` (contract C5): the pool, its standings, and the payouts as they stand. */
export function poolDetail(pool: Pool, now = nowSeconds()) {
  const payouts = poolPayouts(pool);
  const lineOf = new Map(payouts.parties.map((line) => [line.partyId, line]));
  const standings = [...pool.parties.values()]
    .map((party) => {
      const line = lineOf.get(party.partyId)!;
      return {
        partyId: party.partyId.toString(),
        room: party.room,
        members: party.members,
        full: line.full,
        rank: line.rank,
        ticks: party.clear?.ticks ?? null,
        deaths: party.clear?.deaths ?? null,
        attempts: party.attempts,
        lamports: lamports(line.lamports),
      };
    })
    // Ranked parties first, best first; the rest in the order they entered.
    .sort((a, b) => (a.rank || Infinity) - (b.rank || Infinity) || Number(BigInt(a.partyId) - BigInt(b.partyId)));
  return {
    ...poolSummary(pool, now),
    rakeBps: pool.rakeBps,
    minParties: pool.minParties,
    standings,
    payouts: {
      refund: payouts.refund,
      totalLamports: lamports(payouts.totalLamports),
      rakeLamports: lamports(payouts.rakeLamports),
      potLamports: lamports(payouts.potLamports),
      paidPlaces: payouts.paidPlaces,
      members: payouts.members.map((m) => ({ partyId: m.partyId.toString(), memberIndex: m.memberIndex, wallet: m.wallet, lamports: lamports(m.lamports) })),
    },
  };
}
