// The calendar and the Tithe (C18, T-092): a character reaching its 12th entered Bell pays at the
// Noonfall; C18's worked grace (48,000 owed with 41,000 earned: 52,800, then 57,600 paid with
// 600 left); the end of grace barred while TITHE_CONDEMN is off and condemned on chain when it
// is on; the race rates; deferrals (an Elf's year paid with the next as one entry, no deferral
// for a Human); Dragonkin recorded with 0; a death in the due descent owing nothing; a death
// in grace paying from its estate; the desk's view and its refusals.

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import type { SettleRun } from "../../src/city/city.ts";
import { titheSettings } from "../../src/city/tithe.ts";
import { call, character, cityTest, post, randomUUID, type CityTest } from "./helpers.ts";

let t: CityTest;
const recorded: [string, number, number, boolean][] = [];
const condemned: string[] = [];
before(async () => {
  t = await cityTest({
    hooks: {
      recordTithe: async (asset, year, amount, deferred) => {
        recorded.push([asset, year, amount, deferred]);
        return `tx-${asset}-${year}`;
      },
      condemn: async (asset) => {
        condemned.push(asset);
        return `condemn-${asset}`;
      },
    },
  });
});
after(async () => {
  titheSettings.condemn = false;
  await t.close();
});

async function seen(asset: string, race: string, bells: number) {
  t.characters.set(asset, character(asset, `w-${asset}`, { race, bellsEntered: bells }));
  assert.equal((await call(t, "GET", `/api/characters/${asset}/city`)).status, 200);
}

let runs = 0;
/** One settled Bell descent: the delver banks `shards` (board 400 × its modifier is taken after). */
async function bell(asset: string, shards: number, alive = true): Promise<void> {
  const c = t.characters.get(asset)!;
  const run: SettleRun = {
    runId: `tithe-${++runs}`,
    status: "verified",
    bell: 987_700 + runs,
    rift: 0,
    players: [{ slot: 0, character: asset, wallet: c.owner }],
    sheets: [{ asset, name: asset, race: c.race, class: "vanguard" }] as never,
    delvers: [{ slot: 0, asset, alive, shards, goods: [], death: alive ? null : { tick: 100, cause: "yeti" } }],
  };
  await t.app.city.settleRun(run);
  await t.app.city.sweep();
}

const balance = (asset: string) => t.app.ledger.balance(asset).balance;

test("a Human reaches its 12th entered Bell and pays 48,000 at the Noonfall; record_tithe follows", async () => {
  await seen("payer", "human", 11);
  t.app.ledger.write({ asset: "payer", delta: 60_000, name: "drop", key: `drop:x:payer`, ref: "x" });
  const before = (await call(t, "GET", "/api/characters/payer/tithe")).body;
  assert.deepEqual([before.year, before.bellsEntered, before.dueAt, before.bellsLeft, before.rate, before.amount, before.deferralsLeft, before.debt], [1, 11, 12, 1, 80, 48_000, 0, null]);
  await bell("payer", 400);
  assert.equal(balance("payer"), 12_000);
  assert.equal(t.app.ledger.entry("tithe:payer:1")!.delta, -48_000);
  assert.deepEqual(recorded.at(-1), ["payer", 1, 48_000, false]);
  const view = (await call(t, "GET", "/api/characters/payer/tithe")).body;
  assert.deepEqual([view.year, view.dueAt, view.amount], [2, 24, 72_000]);
  assert.deepEqual(view.paid, [{ year: 1, amount: 48_000, bell: t.app.city.bell(), tx: "tx-payer-1" }]);
});

test("C18's worked grace: 48,000 owed with 41,000 earned; 52,800 at Bell 13; 57,600 at Bell 14, paid with 600 left", async () => {
  await seen("grace", "human", 11);
  t.app.ledger.write({ asset: "grace", delta: 41_000, name: "drop", key: "drop:y:grace", ref: "y" });
  await bell("grace", 400);
  let view = (await call(t, "GET", "/api/characters/grace/tithe")).body;
  assert.deepEqual([view.year, view.owedYear, view.amount, view.dueAt], [2, 1, 48_000, 12]);
  assert.deepEqual(view.debt, { amount: 48_000, grace: 0, condemnAfter: 14, year: 1 });
  assert.equal(balance("grace"), 41_000);
  await bell("grace", 4000 + 400);
  view = (await call(t, "GET", "/api/characters/grace/tithe")).body;
  assert.deepEqual(view.debt, { amount: 52_800, grace: 1, condemnAfter: 14, year: 1 });
  await bell("grace", 13_200 + 400);
  assert.equal(balance("grace"), 600, "58,200 earned paid 57,600");
  assert.equal(t.app.ledger.entry("tithe:grace:1")!.delta, -57_600);
  assert.equal((await call(t, "GET", "/api/characters/grace/tithe")).body.debt, null);
});

test("the end of grace: barred from Bells while TITHE_CONDEMN is off, and free again once paid", async () => {
  await seen("debtor", "barbarian", 11);
  for (let i = 0; i < 3; i++) await bell("debtor", 500);
  const view = (await call(t, "GET", "/api/characters/debtor/tithe")).body;
  assert.equal(view.barred, true);
  assert.deepEqual(view.debt, { amount: 86_400, grace: 2, condemnAfter: 14, year: 1 }, "72,000 for a Barbarian, +20%");
  assert.equal(condemned.includes("debtor"), false);
  const room = await call(t, "POST", "/api/rooms", { bell: t.app.city.bell() + 1, character: "debtor" }, "w-debtor");
  assert.deepEqual([room.status, room.body.error], [409, "tithe"]);
  const short = await post(t, "/api/characters/debtor/tithe/pay", {}, "w-debtor");
  assert.deepEqual([short.status, short.body.error, short.body.need], [409, "short", 86_400]);
  t.app.ledger.write({ asset: "debtor", delta: 90_000, name: "drop", key: "drop:z:debtor", ref: "z" });
  const paid = await post(t, "/api/characters/debtor/tithe/pay", {}, "w-debtor");
  assert.equal(paid.status, 200, JSON.stringify(paid.body));
  assert.equal(balance("debtor"), 3600);
  assert.equal(t.app.city.tithes!.barred("debtor"), false);
  await t.app.city.sweep();
  assert.deepEqual(recorded.at(-1), ["debtor", 1, 86_400, false]);
});

test("with TITHE_CONDEMN on, a character that fails grace is condemned on chain with the Tithe as its cause", async () => {
  titheSettings.condemn = true;
  try {
    await seen("doomed", "human", 11);
    t.app.ledger.write({ asset: "doomed", delta: 10_000, name: "drop", key: "drop:d:doomed", ref: "d" });
    for (let i = 0; i < 3; i++) await bell("doomed", 400);
    assert.deepEqual(condemned, ["doomed"]);
    const estate = t.app.city.bank!.estates.get("doomed")!;
    assert.deepEqual([estate.cause, estate.signature], ["tithe", "condemn-doomed"]);
    // The estate paid the open debt first (C19 step 2): every shard went to the Tithe.
    assert.equal(t.app.ledger.entry("death:doomed:tithe")!.delta, -10_000);
    assert.equal(balance("doomed"), 0);
  } finally {
    titheSettings.condemn = false;
  }
});

test("deferrals: an Elf defers year 1 and pays 60,000 and 90,000 as one entry at its 24th Bell; a Human has none", async () => {
  await seen("elf", "elf", 5);
  assert.equal((await post(t, "/api/characters/elf/tithe/defer", {}, "w-elf")).status, 200);
  t.characters.get("elf")!.bellsEntered = 11;
  const row = t.app.city.store.get("elf")!;
  row.bells = 11;
  t.app.city.store.save(row);
  await bell("elf", 0);
  assert.deepEqual(recorded.at(-1), ["elf", 1, 0, true]);
  let view = (await call(t, "GET", "/api/characters/elf/tithe")).body;
  assert.deepEqual([view.deferred, view.deferralsLeft, view.amount], [{ year: 1, amount: 60_000 }, 2, 150_000]);
  assert.equal((await post(t, "/api/characters/elf/tithe/defer", {}, "w-elf")).status, 200, "year 2 may be deferred");
  const again = await post(t, "/api/characters/elf/tithe/defer", {}, "w-elf");
  assert.equal(again.status, 200, "asking twice for one year is the same deferral");
  t.app.ledger.write({ asset: "elf", delta: 200_000, name: "drop", key: "drop:e:elf", ref: "e" });
  t.app.city.store.save({ ...t.app.city.store.get("elf")!, bells: 23 });
  // Year 2 was asked deferred too: T(1) is paid alone and T(2) is deferred.
  await bell("elf", 400);
  assert.equal(t.app.ledger.entry("tithe:elf:1")!.delta, -60_000);
  view = (await call(t, "GET", "/api/characters/elf/tithe")).body;
  assert.deepEqual([view.deferred, view.deferralsLeft], [{ year: 2, amount: 90_000 }, 1]);
  await seen("human", "human", 3);
  const none = await post(t, "/api/characters/human/tithe/defer", {}, "w-human");
  assert.deepEqual([none.status, none.body.error], [409, "not_sold"]);
});

test("a Dragonkin's year is recorded with 0 and no entry; a death in the due descent owes nothing", async () => {
  await seen("drake", "dragonkin", 11);
  t.app.ledger.write({ asset: "drake", delta: 1000, name: "drop", key: "drop:k:drake", ref: "k" });
  await bell("drake", 0);
  assert.deepEqual(recorded.at(-1), ["drake", 1, 0, false]);
  assert.equal(t.app.ledger.entry("tithe:drake:1"), undefined);
  await seen("fallen", "dwarf", 11);
  t.app.ledger.write({ asset: "fallen", delta: 100_000, name: "drop", key: "drop:f:fallen", ref: "f" });
  await bell("fallen", 0, false);
  assert.equal(t.app.ledger.entry("tithe:fallen:1"), undefined);
  assert.equal(t.app.ledger.entry("death:fallen:tithe"), undefined);
});

test("a death in grace: the estate pays the open debt from its shards, then its goods at assay, highest first", async () => {
  await seen("broke", "dwarf", 11);
  await bell("broke", 400);
  const row = t.app.city.store.get("broke")!;
  row.vault = [{ id: "grand_draught", count: 1 }, { id: "small_draught", count: 3 }];
  t.app.city.store.save(row);
  t.app.ledger.write({ asset: "broke", delta: 5000, name: "drop", key: `drop:${randomUUID()}:broke`, ref: "b" });
  await bell("broke", 400, false);
  // Debt 60,000 × 110% = 66,000: 5,000 shards, then the grand draught (60,000 at assay) covers it, no change.
  assert.equal(t.app.ledger.entry("death:broke:tithe")!.delta, -5000);
  const estate = t.app.city.bank!.estates.get("broke")!;
  assert.deepEqual(JSON.parse(estate.goods), [{ id: "small_draught", count: 3 }]);
  assert.deepEqual(JSON.parse(estate.tithe_goods), [{ id: "grand_draught", count: 1 }]);
});


test("a deferred year carried into debt keeps the combined amount and owed year", async () => {
  await seen("deferred-debt", "elf", 11);
  assert.equal((await post(t, "/api/characters/deferred-debt/tithe/defer", {}, "w-deferred-debt")).status, 200);
  await bell("deferred-debt", 0);
  t.app.city.store.save({ ...t.app.city.store.get("deferred-debt")!, bells: 23 });
  await bell("deferred-debt", 0);
  const view = (await call(t, "GET", "/api/characters/deferred-debt/tithe")).body;
  assert.deepEqual([view.year, view.owedYear, view.amount, view.dueAt], [3, 2, 150_000, 24]);
  assert.deepEqual(view.debt, { amount: 150_000, grace: 0, condemnAfter: 26, year: 2 });
});
