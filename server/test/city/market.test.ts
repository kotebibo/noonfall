// The market on the shard rail (C17, T-094): the trade gate; goods listed, bought in one ledger
// transaction and withdrawn; the fee destroyed (5%, 10% for a Dragonkin seller, at least 1);
// a relic traded for shards through list_item and settle_sale (40,000 pays 2,000 and banks
// 38,000); a crash between the buyer's debit and the transfer recovered from the chain to one
// consistent state; expiry; a seller's death closing its listings; and the seller's own page.

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { onItemEvent } from "../../src/city/city.ts";
import { feeOf } from "../../src/city/market.ts";
import { call, character, cityTest, post, type CityTest } from "./helpers.ts";

let t: CityTest;
let wall = 987_654 * 1_800_000 + 60_000;
const ringBell = () => Math.floor(wall / 1_800_000);
let settleFails = false;
const chain: { listed: Map<string, boolean>; owner: Map<string, string>; calls: string[] } = { listed: new Map(), owner: new Map(), calls: [] };
before(async () => {
  t = await cityTest({
    wall: () => wall,
    hooks: {
      listItemTx: async (owner, asset, _character, price, listingId) => {
        chain.calls.push(`list ${asset} ${price} ${listingId}`);
        return `LISTTX-${listingId}`;
      },
      settleSale: async (asset, buyer, listingId) => {
        chain.calls.push(`settle ${asset} ${buyer} ${listingId}`);
        if (settleFails) throw new Error("the cluster is down");
        chain.listed.set(asset, false);
        chain.owner.set(asset, buyer);
        return `SALE-${listingId}`;
      },
      delist: async (asset) => {
        chain.calls.push(`delist ${asset}`);
        chain.listed.set(asset, false);
        return `DELIST-${asset}`;
      },
      itemState: async (asset) => (chain.owner.has(asset) ? { owner: chain.owner.get(asset)!, listed: chain.listed.get(asset) ?? false } : null),
    },
  });
});
after(async () => {
  await t.close();
});

const DAY = 86_400;
function trader(asset: string, owner: string, extra = {}) {
  t.characters.set(asset, character(asset, owner, { bellsEntered: 30, rolledTs: Math.floor(wall / 1000) - 20 * DAY, ...extra }));
}
function fund(asset: string, shards: number) {
  t.app.ledger.write({ asset, delta: shards, name: "drop", key: `drop:${asset}:${shards}:${Math.random()}`, ref: "r" });
}
async function stock(asset: string, goods: { id: string; count: number }[]) {
  await call(t, "GET", `/api/characters/${asset}/city`);
  const row = t.app.city.store.get(asset)!;
  row.vault = goods;
  t.app.city.store.save(row);
}

test("the fee: 5% rounded down and at least 1; 10% for a Dragonkin seller", () => {
  assert.equal(feeOf(40_000, "human"), 2000);
  assert.equal(feeOf(39, "human"), 1);
  assert.equal(feeOf(1, "human"), 1);
  assert.equal(feeOf(40_000, "dragonkin"), 4000);
});

test("the trade gate binds sellers: 14 days, 24 Bells, 10 listings a week", async () => {
  trader("young", "w-young", { rolledTs: Math.floor(wall / 1000) - 3 * DAY });
  await stock("young", [{ id: "ration", count: 5 }]);
  const young = await post(t, "/api/characters/young/market", { id: "ration", count: 1, price: 10 }, "w-young");
  assert.deepEqual([young.status, young.body.error, young.body.condition], [409, "gate", "age"]);
  trader("idle", "w-idle", { bellsEntered: 3 });
  await stock("idle", [{ id: "ration", count: 5 }]);
  assert.equal((await post(t, "/api/characters/idle/market", { id: "ration", count: 1, price: 10 }, "w-idle")).body.condition, "bells");
  trader("busy", "w-busy");
  await stock("busy", [{ id: "ration", count: 20 }]);
  for (let i = 0; i < 10; i++) assert.equal((await post(t, "/api/characters/busy/market", { id: "ration", count: 1, price: 10 }, "w-busy")).status, 200);
  assert.equal((await post(t, "/api/characters/busy/market", { id: "ration", count: 1, price: 10 }, "w-busy")).body.condition, "listings");
  const page = await call(t, "GET", "/api/characters/busy/market");
  assert.deepEqual(page.body.gate, { ageDays: 20, bells: 30, listingsThisWeek: 10, open: false });
});

test("goods: listed at once, bought in one transaction (the buyer −price, the seller +price −fee), withdrawn to the vault", async () => {
  trader("grocer", "w-grocer");
  trader("drake", "w-drake", { race: "dragonkin" });
  trader("shopper", "w-shopper");
  await stock("grocer", [{ id: "small_draught", count: 6 }]);
  await stock("drake", [{ id: "flare", count: 3 }]);
  await call(t, "GET", "/api/characters/shopper/city");
  fund("shopper", 10_000);
  const tooMany = await post(t, "/api/characters/grocer/market", { id: "small_draught", count: 21, price: 100 }, "w-grocer");
  assert.deepEqual([tooMany.status, tooMany.body.error], [409, "stack"]);
  const listed = await post(t, "/api/characters/grocer/market", { id: "small_draught", count: 4, price: 2500 }, "w-grocer");
  assert.equal(listed.status, 200, JSON.stringify(listed.body));
  const listing = listed.body.listing as string;
  assert.match(listing, /^[0-9a-f]{16}$/);
  assert.deepEqual((listed.body.vault as { goods: unknown[] }).goods, [{ id: "small_draught", count: 2 }], "listed goods leave the vault");
  const board = await call(t, "GET", "/api/market?id=small_draught");
  assert.deepEqual((board.body.listings as { listing: string; price: number; fee: number; item: unknown }[]).map((l) => [l.listing, l.price, l.fee, l.item]), [[listing, 2500, 125, { id: "small_draught", count: 4 }]]);
  assert.equal((await post(t, `/api/market/${listing}/buy`, { character: "grocer" }, "w-grocer")).body.error, "own_listing");
  const bought = await post(t, `/api/market/${listing}/buy`, { character: "shopper" }, "w-shopper");
  assert.equal(bought.status, 200, JSON.stringify(bought.body));
  assert.equal(t.app.ledger.balance("shopper").balance, 7500);
  assert.equal(t.app.ledger.balance("grocer").balance, 2375);
  assert.deepEqual((bought.body.pack as { id: string; count: number }[]).find((h) => h.id === "small_draught"), { id: "small_draught", count: 4 });
  assert.equal((await post(t, `/api/market/${listing}/buy`, { character: "shopper" }, "w-shopper")).body.error, "closed");
  // A Dragonkin seller pays 10%; a withdrawn listing comes home to the vault.
  const flare = await post(t, "/api/characters/drake/market", { id: "flare", count: 3, price: 1000 }, "w-drake");
  const withdrawn = await call(t, "DELETE", `/api/market/${flare.body.listing}`, { request: crypto.randomUUID() }, "w-drake");
  assert.equal(withdrawn.status, 200, JSON.stringify(withdrawn.body));
  assert.deepEqual((withdrawn.body.vault as { goods: unknown[] }).goods, [{ id: "flare", count: 3 }]);
  const again = await post(t, "/api/characters/drake/market", { id: "flare", count: 1, price: 1000 }, "w-drake");
  await post(t, `/api/market/${again.body.listing}/buy`, { character: "shopper" }, "w-shopper");
  assert.equal(t.app.ledger.balance("drake").balance, 900);
  // The Assay House's search sells the history and the lowest asks.
  fund("shopper", 100);
  const search = await post(t, "/api/characters/shopper/search", { id: "small_draught" }, "w-shopper");
  assert.deepEqual((search.body.search as { sales: { price: number }[] }).sales.map((s) => s.price), [2500]);
});

test("two characters trade a relic for shards: list_item, settle_sale, the asset moves, the fee is destroyed", async () => {
  trader("finder", "w-finder");
  trader("collector", "w-collector");
  await call(t, "GET", "/api/characters/finder/city");
  await call(t, "GET", "/api/characters/collector/city");
  t.app.city.registry.add({ key: "Ring9311", asset: true, kind: "relic", id: "rimeseal_ring", pattern: null, tier: 4, number: 9311, wear: 80, durability: 80, state: "free", character: "finder", wallet: "w-finder", extra: {}, origin: {} }, "test");
  chain.owner.set("Ring9311", "w-finder");
  fund("collector", 50_000);
  const listed = await post(t, "/api/characters/finder/market", { asset: "Ring9311", price: 40_000 }, "w-finder");
  assert.equal(listed.status, 200, JSON.stringify(listed.body));
  const listing = listed.body.listing as string;
  assert.equal(listed.body.transaction, `LISTTX-${listing}`);
  assert.equal((await call(t, "GET", "/api/market?kind=relic")).body.listings instanceof Array && ((await call(t, "GET", "/api/market?kind=relic")).body.listings as unknown[]).length, 0, "open once ItemListed is seen");
  chain.listed.set("Ring9311", true);
  onItemEvent({ kind: "ItemListed", asset: "Ring9311", listing_id: listing, price: 40_000 });
  assert.equal(t.app.city.registry.get("Ring9311")!.state, "listed");
  const board = (await call(t, "GET", "/api/market?kind=relic")).body.listings as { listing: string; item: { asset: string; wear: number } }[];
  assert.deepEqual(board.map((l) => [l.listing, l.item.asset, l.item.wear]), [[listing, "Ring9311", 80]]);
  const buying = await post(t, `/api/market/${listing}/buy`, { character: "collector" }, "w-collector");
  assert.deepEqual([buying.status, buying.body.state], [202, "settling"]);
  await new Promise((r) => setTimeout(r, 20));
  assert.equal(t.app.ledger.balance("collector").balance, 10_000);
  assert.equal(t.app.ledger.balance("finder").balance, 38_000, "40,000 pays 2,000 and banks 38,000");
  const ring = t.app.city.registry.get("Ring9311")!;
  assert.deepEqual([ring.state, ring.wallet], ["free", "w-collector"]);
  const report = (await call(t, "GET", `/api/economy/week/${Math.floor(ringBell() / 336)}`)).body as { sinks: { market_fee: number }; transfers: { sale: number } };
  assert.ok(report.sinks.market_fee >= 2000);
  assert.ok(report.transfers.sale >= 40_000);
  const sales = (await call(t, "GET", "/api/characters/finder/market")).body.sales as { listing: string; net: number }[];
  assert.deepEqual(sales.map((s) => [s.listing, s.net]), [[listing, 38_000]]);
});

test("a crash between the buyer's debit and the transfer recovers from the chain to one consistent state", async () => {
  trader("seller2", "w-seller2");
  trader("buyer2", "w-buyer2");
  await call(t, "GET", "/api/characters/seller2/city");
  await call(t, "GET", "/api/characters/buyer2/city");
  fund("buyer2", 30_000);
  const sell = async (asset: string) => {
    t.app.city.registry.add({ key: asset, asset: true, kind: "relic", id: "rimeseal_ring", pattern: null, tier: 4, number: 9311, wear: 80, durability: 80, state: "free", character: "seller2", wallet: "w-seller2", extra: {}, origin: {} }, "test");
    chain.owner.set(asset, "w-seller2");
    const listed = await post(t, "/api/characters/seller2/market", { asset, price: 10_000 }, "w-seller2");
    chain.listed.set(asset, true);
    onItemEvent({ kind: "ItemListed", asset, listing_id: listed.body.listing });
    return listed.body.listing as string;
  };
  settleFails = true;
  const a = await sell("RingA");
  const b = await sell("RingB");
  const c = await sell("RingC");
  for (const l of [a, b, c]) assert.equal((await post(t, `/api/market/${l}/buy`, { character: "buyer2" }, "w-buyer2")).status, 202);
  await new Promise((r) => setTimeout(r, 20));
  assert.equal(t.app.ledger.balance("buyer2").balance, 0, "three legs held");
  assert.ok(["settling"].includes(t.app.city.market!.get(a)!.state));
  // The chain went on without us: A was sold to the buyer; B was delisted by its seller; C is still listed.
  chain.listed.set("RingA", false);
  chain.owner.set("RingA", "w-buyer2");
  chain.listed.set("RingB", false);
  settleFails = false;
  await t.app.city.sweep();
  assert.equal(t.app.city.market!.get(a)!.state, "sold");
  assert.equal(t.app.city.market!.get(b)!.state, "closed");
  assert.equal(t.app.city.market!.get(c)!.state, "sold", "C's settle_sale was sent again");
  assert.equal(t.app.ledger.balance("buyer2").balance, 10_000, "B's leg was reversed");
  assert.equal(t.app.ledger.balance("seller2").balance, 2 * 9500);
  await t.app.city.sweep();
  assert.equal(t.app.ledger.balance("seller2").balance, 2 * 9500, "settled once");
});

test("expiry after 336 Bells returns goods to the vault and delists an asset; a seller's death closes its listings first", async () => {
  trader("old", "w-old");
  await stock("old", [{ id: "bandage", count: 2 }]);
  const listed = await post(t, "/api/characters/old/market", { id: "bandage", count: 2, price: 50 }, "w-old");
  wall += 337 * 1_800_000;
  await t.app.city.sweep();
  assert.equal(t.app.city.market!.get(listed.body.listing as string)!.state, "closed");
  assert.deepEqual(t.app.city.store.get("old")!.vault, [{ id: "bandage", count: 2 }]);
  // A death: the listed goods come home first and the estate counts them.
  trader("mortal", "w-mortal", { rolledTs: Math.floor(wall / 1000) - 20 * DAY });
  await stock("mortal", [{ id: "great_draught", count: 1 }]);
  const l = await post(t, "/api/characters/mortal/market", { id: "great_draught", count: 1, price: 30_000 }, "w-mortal");
  assert.equal(l.status, 200, JSON.stringify(l.body));
  t.app.city.bank!.estates.death("mortal", "yeti", { inCity: false });
  assert.equal(t.app.city.market!.get(l.body.listing as string)!.state, "closed");
  assert.deepEqual(JSON.parse(t.app.city.bank!.estates.get("mortal")!.goods), [{ id: "great_draught", count: 1 }]);
});
