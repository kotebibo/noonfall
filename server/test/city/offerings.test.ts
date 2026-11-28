import assert from "node:assert/strict";
import { test } from "node:test";
import { call, character, cityTest, post } from "./helpers.ts";

test("offerings return from a run, bank, carry, list and sell at grade 8 assay", async () => {
  const t = await cityTest();
  try {
    const asset = "offering-delver", wallet = "offering-wallet", id = "offering_rimehollow";
    t.characters.set(asset, character(asset, wallet, { bellsEntered: 30, rolledTs: 987654 * 1800 - 20 * 86400 }));
    await call(t, "GET", `/api/characters/${asset}/city`);
    await t.app.city.settleRun({ runId: "00000000000000a1", status: "verified", bell: 0, rift: 0, players: [{ slot: 0, character: asset, wallet }], sheets: [{ asset, race: "human", class: "vanguard" }] as never, delvers: [{ slot: 0, asset, alive: true, shards: 0, goods: [{ id, count: 20 }] }] });
    assert.deepEqual(t.app.city.store.get(asset)!.pack, [{ id, count: 20 }]);
    const bank = await call(t, "PUT", `/api/characters/${asset}/loadout`, { pack: [], buttons: {} }, wallet);
    assert.equal(bank.status, 200, JSON.stringify(bank.body));
    const carry = await call(t, "PUT", `/api/characters/${asset}/loadout`, { pack: [{ id, count: 20 }], buttons: {} }, wallet);
    assert.equal(carry.status, 200, JSON.stringify(carry.body));
    const listed = await post(t, `/api/characters/${asset}/market`, { id, count: 20, price: 1000 }, wallet);
    assert.equal(listed.status, 200, JSON.stringify(listed.body));
    const withdrawn = await call(t, "DELETE", `/api/market/${listed.body.listing}`, { request: crypto.randomUUID() }, wallet);
    assert.equal(withdrawn.status, 200);
    const sold = await post(t, `/api/characters/${asset}/sell`, { id, count: 20 }, wallet);
    assert.equal(sold.status, 200, JSON.stringify(sold.body));
    assert.equal(sold.body.paid, 2000);
  } finally { await t.close(); }
});

test("practice and ladder routes expose weekly seeds and ranked clears", async () => {
  const t = await cityTest();
  try {
    const week = Math.floor(987654 / 336);
    const practice = await call(t, "GET", "/api/rifts/3/practice");
    assert.deepEqual(practice.body, { rift: 3, week, seed: (await import("../../src/net/seeds.ts")).practiceSeed(3, week).toString("hex") });
    const base = { room: "TEST", status: "verified" as const, rift: 1, ladder: true, practice: false, seed: "", players: [{ slot: 0, name: "A", character: "a", wallet: "w" }], sheets: [], startedAt: new Date(987654 * 1800000).toISOString() };
    for (const [id, tick] of [["0000000000000001", 100], ["0000000000000002", 50]] as const) t.app.store.save({ ...base, id, result: { outcome: "clear", ticks: tick, deaths: 0, bossHp: 0, clearTick: tick } });
    const ladder = await call(t, "GET", `/api/ladder/1?band=1&week=${week}`);
    assert.deepEqual((ladder.body.clears as { clearTick: number }[]).map((c) => c.clearTick), [50, 100]);
  } finally { await t.close(); }
});
