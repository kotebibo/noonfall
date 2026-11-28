// Dunmarrow III (C15, T-091): essence deletion (the typed name, the second ask for a warden of
// grade 5 or better, a floor lord's essence refused, 50,000 doubling, the Barbarian's 125%, a
// chain refusal reversed), curse cures, the Guild's grade card, and the Tether bought for a
// Bell room (split equally, refused for a solo room, by a member, twice, or when one is short).

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { soulGrade } from "../../src/city/guild.ts";
import { call, character, cityTest, post, type CityTest } from "./helpers.ts";

let t: CityTest;
const deleted: [string, number][] = [];
const cured: [string, number][] = [];
let chainDown = false;
before(async () => {
  t = await cityTest({
    hooks: {
      deleteEssence: async (asset, slot) => {
        if (chainDown) throw new Error("SlotEmpty");
        deleted.push([asset, slot]);
        return `del-${asset}-${slot}`;
      },
      cureCurses: async (asset, stacks) => {
        cured.push([asset, stacks]);
        return `cure-${asset}`;
      },
    },
  });
});
after(async () => {
  await t.close();
});

function fund(asset: string, shards: number) {
  t.app.ledger.write({ asset, delta: shards, name: "drop", key: `drop:${asset}:${shards}:${Math.random()}`, ref: "r" });
}

const essences = [
  { slot: 0, id: "goblin", colour: "green", grade: 9 },
  { slot: 1, id: "test_warden", colour: "white", grade: 5 },
  { slot: 2, id: "test_lord", colour: "gold", grade: 2 },
];

test("deletion: the typed name, 50,000 then 100,000, a warden of grade 5 asked twice, a floor lord refused", async () => {
  t.characters.set("priest", character("priest", "w-p", { essences, curses: 0 }));
  fund("priest", 200_000);
  const wrong = await post(t, "/api/characters/priest/temple/delete", { slot: 0, name: "Gobbo" }, "w-p");
  assert.deepEqual([wrong.status, wrong.body.error], [409, "confirm"]);
  const first = await post(t, "/api/characters/priest/temple/delete", { slot: 0, name: "goblin essence" }, "w-p");
  assert.equal(first.status, 200, JSON.stringify(first.body));
  assert.deepEqual([first.body.paid, first.body.tx], [50_000, "del-priest-0"]);
  assert.deepEqual(deleted, [["priest", 0]]);
  assert.equal(t.app.ledger.entries("priest")[0].name, "deletion");
  const once = await post(t, "/api/characters/priest/temple/delete", { slot: 1, name: "Vigil" }, "w-p");
  assert.deepEqual([once.status, once.body.error], [409, "confirm"], "a warden essence of grade 5 asks twice");
  const twice = await post(t, "/api/characters/priest/temple/delete", { slot: 1, name: "Vigil", again: true }, "w-p");
  assert.equal(twice.status, 200);
  assert.equal(twice.body.paid, 100_000, "the second deletion costs twice the first");
  const lord = await post(t, "/api/characters/priest/temple/delete", { slot: 2, name: "Lantern Lord Essence" }, "w-p");
  assert.deepEqual([lord.status, lord.body.error], [409, "not_sold"]);
  assert.equal((await post(t, "/api/characters/priest/temple/delete", { slot: 7, name: "x" }, "w-p")).body.error, "unknown");
  assert.equal(t.app.ledger.balance("priest").balance, 50_000);
});

test("a deletion the chain refuses is reversed (502 chain) and does not raise the next price; a Barbarian pays 125%", async () => {
  t.characters.set("brute", character("brute", "w-b", { race: "barbarian", essences }));
  fund("brute", 100_000);
  chainDown = true;
  const refused = await post(t, "/api/characters/brute/temple/delete", { slot: 0, name: "Goblin" }, "w-b");
  chainDown = false;
  assert.deepEqual([refused.status, refused.body.error], [502, "chain"]);
  assert.equal(t.app.ledger.balance("brute").balance, 100_000);
  const ok = await post(t, "/api/characters/brute/temple/delete", { slot: 0, name: "Goblin" }, "w-b");
  assert.equal(ok.body.paid, 62_500);
  t.characters.set("brute", character("brute", "w-b", { race: "barbarian", essences, state: "descent" }));
  assert.equal((await post(t, "/api/characters/brute/temple/delete", { slot: 1, name: "Vigil", again: true }, "w-b")).body.error, "in_descent");
});

test("a curse cure: 300 a stack, then cureCurses; at most the stacks carried", async () => {
  t.characters.set("cursed", character("cursed", "w-c", { curses: 18 }));
  fund("cursed", 5000);
  const cure = await post(t, "/api/characters/cursed/temple/cure", { stacks: 4 }, "w-c");
  assert.equal(cure.status, 200, JSON.stringify(cure.body));
  assert.deepEqual([cure.body.paid, cure.body.cured], [1200, { stacks: 4, left: 0 }], "18 - 4 is under 15: the persistence ends");
  assert.deepEqual(cured, [["cursed", 4]]);
  assert.equal((await post(t, "/api/characters/cursed/temple/cure", { stacks: 19 }, "w-c")).status, 400);
});

test("the grade card: soul grade (2 × sum + n) ÷ (2n), a floor lord counting 1, 9 with none", async () => {
  assert.equal(soulGrade([]), 9);
  assert.equal(soulGrade([9, 8]), 9);
  assert.equal(soulGrade([9, 8, 7]), 8);
  assert.equal(soulGrade([9, 1]), 5);
  t.characters.set("graded", character("graded", "w-g", { essences }));
  const card = await call(t, "GET", "/api/characters/graded/guild/grade");
  assert.equal(card.status, 200);
  assert.deepEqual(card.body, { soul: 5, guild: 5, passed: 9, essences: [{ id: "goblin", grade: 9 }, { id: "test_warden", grade: 5 }, { id: "test_lord", grade: 1 }] });
});

test("the Tether: 1,500 split equally among a Bell room's members, the room then Tethered; refused for a solo room, a member, twice, a short member", async () => {
  const bell = t.app.city.bell();
  const made = await call(t, "POST", "/api/rooms", { bell, character: "vanguard_b1" }, "lead");
  assert.equal(made.status, 201, JSON.stringify(made.body));
  const code = made.body.code as string;
  for (const [c, w] of [["striker_b1", "two"], ["ranger_b1", "three"]]) assert.equal((await call(t, "POST", `/api/rooms/${code}/join`, { character: c }, w)).status, 200);
  for (const c of ["vanguard_b1", "striker_b1"]) fund(c, 1000);
  fund("ranger_b1", 300);
  const short = await post(t, `/api/rooms/${code}/tether`, {}, "lead");
  assert.deepEqual([short.status, short.body.error, short.body.slot, short.body.need], [409, "short", 2, 500]);
  assert.equal(t.app.ledger.balance("vanguard_b1").balance, 1000, "nobody paid");
  assert.equal((await post(t, `/api/rooms/${code}/tether`, {}, "two")).body.error, "not_owner");
  fund("ranger_b1", 200);
  const bought = await post(t, `/api/rooms/${code}/tether`, {}, "lead");
  assert.equal(bought.status, 200, JSON.stringify(bought.body));
  assert.deepEqual((bought.body.paid as { amount: number }[]).map((p) => p.amount), [500, 500, 500]);
  for (const c of ["vanguard_b1", "striker_b1", "ranger_b1"]) assert.equal(t.app.ledger.entries(c)[0].name, "tether");
  assert.equal(((await call(t, "GET", `/api/rooms/${code}`)).body as { tether: boolean }).tether, true);
  assert.equal((await post(t, `/api/rooms/${code}/tether`, {}, "lead")).body.error, "not_sold", "already Tethered");
  const solo = await call(t, "POST", "/api/rooms", { bell, character: "mender_b1", solo: true }, "alone");
  assert.equal((await post(t, `/api/rooms/${solo.body.code}/tether`, {}, "alone")).body.error, "not_sold");
  assert.equal((await post(t, "/api/rooms/ZZZZ/tether", {}, "lead")).body.error, "unknown");
});


test("deletion without its chain hook is unavailable and leaves the balance untouched", async () => {
  t.characters.set("no-hook", character("no-hook", "w-no-hook", { essences }));
  fund("no-hook", 60_000);
  const hook = t.hooks.deleteEssence;
  delete t.hooks.deleteEssence;
  try {
    const before = t.app.ledger.balance("no-hook").balance;
    const answer = await post(t, "/api/characters/no-hook/temple/delete", { slot: 0, name: "goblin essence" }, "w-no-hook");
    assert.deepEqual([answer.status, answer.body.error], [503, "unavailable"]);
    assert.equal(t.app.ledger.balance("no-hook").balance, before);
  } finally {
    t.hooks.deleteEssence = hook;
  }
});
