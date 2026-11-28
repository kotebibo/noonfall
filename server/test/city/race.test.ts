import assert from "node:assert/strict";
import { test } from "node:test";
import { call, character, cityTest, post } from "./helpers.ts";

test("race halls and lift debit, reverse failures, and refuse absent hooks", async () => {
  let fail = false; const calls: number[] = [];
  const t = await cityTest({ hooks: { writeBloodline: async (_a, op) => { calls.push(op); if (fail) throw Error("refused"); return "tx"; }, liftMark: async () => { if (fail) throw Error("refused"); return "lift"; }, lastGiftTx: async () => "gift" } });
  try {
    const c = character("a", "w", { race: "barbarian", level: 4, blood: {}, marks: ["forsworn"], titheYear: 1, essences: [{ slot: 1, id: "goblin", grade: 9 }] });
    t.characters.set("a", c); t.app.ledger.write({ asset: "a", delta: 100000, name: "drop", key: "fund", ref: "test" });
    assert.equal((await call(t, "GET", "/api/characters/a/race")).body.hall, "mark-house");
    assert.equal((await post(t, "/api/characters/a/race/mark", {}, "w")).body.paid, 15000);
    fail = true; assert.equal((await post(t, "/api/characters/a/race/mark", {}, "w")).body.error, "chain"); assert.equal(t.app.ledger.balance("a").balance, 85000);
    assert.equal((await post(t, "/api/characters/a/temple/lift", { mark: "forsworn" }, "w")).body.error, "chain"); assert.equal(t.app.ledger.balance("a").balance, 85000);
    fail = false; assert.equal((await post(t, "/api/characters/a/temple/lift", { mark: "forsworn" }, "w")).body.paid, 2500);
    assert.equal((await post(t, "/api/characters/a/race/gift", { slot: 1, name: "a", again: true }, "w")).body.transaction, "gift");
    c.race = "beastfolk"; c.blood = { called: true }; assert.equal((await post(t, "/api/characters/a/race/pact", {}, "w")).body.paid, 5000);
    c.blood = { pact: "sense", beast: 1, beastBells: 0 }; c.bellsEntered = 3; assert.equal((await post(t, "/api/characters/a/race/feed", {}, "w")).body.paid, 10000);
    c.race = "dragonkin"; c.blood = {}; assert.equal((await post(t, "/api/characters/a/race/word", { word: "stay" }, "w")).body.paid, 20000);
    t.hooks.writeBloodline = undefined; const before = t.app.ledger.balance("a").balance; assert.equal((await post(t, "/api/characters/a/race/word", { word: "stay" }, "w")).status, 503); assert.equal(t.app.ledger.balance("a").balance, before);
    assert.deepEqual(calls, [1, 1, 2, 3, 4]);
  } finally { await t.close(); }
});

test("GET race describes each hall and its next step", async () => {
  const t = await cityTest();
  try {
    const c = character("view", "w", { race: "barbarian", blood: { marks: 2, rawTicks: 7 } });
    t.characters.set("view", c);
    const view = async () => (await call(t, "GET", "/api/characters/view/race")).body;
    assert.deepEqual((await view()).next, { step: "mark", price: 60000, needs: { level: 0, bells: 0, raw: 7 } });
    assert.equal((await view()).hall, "mark-house");
    c.race = "beastfolk"; c.blood = { called: true };
    assert.equal((await view()).hall, "pact-ring");
    assert.equal(((await view()).next as { step: string }).step, "pact");
    c.blood = { pact: "sense", beast: 2, beastBells: 4 }; c.bellsEntered = 5;
    assert.deepEqual((await view()).next, { step: "feed", price: 40000, needs: { level: 0, bells: 2, raw: 0 } });
    c.race = "dragonkin"; c.blood = { words: ["stay"] };
    assert.equal((await view()).hall, "brood-house");
    assert.deepEqual((await view()).next, { step: "word", price: 60000, needs: { level: 5, bells: 0, raw: 0 } });
    c.race = "human";
    assert.equal((await view()).hall, null);
    assert.equal((await view()).next, null);
  } finally { await t.close(); }
});

test("race halls, gift and lift refuse every invalid choice", async () => {
  const t = await cityTest({ hooks: { writeBloodline: async () => "tx", liftMark: async () => "tx", lastGiftTx: async () => "tx" } });
  try {
    const c = character("refuse", "w", { race: "barbarian", level: 9, blood: {}, titheYear: 1, essences: [{ slot: 0, id: "goblin", grade: 9 }, { slot: 1, id: "test_lord", grade: 2 }] });
    t.characters.set("refuse", c);
    const check = async (path: string, body: Record<string, unknown>, error: string, extra: Record<string, unknown> = {}) => {
      const result = await post(t, `/api/characters/refuse/${path}`, body, "w");
      assert.equal(result.body.error, error, JSON.stringify(result.body));
      for (const [key, value] of Object.entries(extra)) assert.equal(result.body[key], value);
    };
    for (const path of ["mark", "pact", "feed", "word", "gift"]) {
      c.race = "human"; await check(`race/${path}`, {}, "race");
    }
    c.race = "barbarian"; c.blood = { rawTicks: 42 }; await check("race/mark", {}, "raw", { left: 42 });
    c.blood = { marks: 6 }; await check("race/mark", {}, "complete");
    c.blood = undefined; await check("race/mark", {}, "bloodline");
    c.blood = { account: false }; await check("race/mark", {}, "bloodline");
    c.blood = { marks: 2 }; await check("race/mark", { branch: "wrong" }, "bad_request");
    c.blood = {}; await check("race/mark", { branch: "iron" }, "bad_request");
    c.race = "beastfolk"; c.blood = {}; await check("race/pact", {}, "uncalled");
    c.blood = { called: true }; c.level = 1; await check("race/pact", {}, "level", { need: 2 });
    c.level = 9; c.blood = { called: true, pact: "sense" }; await check("race/pact", {}, "taken");
    c.blood = undefined; await check("race/pact", {}, "bloodline");
    c.blood = {}; await check("race/feed", {}, "no_pact");
    c.blood = { pact: "sense", beast: 1, beastBells: 4 }; c.bellsEntered = 5; await check("race/feed", {}, "bells", { bellsLeft: 2 });
    c.blood = { pact: "sense", beast: 5 }; await check("race/feed", {}, "complete");
    c.race = "dragonkin"; c.blood = {}; c.level = 2; await check("race/word", { word: "stay" }, "level", { need: 3 });
    c.level = 9; c.blood = { words: ["stay"] }; await check("race/word", { word: "stay" }, "known");
    c.blood = { words: ["stay", "fall", "burn", "mend"] }; await check("race/word", { word: "stay" }, "known");
    c.blood.words = ["other", "other", "other", "other"]; await check("race/word", { word: "stay" }, "complete");
    c.blood = undefined; await check("race/word", { word: "stay" }, "bloodline");
    c.blood = {}; await check("race/word", { word: "wrong" }, "bad_request");
    c.race = "barbarian"; c.level = 3; await check("race/gift", {}, "level", { need: 4 });
    c.level = 4; c.titheYear = 0; await check("race/gift", {}, "tithe");
    c.titheYear = 1; c.titheDeferred = true; await check("race/gift", {}, "tithe");
    c.titheDeferred = false; await check("race/gift", { slot: 1 }, "lord");
    c.gift = { id: "goblin" }; await check("race/gift", { slot: 0 }, "gifted");
    c.gift = null; await check("race/gift", { slot: 0, name: "wrong", again: true }, "confirm");
    await check("race/gift", { slot: 0, name: "refuse" }, "confirm");
    c.marks = []; await check("temple/lift", { mark: "forsworn" }, "unknown");
    c.marks = ["unknown"]; await check("temple/lift", { mark: "unknown" }, "unknown");
  } finally { await t.close(); }
});

test("all hall prices, lift modifiers, hook failures and request replay", async () => {
  let fail = false;
  const argumentsSeen: [number, number][] = [];
  const t = await cityTest({ hooks: {
    writeBloodline: async (_asset, op, arg) => { argumentsSeen.push([op, arg]); if (fail) throw Error("refused"); return "tx"; },
    liftMark: async (_asset, number) => { assert.equal(number, 1); if (fail) throw Error("refused"); return "tx"; },
    lastGiftTx: async () => "tx",
  } });
  try {
    const c = character("prices", "w", { race: "barbarian", level: 9, blood: {}, marks: ["forsworn"], titheYear: 1, essences: [{ slot: 1, id: "goblin", grade: 9 }] });
    t.characters.set("prices", c);
    t.app.ledger.write({ asset: "prices", delta: 5000000, name: "drop", key: "fund-prices", ref: "test" });
    const send = (path: string, body: Record<string, unknown> = {}, request?: string) => post(t, `/api/characters/prices/${path}`, body, "w", request);
    for (const [stage, price] of [15000, 30000, 60000, 120000, 240000, 480000].entries()) {
      c.blood = { marks: stage }; assert.equal((await send("race/mark", stage === 2 ? { branch: "iron" } : {})).body.paid, price);
    }
    assert.ok(argumentsSeen.some(([op, arg]) => op === 1 && arg === 2));
    c.race = "beastfolk";
    for (const [i, price] of [10000, 40000, 150000, 500000].entries()) {
      c.blood = { pact: "sense", beast: i + 1, beastBells: 0 }; c.bellsEntered = 3;
      assert.equal((await send("race/feed")).body.paid, price);
    }
    c.race = "dragonkin";
    for (const [i, price] of [20000, 60000, 150000, 400000].entries()) {
      c.blood = { words: ["stay", "fall", "burn"].slice(0, i) };
      assert.equal((await send("race/word", { word: "mend" })).body.paid, price);
    }
    assert.equal((await send("temple/lift", { mark: "forsworn" })).body.paid, 2000);
    c.race = "barbarian"; assert.equal((await send("temple/lift", { mark: "forsworn" })).body.paid, 2500);
    c.blood = {}; const request = "00000000-0000-4000-8000-000000000001";
    const beforeReplay = t.app.ledger.balance("prices").balance;
    const first = await send("race/mark", {}, request); const replay = await send("race/mark", {}, request);
    assert.deepEqual(replay.body, first.body); assert.equal(t.app.ledger.balance("prices").balance, beforeReplay - 15000);
    fail = true;
    for (const [race, blood, path, body] of [
      ["barbarian", {}, "race/mark", {}], ["beastfolk", { called: true }, "race/pact", {}],
      ["beastfolk", { pact: "sense", beast: 1 }, "race/feed", {}], ["dragonkin", {}, "race/word", { word: "stay" }],
      ["barbarian", {}, "temple/lift", { mark: "forsworn" }],
    ] as const) {
      c.race = race; c.blood = blood; const before = t.app.ledger.balance("prices").balance;
      const result = await send(path, body); assert.equal(result.body.error, "chain"); assert.equal(t.app.ledger.balance("prices").balance, before);
    }
    fail = false;
    for (const [hook, path, body] of [["writeBloodline", "race/mark", {}], ["liftMark", "temple/lift", { mark: "forsworn" }], ["lastGiftTx", "race/gift", { slot: 1, name: "prices", again: true }]] as const) {
      c.race = "barbarian"; c.blood = {}; t.hooks[hook] = undefined;
      const before = t.app.ledger.balance("prices").balance;
      assert.equal((await send(path, body)).status, 503); assert.equal(t.app.ledger.balance("prices").balance, before);
    }
  } finally { await t.close(); }
});

test("lift reads arbitrary held marks from the catalogue", async () => {
  const { data } = await import("../../src/city/catalog.ts");
  let lifted = 0;
  const t = await cityTest({ hooks: { liftMark: async (_asset, number) => { lifted = number; return "tx"; } } });
  try {
    data("marks").test_mark = { number: 7, lift: 1234 };
    t.characters.set("marked", character("marked", "w", { marks: ["test_mark"] }));
    t.app.ledger.write({ asset: "marked", delta: 2000, name: "drop", key: "mark-fund", ref: "test" });
    const answer = await post(t, "/api/characters/marked/temple/lift", { mark: "test_mark" }, "w");
    assert.equal(answer.body.paid, 1234);
    assert.equal(lifted, 7);
  } finally {
    delete data("marks").test_mark;
    await t.close();
  }
});
