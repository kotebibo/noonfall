// Dunmarrow I (C15, T-089): the city state and the class start issued once, the stalls and
// smithies, the loadout and the two buttons becoming the sheet (loadoutOf), the Assay House
// (selling a tier-1 find, its stock, appraisal and search), the price table, board and goods at
// the verdict, and the refusals: a short balance, the carry limit, a dead or descending
// character, the wrong wallet, no session, and a replayed request writing once.

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { loadoutOf } from "../../src/city/city.ts";
import { NAMES } from "../../src/city/ledger.ts";
import { call, character, cityTest, post, randomUUID, type CityTest } from "./helpers.ts";

let t: CityTest;
before(async () => {
  t = await cityTest();
});
after(async () => {
  await t.close();
});

const W = "wallet-one";
function fund(asset: string, shards: number, run = randomUUID()) {
  t.app.ledger.write({ asset, delta: shards, name: "drop", key: `drop:${run}:${asset}`, ref: run });
}

test("the city state issues the class start once: the weapon and clothes worn, the torch and rations in the pack", async () => {
  t.characters.set("brannoc", character("brannoc", W));
  const state = await call(t, "GET", "/api/characters/brannoc/city");
  assert.equal(state.status, 200);
  assert.deepEqual(state.body.worn, { weapon: { id: "axe_shield" }, body: { id: "plain_clothes" } });
  assert.deepEqual(state.body.pack, [{ id: "ration", count: 2 }, { id: "torch", count: 1 }]);
  assert.deepEqual(state.body.vault, { slots: 30, goods: [] });
  assert.deepEqual(state.body.bound, { torch: 1, ration: 2 });
  assert.equal(state.body.balance, 0);
  assert.equal(state.body.board, 400);
  assert.equal((await call(t, "GET", "/api/characters/nobody/city")).status, 404);
});

test("a character buys torches and rations, sets its buttons and carries them into a Bell: they are in its sheet", async () => {
  t.characters.set("ysolde", character("ysolde", W, { race: "human" }));
  fund("ysolde", 10_000);
  assert.equal((await post(t, "/api/characters/ysolde/buy", { id: "torch", count: 1 }, W)).status, 200);
  const rations = await post(t, "/api/characters/ysolde/buy", { id: "ration", count: 3 }, W);
  assert.equal(rations.status, 200);
  const draughts = await post(t, "/api/characters/ysolde/buy", { id: "small_draught", count: 2 }, W);
  assert.equal(draughts.status, 200);
  assert.equal(draughts.body.balance, 10_000 - 300 - 300 - 1600);
  const loadout = await call(t, "PUT", "/api/characters/ysolde/loadout", { pack: [{ id: "torch", count: 2 }, { id: "ration", count: 5 }, { id: "small_draught", count: 2 }], buttons: { "1": "small_draught", "2": "ration" } }, W);
  assert.equal(loadout.status, 200, JSON.stringify(loadout.body));
  assert.deepEqual(loadout.body.buttons, { "1": "small_draught", "2": "ration" });
  const { items, assets } = await loadoutOf("ysolde");
  assert.deepEqual(items, [
    { id: "axe_shield", count: 1, slot: "weapon" },
    { id: "plain_clothes", count: 1, slot: "body" },
    { id: "small_draught", count: 2, button: 1 },
    { id: "ration", count: 5, button: 2 },
    { id: "torch", count: 2 },
  ]);
  assert.deepEqual(assets, []);
  // Moving goods to the vault: what the pack does not name is banked.
  const banked = await call(t, "PUT", "/api/characters/ysolde/loadout", { pack: [{ id: "torch", count: 1 }, { id: "ration", count: 2 }], buttons: {} }, W);
  assert.equal(banked.status, 200, JSON.stringify(banked.body));
  assert.deepEqual((banked.body.vault as { goods: unknown[] }).goods, [{ id: "ration", count: 3 }, { id: "small_draught", count: 2 }, { id: "torch", count: 1 }]);
  // The class start's torch and rations are bound: never banked.
  const bound = await call(t, "PUT", "/api/characters/ysolde/loadout", { pack: [{ id: "torch", count: 1 }], buttons: {} }, W);
  assert.deepEqual([bound.status, bound.body.error], [409, "bound"]);
  for (const e of t.app.ledger.entries("ysolde")) assert.ok(Object.hasOwn(NAMES, e.name), e.name);
  assert.deepEqual(t.app.ledger.entries("ysolde").map((e) => e.name).sort(), ["drop", "goods", "goods", "goods"]);
});

test("the carry limit: two torches, six draughts between them; over it is 409 carry with its limit", async () => {
  t.characters.set("carrier", character("carrier", W));
  fund("carrier", 100_000);
  assert.equal((await post(t, "/api/characters/carrier/buy", { id: "torch" }, W)).status, 200);
  const third = await post(t, "/api/characters/carrier/buy", { id: "torch" }, W);
  assert.deepEqual([third.status, third.body.error, third.body.limit], [409, "carry", 2]);
  assert.equal((await post(t, "/api/characters/carrier/buy", { id: "torch", to: "vault" }, W)).status, 200, "the vault has no carry limit");
  assert.equal((await post(t, "/api/characters/carrier/buy", { id: "small_draught", count: 4 }, W)).status, 200);
  const shared = await post(t, "/api/characters/carrier/buy", { id: "soul_draught", count: 3 }, W);
  assert.deepEqual([shared.status, shared.body.error, shared.body.limit], [409, "carry", 6], "the six draughts share one limit of 6");
  assert.equal(t.app.ledger.balance("carrier").balance, 100_000 - 300 - 300 - 3200);
});

test("refusals: a short balance, a dead or descending character, the wrong wallet, no session, something the city does not sell", async () => {
  t.characters.set("poor", character("poor", W));
  fund("poor", 500);
  const short = await post(t, "/api/characters/poor/buy", { id: "small_draught" }, W);
  assert.deepEqual([short.status, short.body.error, short.body.need], [409, "short", 800]);
  assert.equal(t.app.ledger.balance("poor").balance, 500, "nothing was taken");
  assert.deepEqual((await post(t, "/api/characters/poor/buy", { id: "torch" }, "someone-else")).status, 403);
  const none = await call(t, "POST", "/api/characters/poor/buy", { id: "torch", request: randomUUID() });
  assert.deepEqual([none.status, none.body.error], [401, "session"]);
  const noRequest = await call(t, "POST", "/api/characters/poor/buy", { id: "torch" }, W);
  assert.equal(noRequest.status, 400);
  assert.equal((await post(t, "/api/characters/poor/buy", { id: "rimeseal_ring" }, W)).body.error, "not_sold");
  assert.equal((await post(t, "/api/characters/poor/buy", { id: "nothing" }, W)).body.error, "not_sold");
  t.characters.set("poor", character("poor", W, { state: "descent" }));
  const locked = await post(t, "/api/characters/poor/buy", { id: "ration" }, W);
  assert.deepEqual([locked.status, locked.body.error], [409, "in_descent"]);
  assert.equal((await call(t, "PUT", "/api/characters/poor/loadout", { pack: [] }, W)).body.error, "in_descent", "a loadout is refused during a descent");
  t.characters.set("poor", character("poor", W, { state: "dead" }));
  const dead = await post(t, "/api/characters/poor/buy", { id: "ration" }, W);
  assert.deepEqual([dead.status, dead.body.error], [409, "dead"]);
});

test("a replayed request returns its first answer and writes once", async () => {
  t.characters.set("twice", character("twice", W));
  fund("twice", 1000);
  const request = randomUUID();
  const first = await post(t, "/api/characters/twice/buy", { id: "ration" }, W, request);
  const again = await post(t, "/api/characters/twice/buy", { id: "ration" }, W, request);
  assert.equal(first.status, 200);
  assert.deepEqual(again, first);
  assert.equal(t.app.ledger.balance("twice").balance, 900);
  const [a, b] = await Promise.all([post(t, "/api/characters/twice/buy", { id: "ration" }, W), post(t, "/api/characters/twice/buy", { id: "ration" }, W)]);
  assert.equal(a.status + b.status, 400);
  assert.equal(t.app.ledger.balance("twice").balance, 700);
});

test("the Assay House buys a tier-1 find at half list and resells it at list; appraisal and search are sinks", async () => {
  t.characters.set("finder", character("finder", W, { race: "barbarian" }));
  fund("finder", 50_000);
  // A tier-1 mail body found in the Hollow, back in the pack as a good (T-093 writes these from C11).
  const find = t.app.city.registry.add({ asset: false, kind: "equipment", id: "body", pattern: "mail", tier: 1, number: 40, wear: 210, durability: 300, state: "pack", character: "finder", wallet: W, extra: {}, origin: { runId: "r" } }, "found");
  const row = t.app.city.store.ensure(t.characters.get("finder")!);
  row.pack = [...row.pack, { ref: find.key }];
  t.app.city.store.save(row);
  const appraised = await post(t, "/api/characters/finder/appraise", { ref: find.key }, W);
  assert.equal(appraised.status, 200);
  assert.equal(t.app.ledger.balance("finder").balance, 50_000 - 3750, "3,000 at the Barbarian's 125%");
  assert.equal((appraised.body.item as { appraised: boolean }).appraised, true);
  const searched = await post(t, "/api/characters/finder/search", { id: "body" }, W);
  assert.equal(searched.status, 200);
  assert.deepEqual(searched.body.search, { id: "body", sales: [], asks: [] });
  const sold = await post(t, "/api/characters/finder/sell", { ref: find.key }, W);
  assert.equal(sold.status, 200, JSON.stringify(sold.body));
  assert.equal(sold.body.paid, 180, "3 units × 120 at half list");
  assert.ok(!(sold.body.pack as { ref?: string }[]).some((h) => h.ref === find.key));
  const stock = await call(t, "GET", "/api/city/assay");
  assert.deepEqual(stock.body, [{ ref: find.key, id: "body", count: 1, price: 360, piece: { id: "body", pattern: "mail", tier: 1, wear: 210, durability: 300, repairs: 0, heirloom: false, appraised: true } }]);
  assert.equal((await post(t, "/api/characters/finder/sell", { id: "ration", count: 2 }, W)).body.error, "bound", "the start's rations are bound");
  const sales = t.app.ledger.entries("finder").map((e) => [e.name, e.class, e.delta]);
  assert.deepEqual(sales.slice(0, 3), [["assay", "faucet", 180], ["search", "sink", -38], ["appraisal", "sink", -3750]]);
  // Another character buys it back from the house at list.
  t.characters.set("buyer", character("buyer", W));
  fund("buyer", 1000);
  const bought = await post(t, "/api/characters/buyer/buy", { from: "assay", ref: find.key }, W);
  assert.equal(bought.status, 200, JSON.stringify(bought.body));
  assert.equal(bought.body.balance, 640);
  assert.equal(t.app.city.registry.get(find.key)?.character, "buyer");
  assert.deepEqual((await call(t, "GET", "/api/city/assay")).body, []);
});

test("smithies sell tier-1 and tier-2 pieces as goods; a piece can be worn and its wear is in the sheet", async () => {
  t.characters.set("smith", character("smith", W));
  fund("smith", 10_000);
  const bought = await post(t, "/api/characters/smith/buy", { id: "body", pattern: "mail", tier: 2 }, W);
  assert.equal(bought.status, 200, JSON.stringify(bought.body));
  assert.equal(bought.body.balance, 10_000 - 1800, "3 units × 600");
  const ref = bought.body.ref as string;
  assert.match(ref, /^g:\d+$/);
  assert.equal((await post(t, "/api/characters/smith/buy", { id: "body", pattern: "mail", tier: 3 }, W)).body.error, "not_sold");
  const worn = await call(t, "PUT", "/api/characters/smith/loadout", { worn: { body: { ref } }, pack: [{ id: "torch", count: 1 }, { id: "ration", count: 2 }] }, W);
  assert.equal(worn.status, 200, JSON.stringify(worn.body));
  assert.deepEqual(worn.body.worn, { body: { ref }, weapon: { id: "axe_shield" } });
  const { items } = await loadoutOf("smith");
  assert.deepEqual(items.slice(0, 2), [
    { id: "axe_shield", count: 1, slot: "weapon" },
    { id: "body", count: 1, slot: "body", pattern: "mail", tier: 2, wear: 400 },
  ]);
  const wrong = await call(t, "PUT", "/api/characters/smith/loadout", { worn: { head: { ref } }, pack: [{ id: "torch", count: 1 }, { id: "ration", count: 2 }] }, W);
  assert.deepEqual([wrong.status, wrong.body.error, wrong.body.code], [409, "audit", "ERR_SLOT"]);
  // A pool attempt carries the worn pieces and only its rift's issue.
  await assert.rejects(loadoutOf("smith", { pool: "rimehollow" }), (err: { code?: string; extra?: { code?: string } }) => err.code === "audit" && err.extra?.code === "ERR_GEAR");
});

test("GET /api/city/prices: the stalls' list prices, the services with their modifiers' base, and the announced changes", async () => {
  const prices = await call(t, "GET", "/api/city/prices");
  assert.equal(prices.status, 200);
  const goods = prices.body.goods as Record<string, { price: number; where: string; tiers?: Record<string, number> }>;
  assert.deepEqual(goods.torch, { price: 300, where: "stall" });
  assert.deepEqual(goods.ration, { price: 100, where: "stall" });
  assert.deepEqual(goods.small_draught, { price: 800, where: "stall" });
  assert.deepEqual(goods.phial, { price: 150_000, where: "stall" });
  assert.deepEqual(goods.body.tiers, { "1": 360, "2": 1800 });
  const services = prices.body.services as Record<string, number>;
  assert.equal(services.board, 400);
  assert.equal(services.appraisal, 3000);
  assert.equal(services.search, 30);
  assert.equal(services.tether, 1500);
  assert.deepEqual(prices.body.next, []);
});

test("at the verdict: drop, then board for the Bell (Barbarians 125%, Dragonkin 200%), and the goods carried out back in the pack", async () => {
  const run = (id: string, delvers: unknown[], races: string[]) =>
    t.app.city.settleRun({
      runId: id,
      status: "verified",
      bell: 987_654,
      rift: 0,
      players: races.map((_, slot) => ({ slot, character: `d${slot}-${id}`, wallet: W })),
      sheets: races.map((race, slot) => ({ asset: `d${slot}-${id}`, race, class: "vanguard" })) as never,
      delvers,
    });
  const id = "00000000000000c1";
  for (const [slot, race] of ["dwarf", "barbarian", "dragonkin", "human"].entries()) t.characters.set(`d${slot}-${id}`, character(`d${slot}-${id}`, W, { race }));
  for (let slot = 0; slot < 4; slot++) await call(t, "GET", `/api/characters/d${slot}-${id}/city`);
  const delvers = [
    { slot: 0, asset: `d0-${id}`, alive: true, shards: 4210, goods: [{ id: "ration", count: 1 }, { id: "small_draught", count: 3 }] },
    { slot: 1, asset: `d1-${id}`, alive: true, shards: 4210, goods: [] },
    { slot: 2, asset: `d2-${id}`, alive: true, shards: 300, goods: [{ id: "torch", count: 1 }] },
    { slot: 3, asset: `d3-${id}`, alive: false, shards: 0, goods: [] },
  ];
  await run(id, delvers, ["dwarf", "barbarian", "dragonkin", "human"]);
  await run(id, delvers, ["dwarf", "barbarian", "dragonkin", "human"]);
  assert.equal(t.app.ledger.balance(`d0-${id}`).balance, 3810);
  assert.equal(t.app.ledger.balance(`d1-${id}`).balance, 3710);
  assert.equal(t.app.ledger.balance(`d2-${id}`).balance, 0, "board takes what is there and forgives the rest");
  assert.equal(t.app.ledger.balance(`d3-${id}`).balance, 0, "the dead pay no board");
  const d0 = t.app.city.store.get(`d0-${id}`)!;
  assert.deepEqual(d0.pack, [{ id: "ration", count: 1 }, { id: "small_draught", count: 3 }]);
  assert.deepEqual(d0.bound, { ration: 1 }, "the spent torch and ration were the start's");
  assert.deepEqual(t.app.city.store.get(`d3-${id}`)!.pack, [], "the dead lose what they carried");
  const entries = t.app.ledger.entries(`d0-${id}`).map((e) => [e.name, e.key]);
  assert.deepEqual(entries, [["board", `board:${id}:d0-${id}`], ["drop", `drop:${id}:d0-${id}`]]);
});

test("verifyRun hands a judged descent to the city's settlement once, before the verdict is stored; practice settles nothing", async () => {
  const { writeFileSync } = await import("node:fs");
  const { RunStore } = await import("../../src/net/runs.ts");
  const { verifyRun } = await import("../../src/net/verify.ts");
  const { deriveAttemptSeed, seedCommitment } = await import("../../src/net/attempt.ts");
  const { encode } = await import("../../src/net/nfl.ts");
  const { config } = await import("../../src/config.ts");
  const { tempDir } = await import("../net/helpers.ts");
  const settled: string[] = [];
  for (const practice of [false, true]) {
    const store = new RunStore(tempDir());
    const id = practice ? "00000000000000e2" : "00000000000000e1";
    const seed = deriveAttemptSeed(config.seedSecret, id);
    writeFileSync(store.nflPath(id), encode({ simVersion: config.simVersion, seed, rift: 0, sheetHashes: [Buffer.alloc(32, 1)], rows: Buffer.alloc(60 * 4) }));
    const players = [{ slot: 0, name: "V", character: `v-${id}`, wallet: W }];
    store.save({ id, room: "ABCD", status: "pending", rift: 0, practice, seed: seed.toString("hex"), players, sheets: [], startedAt: new Date(0).toISOString() });
    const result = { simVersion: config.simVersion, ticks: 60, outcome: "timeout", deaths: 0, bossHp: 0, inputHash: "ab".repeat(32), stateHash: "cd".repeat(32), hashes: ["00", "11"], ignoredRows: 0, delvers: [{ slot: 0, asset: `v-${id}`, alive: true, shards: 77 }] };
    const finished = {
      id, room: "ABCD", nflPath: store.nflPath(id), sheetsPath: store.sheetsPath(id), inputHash: "ab".repeat(32), seed: seed.toString("hex"), rift: 0, practice,
      seedCommit: seedCommitment(seed).toString("hex"), liveTicks: 60, elapsedMs: 2000, players, sheets: [], ticks: 60, reason: "over",
      claims: [{ slot: 0, tick: 60, outcome: "timeout" as const }], hashes: [{ slot: 0, tick: 30, hash: "00" }, { slot: 0, tick: 60, hash: "11" }],
    };
    const settle = (run: Parameters<typeof t.app.city.settleRun>[0]) => {
      settled.push(run.runId);
      return t.app.city.settleRun(run);
    };
    const record = await verifyRun(finished as never, store, { resim: async () => result as never, settle });
    assert.equal(record.status, "verified", record.reason);
  }
  assert.deepEqual(settled, ["00000000000000e1"]);
  assert.equal(t.app.ledger.balance("v-00000000000000e1").balance, 77, "a rift run banks its drop and pays no board");
  assert.equal(t.app.ledger.balance("v-00000000000000e2").balance, 0);
});

test("the audit's structural rules of C9 M3: a slot its entry cannot fill, two in one slot, a button off a consumable", async () => {
  const { structuralAudit } = await import("../../src/city/audit.ts");
  assert.equal(structuralAudit([{ id: "axe_shield", count: 1, slot: "weapon" }, { id: "small_draught", count: 2, button: 1 }]), null);
  assert.equal(structuralAudit([{ id: "axe_shield", count: 1, slot: "body" }]), "ERR_SLOT");
  assert.equal(structuralAudit([{ id: "axe_shield", count: 1, slot: "weapon" }, { id: "bow", count: 1, slot: "weapon" }]), "ERR_TWO_IN_SLOT");
  assert.equal(structuralAudit([{ id: "torch", count: 2, button: 1 }]), "ERR_BUTTON");
  assert.equal(structuralAudit([{ id: "ration", count: 2, button: 1 }, { id: "small_draught", count: 1, button: 1 }]), "ERR_BUTTON");
  assert.equal(structuralAudit([{ id: "body", count: 1, slot: "body", pattern: "silk", tier: 1 }]), "ERR_PATTERN");
  assert.equal(structuralAudit([{ id: "body", count: 1, slot: "body", pattern: "mail", tier: 1, asset: "x" }]), "ERR_ASSET", "a tier-1 piece is never an asset");
  assert.equal(structuralAudit([{ id: "rimeseal_ring", count: 1, slot: "trinket1" }, { id: "rimeseal_ring", count: 1, slot: "trinket2" }]), "ERR_RELIC_TWICE");
});

test("the structural audit matches docs/vectors/audit.json", async () => {
  const { structuralAudit, auditVectors } = await import("../../src/city/audit.ts");
  const vectors = auditVectors();
  assert.ok(vectors);
  for (const c of vectors.cases) assert.equal(structuralAudit(c.sheet.items), c.code);
});


test("a loadout over the gear score is refused by the audit", async () => {
  const { readFileSync, writeFileSync } = await import("node:fs");
  const { join } = await import("node:path");
  const { config } = await import("../../src/config.ts");
  const { clearCatalog } = await import("../../src/city/catalog.ts");
  const path = join(config.gameDir, "data", "items.json");
  const original = readFileSync(path, "utf8");
  const items = JSON.parse(original);
  items.body.patterns.mail.line = { BON: 7 };
  writeFileSync(path, JSON.stringify(items));
  clearCatalog();
  try {
    t.characters.set("over-budget", character("over-budget", W));
    fund("over-budget", 10_000);
    const bought = await post(t, "/api/characters/over-budget/buy", { id: "body", pattern: "mail", tier: 1 }, W);
    assert.equal(bought.status, 200, JSON.stringify(bought.body));
    const worn = await call(t, "PUT", "/api/characters/over-budget/loadout", {
      worn: { body: { ref: bought.body.ref } },
      pack: [{ id: "torch", count: 1 }, { id: "ration", count: 2 }],
    }, W);
    assert.deepEqual([worn.status, worn.body.error, worn.body.code], [409, "audit", "ERR_GEAR"]);
  } finally {
    writeFileSync(path, original);
    clearCatalog();
  }
});
