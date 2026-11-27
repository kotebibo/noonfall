// The published payout rule for a rift-pass pool, in whole lamports (design notes `_canon`,
// section 11, and "Payout Examples").
//
// It is a pure function of what is on-chain: the pool's rules and, for every party, its members
// and its best verified clear. Anyone can read the `RiftPool` and `PartyEntry` accounts, run this
// file and get the same amounts the server paid. There is no floating point anywhere in it, and
// every division rounds down.
//
// The rule. S is a complete party's stake (party size × entry), N the number of complete parties.
//  1. A party that never reached the pool's party size could not play. Its members get their
//     stakes back in full, always, and that money is outside N, the ranking, the pot and the rake.
//  2. With N below the pool's minimum, or with no verified clear at all, every stake is returned
//     and no rake is taken (`refund` is true).
//  3. Otherwise rake = N × S × rake_bps ÷ 10,000, and the pot is N × S − rake.
//  4. Parties with a clear are ranked by fewest ticks, then fewer deaths, then earlier
//     verification (the clear's sequence number in the pool; then the lower party id, which
//     only matters for input the program could not produce).
//  5. k = min(ranked parties, max(1, (N + 2) ÷ 5)) places are paid: the top 20%, rounded to nearest.
//  6. Every paid place first gets base = (3 × S + 1) ÷ 2, 1.5 times its stake rounded up. While
//     the pot cannot give k places the base, k is reduced; if it cannot even give one, first
//     place takes the whole pot. (Neither can happen on-chain, where a pool has at least four
//     parties and at most a 20% rake.)
//  7. The rest, pot − k × base, is shared by weight W(place) = 10,000 ÷ place:
//     place i gets base + rest × W(i) ÷ ΣW. The lamports lost to rounding go to first place.
//  8. A party's payout is split equally among its members; lamports that do not divide go to
//     the lowest slot (member index 0, the wallet that created the party).
//
// The program checks the outcome. `close_pool` fails unless paid + rake equals the stakes
// exactly, with the same rake (programs/noonfall/src/state.rs, `RiftPool::rake`), and `pay_out`
// checks the refunds, the equal split, the 1.5 times floor, the number of paid places, that
// first place is the pool's best clear and that no prize is above it.

/** The parts of a `RiftPool` account the payout depends on. */
export interface PoolRules {
  /** Members per party, 1 to 5. */
  partySize: number;
  /** The stake of one member. */
  entryLamports: bigint;
  /** The house's share of the complete parties' stakes, in basis points (at most 2,000). */
  rakeBps: number;
  /** With fewer complete parties than this the pool is refunded. The program asks for at least 4. */
  minParties: number;
}

/** A party's best verified clear, as stored in its `PartyEntry` account. */
export interface Clear {
  ticks: number;
  deaths: number;
  /** The clear's place in the pool's order of verification, from 1 (`best_seq` on-chain). */
  seq: number;
}

/** One `PartyEntry` account. */
export interface PartyStanding {
  partyId: bigint;
  /** Wallets in on-chain member order. Fewer than the pool's party size means it never filled. */
  members: string[];
  clear?: Clear;
}

export interface MemberPayout {
  partyId: bigint;
  /** The member's slot in the party; slot 0 takes the lamports that do not divide. */
  memberIndex: number;
  wallet: string;
  /** What this member receives; 0 means there is no `pay_out` for them. */
  lamports: bigint;
}

export interface PartyPayout {
  partyId: bigint;
  /** Did the party reach the pool's party size? */
  full: boolean;
  /** 1 for the best clear, 2 for the next, and so on; 0 for a party without a clear. */
  rank: number;
  /** What the party receives in all: a prize, its stakes back, or nothing. */
  lamports: bigint;
}

export interface Payouts {
  /** The `refund` argument of `close_pool`: every stake goes back and no rake is taken. */
  refund: boolean;
  /** Every stake in the pool (`total_lamports` on-chain). */
  totalLamports: bigint;
  /** What the house keeps; the program moves it to the authority at the close. */
  rakeLamports: bigint;
  /** What the paid places share: the complete parties' stakes minus the rake. 0 for a refund. */
  potLamports: bigint;
  /** How many places are paid. 0 for a refund. */
  paidPlaces: number;
  /** One line per party, in the order they were given. */
  parties: PartyPayout[];
  /** One line per member of every party, in the order given. Sums, with the rake, to the stakes. */
  members: MemberPayout[];
}

export const MAX_PARTY_SIZE = 5;
export const MAX_RAKE_BPS = 2_000;
const BPS = 10_000n;

const sum = (values: bigint[]): bigint => values.reduce((a, b) => a + b, 0n);

/** The weight of a paid place: 10,000 ÷ place, rounded down (10,000, 5,000, 3,333, 2,500, 2,000, ...). */
export function placeWeight(place: number): bigint {
  if (!Number.isSafeInteger(place) || place < 1) throw new Error("placeWeight: places start at 1");
  return 10_000n / BigInt(place);
}

/** How many places a pool with this many complete parties pays: N ÷ 5 rounded to nearest, at least one. */
export function paidPlaces(fullParties: number): number {
  // round(n ÷ 5) = floor((n + 2) ÷ 5) for whole n: the fraction is never exactly one half.
  return Math.max(1, Math.floor((fullParties + 2) / 5));
}

/** 1.5 times a party's total stake, rounded up to a whole lamport so it is never below 1.5 times. */
export function minimumPrize(partyStake: bigint): bigint {
  return (partyStake * 3n + 1n) / 2n;
}

/** Best first: fewest ticks, then fewer deaths, then earlier verification, then the lower party id. */
export function compareClears(a: PartyStanding, b: PartyStanding): number {
  const x = a.clear!;
  const y = b.clear!;
  if (x.ticks !== y.ticks) return x.ticks - y.ticks;
  if (x.deaths !== y.deaths) return x.deaths - y.deaths;
  if (x.seq !== y.seq) return x.seq - y.seq;
  return a.partyId < b.partyId ? -1 : a.partyId > b.partyId ? 1 : 0;
}

/**
 * Lamports per paid place, best first. The amounts sum to `pot` exactly.
 * `places` is how many the rule wants to pay; fewer are paid if the pot cannot give
 * every one of them 1.5 times the party's stake.
 */
export function prizeTable(pot: bigint, partyStake: bigint, places: number): bigint[] {
  const base = minimumPrize(partyStake);
  let k = places;
  while (k > 1 && base * BigInt(k) > pot) k--;
  // One place takes the whole pot: base + rest × W(1) ÷ W(1), or all of it if the pot is below the base.
  if (k <= 1) return [pot];

  const rest = pot - base * BigInt(k);
  const weights = Array.from({ length: k }, (_, i) => placeWeight(i + 1));
  const weightSum = sum(weights);
  const prizes = weights.map((weight) => base + (rest * weight) / weightSum);
  prizes[0] += pot - sum(prizes); // the lamports lost to rounding go to first place
  return prizes;
}

/** Splits a party's payout among its members: equal parts, with the indivisible lamports to index 0. */
export function splitAmongMembers(lamports: bigint, members: number): bigint[] {
  const each = lamports / BigInt(members);
  const shares = new Array<bigint>(members).fill(each);
  shares[0] += lamports - each * BigInt(members);
  return shares;
}

function fail(message: string): never {
  throw new Error(`computePayouts: ${message}`);
}

function checkInput(pool: PoolRules, parties: PartyStanding[]): void {
  if (!Number.isInteger(pool.partySize) || pool.partySize < 1 || pool.partySize > MAX_PARTY_SIZE) fail("party size must be 1 to 5");
  if (typeof pool.entryLamports !== "bigint" || pool.entryLamports <= 0n) fail("the entry must be a positive bigint");
  if (!Number.isInteger(pool.rakeBps) || pool.rakeBps < 0 || pool.rakeBps > MAX_RAKE_BPS) fail("the rake must be 0 to 2,000 basis points");
  if (!Number.isInteger(pool.minParties) || pool.minParties < 1) fail("the minimum number of parties must be at least 1");

  const ids = new Set<bigint>();
  const wallets = new Set<string>();
  const seqs = new Set<number>();
  for (const party of parties) {
    if (ids.has(party.partyId)) fail(`party ${party.partyId} is listed twice`);
    ids.add(party.partyId);
    if (party.members.length < 1 || party.members.length > pool.partySize) fail(`party ${party.partyId} has ${party.members.length} members`);
    for (const wallet of party.members) {
      // The program makes this impossible (the Membership account), so it means bad input.
      if (wallets.has(wallet)) fail(`wallet ${wallet} is in two parties`);
      wallets.add(wallet);
    }
    if (party.clear) {
      if (party.members.length !== pool.partySize) fail(`party ${party.partyId} never filled but has a clear`);
      const { ticks, deaths, seq } = party.clear;
      if (![ticks, deaths, seq].every(Number.isSafeInteger) || ticks <= 0 || deaths < 0 || seq < 1) fail(`party ${party.partyId} has an invalid clear`);
      // Every clear posted takes the next number of its pool, so two bests never share one.
      if (seqs.has(seq)) fail(`two clears have the sequence number ${seq}`);
      seqs.add(seq);
    }
  }
}

/**
 * Who is paid what when a pool closes. The amounts in `members`, plus `rakeLamports`, equal
 * `totalLamports` exactly; the function throws rather than return anything else.
 */
export function computePayouts(pool: PoolRules, parties: PartyStanding[]): Payouts {
  checkInput(pool, parties);

  const entry = pool.entryLamports;
  const partyStake = entry * BigInt(pool.partySize);
  const stakeOf = (party: PartyStanding) => entry * BigInt(party.members.length);
  const totalLamports = sum(parties.map(stakeOf));

  const full = parties.filter((party) => party.members.length === pool.partySize);
  const ranking = full.filter((party) => party.clear).sort(compareClears);
  const rankOf = new Map(ranking.map((party, i) => [party.partyId, i + 1]));
  const refund = full.length < pool.minParties || ranking.length === 0;

  let rakeLamports = 0n;
  let potLamports = 0n;
  let prizes: bigint[] = [];
  if (!refund) {
    const fullStakes = partyStake * BigInt(full.length);
    rakeLamports = (fullStakes * BigInt(pool.rakeBps)) / BPS;
    potLamports = fullStakes - rakeLamports;
    prizes = prizeTable(potLamports, partyStake, Math.min(ranking.length, paidPlaces(full.length)));
  }

  const partyLines: PartyPayout[] = [];
  const memberLines: MemberPayout[] = [];
  for (const party of parties) {
    const isFull = party.members.length === pool.partySize;
    const rank = rankOf.get(party.partyId) ?? 0;
    // A refund and a party that never filled both mean: the stakes go back as they came.
    // Otherwise a paid place gets its prize and every other complete party gets nothing.
    const lamports = refund || !isFull ? stakeOf(party) : rank >= 1 && rank <= prizes.length ? prizes[rank - 1] : 0n;
    partyLines.push({ partyId: party.partyId, full: isFull, rank, lamports });
    splitAmongMembers(lamports, party.members.length).forEach((share, memberIndex) => {
      memberLines.push({ partyId: party.partyId, memberIndex, wallet: party.members[memberIndex], lamports: share });
    });
  }

  // The same check the program makes at the close. Never return amounts that would fail it.
  const paid = sum(memberLines.map((line) => line.lamports));
  if (paid + rakeLamports !== totalLamports) {
    fail(`payouts ${paid} plus rake ${rakeLamports} do not equal the stakes ${totalLamports}`);
  }

  return { refund, totalLamports, rakeLamports, potLamports, paidPlaces: prizes.length, parties: partyLines, members: memberLines };
}

/**
 * The `pay_out` calls that settle a pool, in an order the program accepts: the prizes by place,
 * so that first place is paid in full before any other prize, then every stake given back.
 * Members who receive nothing get no call.
 */
export function payoutOrder(payouts: Payouts): MemberPayout[] {
  const partyOf = new Map(payouts.parties.map((line) => [line.partyId, line]));
  const place = (line: MemberPayout): number => {
    const party = partyOf.get(line.partyId)!;
    return !payouts.refund && party.full && party.rank > 0 ? party.rank : Number.MAX_SAFE_INTEGER;
  };
  return payouts.members
    .filter((line) => line.lamports > 0n)
    .map((line, i) => ({ line, i }))
    .sort((a, b) => place(a.line) - place(b.line) || a.i - b.i)
    .map(({ line }) => line);
}
