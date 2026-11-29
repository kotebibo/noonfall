// The wallet rail in the city (P7, T-146): an item asset listed for USDC or SOL with P7's 5% fee,
// goods refused off the shard rail, the rail's price limits, the board by rail, the buy route
// answering the buyer's buy_item and writing no ledger entry, ItemBought closing the listing and
// marking the asset railBought, the gate counting every rail, and a later shard sale of that
// asset crediting marked shards only.

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { onItemEvent } from "../../src/city/city.ts";
import { call, character, cityTest, post, randomUUID, type CityTest } from "./helpers.ts";

let t: CityTest;
const wall = 987_654 * 1_800_000 + 60_000;
const calls: string[] = [];
before(async () => {
  t = await cityTest({
    wall: () => wall,
    hooks: {
      listItemTx: async (_owner, asset, _character, price, listingId, rail) => {
        calls.push(`list ${asset} ${price} ${rail ?? "shards"}`);
        return `LISTTX-${listingId}`;
      },
      buyItemTx: async (buyer, asset) => {
        calls.push(`buy ${asset} ${buyer}`);
        return { transaction: `BUYTX-${asset}-${buyer}`, rail: "usdc", price: "0", fee: "0" };
      },
      settleSale: async (_asset, _buyer, listingId) => `SALE-${listingId}`,
      itemState: async () => null,
    },
  });
});
after(async () => {
  await t.close();
});

const DAY = 86_400;
function trader(asset: string, owner: string) {
  t.characters.set(asset, character(asset, owner, { bellsEntered: 30, rolledTs: Math.floor(wall / 1000) - 20 * DAY }));
}
function ring(key: string, holder: string, wallet: string) {
  t.app.city.registry.add({ key, asset: true, kind: "relic", id: "rimeseal_ring", pattern: null, tier: 4, number: 9311, wear: 80, durability: 80, state: "free", character: holder, wallet, extra: {}, origin: {} }, "test");
}

test("a USDC listing: P7's 5% fee, its board, the buyer's buy_item and no shards moved; ItemBought marks the asset railBought", async () => {
  trader("railseller", "w-railseller");
  trader("railbuyer", "w-railbuyer");
  await call(t, "GET", "/api/characters/railseller/city");
  await call(t, "GET", "/api/characters/railbuyer/city");
  ring("RailRing", "railseller", "w-railseller");
  const before = (await call(t, "GET", "/api/characters/railseller/market")).body.gate as { listingsThisWeek: number };
  const listed = await post(t, "/api/characters/railseller/market", { asset: "RailRing", price: 2_500_000, rail: "usdc" }, "w-railseller");
  assert.equal(listed.status, 200, JSON.stringify(listed.body));
  const listing = listed.body.listing as string;
  assert.equal(calls.at(-1), "list RailRing 2500000 usdc");
  const after = (await call(t, "GET", "/api/characters/railseller/market")).body.gate as { listingsThisWeek: number };
  assert.equal(after.listingsThisWeek, before.listingsThisWeek + 1, "the gate counts listings on every rail");
  onItemEvent({ kind: "ItemListed", asset: "RailRing", listing_id: listing, price: 2_500_000 });
  const shardsBoard = (await call(t, "GET", "/api/market?kind=relic")).body.listings as { listing: string }[];
  assert.ok(!shardsBoard.some((l) => l.listing === listing), "the shard board is C17's");
  const usdc = (await call(t, "GET", "/api/market?rail=usdc")).body.listings as { listing: string; rail: string; price: number; fee: number }[];
  assert.deepEqual(usdc.filter((l) => l.listing === listing).map((l) => [l.rail, l.price, l.fee]), [["usdc", 2_500_000, 125_000]]);
  assert.equal((await call(t, "GET", "/api/market?rail=gold")).status, 400);
  // The buy route answers the buyer's transaction; nothing is written to the ledger.
  const own = await post(t, `/api/market/${listing}/buy`, { wallet: "w-railseller" }, "w-railseller");
  assert.deepEqual([own.status, own.body.error], [409, "own_listing"]);
  const request = randomUUID();
  const bought = await post(t, `/api/market/${listing}/buy`, { wallet: "w-railbuyer" }, "w-railbuyer", request);
  assert.equal(bought.status, 200, JSON.stringify(bought.body));
  assert.deepEqual([bought.body.transaction, bought.body.rail], ["BUYTX-RailRing-w-railbuyer", "usdc"]);
  const again = await post(t, `/api/market/${listing}/buy`, { wallet: "w-railbuyer" }, "w-railbuyer", request);
  assert.deepEqual(again.body, bought.body, "a retried request answers the same");
  assert.equal(calls.filter((c) => c.startsWith("buy ")).length, 1);
  assert.equal(t.app.ledger.balance("railseller").balance, 0, "no shards move on the wallet rail");
  // The buyer signs; ItemBought closes the listing and marks the asset.
  onItemEvent({ kind: "ItemBought", asset: "RailRing", buyer: "w-railbuyer", seller: "w-railseller", rail: 2, price: 2_500_000n, fee: 125_000n, listing_id: listing, signature: "sig-buy" });
  assert.equal(t.app.city.market!.get(listing)!.state, "sold");
  const row = t.app.city.registry.get("RailRing")!;
  assert.deepEqual([row.state, row.wallet, row.extra.railBought], ["free", "w-railbuyer", true]);
  // Sold on later for shards, it credits its seller marked shards only (C14), so they never pay the Tithe.
  t.app.city.registry.update("RailRing", { character: "railbuyer" }, "test");
  trader("shardbuyer", "w-shardbuyer");
  await call(t, "GET", "/api/characters/shardbuyer/city");
  t.app.ledger.write({ asset: "shardbuyer", delta: 1_000, name: "drop", key: "drop:shardbuyer", ref: "r" });
  const relist = await post(t, "/api/characters/railbuyer/market", { asset: "RailRing", price: 1_000 }, "w-railbuyer");
  assert.equal(relist.status, 200, JSON.stringify(relist.body));
  onItemEvent({ kind: "ItemListed", asset: "RailRing", listing_id: relist.body.listing, price: 1_000 });
  const sale = await post(t, `/api/market/${relist.body.listing}/buy`, { character: "shardbuyer" }, "w-shardbuyer");
  assert.equal(sale.status, 202, JSON.stringify(sale.body));
  await new Promise((r) => setTimeout(r, 20));
  const balance = t.app.ledger.balance("railbuyer");
  assert.deepEqual([balance.balance, balance.earned], [1_000 - 50, 0], "the sale's 1,000 is marked; the fee comes out of it");
});

test("the rail's refusals: goods for shards only, SOL at least 1,000,000 lamports, USDC in whole cents", async () => {
  trader("railgoods", "w-railgoods");
  await call(t, "GET", "/api/characters/railgoods/city");
  const row = t.app.city.store.get("railgoods")!;
  row.vault = [{ id: "ration", count: 5 }];
  t.app.city.store.save(row);
  const goods = await post(t, "/api/characters/railgoods/market", { id: "ration", count: 1, price: 2_000_000, rail: "sol" }, "w-railgoods");
  assert.deepEqual([goods.status, goods.body.error], [409, "rail"]);
  ring("RailRing2", "railgoods", "w-railgoods");
  const cheap = await post(t, "/api/characters/railgoods/market", { asset: "RailRing2", price: 999_999, rail: "sol" }, "w-railgoods");
  assert.deepEqual([cheap.status, cheap.body.error], [409, "price"]);
  const odd = await post(t, "/api/characters/railgoods/market", { asset: "RailRing2", price: 15_000, rail: "usdc" }, "w-railgoods");
  assert.deepEqual([odd.status, odd.body.error], [409, "price"]);
  const bad = await post(t, "/api/characters/railgoods/market", { asset: "RailRing2", price: 15_000, rail: "gold" }, "w-railgoods");
  assert.equal(bad.status, 400);
  const sol = await post(t, "/api/characters/railgoods/market", { asset: "RailRing2", price: 2_000_000, rail: "sol" }, "w-railgoods");
  assert.equal(sol.status, 200, JSON.stringify(sol.body));
  assert.equal(t.app.city.market!.get(sol.body.listing as string)!.fee, 100_000, "5% of 2,000,000 lamports");
});
