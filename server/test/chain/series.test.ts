// The pool series of Rift Passes (T-174): the launch's four pools a day, the add rule (a neighbour
// averaging 12 or more complete parties over 7 days), the retire rule (refunded on 4 of the last 7;
// never a launch kind), the job's idempotent creation and its reading of closed days, the devnet
// guard, and entries refused once the server's simulation moved past a pool's.
import assert from "node:assert/strict";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, test } from "node:test";
import { ChainRefusal } from "../../src/chain/characters.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { pools, useChain } from "../../src/chain/hooks.ts";
import { IDL_FEATURES, poolAddress } from "../../src/chain/layout.ts";
import { LAUNCH, PoolSeries, SERIES, TIER_LAMPORTS, kindId, neighbours, nextKinds, parseKind, type DayResult } from "../../src/chain/series.ts";
import { PoolService } from "../../src/chain/pools.ts";
import { config } from "../../src/config.ts";
import { character, funded, levelTwo } from "./helpers.ts";

afterEach(() => useChain(undefined));

const launch = LAUNCH.map(kindId);
const days = (kind: string, from: number, complete: number, refund = false): DayResult[] =>
  Array.from({ length: 7 }, (_, i) => ({ day: from + i, kind, complete, refund }));

test("the launch: four kinds, band I, the Rimehollow, sizes 1 and 3, Copper and Silver", () => {
  assert.deepEqual(launch, ["r1-b1-s1-copper", "r1-b1-s1-silver", "r1-b1-s3-copper", "r1-b1-s3-silver"]);
  assert.deepEqual(parseKind("r1-b1-s3-silver"), { rift: 1, band: 1, size: 3, tier: "silver" });
  assert.deepEqual(neighbours(parseKind("r1-b1-s3-silver")).map(kindId).sort(), ["r1-b1-s1-silver", "r1-b1-s3-copper", "r1-b1-s3-gold", "r1-b1-s5-silver", "r6-b2-s3-silver"]);
});

test("the add rule: a neighbour averaging 12 or more complete parties over all of the last 7 days", () => {
  assert.deepEqual(nextKinds(launch, days("r1-b1-s3-copper", 10, 11), 17).added, [], "an average of 11 adds nothing");
  const busy = nextKinds(launch, days("r1-b1-s3-copper", 10, 12), 17);
  assert.deepEqual(busy.added, ["r1-b1-s5-copper", "r6-b2-s3-copper"], "12 adds its neighbours not yet running");
  assert.deepEqual(nextKinds(launch, days("r1-b1-s3-copper", 10, 30).slice(1), 17).added, [], "six days on record is not a week");
});

test("the retire rule: an added kind that refunded on 4 of its last 7; launch kinds always stay", () => {
  const added = "r1-b1-s5-copper";
  const mixed = [...days(added, 20, 5, false).slice(0, 3), ...days(added, 23, 0, true).slice(0, 4)];
  assert.deepEqual(nextKinds([...launch, added], mixed, 27).retired, [added]);
  const three = [...days(added, 20, 5, false).slice(0, 4), ...days(added, 24, 0, true).slice(0, 3)];
  assert.deepEqual(nextKinds([...launch, added], three, 27).retired, [], "3 of 7 keeps it");
  assert.deepEqual(nextKinds(launch, days("r1-b1-s1-copper", 20, 0, true), 27).retired, [], "a launch kind is never retired");
});

function world() {
  const fake = new FakeChain({ features: IDL_FEATURES, now: 20_000 * SERIES.day + 3_600 });
  const dir = mkdtempSync(join(tmpdir(), "noonfall-series-"));
  const svc = useChain(fake, { revealWaitMs: 0, log: () => {}, pools: { stateFile: join(dir, "pools.json"), secret: Buffer.from("series test secret") } })!;
  return { fake, svc, dir, series: new PoolSeries(pools(), { stateFile: join(dir, "series.json"), log: () => {} }) };
}

test("the job opens today's four pools once, open 24 hours at their tier's entry, then reads each closed day", async () => {
  const w = world();
  const first = await w.series.tick();
  assert.equal(first.created.length, 4);
  assert.deepEqual((await w.series.tick()).created, [], "a second round the same day opens nothing");
  const opened = await Promise.all(first.created.map((id) => pools().pool(BigInt(id))));
  assert.deepEqual(opened.map((p) => [p!.band, p!.rift_id, p!.party_size, p!.entry_lamports, Number(p!.closes_ts)]).sort(),
    [[1, 1, 1, TIER_LAMPORTS.copper, 20_001 * SERIES.day], [1, 1, 1, TIER_LAMPORTS.silver, 20_001 * SERIES.day],
      [1, 1, 3, TIER_LAMPORTS.copper, 20_001 * SERIES.day], [1, 1, 3, TIER_LAMPORTS.silver, 20_001 * SERIES.day]].sort());
  // The next day: no party came, the crank settles each as a refund, and the job records it.
  w.fake.clock = 20_001 * SERIES.day + 7_200 + 3_600;
  await pools().settleDue();
  const next = await w.series.tick();
  assert.equal(next.created.length, 4, "the next day's four");
  const history = w.series.history();
  assert.equal(history.length, 4);
  assert.ok(history.every((r) => r.day === 20_000 && r.complete === 0 && r.refund), JSON.stringify(history));
  // The state outlives a restart.
  const again = new PoolSeries(pools(), { stateFile: join(w.dir, "series.json"), log: () => {} });
  assert.deepEqual((await again.tick()).created, []);
});

test("the series runs on devnet only", async () => {
  const fake = new FakeChain({ features: IDL_FEATURES });
  Object.defineProperty(fake, "cluster", { value: "mainnet-beta" });
  const svc = useChain(fake, { revealWaitMs: 0, log: () => {}, pools: { stateFile: join(mkdtempSync(join(tmpdir(), "noonfall-series-")), "pools.json"), secret: Buffer.from("x") } })!;
  const series = new PoolSeries(new PoolService(svc, { stateFile: join(mkdtempSync(join(tmpdir(), "noonfall-series-")), "p.json"), secret: Buffer.from("x") }), { stateFile: join(mkdtempSync(join(tmpdir(), "noonfall-series-")), "s.json") });
  await assert.rejects(series.tick(), (err: ChainRefusal) => err.status === 409);
});

test("with the series on, a pool whose simulation the server moved past refuses entries", async () => {
  const fake = new FakeChain({ features: IDL_FEATURES });
  const svc = useChain(fake, { revealWaitMs: 0, log: () => {} })!;
  const dir = mkdtempSync(join(tmpdir(), "noonfall-series-"));
  const strict = new PoolService(svc, { stateFile: join(dir, "pools.json"), secret: Buffer.from("strict"), refuseMovedSim: true, log: () => {} });
  const { poolId } = await strict.create({ rift: 1, band: 1, partySize: 1, entryLamports: 10_000_000n, closesTs: fake.clock + 3_600, simVersion: config.simVersion - 1 });
  const owner = funded(fake);
  const asset = await character({ fake, svc, logs: [] }, owner, "alive");
  levelTwo(fake, asset);
  await assert.rejects(strict.entryTransaction(poolId, { room: "ABCD", wallet: owner.publicKey.toBase58(), character: asset }),
    (err: ChainRefusal) => err.status === 409 && /judged by simulation/.test(err.message));
  const lenient = new PoolService(svc, { stateFile: join(dir, "pools.json"), secret: Buffer.from("strict"), refuseMovedSim: false, log: () => {} });
  assert.ok((await lenient.entryTransaction(poolId, { room: "ABCD", wallet: owner.publicKey.toBase58(), character: asset })).transaction);
  assert.ok(await fake.getAccount(poolAddress(fake.programId, BigInt(poolId))));
});
