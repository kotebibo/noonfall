// Dunmarrow II (C19, T-090): vault slots and the heirloom seal; a death's estate with C19's three
// worked vaults (open, sealed, and shards alone), the duty's rounding, the heir's next character
// claiming and redeeming, the forfeit at its first Tithe; the Guild's finds (Keep, Return, the
// sealed heirloom, the unchosen find returned at the finder's next descent, a failed release
// reversed); and a death in the city (onCharacterDied) taking the pack too.

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { onCharacterDied, type SettleRun } from "../../src/city/city.ts";
import { dutyOf } from "../../src/city/estate.ts";
import type { Held } from "../../src/city/state.ts";
import { call, character, cityTest, post, randomUUID, type CityTest } from "./helpers.ts";

let t: CityTest;
let release: (asset: string, to: string) => Promise<string>;
before(async () => {
  t = await cityTest({ hooks: { releaseItem: (asset, to) => release(asset, to) } });
});
after(async () => {
  await t.close();
});

function fund(asset: string, shards: number) {
  const run = randomUUID();
  t.app.ledger.write({ asset, delta: shards, name: "drop", key: `drop:${run}:${asset}`, ref: run });
}

async function seen(asset: string, owner: string, extra = {}) {
  t.characters.set(asset, character(asset, owner, extra));
  const state = await call(t, "GET", `/api/characters/${asset}/city`);
  assert.equal(state.status, 200);
}

function bank(asset: string, goods: Held[]) {
  const row = t.app.city.store.get(asset)!;
  row.vault = goods;
  t.app.city.store.save(row);
}

let runs = 0;
/** A Bell descent of one delver, settled; `alive` false kills it. */
async function descend(asset: string, alive: boolean, extra: Record<string, unknown> = {}): Promise<SettleRun> {
  const run: SettleRun = {
    runId: `run-${++runs}`,
    status: "verified",
    bell: 987_654 + runs,
    rift: 0,
    players: [{ slot: 0, character: asset, wallet: t.characters.get(asset)!.owner }],
    sheets: [{ asset, name: asset.toUpperCase(), race: t.characters.get(asset)!.race, class: "vanguard" }] as never,
    delvers: [{ slot: 0, asset, alive, shards: 0, goods: [], death: alive ? null : { tick: 4512, cause: "hoarfang" }, ...extra }],
  };
  await t.app.city.settleRun(run);
  if (!alive) t.characters.set(asset, character(asset, t.characters.get(asset)!.owner, { state: "dead" }));
  return run;
}

test("the duty is (A × 30 + 99) ÷ 100, rounded in the city's favour", () => {
  assert.equal(dutyOf(100_000), 30_000);
  assert.equal(dutyOf(4321), 1297);
  assert.equal(dutyOf(1), 1);
  assert.equal(dutyOf(0), 0);
  assert.equal(dutyOf(3), 1);
  assert.equal(dutyOf(4), 2);
});

test("vault slots: 10 more for 20,000 (Barbarians 25,000), up to 60", async () => {
  await seen("slots", "w-slots", { race: "barbarian" });
  fund("slots", 100_000);
  for (const expected of [40, 50, 60]) {
    const r = await post(t, "/api/characters/slots/vault/slots", {}, "w-slots");
    assert.equal(r.status, 200);
    assert.equal((r.body.vault as { slots: number }).slots, expected);
  }
  assert.equal(t.app.ledger.balance("slots").balance, 25_000);
  const full = await post(t, "/api/characters/slots/vault/slots", {}, "w-slots");
  assert.deepEqual([full.status, full.body.error], [409, "not_sold"]);
});

test("the heirloom: sealed for 1,000, replacing any other, unsealed free; a sealed piece is never sold", async () => {
  await seen("keeper", "w-keeper");
  fund("keeper", 5000);
  const make = () => t.app.city.registry.add({ asset: false, kind: "equipment", id: "head", pattern: "mail", tier: 1, number: 41, wear: 300, durability: 300, state: "vault", character: "keeper", wallet: "w-keeper", extra: {}, origin: {} }, "test");
  const a = make();
  const b = make();
  bank("keeper", [{ ref: a.key }, { ref: b.key }]);
  const sealed = await post(t, "/api/characters/keeper/heirloom", { ref: a.key }, "w-keeper");
  assert.equal(sealed.status, 200);
  assert.equal(sealed.body.heirloom, a.key);
  assert.equal((await post(t, "/api/characters/keeper/sell", { ref: a.key }, "w-keeper")).body.error, "held");
  await post(t, "/api/characters/keeper/heirloom", { ref: b.key }, "w-keeper");
  assert.equal(t.app.city.registry.get(a.key)!.heirloom, false, "the seal moved");
  assert.equal(t.app.city.registry.get(b.key)!.heirloom, true);
  const unsealed = await post(t, "/api/characters/keeper/heirloom", {}, "w-keeper");
  assert.equal(unsealed.body.heirloom, null);
  assert.equal(t.app.ledger.balance("keeper").balance, 3000, "two seals, a free unseal");
  assert.equal((await post(t, "/api/characters/keeper/heirloom", { id: "axe_shield" }, "w-keeper")).body.error, "bound");
});

test("C19's sealed vault: 5,000 shards and goods at 95,000 owe 30,000; the heir's next character redeems the 25,000 and gets the goods", async () => {
  await seen("brannoc", "w-line");
  fund("brannoc", 5000);
  // Goods at 95,000 at assay: a grand draught (60,000), two great (15,000 each) and two medium (2,500 each).
  const goods: Held[] = [{ id: "grand_draught", count: 1 }, { id: "great_draught", count: 2 }, { id: "medium_draught", count: 2 }];
  bank("brannoc", goods);
  await descend("brannoc", false);
  const estate = t.app.city.bank!.estates.get("brannoc")!;
  assert.deepEqual([estate.state, estate.assayed, estate.duty, estate.owed, estate.heir], ["sealed", 100_000, 30_000, 25_000, null]);
  assert.equal(t.app.ledger.balance("brannoc").balance, 0, "every shard went to the duty");
  assert.equal(t.app.ledger.entry("death:brannoc:duty")!.delta, -5000);
  // The wallet's next character, once it has its class, is the heir's character.
  await seen("brannoc-ii", "w-line");
  const inheritance = await call(t, "GET", "/api/characters/brannoc-ii/inheritance");
  assert.deepEqual(inheritance.body, [{ from: "brannoc", name: "BRANNOC", state: "sealed", owed: 25_000, goods, returned: [], forfeitAt: 12 }]);
  fund("brannoc-ii", 20_000);
  const short = await post(t, "/api/characters/brannoc-ii/inheritance/redeem", { from: "brannoc" }, "w-line");
  assert.deepEqual([short.status, short.body.error, short.body.need], [409, "short", 25_000]);
  fund("brannoc-ii", 10_000);
  const redeemed = await post(t, "/api/characters/brannoc-ii/inheritance/redeem", { from: "brannoc" }, "w-line");
  assert.equal(redeemed.status, 200, JSON.stringify(redeemed.body));
  assert.equal(redeemed.body.balance, 5000);
  assert.deepEqual((redeemed.body.vault as { goods: Held[] }).goods, goods);
  assert.equal(t.app.city.bank!.estates.get("brannoc")!.state, "open");
  assert.deepEqual((await call(t, "GET", "/api/characters/brannoc-ii/inheritance")).body, []);
});

test("C19's open vault: 40,000 shards and goods at 60,000 pay 30,000 and pass 10,000 and every good to the heir's living character", async () => {
  await seen("heir-living", "w-other");
  await seen("rich", "w-rich", { heir: "w-other" });
  fund("rich", 40_000);
  bank("rich", [{ id: "grand_draught", count: 1 }]);
  await descend("rich", false);
  const estate = t.app.city.bank!.estates.get("rich")!;
  assert.deepEqual([estate.state, estate.duty, estate.heir], ["open", 30_000, "heir-living"]);
  assert.equal(t.app.ledger.balance("rich").balance, 0);
  assert.equal(t.app.ledger.balance("heir-living").balance, 10_000);
  assert.deepEqual(t.app.city.store.get("heir-living")!.vault, [{ id: "grand_draught", count: 1 }]);
  const legs = [t.app.ledger.entry("death:rich:inheritance")!, t.app.ledger.entry("death:rich:inheritance:heir-living")!];
  assert.deepEqual(legs.map((e) => [e.name, e.class, e.delta]), [["inheritance", "transfer", -10_000], ["inheritance", "transfer", 10_000]]);
});

test("C19's shards alone: 4,321 pay 1,297 and 3,024 wait for the heir's next character", async () => {
  await seen("small", "w-small");
  fund("small", 4321);
  await descend("small", false);
  assert.equal(t.app.city.bank!.estates.get("small")!.state, "waiting");
  assert.equal(t.app.ledger.balance("small").balance, 3024, "kept for the heir");
  await seen("small-ii", "w-small");
  assert.equal(t.app.ledger.balance("small-ii").balance, 3024);
  assert.equal(t.app.ledger.balance("small").balance, 0);
  assert.equal(t.app.city.bank!.estates.get("small")!.state, "open");
});

test("a sealed vault still sealed at the heir's character's 12th entered Bell is forfeited, its goods destroyed", async () => {
  await seen("doomed", "w-forfeit");
  const piece = t.app.city.registry.add({ asset: false, kind: "equipment", id: "head", pattern: "mail", tier: 1, number: 41, wear: 300, durability: 300, state: "vault", character: "doomed", wallet: "w-forfeit", extra: {}, origin: {} }, "test");
  bank("doomed", [{ ref: piece.key }, { id: "grand_draught", count: 1 }]);
  await descend("doomed", false);
  assert.equal(t.app.city.bank!.estates.get("doomed")!.state, "sealed");
  await seen("doomed-ii", "w-forfeit");
  const heir = t.app.city.store.get("doomed-ii")!;
  heir.bells = 10;
  t.app.city.store.save(heir);
  await descend("doomed-ii", true);
  assert.equal(t.app.city.bank!.estates.get("doomed")!.state, "sealed", "11 Bells: still waiting");
  await descend("doomed-ii", true);
  assert.equal(t.app.city.store.get("doomed-ii")!.bells, 12);
  assert.equal(t.app.city.bank!.estates.get("doomed")!.state, "forfeit");
  assert.equal(t.app.city.registry.get(piece.key)!.state, "lost");
  assert.equal((await post(t, "/api/characters/doomed-ii/inheritance/redeem", { from: "doomed" }, "w-forfeit")).body.error, "unknown");
});

test("the Guild's finds: Keep pays 10% of assay, Return earns 2% and waits for the heir, a sealed heirloom only returns, the unchosen return at the next descent", async () => {
  await seen("fallen", "w-fallen");
  await seen("mate", "w-mate");
  fund("mate", 1000);
  await descend("fallen", false);
  const make = () => t.app.city.registry.add({ asset: false, kind: "equipment", id: "body", pattern: "mail", tier: 2, number: 40, wear: 200, durability: 400, state: "pack", character: "fallen", wallet: "w-fallen", extra: {}, origin: {} }, "test");
  const bank = t.app.city.bank!;
  // Assay of a tier-2 mail body: 3 × 600 ÷ 2 = 900; Keep 90, bounty 18.
  const kept = bank.hold({ dead: "fallen", finder: "mate", finderWallet: "w-mate", item: make().key, isAsset: false, runId: "r-f" });
  const returned = bank.hold({ dead: "fallen", finder: "mate", finderWallet: "w-mate", item: make().key, isAsset: false, runId: "r-f" });
  const heirloom = bank.hold({ dead: "fallen", finder: "mate", finderWallet: "w-mate", item: make().key, isAsset: false, heirloom: true, runId: "r-f" });
  const unchosen = bank.hold({ dead: "fallen", finder: "mate", finderWallet: "w-mate", item: make().key, isAsset: false, runId: "r-f" });
  const state = await call(t, "GET", "/api/characters/mate/city");
  assert.equal((state.body.finds as unknown[]).length, 4);
  assert.deepEqual((state.body.finds as { keep: number; bounty: number }[])[0], { id: kept, item: bank.find(kept)!.item, from: "fallen", name: "FALLEN", assay: 900, keep: 90, bounty: 18, heirloom: false });
  assert.ok((state.body.pieces as Record<string, unknown>)[bank.find(kept)!.item]);
  const k = await post(t, `/api/characters/mate/finds/${kept}`, { keep: true }, "w-mate");
  assert.equal(k.status, 200, JSON.stringify(k.body));
  assert.ok((k.body.pack as { ref?: string }[]).some((h) => h.ref === bank.find(kept)!.item));
  const r = await post(t, `/api/characters/mate/finds/${returned}`, { keep: false }, "w-mate");
  assert.equal(r.status, 200);
  assert.equal(t.app.ledger.balance("mate").balance, 1000 - 90 + 18);
  assert.equal((await post(t, `/api/characters/mate/finds/${heirloom}`, { keep: true }, "w-mate")).body.error, "held");
  assert.equal((await post(t, `/api/characters/mate/finds/${kept}`, { keep: false }, "w-mate")).body.error, "unknown", "chosen once");
  // The finder's next descent returns what it did not choose.
  await descend("mate", true);
  assert.equal(bank.find(heirloom)!.state, "returned");
  assert.equal(bank.find(unchosen)!.state, "returned");
  // The dead one's heir redeems a returned good at 10% of its assay.
  await seen("fallen-ii", "w-fallen");
  fund("fallen-ii", 500);
  const view = (await call(t, "GET", "/api/characters/fallen-ii/inheritance")).body as unknown as { returned: { id: number; fee: number }[] }[];
  assert.deepEqual(view[0].returned.map((x) => x.fee), [90, 90, 90]);
  const red = await post(t, "/api/characters/fallen-ii/inheritance/redeem", { item: returned }, "w-fallen");
  assert.equal(red.status, 200, JSON.stringify(red.body));
  assert.equal(red.body.balance, 410);
  assert.equal(bank.find(returned)!.state, "redeemed");
});

test("Keep of an item asset: the duty, then release_item; a failed release reverses the duty (502 chain)", async () => {
  await seen("ghost", "w-ghost");
  await seen("taker", "w-taker");
  fund("taker", 50_000);
  await descend("ghost", false);
  const ring = t.app.city.registry.add({ key: "RingAsset111", asset: true, kind: "relic", id: "rimeseal_ring", pattern: null, tier: 4, number: 9311, wear: 60, durability: 80, state: "guild", character: null, wallet: "w-ghost", extra: {}, origin: {} }, "test");
  const id = t.app.city.bank!.hold({ dead: "ghost", finder: "taker", finderWallet: "w-taker", item: ring.key, isAsset: true, runId: "r-g" });
  release = async () => {
    throw new Error("the cluster is down");
  };
  const failed = await post(t, `/api/characters/taker/finds/${id}`, { keep: true }, "w-taker");
  assert.deepEqual([failed.status, failed.body.error], [502, "chain"]);
  assert.equal(t.app.ledger.balance("taker").balance, 50_000, "the 2,000 duty was reversed");
  assert.equal(t.app.city.bank!.find(id)!.state, "held");
  release = async (asset, to) => `sig-${asset}-${to}`;
  const ok = await post(t, `/api/characters/taker/finds/${id}`, { keep: true }, "w-taker");
  assert.equal(ok.status, 200, JSON.stringify(ok.body));
  assert.equal(ok.body.tx, "sig-RingAsset111-w-taker");
  assert.equal(t.app.ledger.balance("taker").balance, 48_000, "10% of the ring's 20,000 assay");
  const row = t.app.city.registry.get("RingAsset111")!;
  assert.deepEqual([row.state, row.wallet], ["free", "w-taker"]);
});

test("a death in the city (onCharacterDied): the pack's goods join the estate, the bound kit does not", async () => {
  await seen("condemned", "w-cond");
  fund("condemned", 1000);
  await post(t, "/api/characters/condemned/buy", { id: "small_draught", count: 1 }, "w-cond");
  await onCharacterDied("condemned", "tithe", "sig-condemn");
  const estate = t.app.city.bank!.estates.get("condemned")!;
  // 200 shards and a small draught at 400: A = 600, duty 180.
  assert.deepEqual(JSON.parse(estate.goods), [{ id: "small_draught", count: 1 }]);
  assert.deepEqual([estate.assayed, estate.duty, estate.state, estate.signature], [600, 180, "waiting", "sig-condemn"]);
  await onCharacterDied("condemned", "tithe", "sig-condemn");
  assert.equal(t.app.ledger.entries("condemned").filter((e) => e.name === "death_duty").length, 1, "a death settles once");
  assert.equal((await post(t, "/api/characters/condemned/buy", { id: "ration" }, "w-cond")).body.error, "dead");
});
