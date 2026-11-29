// The item routes (C5 M3, T-177): GET /api/items/:asset with the registry's live wear, its
// metadata.json (cache-control 60), the icon of C8 for each kind, the collection's metadata, a 404
// for an unknown item, and the wallet's items and owed finds through the walletItems seam.
import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { walletItems } from "../../src/city/city.ts";
import { iconFile } from "../../src/chain/items-view.ts";
import { cityTest, type CityTest } from "./helpers.ts";

let t: CityTest;
before(async () => {
  t = await cityTest();
});
after(async () => {
  await t.close();
});

const add = (key: string, row: Record<string, unknown>) =>
  t.app.city.registry.add({ key, asset: true, pattern: null, tier: 4, number: 0, wear: 80, durability: 80, state: "free", character: "finder", wallet: "w-items-view", extra: {}, origin: { character: "finder", descent: 3, place: 1 }, ...row } as never, "test");

test("the item view, its metadata and its icon, with the live wear", async () => {
  add("MailBody2", { kind: "equipment", id: "body", pattern: "mail", tier: 2, number: 40, wear: 342, durability: 400 });
  t.app.city.registry.update("MailBody2", { repairs: 1 }, "mend");
  const view = await fetch(`${t.base}/api/items/MailBody2`);
  assert.equal(view.status, 200);
  assert.equal(view.headers.get("cache-control"), "max-age=60");
  const v = await view.json() as Record<string, unknown>;
  assert.deepEqual([v.asset, v.owner, v.kind, v.id, v.pattern, v.tier, v.name, v.wear, v.durability, v.repairs, v.state], ["MailBody2", "w-items-view", "equipment", "body", "mail", 2, "Mail body II", 342, 400, 1, "free"]);
  assert.deepEqual(v.origin, { character: "finder", descent: 3, place: 1 });
  const meta = await (await fetch(`${t.base}/api/items/MailBody2/metadata.json`)).json() as { name: string; symbol: string; description: string; image: string; external_url: string; attributes: { trait_type: string; value: unknown }[] };
  assert.deepEqual([meta.name, meta.symbol], ["Mail body II", "NOONFALL"]);
  assert.match(meta.description, /^A tier-2 Mail body II found by finder\. Wear 342 of 400, repaired once\.$/);
  assert.ok(meta.image.endsWith("/api/items/MailBody2/image.png") && meta.external_url.endsWith("/#item=MailBody2"));
  assert.deepEqual(meta.attributes.map((a) => a.trait_type), ["Kind", "Tier", "Pattern", "Wear", "Repairs", "Found by", "Descent", "State"]);
  const png = await fetch(`${t.base}/api/items/MailBody2/image.png`);
  assert.deepEqual([png.status, png.headers.get("content-type")], [200, "image/png"]);
  assert.deepEqual([...new Uint8Array(await png.arrayBuffer()).subarray(1, 4)], [0x50, 0x4e, 0x47], "a PNG");
  // Wear lowers in the registry; the next read shows it (wallets read again after 60 s).
  t.app.city.registry.update("MailBody2", { wear: 300 }, "run");
  assert.equal(((await (await fetch(`${t.base}/api/items/MailBody2`)).json()) as { wear: number }).wear, 300);
  assert.equal((await fetch(`${t.base}/api/items/NoSuchItem`)).status, 404);
  const collection = await (await fetch(`${t.base}/api/items/collection.json`)).json() as { name: string; symbol: string };
  assert.deepEqual([collection.name, collection.symbol], ["Noonfall items", "NOONFALL"]);
});

test("the icon of C8 by kind: a weapon's family, a pattern's piece, a relic's number, a phial", () => {
  assert.equal(iconFile({ kind: "equipment", id: "axe_shield", pattern: "edge", tier: 2, number: 0, appraised: false }), "eq_axe_t2.png");
  assert.equal(iconFile({ kind: "equipment", id: "offhand", pattern: "round", tier: 3, number: 0, appraised: false }), "eq_round_shield_t3.png");
  assert.equal(iconFile({ kind: "equipment", id: "body", pattern: "leather", tier: 2, number: 0, appraised: false }), "eq_leather_armour_t2.png");
  assert.equal(iconFile({ kind: "equipment", id: "trinket", pattern: "charm_fire", tier: 2, number: 0, appraised: false }), "eq_charm_t2.png");
  assert.equal(iconFile({ kind: "relic", id: "no_such_relic", pattern: null, tier: 4, number: 9999, appraised: false }), "relic_unknown.png");
  assert.equal(iconFile({ kind: "phial", id: "phial", pattern: null, tier: 0, number: 0, appraised: false }), "essence_phial.png");
});

test("the wallet's items and owed finds (the wallet view's items and owed)", () => {
  add("OwedRing", { kind: "relic", id: "rimeseal_ring", number: 9311, state: "owed", wallet: "w-items-owed" });
  add("FreeRing", { kind: "relic", id: "rimeseal_ring", number: 9311, state: "free", wallet: "w-items-owed" });
  add("GoneRing", { kind: "relic", id: "rimeseal_ring", number: 9311, state: "burnt", wallet: "w-items-owed" });
  const w = walletItems("w-items-owed");
  assert.deepEqual(w.items.map((i) => i.key), ["FreeRing"]);
  assert.deepEqual(w.owed, [{ address: "OwedRing", id: "rimeseal_ring", tier: 4, needed: 7_736_160 }]);
});
