import assert from "node:assert/strict";
import { test } from "node:test";
import {
  computePayouts,
  minimumPrize,
  paidPlaces,
  payoutOrder,
  placeWeight,
  prizeTable,
  splitAmongMembers,
  type Payouts,
  type PartyStanding,
  type PoolRules,
} from "../../src/chain/payout.ts";

const ENTRY = 50_000_000n; // 0.05 SOL per member, the Silver entry of the design note

const rules = (partySize: number, over: Partial<PoolRules> = {}): PoolRules => ({ partySize, entryLamports: ENTRY, rakeBps: 1_000, minParties: 4, ...over });

/** A party of `size` wallets; `clear` is [ticks, deaths, sequence number of verification]. */
function party(id: number, size: number, clear?: [number, number, number]): PartyStanding {
  const members = Array.from({ length: size }, (_, slot) => `wallet-${id}-${slot}`);
  return { partyId: BigInt(id), members, clear: clear && { ticks: clear[0], deaths: clear[1], seq: clear[2] } };
}

const sum = (values: bigint[]) => values.reduce((a, b) => a + b, 0n);
const partyLine = (result: Payouts, id: number) => result.parties.find((p) => p.partyId === BigInt(id))!;
const memberShares = (result: Payouts, id: number) => result.members.filter((m) => m.partyId === BigInt(id)).map((m) => m.lamports);
/** Party ids by rank, best first. */
const ranking = (result: Payouts) =>
  result.parties
    .filter((p) => p.rank > 0)
    .sort((a, b) => a.rank - b.rank)
    .map((p) => Number(p.partyId));
/** A member's share as a multiple of the entry, to two places (the note's "times entry" column). */
const timesEntry = (lamports: bigint) => Number((lamports * 100n + ENTRY / 2n) / ENTRY) / 100;

/** Everything the published rule promises, checked without reusing the code under test. */
function checkRule(pool: PoolRules, parties: PartyStanding[], result: Payouts): void {
  const size = BigInt(pool.partySize);
  const partyStake = size * pool.entryLamports;
  const total = sum(parties.map((p) => BigInt(p.members.length) * pool.entryLamports));
  const full = parties.filter((p) => p.members.length === pool.partySize);
  const cleared = full.filter((p) => p.clear);

  // The exact sum: what the program checks before it lets a pool close.
  assert.equal(result.totalLamports, total);
  assert.equal(sum(result.members.map((m) => m.lamports)) + result.rakeLamports, total, "paid + rake = stakes");

  // One line per member, in order, and a party's lines add up to the party's payout.
  assert.deepEqual(
    result.members.map((m) => [m.partyId, m.memberIndex, m.wallet]),
    parties.flatMap((p) => p.members.map((wallet, i) => [p.partyId, i, wallet])),
  );
  for (const p of parties) {
    const line = result.parties.find((x) => x.partyId === p.partyId)!;
    const shares = result.members.filter((m) => m.partyId === p.partyId).map((m) => m.lamports);
    assert.equal(sum(shares), line.lamports);
    // Equal shares; only the lowest slot may hold the lamports that did not divide.
    for (const share of shares.slice(1)) assert.equal(share, line.lamports / BigInt(shares.length));
    assert.ok(shares[0] - line.lamports / BigInt(shares.length) < BigInt(shares.length));
    // A party that never filled always gets exactly its stakes back.
    if (p.members.length !== pool.partySize) assert.deepEqual(shares, shares.map(() => pool.entryLamports));
  }

  assert.equal(result.refund, full.length < pool.minParties || cleared.length === 0);
  if (result.refund) {
    assert.equal(result.rakeLamports, 0n);
    assert.equal(result.paidPlaces, 0);
    for (const m of result.members) assert.equal(m.lamports, pool.entryLamports, "a refund returns every stake");
    return;
  }

  const fullStakes = partyStake * BigInt(full.length);
  assert.equal(result.rakeLamports, (fullStakes * BigInt(pool.rakeBps)) / 10_000n, "the program's rake formula");
  assert.equal(result.potLamports, fullStakes - result.rakeLamports);
  assert.ok(result.paidPlaces >= 1 && result.paidPlaces <= Math.min(cleared.length, Math.max(1, Math.round(0.2 * full.length))));

  // Ranks 1..n go to the parties with a clear, in the published order.
  const ranked = result.parties.filter((p) => p.rank > 0).sort((a, b) => a.rank - b.rank);
  assert.deepEqual(ranked.map((p) => p.rank), cleared.map((_, i) => i + 1));
  const clearOf = new Map(parties.map((p) => [p.partyId, p.clear]));
  for (let i = 1; i < ranked.length; i++) {
    const a = clearOf.get(ranked[i - 1].partyId)!;
    const b = clearOf.get(ranked[i].partyId)!;
    const key = (c: typeof a) => [c.ticks, c.deaths, c.seq];
    const [ka, kb] = [key(a), key(b)];
    const firstDifference = ka.findIndex((v, n) => v !== kb[n]);
    assert.ok(firstDifference >= 0 && ka[firstDifference] < kb[firstDifference], `rank ${i} is ahead of rank ${i + 1}`);
  }

  // Exactly the top places are paid, each at least 1.5 times its stake, in non-increasing order:
  // what `pay_out` checks on-chain.
  for (const line of result.parties) {
    if (!line.full) continue;
    const isPaid = line.rank >= 1 && line.rank <= result.paidPlaces;
    assert.equal(line.lamports > 0n, isPaid, `party ${line.partyId} rank ${line.rank}`);
    // (A single place takes the whole pot; that can only be below 1.5 times in a pool of one party.)
    if (isPaid && full.length > 1) assert.ok(line.lamports * 2n >= partyStake * 3n, "at least 1.5 times the party's stake");
  }
  for (let i = 1; i < result.paidPlaces; i++) assert.ok(ranked[i - 1].lamports >= ranked[i].lamports, "a better place is never paid less");
  assert.equal(sum(ranked.slice(0, result.paidPlaces).map((p) => p.lamports)), result.potLamports, "the paid places share the whole pot");
}

// The first four tests are the four pools of the design note "Payout Examples", lamport for lamport.
// The same figures for examples 3 and 4 are paid out on-chain by programs/noonfall/tests/pools.rs.

test("example 1, a refunded small pool: three parties of two", () => {
  const pool = rules(2);
  const parties = [party(1, 2, [5_000, 0, 1]), party(2, 2, [5_500, 1, 2]), party(3, 2, [6_100, 0, 3])];
  const result = computePayouts(pool, parties);
  checkRule(pool, parties, result);
  // N = 3 is under the minimum of four. All three cleared; it makes no difference.
  assert.equal(result.refund, true);
  assert.equal(result.rakeLamports, 0n);
  assert.equal(result.totalLamports, 300_000_000n);
  assert.deepEqual(result.members.map((m) => m.lamports), new Array(6).fill(ENTRY));
  // The fastest party is still ranked first; it just wins nothing.
  assert.deepEqual(ranking(result), [1, 2, 3]);
});

test("example 2, the smallest paid pool: four parties of three, one place takes the pot", () => {
  const pool = rules(3);
  const parties = [party(1, 3, [5_400, 1, 1]), party(2, 3, [5_000, 0, 2]), party(3, 3), party(4, 3)];
  const result = computePayouts(pool, parties);
  checkRule(pool, parties, result);
  assert.equal(result.refund, false);
  assert.equal(result.totalLamports, 600_000_000n);
  assert.equal(result.rakeLamports, 60_000_000n);
  assert.equal(result.potLamports, 540_000_000n);
  // k = min(2, max(1, 6 ÷ 5)) = 1; base 225,000,000 + rest 315,000,000 × 10,000 ÷ 10,000.
  assert.equal(result.paidPlaces, 1);
  assert.equal(minimumPrize(150_000_000n), 225_000_000n);
  assert.deepEqual(ranking(result), [2, 1]);
  assert.equal(partyLine(result, 2).lamports, 540_000_000n);
  assert.deepEqual(memberShares(result, 2), [180_000_000n, 180_000_000n, 180_000_000n]);
  assert.equal(timesEntry(180_000_000n), 3.6);
  // The second clearing party is paid nothing.
  for (const id of [1, 3, 4]) assert.equal(partyLine(result, id).lamports, 0n);
});

test("example 3, ten parties of five and an eleventh that never filled", () => {
  const pool = rules(5);
  // Seven clear; three never finish. The eleventh party has three of its five members at the close.
  const parties = Array.from({ length: 10 }, (_, i) => party(i + 1, 5, i < 7 ? [9_000 - i * 100, i % 3, i + 1] : undefined));
  parties.push(party(11, 3));
  const result = computePayouts(pool, parties);
  checkRule(pool, parties, result);
  // 2,650,000,000 in the account. The unfilled party gets its 150,000,000 back and is outside the
  // rake: 250,000,000 on the ten complete parties, leaving 2,250,000,000 for k = (10 + 2) ÷ 5 = 2.
  assert.equal(result.totalLamports, 2_650_000_000n);
  assert.equal(result.rakeLamports, 250_000_000n);
  assert.equal(result.potLamports, 2_250_000_000n);
  assert.equal(result.paidPlaces, 2);
  assert.deepEqual(memberShares(result, 11), [ENTRY, ENTRY, ENTRY]);
  assert.deepEqual(ranking(result), [7, 6, 5, 4, 3, 2, 1]);
  // base 375,000,000 each; rest 1,500,000,000 shared 10,000 : 5,000.
  assert.equal(partyLine(result, 7).lamports, 1_375_000_000n);
  assert.equal(partyLine(result, 6).lamports, 875_000_000n);
  assert.deepEqual(memberShares(result, 7), new Array(5).fill(275_000_000n));
  assert.deepEqual(memberShares(result, 6), new Array(5).fill(175_000_000n));
  assert.deepEqual([timesEntry(275_000_000n), timesEntry(175_000_000n)], [5.5, 3.5]);
  assert.equal(partyLine(result, 5).lamports, 0n, "third place is outside the top 20%");
  // paid 1,375,000,000 + 875,000,000 + 150,000,000 = 2,400,000,000, + rake 250,000,000 = every stake.
  assert.equal(1_375_000_000n + 875_000_000n + 150_000_000n + result.rakeLamports, result.totalLamports);
});

test("example 4, twenty-five parties of three with two ties and lamports that do not divide", () => {
  const pool = rules(3);
  // The top six clears of the note: [party, ticks, deaths, sequence of verification].
  const top: [number, number, number, number][] = [
    [3, 7_214, 0, 12], // fewest ticks
    [8, 7_390, 1, 40],
    [21, 7_902, 1, 31], // ties the next on ticks and deaths; verified earlier
    [5, 7_902, 1, 44],
    [17, 8_120, 0, 52], // ties the next on ticks; fewer deaths
    [1, 8_120, 2, 9], // unpaid although verified first: deaths are compared before the sequence
  ];
  const topIds = top.map(([id]) => id);
  // R = 19: these six, and thirteen slower ones.
  const others = Array.from({ length: 25 }, (_, i) => i + 1).filter((id) => !topIds.includes(id));
  const parties = [
    ...top.map(([id, ticks, deaths, seq]) => party(id, 3, [ticks, deaths, seq])),
    ...others.map((id, i) => party(id, 3, i < 13 ? [8_200 + i, 0, 60 + i] : undefined)),
  ].sort((a, b) => Number(a.partyId - b.partyId));
  const result = computePayouts(pool, parties);
  checkRule(pool, parties, result);

  assert.equal(result.totalLamports, 3_750_000_000n);
  assert.equal(result.rakeLamports, 375_000_000n);
  assert.equal(result.potLamports, 3_375_000_000n);
  assert.equal(result.paidPlaces, 5, "k = min(19, (25 + 2) ÷ 5)");
  assert.deepEqual(ranking(result).slice(0, 6), topIds);
  assert.equal(ranking(result).length, 19);

  // base 225,000,000; rest 2,250,000,000; ΣW = 10,000 + 5,000 + 3,333 + 2,500 + 2,000 = 22,833.
  assert.equal(sum([1, 2, 3, 4, 5].map(placeWeight)), 22_833n);
  // rest × W ÷ 22,833 per place; the five shares are 2 short of rest and those 2 go to first place.
  const shareOfRest = [985_415_845n, 492_707_922n, 328_439_101n, 246_353_961n, 197_083_169n];
  assert.equal(2_250_000_000n - sum(shareOfRest), 2n);
  const expected = [1_210_415_847n, 717_707_922n, 553_439_101n, 471_353_961n, 422_083_169n];
  assert.deepEqual(expected, shareOfRest.map((share, i) => 225_000_000n + share + (i === 0 ? 2n : 0n)));
  assert.deepEqual(topIds.slice(0, 5).map((id) => partyLine(result, id).lamports), expected);
  assert.equal(partyLine(result, 1).lamports, 0n, "sixth place is paid nothing");
  // The tie between ranks 3 and 4 is worth 82,085,140 to the party verified earlier.
  assert.equal(partyLine(result, 21).lamports - partyLine(result, 5).lamports, 82_085_140n);

  assert.deepEqual(memberShares(result, 3), [403_471_949n, 403_471_949n, 403_471_949n]);
  assert.deepEqual(memberShares(result, 8), [239_235_974n, 239_235_974n, 239_235_974n]);
  // Place 3 leaves 1 lamport after dividing by three and place 5 leaves 2: slot 0 gets them.
  assert.deepEqual(memberShares(result, 21), [184_479_701n, 184_479_700n, 184_479_700n]);
  assert.deepEqual(memberShares(result, 5), [157_117_987n, 157_117_987n, 157_117_987n]);
  assert.deepEqual(memberShares(result, 17), [140_694_391n, 140_694_389n, 140_694_389n]);
  // "What the examples show": first place 8.07 times the entry, the last paid place 2.81.
  assert.deepEqual([timesEntry(403_471_949n), timesEntry(140_694_389n)], [8.07, 2.81]);
  // The program's own checks: 5 prizes is within max(1, 27 ÷ 5); the smallest is at least 1.5 times.
  assert.ok(422_083_169n * 2n >= 150_000_000n * 3n);
});

test("an awkward entry: every amount rounds, four parties tie on ticks, two tie on ticks and deaths", () => {
  const pool = rules(3, { entryLamports: 33_333_333n });
  const parties = Array.from({ length: 25 }, (_, i) => party(i + 1, 3, [6_000 + i, 0, 1_000 + i]));
  // Five parties fight for the top, and four of them tie on ticks.
  parties[10] = party(11, 3, [5_000, 1, 100]); // the same ticks as 12 to 14, but a death
  parties[11] = party(12, 3, [5_000, 0, 200]); // no death, verified later than 13 and 14
  parties[12] = party(13, 3, [5_000, 0, 150]); // ties 14 on ticks and deaths, verified earlier
  parties[13] = party(14, 3, [5_000, 0, 151]);
  parties[14] = party(15, 3, [4_999, 3, 900]); // fewest ticks beats everything else
  const result = computePayouts(pool, parties);
  checkRule(pool, parties, result);

  assert.equal(result.paidPlaces, 5);
  assert.deepEqual(ranking(result).slice(0, 6), [15, 13, 14, 12, 11, 1]);
  // Stakes of 99,999,999 per party: the rake rounds down, and 1.5 times rounds up to 149,999,999.
  assert.equal(result.totalLamports, 2_499_999_975n);
  assert.equal(result.rakeLamports, 249_999_997n);
  assert.equal(result.potLamports, 2_249_999_978n);
  assert.equal(minimumPrize(99_999_999n), 149_999_999n);
  // rest = 1,499,999,983; the shares lose 3 lamports to rounding, which go to first place.
  assert.deepEqual(
    [15, 13, 14, 12, 11].map((id) => partyLine(result, id).lamports),
    [806_943_891n, 478_471_943n, 368_959_397n, 314_235_971n, 281_388_776n],
  );
  assert.deepEqual(memberShares(result, 15), [268_981_297n, 268_981_297n, 268_981_297n]);
  assert.deepEqual(memberShares(result, 13), [159_490_649n, 159_490_647n, 159_490_647n]);
  assert.deepEqual(memberShares(result, 11), [93_796_260n, 93_796_258n, 93_796_258n]);

  // The order the parties are listed in changes nothing.
  const reversed = computePayouts(pool, [...parties].reverse());
  const byWallet = (r: Payouts) => new Map(r.members.map((m) => [m.wallet, m.lamports]));
  assert.deepEqual(byWallet(reversed), byWallet(result));
});

test("a party that never filled gets its stakes back and pays no rake", () => {
  const pool = rules(2);
  const parties = [party(1, 2, [7_000, 0, 1]), party(2, 2), party(3, 2, [5_000, 0, 3]), party(4, 2, [6_000, 2, 2]), party(5, 1)];
  const result = computePayouts(pool, parties);
  checkRule(pool, parties, result);
  // Nine stakes are in the pool, but the rake is 10% of the eight that could play.
  assert.equal(result.refund, false);
  assert.equal(result.totalLamports, 450_000_000n);
  assert.equal(result.rakeLamports, 40_000_000n);
  assert.equal(result.potLamports, 360_000_000n);
  assert.deepEqual(memberShares(result, 5), [ENTRY]);
  assert.deepEqual(memberShares(result, 3), [180_000_000n, 180_000_000n]);
  assert.deepEqual({ ...partyLine(result, 5) }, { partyId: 5n, full: false, rank: 0, lamports: ENTRY });

  // It does not count towards the minimum either: three complete parties and one unfilled is a refund.
  const small = [party(1, 2, [7_000, 0, 1]), party(2, 2), party(3, 2), party(4, 1)];
  const refunded = computePayouts(pool, small);
  checkRule(pool, small, refunded);
  assert.equal(refunded.refund, true);
});

test("a pool where nobody cleared is refunded in full", () => {
  const pool = rules(4);
  const parties = [...Array.from({ length: 6 }, (_, i) => party(i + 1, 4)), party(7, 2)];
  const result = computePayouts(pool, parties);
  checkRule(pool, parties, result);
  assert.equal(result.refund, true);
  assert.equal(result.rakeLamports, 0n);
  assert.equal(result.potLamports, 0n);
  assert.equal(result.totalLamports, 26n * ENTRY);
  assert.deepEqual(ranking(result), []);
});

test("the sum is exact for every shape of pool", () => {
  let pools = 0;
  for (const partySize of [1, 2, 3, 4, 5]) {
    for (const fullParties of [1, 2, 3, 4, 5, 7, 8, 12, 13, 25, 40, 101, 523]) {
      for (const entryLamports of [1n, 7n, 33_333_333n, ENTRY, 999_999_999_999n]) {
        for (const rakeBps of [0, 1, 999, 1_000, 2_000]) {
          const pool: PoolRules = { partySize, entryLamports, rakeBps, minParties: 1 + (fullParties % 4) };
          // Every third party never clears, and one in seven never filled. Sequence numbers run
          // backwards, so the order of verification differs from the order of the list.
          const parties: PartyStanding[] = [];
          for (let i = 0; i < fullParties; i++) parties.push(party(i + 1, partySize, i % 3 === 2 ? undefined : [5_000 + ((i * 37) % 11), i % 4, fullParties - i]));
          if (partySize > 1) for (let i = 0; i < fullParties; i += 7) parties.push(party(10_000 + i, 1 + (i % (partySize - 1))));
          checkRule(pool, parties, computePayouts(pool, parties));
          pools++;
        }
      }
    }
  }
  assert.equal(pools, 5 * 13 * 5 * 5);
});

test("paid + rake = stakes for every pool from 4 to 500 parties of every size", () => {
  for (const partySize of [1, 2, 3, 4, 5]) {
    const pool = rules(partySize, { entryLamports: 10_000_007n });
    const parties: PartyStanding[] = [];
    for (let n = 1; n <= 500; n++) {
      // Two in three clear, and several tie on ticks.
      parties.push(party(n, partySize, n % 3 === 0 ? undefined : [7_000 + (n % 50), n % 2, n]));
      if (n < 4) continue;
      const result = computePayouts(pool, parties);
      const stakes = BigInt(n * partySize) * pool.entryLamports;
      assert.equal(result.refund, false);
      assert.equal(result.rakeLamports, stakes / 10n);
      assert.equal(result.members.reduce((total, m) => total + m.lamports, 0n) + result.rakeLamports, stakes, `${n} parties of ${partySize}`);
    }
  }
});

test("about the top 20% of complete parties are paid, and never fewer than one", () => {
  assert.deepEqual([1, 2, 3, 4, 7, 8, 10, 12, 13, 25, 100].map(paidPlaces), [1, 1, 1, 1, 1, 2, 2, 2, 3, 5, 20]);
  for (let n = 1; n <= 2_000; n++) assert.equal(paidPlaces(n), Math.max(1, Math.round(0.2 * n)));
});

test("the place weights are 10,000 ÷ place, rounded down", () => {
  assert.deepEqual([1, 2, 3, 4, 5, 6, 7].map(placeWeight), [10_000n, 5_000n, 3_333n, 2_500n, 2_000n, 1_666n, 1_428n]);
  assert.equal(placeWeight(10_000), 1n);
  assert.equal(placeWeight(10_001), 0n, "past place 10,000 a place gets only the base");
  assert.throws(() => placeWeight(0), /places start at 1/);
  // Many places still share the pot exactly, best first.
  const prizes = prizeTable(10n ** 12n, 1_000_000n, 120);
  assert.equal(prizes.length, 120);
  assert.equal(sum(prizes), 10n ** 12n);
  for (let i = 1; i < prizes.length; i++) assert.ok(prizes[i - 1] >= prizes[i]);
});

test("fewer places are paid when the pot cannot give each of them 1.5 times the stake", () => {
  const stake = 100n;
  assert.equal(minimumPrize(stake), 150n);
  assert.equal(minimumPrize(101n), 152n, "151.5 rounds up, so it is never below 1.5 times");
  // 400 covers two places at 150 but not three: rest 100 shared 10,000 : 5,000, 1 lamport to first.
  assert.deepEqual(prizeTable(400n, stake, 3), [217n, 183n]);
  // 290 covers one; 90 covers none, and the whole pot still goes to first place.
  assert.deepEqual(prizeTable(290n, stake, 3), [290n]);
  assert.deepEqual(prizeTable(90n, stake, 3), [90n]);

  // A pool that allows a single party (the program asks for at least four): the pot after the
  // rake is below 1.5 times its stake, and first place takes all of it.
  const pool = rules(3, { minParties: 1 });
  const result = computePayouts(pool, [party(1, 3, [5_000, 0, 1])]);
  assert.equal(result.refund, false);
  assert.equal(result.rakeLamports, 15_000_000n);
  assert.deepEqual(memberShares(result, 1), [45_000_000n, 45_000_000n, 45_000_000n]);
});

test("indivisible lamports go to the lowest slot", () => {
  assert.deepEqual(splitAmongMembers(10n, 3), [4n, 3n, 3n]);
  assert.deepEqual(splitAmongMembers(14n, 5), [6n, 2n, 2n, 2n, 2n]);
  assert.deepEqual(splitAmongMembers(15n, 5), [3n, 3n, 3n, 3n, 3n]);
  assert.deepEqual(splitAmongMembers(7n, 1), [7n]);
  // The worked split of the note "Program Instructions".
  assert.deepEqual(splitAmongMembers(553_439_101n, 3), [184_479_701n, 184_479_700n, 184_479_700n]);
});

test("the payout order pays first place in full first, then the other places, then the refunds", () => {
  const pool = rules(2);
  // Nine complete parties (two places) and two unfilled; party 6 is first, party 2 second.
  const parties = Array.from({ length: 9 }, (_, i) => party(i + 1, 2, [6_000 - (i === 5 ? 900 : i === 1 ? 800 : 0) + i, 0, i + 1]));
  parties.splice(3, 0, party(20, 1));
  parties.push(party(21, 1));
  const result = computePayouts(pool, parties);
  checkRule(pool, parties, result);
  const order = payoutOrder(result);
  assert.deepEqual(
    order.map((m) => [Number(m.partyId), m.memberIndex]),
    [[6, 0], [6, 1], [2, 0], [2, 1], [20, 0], [21, 0]],
  );
  assert.equal(sum(order.map((m) => m.lamports)) + result.rakeLamports, result.totalLamports, "nobody paid is left out");
  // In a refund every member gets a call, in the order given.
  const refund = computePayouts(rules(2, { minParties: 20 }), parties);
  assert.deepEqual(payoutOrder(refund).map((m) => m.wallet), refund.members.map((m) => m.wallet));
});

test("input the program could never produce is rejected", () => {
  const pool = rules(3);
  const ok = [party(1, 3, [5_000, 0, 1])];
  assert.throws(() => computePayouts(rules(6), ok), /party size/);
  assert.throws(() => computePayouts(rules(3, { entryLamports: 0n }), ok), /entry/);
  assert.throws(() => computePayouts(rules(3, { rakeBps: 2_001 }), ok), /rake/);
  assert.throws(() => computePayouts(rules(3, { minParties: 0 }), ok), /minimum/);
  assert.throws(() => computePayouts(pool, [party(1, 3), party(1, 3)]), /listed twice/);
  assert.throws(() => computePayouts(pool, [party(1, 4)]), /4 members/);
  assert.throws(() => computePayouts(pool, [party(1, 3), { partyId: 2n, members: ["wallet-1-0", "x", "y"] }]), /two parties/);
  assert.throws(() => computePayouts(pool, [party(1, 2, [5_000, 0, 1])]), /never filled/);
  assert.throws(() => computePayouts(pool, [party(1, 3, [0, 0, 1])]), /invalid clear/);
  assert.throws(() => computePayouts(pool, [party(1, 3, [5_000, 0, 0])]), /invalid clear/);
  assert.throws(() => computePayouts(pool, [party(1, 3, [5_000, 0, 4]), party(2, 3, [5_100, 0, 4])]), /sequence number 4/);
});
