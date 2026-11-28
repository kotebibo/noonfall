// Writs and the lord calendar in the city (C14, C15 and C16 as amended for M4, T-127): the
// Guild's posted schedule at GET /api/lords; a writ for a room's Bell split like the Tether
// (sink `writ`, keyed per member), refused not_awake, tether, started, filed and short (with the
// slot), the lobby's writs; at the verdict a writless kill's regalia and lordstone are `seized`
// registry rows that never reach the item actions, a writ kill's regalia is minted as kind 5, and
// the world's first writ kill of a lord sends recordLordFirst once.

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { LordBook } from "../../src/net/lords.ts";
import type { JoinRequest } from "../../src/net/rooms.ts";
import { lordSchedule } from "../../src/city/writs.ts";
import { call, character, cityTest, post, randomUUID, type CityTest } from "./helpers.ts";

const BELL = 987_654; // the fixture's clock: Morrowgrim (12, 6) wakes, Old Hollowmaw (50, 5) wakes in 987,655
let t: CityTest;
const firsts: unknown[][] = [];
let chainDown = false;
before(async () => {
  t = await cityTest({
    hooks: {
      recordLordFirst: async (...args) => {
        if (chainDown) throw new Error("the chain is down");
        firsts.push(args);
        return `first-${String(args[0])}`;
      },
    },
  });
});
after(async () => {
  await t.close();
});

function fund(asset: string, shards: number) {
  t.app.ledger.write({ asset, delta: shards, name: "drop", key: `drop:${asset}:${randomUUID()}`, ref: "r" });
}

const join = (wallet: string, asset: string): JoinRequest => ({ wallet, character: asset, sheet: { asset, name: asset } as never });

/** A Bell room led by `members[0]`, every member a living character with `shards`. */
function room(members: string[], shards = 5000, bell = BELL) {
  for (const m of members) {
    t.characters.set(m, character(m, `w-${m}`));
    fund(m, shards);
  }
  const made = t.app.relay.rooms.create(join(`w-${members[0]}`, members[0]), undefined, false, { bell, floor: 1 });
  for (const m of members.slice(1)) t.app.relay.rooms.join(made.room.code, join(`w-${m}`, m));
  return made.room;
}

test("GET /api/lords: the Guild's schedule with the next three wakings, the writ and the server's hold", async () => {
  const res = await call(t, "GET", "/api/lords");
  assert.equal(res.status, 200);
  assert.deepEqual(res.body, [
    { lord: "morrowgrim", name: "Morrowgrim", floor: 1, grade: 6, interval: 12, phase: 6, awake: true, asleep: false, next: [BELL, BELL + 12, BELL + 24], writ: 3000 },
    { lord: "old_hollowmaw", name: "Old Hollowmaw", floor: 1, grade: 5, interval: 50, phase: 5, awake: false, asleep: false, next: [BELL + 1, BELL + 51, BELL + 101], writ: 10_000 },
  ]);
  const book = new LordBook();
  book.setAsleep("old_hollowmaw", true);
  assert.equal(lordSchedule(book, BELL + 1)[1].asleep, true, "held asleep in its own Bell");
  assert.equal(lordSchedule(book, BELL + 1)[1].awake, true, "the schedule still says it is its Bell");
});

test("a writ is split like the Tether, keyed per member, and the lobby holds it; a repeat request writes once", async () => {
  const r = room(["wa", "wb", "wc"], 5000);
  t.app.relay.tether(r);
  const request = randomUUID();
  const res = await post(t, `/api/rooms/${r.code}/writ`, { lord: "morrowgrim" }, "w-wa", request);
  assert.equal(res.status, 200, JSON.stringify(res.body));
  assert.deepEqual(res.body.paid, [
    { slot: 0, character: "wa", amount: 1000 },
    { slot: 1, character: "wb", amount: 1000 },
    { slot: 2, character: "wc", amount: 1000 },
  ]);
  assert.deepEqual(res.body.writs, ["morrowgrim"]);
  const entry = t.app.ledger.entries("wb")[0];
  assert.deepEqual([entry.name, entry.class, entry.delta, entry.key], ["writ", "sink", -1000, `writ:${BELL}:morrowgrim:${r.code}:wb`]);
  const again = await post(t, `/api/rooms/${r.code}/writ`, { lord: "morrowgrim" }, "w-wa", request);
  assert.deepEqual(again.body, res.body, "the first answer");
  assert.equal(t.app.ledger.balance("wa").balance, 4000, "written once");
  const view = await call(t, "GET", `/api/rooms/${r.code}`);
  assert.deepEqual(view.body.writs, ["morrowgrim"]);
  const filed = await post(t, `/api/rooms/${r.code}/writ`, { lord: "morrowgrim" }, "w-wa");
  assert.deepEqual([filed.status, filed.body.error], [409, "filed"]);
});

test("the leader pays the remainder; a solo delver needs no Tether", async () => {
  const duo = room(["xa", "xb"], 10_000, BELL + 1);
  t.app.relay.tether(duo);
  const res = await post(t, `/api/rooms/${duo.code}/writ`, { lord: "old_hollowmaw" }, "w-xa");
  assert.equal(res.status, 200, JSON.stringify(res.body));
  assert.deepEqual((res.body.paid as { amount: number }[]).map((p) => p.amount), [5000, 5000]);
  const trio = room(["ya", "yb", "yc"], 10_000, BELL + 1);
  t.app.relay.tether(trio);
  const three = await post(t, `/api/rooms/${trio.code}/writ`, { lord: "old_hollowmaw" }, "w-ya");
  assert.deepEqual((three.body.paid as { amount: number }[]).map((p) => p.amount), [3334, 3333, 3333]);
  const solo = room(["za"], 4000);
  const one = await post(t, `/api/rooms/${solo.code}/writ`, { lord: "morrowgrim" }, "w-za");
  assert.equal(one.status, 200, JSON.stringify(one.body));
  assert.equal(t.app.ledger.balance("za").balance, 1000);
});

test("refusals: not_awake, tether, started, short with the slot, not the leader, an unknown lord", async () => {
  const r = room(["ra", "rb"], 5000);
  const asleep = await post(t, `/api/rooms/${r.code}/writ`, { lord: "old_hollowmaw" }, "w-ra");
  assert.deepEqual([asleep.status, asleep.body.error], [409, "not_awake"]);
  assert.deepEqual(asleep.body.next, [BELL + 1, BELL + 51, BELL + 101]);
  const untethered = await post(t, `/api/rooms/${r.code}/writ`, { lord: "morrowgrim" }, "w-ra");
  assert.deepEqual([untethered.status, untethered.body.error], [409, "tether"]);
  const member = await post(t, `/api/rooms/${r.code}/writ`, { lord: "morrowgrim" }, "w-rb");
  assert.deepEqual([member.status, member.body.error], [403, "not_owner"]);
  const unknown = await post(t, `/api/rooms/${r.code}/writ`, { lord: "vhal" }, "w-ra");
  assert.deepEqual([unknown.status, unknown.body.error], [404, "unknown"]);
  t.app.relay.tether(r);
  t.app.ledger.write({ asset: "rb", delta: -4500, name: "goods", key: `goods:${randomUUID()}`, ref: "x" });
  const short = await post(t, `/api/rooms/${r.code}/writ`, { lord: "morrowgrim" }, "w-ra");
  assert.deepEqual([short.status, short.body.error, short.body.slot, short.body.need], [409, "short", 1, 1500]);
  assert.equal(t.app.ledger.balance("ra").balance, 5000, "nobody pays when one is short");
  const s = room(["sa"], 5000);
  t.app.relay.rooms.start(s, "run-started");
  const started = await post(t, `/api/rooms/${s.code}/writ`, { lord: "morrowgrim" }, "w-sa");
  assert.deepEqual([started.status, started.body.error], [409, "started"]);
  const held = new LordBook();
  held.setAsleep("morrowgrim", true);
  assert.equal(lordSchedule(held, BELL + 12)[0].asleep, true);
});

test("at the verdict: a writless kill's trophies are seized rows, never actions; a writ kill's regalia mints; the first writ kill is recorded once", async () => {
  for (const a of ["ka", "kb", "la"]) t.characters.set(a, character(a, `w-${a}`));
  const players = [
    { slot: 0, character: "ka", wallet: "w-ka" },
    { slot: 1, character: "kb", wallet: "w-kb" },
  ];
  const delvers = [
    { slot: 0, asset: "ka", alive: true, shards: 0, goods: [] },
    { slot: 1, asset: "kb", alive: true, shards: 0, goods: [] },
  ];
  const poached = await t.app.city.settleRun({
    runId: "run-poach",
    status: "verified",
    bell: BELL,
    rift: 0,
    players,
    sheets: [{}, {}] as never,
    delvers,
    items: [
      { id: "grimlight", asset: null, from: -1, index: 0, holder: 0, taken: -1, seized: true },
      { id: "lordstone_1", asset: null, from: -1, index: 1, holder: 1, taken: -1, seized: true },
    ],
    inputHash: "aa".repeat(32),
    lords: [{ lord: "morrowgrim", riseTick: 6000, killTick: 18_400, writ: false, tolls: 25 }],
  });
  assert.deepEqual(poached, {}, "a seized trophy never reaches the item actions");
  const rows = t.app.db.prepare("SELECT kind, id, state, number, character FROM registry WHERE key LIKE 'seized:run-poach:%' ORDER BY key").all();
  assert.deepEqual(rows.map((r) => ({ ...r })), [
    { kind: "regalia", id: "grimlight", state: "seized", number: 1, character: "ka" },
    { kind: "lordstone", id: "lordstone_1", state: "seized", number: 1, character: "kb" },
  ]);
  assert.ok(!t.app.ledger.entries("ka").some((e) => e.ref === "run-poach" && e.name !== "board"), "seized trophies never reach the ledger");
  await new Promise((done) => setTimeout(done, 20));
  assert.deepEqual(firsts, [], "a writless kill is no world first");

  chainDown = true;
  const hunted = await t.app.city.settleRun({
    runId: "run-writ",
    status: "verified",
    bell: BELL,
    rift: 0,
    players,
    sheets: [{}, {}] as never,
    delvers,
    items: [
      { id: "grimlight", asset: null, from: -1, index: 0, holder: 0, taken: -1, seized: false },
      { id: "lordstone_1", asset: null, from: -1, index: 1, holder: 1, taken: -1, seized: false },
    ],
    inputHash: "bb".repeat(32),
    lords: [{ lord: "morrowgrim", riseTick: 6000, killTick: 18_400, writ: true, tolls: 25 }],
  });
  const ka = hunted.ka as { action: number; item: { kind: number; number: number }; name: string }[];
  const kb = hunted.kb as { action: number; item: { kind: number; number: number }; name: string }[];
  assert.deepEqual([ka[0].action, ka[0].item, ka[0].name], [1, { kind: 5, number: 1, pattern: 0, tier: 0 }, "Grimlight, regalia of Morrowgrim"]);
  assert.deepEqual([kb[0].item.kind, kb[0].item.number, kb[0].name], [6, 1, "Lordstone of the Lantern Caves"]);
  await new Promise((done) => setTimeout(done, 20));
  assert.deepEqual(firsts, [], "the chain is down: kept for the sweep");
  chainDown = false;
  await t.app.city.sweep();
  assert.deepEqual(firsts, [[1, BELL, "bb".repeat(32), ["ka", "kb"]]]);
  await t.app.city.settleRun({
    runId: "run-second",
    status: "verified",
    bell: BELL + 12,
    rift: 0,
    players: [{ slot: 0, character: "la", wallet: "w-la" }],
    sheets: [{}] as never,
    delvers: [{ slot: 0, asset: "la", alive: true, shards: 0, goods: [] }],
    items: [],
    inputHash: "cc".repeat(32),
    lords: [{ lord: "morrowgrim", riseTick: 6000, killTick: 9000, writ: true, tolls: 0 }],
  });
  await t.app.city.sweep();
  assert.equal(firsts.length, 1, "recordLordFirst is called once per lord");
  const row = t.app.db.prepare("SELECT run_id, tx FROM lord_firsts WHERE lord = 'morrowgrim'").get() as { run_id: string; tx: string };
  assert.deepEqual({ ...row }, { run_id: "run-writ", tx: "first-1" });
});
