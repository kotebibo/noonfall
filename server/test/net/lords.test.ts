// The floor lords on the relay (contracts C4, C13 and C15 as amended for M4, T-127): the
// schedule (awake when b mod interval = phase, the next three wakings), the switch that keeps a
// lord asleep for a whole Bell but never wakes one off schedule and is read once per Bell, the
// lord_wake stamps on the first tick (after the salt, before any other written stamp, in
// lord-number order, with the room's writ byte, the same lords for every party of the Bell), and
// the war camp chief's claim: one warden_roll per floor from child(bell seed, "chief:<floor>:<party>")
// with rift 32,768 + floor and its relic_pick, later claims and rift rooms ignored.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { after, before, test } from "node:test";
import { config } from "../../src/config.ts";
import { openDatabase } from "../../src/db/db.ts";
import { ringTs } from "../../src/net/bell.ts";
import { clearContent, lords, type LordInfo } from "../../src/net/content.ts";
import { LordBook, nextWakings, scheduled } from "../../src/net/lords.ts";
import { decode, inputHash, splitStamps, STAMP_LORD_WAKE, STAMP_RELIC_PICK, STAMP_WARDEN_ROLL } from "../../src/net/nfl.ts";
import { encodeInput, parseClientMessage, ProtocolError, type ClientMessage } from "../../src/net/protocol.ts";
import { Relay, type FinishedRun } from "../../src/net/relay.ts";
import type { JoinRequest } from "../../src/net/rooms.ts";
import { RunStore } from "../../src/net/runs.ts";
import { bellSeed, chiefDraws } from "../../src/net/seeds.ts";
import { CHIEF_RIFT_BASE, chiefRollStamp, lordWakeStamp } from "../../src/net/stamps.ts";
import { fixtureGame } from "../city/helpers.ts";
import { FakeClient, FakeClock, installTestSeam, resetTestSeam, TEST_SEED_SECRET, tempDir, testSheet } from "./helpers.ts";

const BELL = 987_654; // Morrowgrim (interval 12, phase 6) wakes; Old Hollowmaw (50, 5) does not.
const atTick = (bell: number, n: number) => ringTs(bell) * 1000 + Math.ceil((n * 1000) / 30);
const DUO = ["vanguard_b1", "ranger_b1"];
const hex = (data: Uint8Array) => Buffer.from(data).toString("hex");
const realGame = config.gameDir;

before(() => {
  installTestSeam();
  (config as unknown as { gameDir: string }).gameDir = fixtureGame();
  clearContent();
});
after(() => {
  resetTestSeam();
  (config as unknown as { gameDir: string }).gameDir = realGame;
  clearContent();
});

const lord = (over: Partial<LordInfo> = {}): LordInfo => ({ id: "l", number: 1, name: "L", floor: 1, grade: 6, interval: 12, phase: 6, writ: 3000, monster: "l", ...over });

test("the schedule: awake in Bell b when b mod interval = phase, and the next three wakings from a Bell", () => {
  const l = lord();
  assert.equal(scheduled(l, BELL), true);
  assert.equal(scheduled(l, BELL + 1), false);
  assert.deepEqual(nextWakings(l, BELL), [BELL, BELL + 12, BELL + 24], "the current Bell counts when it wakes in it");
  assert.deepEqual(nextWakings(l, BELL + 1), [BELL + 12, BELL + 24, BELL + 36]);
  assert.deepEqual(nextWakings(lord({ interval: 50, phase: 5 }), BELL), [987_655, 987_705, 987_755]);
  assert.deepEqual(lords().map((x) => [x.id, x.number, x.interval, x.phase, x.writ, x.regalia?.id]), [
    ["morrowgrim", 1, 12, 6, 3000, "grimlight"],
    ["old_hollowmaw", 2, 50, 5, 10_000, "hollow_crown"],
  ]);
});

test("the switch keeps a lord asleep from the next Bell read, never mid-Bell, and never wakes one off schedule", () => {
  const book = new LordBook(openDatabase(":memory:"));
  const [morrowgrim, hollowmaw] = lords();
  assert.deepEqual(book.wakings(BELL, [1]).map((l) => l.id), ["morrowgrim"], "Old Hollowmaw sleeps: not its Bell");
  book.setAsleep("morrowgrim", true);
  assert.equal(book.heldAsleep(morrowgrim, BELL), false, "Bell 987,654 was read awake: every party of it still meets Morrowgrim");
  assert.deepEqual(book.wakings(BELL, [1]).map((l) => l.id), ["morrowgrim"]);
  assert.equal(book.heldAsleep(morrowgrim, BELL + 12), true, "its next waking is held asleep");
  assert.deepEqual(book.wakings(BELL + 12, [1]), []);
  book.setAsleep("morrowgrim", false);
  assert.equal(book.heldAsleep(morrowgrim, BELL + 12), true, "a Bell already read keeps its reading");
  assert.equal(book.awake(morrowgrim, BELL + 24), true);
  book.setAsleep("old_hollowmaw", false);
  assert.equal(book.awake(hollowmaw, BELL), false, "the switch never wakes a lord off schedule");
  assert.deepEqual(book.wakings(BELL, [2]), [], "a lord of a floor the party cannot reach is not stamped");
});

/** A running room with hand-driven clients: a Bell descent at Bell tick 2,000, or a practice rift run. */
async function running(options: { bell?: boolean; writs?: string[]; lordWakes?: (bell: number, floors: number[]) => LordInfo[]; sheets?: string[] } = {}) {
  const sheets = options.sheets ?? DUO;
  const clock = new FakeClock();
  const store = new RunStore(tempDir());
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store, clock, wall: () => atTick(BELL, 2000) + clock.time, onEnd: (run) => finished.push(run), lordWakes: options.lordWakes });
  const join = (i: number, s: string): JoinRequest => ({ wallet: `wallet-${i}`, character: s, sheet: testSheet(s) });
  const made = options.bell === false ? relay.rooms.create(join(0, sheets[0]), 0, true) : relay.rooms.create(join(0, sheets[0]), undefined, false, { bell: BELL, floor: 1 });
  const { room } = made;
  const players = [made.player, ...sheets.slice(1).map((s, i) => relay.rooms.join(room.code, join(i + 1, s)).player)];
  const clients = players.map((player) => {
    const client = new FakeClient();
    relay.open(room.code, player.token, client);
    return client;
  });
  for (const w of options.writs ?? []) relay.writ(room, w);
  const send = (slot: number, message: ClientMessage) => relay.receive(clients[slot], Buffer.from(JSON.stringify(message)), false);
  const input = (slot: number) => relay.receive(clients[slot], encodeInput(0, Uint8Array.of(0, 64, 0, 0)), true);
  const playTo = (n: number) => {
    for (let t = (clients[0].ticks.at(-1)?.tick ?? 0) + 1; t <= n; t++) {
      for (let slot = 0; slot < sheets.length; slot++) input(slot);
      clock.advance(Math.floor((t * 1000) / 30) - clock.time);
    }
  };
  sheets.forEach((_, slot) => send(slot, { t: "ready", ready: true }));
  send(0, { t: "start" });
  await Promise.resolve();
  await Promise.resolve();
  const over = (tick: number) => sheets.forEach((_, slot) => send(slot, { t: "over", tick, outcome: "wipe" }));
  return { relay, room, clients, send, playTo, finished, store, over };
}

test("the lobby lists the room's writs; a rift room's is empty", async () => {
  const clock = new FakeClock();
  const relay = new Relay({ store: new RunStore(tempDir()), clock, wall: () => atTick(BELL, 2000), onEnd: () => {} });
  const { room, player } = relay.rooms.create({ wallet: "w", character: DUO[0], sheet: testSheet(DUO[0]) }, undefined, false, { bell: BELL, floor: 1 });
  const client = new FakeClient();
  relay.open(room.code, player.token, client);
  assert.deepEqual(client.last("lobby")?.writs, []);
  relay.writ(room, "morrowgrim");
  assert.deepEqual(client.last("lobby")?.writs, ["morrowgrim"]);
  relay.rooms.rebind(room, BELL + 1);
  relay.writ(room, "old_hollowmaw");
  assert.deepEqual(client.last("lobby")?.writs, ["old_hollowmaw"], "a writ is for one Bell: a party carried over keeps only the new Bell's");
});

test("lord_wake on the first tick, after the salt and before a claim's roll, in lord-number order, with the room's writ bytes", async () => {
  const two = (_bell: number, floors: number[]) => lords().map((l) => ({ ...l })).filter((l) => floors.includes(l.floor));
  const { clients, send, playTo, finished, over } = await running({ writs: ["old_hollowmaw"], lordWakes: two });
  send(0, { t: "claim", kind: "warden", rift: 1, opening: 0, tick: 0 });
  playTo(3);
  const first = clients[0].ticks[0];
  assert.ok(first.salt, "the salt rides first, in its own field");
  const records = splitStamps(first.stamps);
  assert.deepEqual(records.map((r) => r.kind), [STAMP_LORD_WAKE, STAMP_LORD_WAKE, STAMP_WARDEN_ROLL], "the wakings come before any other written stamp");
  assert.equal(hex(first.stamps.subarray(0, 8)), hex(Buffer.concat([lordWakeStamp(1, false), lordWakeStamp(2, true)])), "Morrowgrim without a writ, Old Hollowmaw with one");
  assert.equal(clients[0].ticks[1].stamps.length, 0, "only the first tick");
  over(3);
  const log = decode(readFileSync(finished[0].nflPath));
  assert.equal(log.stamps!.get(0)![0], STAMP_LORD_WAKE, "written to the log's body");
  assert.equal(hex(inputHash(log)), finished[0].inputHash);
  assert.deepEqual(finished[0].lords, [
    { lord: "morrowgrim", number: 1, writ: false },
    { lord: "old_hollowmaw", number: 2, writ: true },
  ]);
});

test("every party of the Bell gets the same wakings from the server's book; a held lord is stamped for nobody", async () => {
  const book = new LordBook();
  const wakes = (bell: number, floors: number[]) => book.wakings(bell, floors);
  const a = await running({ lordWakes: wakes, writs: ["morrowgrim"] });
  book.setAsleep("morrowgrim", true);
  const b = await running({ lordWakes: wakes });
  a.playTo(1);
  b.playTo(1);
  assert.equal(hex(a.clients[0].ticks[0].stamps), hex(lordWakeStamp(1, true)));
  assert.equal(hex(b.clients[0].ticks[0].stamps), hex(lordWakeStamp(1, false)), "switched asleep mid-Bell: this Bell is already read, so it still wakes");
  const later = new LordBook();
  later.setAsleep("morrowgrim", true);
  const c = await running({ lordWakes: (bell, floors) => later.wakings(bell, floors) });
  c.playTo(2);
  assert.ok(c.clients[0].ticks.every((f) => f.stamps.length === 0), "held asleep for the whole Bell: no stamp");
  for (const r of [a, b, c]) r.over(r.clients[0].ticks.length);
});

test("the default book reads lords.json: Morrowgrim wakes in its Bell; a rift run meets no lord", async () => {
  const bell = await running();
  bell.playTo(1);
  assert.equal(hex(bell.clients[0].ticks[0].stamps), hex(lordWakeStamp(1, false)));
  bell.over(1);
  const rift = await running({ bell: false });
  rift.playTo(1);
  assert.equal(rift.clients[0].ticks[0].stamps.length, 0);
  rift.over(1);
});

test("a chief claim rolls once per floor from its own draws, rift 32,768 + floor, then its relic pick; repeats and unreachable floors are ignored", async () => {
  const { clients, send, playTo, store, finished, over } = await running({ lordWakes: () => [] });
  playTo(10);
  send(1, { t: "claim", kind: "chief", floor: 2, tick: 9 });
  send(0, { t: "claim", kind: "chief", floor: 2, tick: 10 });
  send(0, { t: "claim", kind: "chief", floor: 5, tick: 10 });
  playTo(12);
  const seed = bellSeed(TEST_SEED_SECRET, BELL);
  const roll = chiefRollStamp(seed, 2, DUO[0]);
  const records = splitStamps(clients[0].ticks[10].stamps);
  assert.equal(records[0].kind, STAMP_WARDEN_ROLL);
  assert.equal(hex(clients[0].ticks[10].stamps.subarray(0, roll.length)), hex(roll));
  assert.equal(records[0].payload.readUInt16LE(0), CHIEF_RIFT_BASE + 2);
  assert.equal(records[0].payload[2], 0, "opening 0");
  const { draws, pick } = chiefDraws(seed, 2, DUO[0]);
  assert.deepEqual([...records[0].payload.subarray(3)], draws);
  if (draws[1] < 66) {
    assert.equal(records[1].kind, STAMP_RELIC_PICK, "the camp lists relics: a pick follows");
    assert.equal(records[1].payload.readUInt32LE(0), pick);
  } else assert.equal(records.length, 1);
  assert.equal(clients[0].ticks[11].stamps.length, 0, "a repeat claim and a floor out of reach roll nothing");
  over(12);
  assert.deepEqual(store.get(finished[0].id)?.chiefClaims, [{ slot: 1, floor: 2, seen: 9, stamped: 11 }]);
});

test("a chief claim in a rift room is ignored, and the message is parsed by C4 M4", async () => {
  const { clients, send, playTo, over } = await running({ bell: false });
  playTo(2);
  send(0, { t: "claim", kind: "chief", floor: 2, tick: 2 });
  playTo(4);
  assert.ok(clients[0].ticks.every((f) => f.stamps.length === 0));
  over(4);
  assert.deepEqual(parseClientMessage('{"t":"claim","kind":"chief","floor":2,"tick":13020}'), { t: "claim", kind: "chief", floor: 2, tick: 13020 });
  assert.throws(() => parseClientMessage('{"t":"claim","kind":"chief","tick":3}'), ProtocolError);
  assert.throws(() => parseClientMessage('{"t":"claim","kind":"chief","floor":256,"tick":3}'), ProtocolError);
});
