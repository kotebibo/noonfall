// The item registry (C16's off-chain half, C11 M3; T-093): a Rimehollow relic from result.json to
// a registry row, a mint (ItemMinted names its address), its wear from the next result, a mend,
// the final break burning it; a tier-1 find into the pack; a dead carrier's piece to the Guild;
// a lost piece burnt; an owed find minted by a later record of its wallet; repairs and their
// limit; salvage; an asset sold to the Assay House credited when its burn is seen; and the
// relay's relic_pick stamp.

import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { after, before, test } from "node:test";
import { onItemEvent, type SettleRun } from "../../src/city/city.ts";
import { itemName, itemRef } from "../../src/city/items.ts";
import { relicPickStamp, wardenRollStamp } from "../../src/net/stamps.ts";
import { call, character, cityTest, post, randomUUID, type CityTest } from "./helpers.ts";

let t: CityTest;
let purse = 0;
const burnTx: string[] = [];
before(async () => {
  t = await cityTest({
    hooks: {
      purseLamports: async () => purse,
      ownerBurnTx: async (owner, asset, why) => {
        burnTx.push(`${owner}:${asset}:${why}`);
        return "BASE64TX";
      },
    },
  });
});
after(async () => {
  await t.close();
});

const W = "w-items";
function fund(asset: string, shards: number) {
  const run = randomUUID();
  t.app.ledger.write({ asset, delta: shards, name: "drop", key: `drop:${run}:${asset}`, ref: run });
}

let n = 0;
function run(over: Partial<SettleRun> & { delvers: unknown[]; items: unknown[] }, assets: string[], sheets?: unknown[]): SettleRun {
  return {
    runId: `items-${++n}`,
    status: "verified",
    bell: 0,
    rift: 1,
    players: assets.map((character, slot) => ({ slot, character, wallet: t.characters.get(character)!.owner })),
    sheets: (sheets ?? assets.map((asset) => ({ asset, race: "dwarf", class: "vanguard", items: [] }))) as never,
    ...over,
  };
}

test("names and ItemRefs by C16's identity table", () => {
  assert.deepEqual(itemRef({ id: "rimeseal_ring" }), { kind: 2, number: 9311, pattern: 0, tier: 4 });
  assert.equal(itemName({ id: "rimeseal_ring" }), "№9311 Rimeseal Ring");
  assert.deepEqual(itemRef({ id: "body", pattern: "mail", tier: 2 }), { kind: 1, number: 40, pattern: 2, tier: 2 });
  assert.equal(itemName({ id: "body", pattern: "mail", tier: 2 }), "Mail body II");
  assert.deepEqual(itemRef({ id: "riftkey", rift: "rimehollow" }), { kind: 3, number: 1, pattern: 0, tier: 0 });
  assert.equal(itemName({ id: "riftkey", rift: "rimehollow" }), "Riftkey of the Rimehollow");
  assert.equal(itemRef({ id: "body", pattern: "silk", tier: 2 }), undefined);
});

test("a Rimehollow relic: result.json to a registry row to a minted asset; its wear from the next result; a mend; the final break burns", async () => {
  t.characters.set("holder", character("holder", W));
  await call(t, "GET", "/api/characters/holder/city");
  // The warden's relic, carried out by the living holder (C11 M3: a find, from -1, holder 0).
  const found = run({ delvers: [{ slot: 0, asset: "holder", alive: true, shards: 0, goods: [] }], items: [{ id: "rimeseal_ring", asset: null, from: -1, index: -1, holder: 0, taken: -1, wear: 80, wearSpent: 0 }] }, ["holder"]);
  const actions = await t.app.city.settleRun(found);
  assert.deepEqual(actions, { holder: [{ action: 1, item: { kind: 2, number: 9311, pattern: 0, tier: 4 }, descents: 0, place: 0, name: "№9311 Rimeseal Ring" }] });
  assert.equal(t.app.city.registry.get(`find:${found.runId}:holder:0`)!.state, "pending");
  // record_descent mints it: the indexer names its address.
  onItemEvent({ kind: "ItemMinted", asset: "RingAddr1", character: "holder", descents: 3, place: 0, owner: W, signature: "sig-mint" });
  const minted = t.app.city.registry.get("RingAddr1")!;
  assert.deepEqual([minted.state, minted.wallet, minted.wear, minted.durability, minted.origin.descent, minted.signatures], ["free", W, 80, 80, 3, ["sig-mint"]]);
  assert.equal(t.app.city.registry.get(`find:${found.runId}:holder:0`), undefined);
  // Worn into the next descent and carried out with 57 left: the registry follows C11's counter.
  const worn = await call(t, "PUT", "/api/characters/holder/loadout", { worn: { trinket1: { asset: "RingAddr1" } }, pack: [] }, W);
  assert.equal(worn.status, 200, JSON.stringify(worn.body));
  const sheet = { asset: "holder", race: "dwarf", class: "vanguard", items: [{ id: "axe_shield", count: 1, slot: "weapon" }, { id: "plain_clothes", count: 1, slot: "body" }, { id: "rimeseal_ring", count: 1, slot: "trinket1", asset: "RingAddr1", wear: 80 }] };
  const carried = run({ delvers: [{ slot: 0, asset: "holder", alive: true, shards: 0, goods: [] }], items: [{ id: "rimeseal_ring", asset: "RingAddr1", from: 0, index: 2, holder: 0, taken: -1, wear: 57, wearSpent: 23 }] }, ["holder"], [sheet]);
  assert.deepEqual((await t.app.city.settleRun(carried)).holder, [{ action: 3, item: { kind: 0, number: 0, pattern: 0, tier: 0 }, descents: 0, place: 0, name: "" }]);
  assert.equal(t.app.city.registry.get("RingAddr1")!.wear, 57, "the wear read from C11 is the sim's counter");
  assert.deepEqual(t.app.city.registry.history("RingAddr1").map((h) => [h.change, h.wear]).slice(-2), [["run", 57], ["carried out", 57]]);
  // A mend at the Assay House: 23 missing × 20,000 assay ÷ (2 × 80) = 2,875.
  fund("holder", 10_000);
  const mended = await post(t, "/api/characters/holder/repair", { asset: "RingAddr1" }, W);
  assert.equal(mended.status, 200, JSON.stringify(mended.body));
  assert.equal(mended.body.paid, 2875);
  assert.equal(t.app.ledger.entries("holder")[0].name, "mend");
  assert.deepEqual([(mended.body.item as { wear: number }).wear, (mended.body.item as { repairs: number }).repairs], [80, 1]);
  // Two more repairs, then the fourth is refused; a final break (wear 0, three repairs spent) burns it.
  const ring = t.app.city.registry.get("RingAddr1")!;
  t.app.city.registry.update("RingAddr1", { wear: 10, repairs: 3 }, "test");
  assert.equal((await post(t, "/api/characters/holder/repair", { asset: "RingAddr1" }, W)).body.error, "not_sold");
  const broke = run({ delvers: [{ slot: 0, asset: "holder", alive: true, shards: 0, goods: [] }], items: [{ id: "rimeseal_ring", asset: "RingAddr1", from: 0, index: 2, holder: 0, taken: -1, wear: 0, wearSpent: 10 }] }, ["holder"], [sheet]);
  assert.equal((await t.app.city.settleRun(broke)).holder[0].action, 5);
  assert.equal(t.app.city.registry.get("RingAddr1")!.state, "burnt");
  assert.deepEqual(t.app.city.store.get("holder")!.worn.trinket1, undefined);
  assert.ok(ring);
});

test("a tier-1 find joins the pack as a good; a dead carrier's piece taken by a mate goes to the Guild; a lost piece burns", async () => {
  t.characters.set("alive", character("alive", W));
  t.characters.set("fell", character("fell", "w-fell"));
  await call(t, "GET", "/api/characters/alive/city");
  await call(t, "GET", "/api/characters/fell/city");
  for (const key of ["FellRing", "FellBlade"]) t.app.city.registry.add({ key, asset: true, kind: "relic", id: "rimeseal_ring", pattern: null, tier: 4, number: 9311, wear: 70, durability: 80, state: "carried", character: "fell", wallet: "w-fell", extra: {}, origin: {} }, "test");
  const fellRow = t.app.city.store.get("fell")!;
  fellRow.worn.trinket1 = { asset: "FellRing" };
  fellRow.pack = [...fellRow.pack, { asset: "FellBlade" }];
  t.app.city.store.save(fellRow);
  const sheets = [
    { asset: "alive", race: "dwarf", class: "vanguard", items: [] },
    { asset: "fell", race: "dwarf", class: "vanguard", items: [{ id: "axe_shield", count: 1, slot: "weapon" }, { id: "rimeseal_ring", count: 1, slot: "trinket1", asset: "FellRing", wear: 70 }, { id: "rimeseal_ring", count: 1, asset: "FellBlade", wear: 70 }] },
  ];
  const r = run(
    {
      rift: 2,
      delvers: [{ slot: 0, asset: "alive", alive: true, shards: 0, goods: [] }, { slot: 1, asset: "fell", alive: false, shards: 0, goods: [], death: { tick: 900, cause: "yeti" } }],
      items: [
        { id: "rimeseal_ring", asset: "FellRing", from: 1, index: 1, holder: 0, taken: 1, wear: 65, wearSpent: 5 },
        { id: "rimeseal_ring", asset: "FellBlade", from: 1, index: 2, holder: -1, taken: -1, wear: 70, wearSpent: 0 },
        { id: "body", pattern: "mail", tier: 1, asset: null, from: -1, index: -1, holder: 0, taken: -1, wear: 250, wearSpent: 0 },
      ],
    },
    ["alive", "fell"],
    sheets,
  );
  const actions = await t.app.city.settleRun(r);
  assert.deepEqual(actions.fell.map((a) => (a as { action: number }).action), [4, 5], "guild, then burn, in sheet order");
  assert.equal(actions.alive, undefined, "a tier-1 find is not minted");
  const alive = t.app.city.store.get("alive")!;
  const good = alive.pack.find((h) => "ref" in h) as { ref: string };
  assert.deepEqual([t.app.city.registry.get(good.ref)!.id, t.app.city.registry.get(good.ref)!.wear, t.app.city.registry.get(good.ref)!.state], ["body", 250, "pack"]);
  const finds = (await call(t, "GET", "/api/characters/alive/city")).body.finds as { item: string; from: string }[];
  assert.deepEqual(finds.map((f) => [f.item, f.from]), [["FellRing", "fell"]]);
  assert.equal(t.app.city.registry.get("FellRing")!.state, "guild");
  assert.equal(t.app.city.registry.get("FellBlade")!.state, "burnt");
});

test("an owed find is minted by a later record of its wallet once its purse can pay (action 6)", async () => {
  t.characters.set("owing", character("owing", "w-owing"));
  await call(t, "GET", "/api/characters/owing/city");
  purse = 0;
  const first = run({ delvers: [{ slot: 0, asset: "owing", alive: true, shards: 0, goods: [] }], items: [{ id: "body", pattern: "mail", tier: 2, asset: null, from: -1, index: -1, holder: 0, taken: -1, wear: 400, wearSpent: 0 }] }, ["owing"]);
  await t.app.city.settleRun(first);
  onItemEvent({ kind: "ItemOwed", asset: "OwedBody", character: "owing", descents: 4, place: 0 });
  assert.equal(t.app.city.registry.get("OwedBody")!.state, "owed");
  // The next record with a funded purse carries it as action 6, at its finder's descent and place.
  purse = 20_000_000;
  const next = run({ delvers: [{ slot: 0, asset: "owing", alive: true, shards: 0, goods: [] }], items: [] }, ["owing"]);
  const actions = await t.app.city.settleRun(next);
  assert.deepEqual(actions.owing, [{ action: 6, item: { kind: 1, number: 40, pattern: 2, tier: 2 }, descents: 4, place: 0, name: "Mail body II" }]);
  onItemEvent({ kind: "ItemMinted", asset: "OwedBody", character: "owing", descents: 4, place: 0, owner: "w-owing" });
  assert.equal(t.app.city.registry.get("OwedBody")!.state, "free");
});

test("repairs at the forge: missing × list ÷ (2 × maximum), rounded up, × the Barbarian's 125%; salvage into materials", async () => {
  t.characters.set("smith", character("smith", W, { race: "barbarian" }));
  await call(t, "GET", "/api/characters/smith/city");
  fund("smith", 1000);
  const piece = t.app.city.registry.add({ asset: false, kind: "equipment", id: "body", pattern: "mail", tier: 1, number: 40, wear: 210, durability: 300, state: "pack", character: "smith", wallet: W, extra: {}, origin: {} }, "test");
  const row = t.app.city.store.get("smith")!;
  row.pack = [...row.pack, { ref: piece.key }];
  t.app.city.store.save(row);
  // 90 missing × 360 ÷ 600 = 54, × 125% = 67.5, rounded up.
  const repaired = await post(t, "/api/characters/smith/repair", { ref: piece.key }, W);
  assert.equal(repaired.status, 200, JSON.stringify(repaired.body));
  assert.equal(repaired.body.paid, 68);
  assert.equal(t.app.ledger.entries("smith")[0].name, "repair");
  assert.equal((await post(t, "/api/characters/smith/repair", { ref: piece.key }, W)).body.error, "not_sold", "not worn");
  const salvaged = await post(t, "/api/characters/smith/salvage", { ref: piece.key }, W);
  assert.equal(salvaged.status, 200, JSON.stringify(salvaged.body));
  assert.deepEqual(salvaged.body.yields, [{ id: "material_9", count: 1 }]);
  assert.ok((salvaged.body.pack as { id?: string }[]).some((h) => h.id === "material_9"));
  assert.equal(t.app.city.registry.get(piece.key)!.state, "lost");
});

test("an asset sold to the Assay House: the owner's burn transaction, and the assay credited when ItemBurnt is seen", async () => {
  t.characters.set("seller", character("seller", "w-seller"));
  await call(t, "GET", "/api/characters/seller/city");
  t.app.city.registry.add({ key: "SoldRing", asset: true, kind: "relic", id: "rimeseal_ring", pattern: null, tier: 4, number: 9311, wear: 80, durability: 80, state: "free", character: "seller", wallet: "w-seller", extra: {}, origin: {} }, "test");
  const sold = await post(t, "/api/characters/seller/sell", { asset: "SoldRing" }, "w-seller");
  assert.equal(sold.status, 200, JSON.stringify(sold.body));
  assert.deepEqual([sold.body.transaction, sold.body.pays], ["BASE64TX", 20_000]);
  assert.equal(t.app.ledger.balance("seller").balance, 0, "the credit waits for the burn");
  onItemEvent({ kind: "ItemBurnt", asset: "SoldRing", why: 3, signature: "sig-burn" });
  onItemEvent({ kind: "ItemBurnt", asset: "SoldRing", why: 3, signature: "sig-burn" });
  assert.equal(t.app.ledger.balance("seller").balance, 20_000);
  assert.equal(t.app.ledger.entries("seller")[0].name, "assay");
  assert.equal(t.app.city.registry.get("SoldRing")!.state, "burnt");
  assert.equal((await post(t, "/api/characters/seller/sell", { asset: "SoldRing" }, "w-seller")).body.error, "held");
});

test("relic_pick (C13 M3): after a warden_roll whose relic draw is below 33, the pick from the same draws and the mask", () => {
  const seed = createHash("sha256").update("a bell seed").digest();
  let dropped = 0;
  for (let rift = 1; rift < 40; rift++) {
    const roll = wardenRollStamp(seed, rift, 0, "PartyId");
    const relic = roll[2 + 4];
    const pick = relicPickStamp(seed, rift, 0, "PartyId", 0);
    if (relic >= 33) {
      assert.equal(pick, undefined);
      continue;
    }
    dropped += 1;
    const w = createHash("sha256").update(Buffer.concat([seed, Buffer.from(`warden:${rift}:0:PartyId`, "ascii")])).digest();
    assert.deepEqual([...pick!], [4, 6, ...w.subarray(12, 16), 0, 0]);
  }
  assert.ok(dropped > 0);
  assert.equal(relicPickStamp(seed, 1, 0, "PartyId", 0b101)?.readUInt16LE(6) ?? 0b101, 0b101);
});

test("ItemBought (P7): a wallet-rail sale frees the asset to the buyer's wallet and marks it railBought for good", async () => {
  t.characters.set("railseller", character("railseller", "w-rail-seller"));
  await call(t, "GET", "/api/characters/railseller/city");
  const found = run({ delvers: [{ slot: 0, asset: "railseller", alive: true, shards: 0, goods: [] }], items: [{ id: "rimeseal_ring", asset: null, from: -1, index: -1, holder: 0, taken: -1, wear: 80, wearSpent: 0 }] }, ["railseller"]);
  await t.app.city.settleRun(found);
  onItemEvent({ kind: "ItemMinted", asset: "RailRing", character: "railseller", descents: 1, place: 0, owner: "w-rail-seller", signature: "sig-rail-mint" });
  onItemEvent({ kind: "ItemListed", asset: "RailRing", listing_id: 7n, signature: "sig-rail-list" });
  assert.equal(t.app.city.registry.get("RailRing")!.state, "listed");
  onItemEvent({ kind: "ItemBought", asset: "RailRing", buyer: "w-rail-buyer", seller: "w-rail-seller", rail: 2, price: 250_000n, fee: 12_500n, listing_id: 7n, signature: "sig-rail-buy" });
  const row = t.app.city.registry.get("RailRing")!;
  assert.deepEqual([row.state, row.wallet, row.extra.railBought, row.signatures.at(-1)], ["free", "w-rail-buyer", true, "sig-rail-buy"]);
  assert.equal(t.app.city.registry.history("RailRing").at(-1)!.change, "bought");
});
