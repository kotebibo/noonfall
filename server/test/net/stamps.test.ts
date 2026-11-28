// Stamped events on the relay (contracts C4 and C13 as amended for M2, T-059): the salt in every
// TICK frame of a Bell descent and never in its log, the warden_roll of the first claim on the
// next closed tick, the absent mark at 90 silent ticks and back, catch-up replaying all of it
// byte for byte, the neutral fill stamping as the live clock would, and the input hash taking
// the written stamps in.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { after, before, test } from "node:test";
import { ringTs } from "../../src/net/bell.ts";
import { decode, FLAG_SALTED, inputHash, STAMP_ABSENT, STAMP_WARDEN_ROLL } from "../../src/net/nfl.ts";
import { encodeInput, type ClientMessage } from "../../src/net/protocol.ts";
import { Relay, type FinishedRun } from "../../src/net/relay.ts";
import type { JoinRequest } from "../../src/net/rooms.ts";
import { RunStore } from "../../src/net/runs.ts";
import { bellSeed, salt, saltKey, wardenDraws } from "../../src/net/seeds.ts";
import { absentStamp, wardenRollStamp } from "../../src/net/stamps.ts";
import { FakeClient, FakeClock, installTestSeam, resetTestSeam, TEST_SEED_SECRET, tempDir, testSheet } from "./helpers.ts";

const BELL = 987654;
const atTick = (bell: number, n: number) => ringTs(bell) * 1000 + Math.ceil((n * 1000) / 30);
const DUO = ["vanguard_b1", "ranger_b1"];
const hex = (data: Uint8Array) => Buffer.from(data).toString("hex");

before(() => installTestSeam());
after(() => resetTestSeam());

function fixture(id: number, sheetId: string): JoinRequest {
  return { wallet: `wallet-${id}`, character: sheetId, sheet: testSheet(sheetId) };
}

/** A running room (a Bell descent at Bell tick 2,000, or a practice rift run) with hand-driven clients. */
async function running(bell: boolean, sheets: string[] = DUO) {
  const clock = new FakeClock();
  const store = new RunStore(tempDir());
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store, clock, wall: () => atTick(BELL, 2000) + clock.time, onEnd: (run) => finished.push(run) });
  const made = bell ? relay.rooms.create(fixture(0, sheets[0]), undefined, false, { bell: BELL, floor: 1 }) : relay.rooms.create(fixture(0, sheets[0]), 0, true);
  const { room } = made;
  const players = [made.player, ...sheets.slice(1).map((s, i) => relay.rooms.join(room.code, fixture(i + 1, s)).player)];
  const clients = players.map((player) => {
    const client = new FakeClient();
    relay.open(room.code, player.token, client);
    return client;
  });
  const send = (slot: number, message: ClientMessage) => relay.receive(clients[slot], Buffer.from(JSON.stringify(message)), false);
  const input = (slot: number, record: number[] = [0, 64, 0, 0]) => relay.receive(clients[slot], encodeInput(0, Uint8Array.from(record)), true);
  /** Closes ticks up to n, every slot in `live` sending a held input before each. */
  const playTo = (n: number, live: number[] = sheets.map((_, i) => i)) => {
    for (let t = relayTicks() + 1; t <= n; t++) {
      for (const slot of live) input(slot);
      clock.advance(Math.floor((t * 1000) / 30) - clock.time);
    }
  };
  let ticksSeen = 0;
  const relayTicks = () => (ticksSeen = Math.max(ticksSeen, ...clients.map((c) => c.ticks.at(-1)?.tick ?? 0)));
  sheets.forEach((_, slot) => send(slot, { t: "ready", ready: true }));
  send(0, { t: "start" });
  await Promise.resolve();
  await Promise.resolve();
  return { clock, store, finished, relay, room, clients, send, input, playTo };
}

test("every TICK of a Bell descent carries its salt; the log is flagged salted and holds none", async () => {
  const { clients, playTo, send } = await running(true);
  assert.equal(clients[0].last("start")?.t, "start");
  const start = clients[0].last("start") as { salted?: boolean };
  assert.equal(start.salted, true);
  playTo(60);
  const key = saltKey(bellSeed(TEST_SEED_SECRET, BELL), DUO[0]);
  for (const frame of clients[0].ticks) assert.equal(hex(frame.salt!), hex(salt(key, frame.tick)), `salt of tick ${frame.tick}`);
  assert.equal(clients[0].frames[0].length, 6 + 8 + 4, "a salted frame is 4 bytes longer");
  clients.forEach((_, slot) => send(slot, { t: "over", tick: 60, outcome: "wipe" }));
});

test("a rift run's frames carry no salt", async () => {
  const { clients, playTo } = await running(false);
  playTo(30);
  assert.ok(clients[0].ticks.every((f) => f.salt === undefined));
  assert.equal(clients[0].frames[0].length, 6 + 8);
});

test("the first claim is stamped as a warden_roll on the next closed tick; later claims for it are ignored", async () => {
  const { clients, playTo, send, finished, store } = await running(true);
  playTo(100);
  send(1, { t: "claim", kind: "warden", rift: 1, opening: 0, tick: 99 });
  send(0, { t: "claim", kind: "warden", rift: 1, opening: 0, tick: 100 });
  playTo(101);
  const want = wardenRollStamp(bellSeed(TEST_SEED_SECRET, BELL), 1, 0, DUO[0]);
  const draws = wardenDraws(bellSeed(TEST_SEED_SECRET, BELL), 1, 0, DUO[0]);
  assert.deepEqual([...want.subarray(5)], draws, "the party's draws, from slot 0's asset");
  assert.equal(hex(clients[0].ticks[100].stamps), hex(want), "on tick 101, the next the relay closed");
  assert.equal(hex(clients[1].ticks[100].stamps), hex(want), "every client gets it");
  send(0, { t: "claim", kind: "warden", rift: 1, opening: 0, tick: 101 });
  send(0, { t: "claim", kind: "warden", rift: 1, opening: 1, tick: 101 });
  playTo(103);
  assert.equal(hex(clients[0].ticks[101].stamps), hex(wardenRollStamp(bellSeed(TEST_SEED_SECRET, BELL), 1, 1, DUO[0])), "another opening is another roll");
  assert.equal(clients[0].ticks[102].stamps.length, 0, "a repeat claim is never stamped");
  clients.forEach((_, slot) => send(slot, { t: "over", tick: 103, outcome: "wipe" }));
  const run = finished[0];
  const log = decode(readFileSync(run.nflPath));
  assert.ok((log.flags ?? 0) & FLAG_SALTED);
  assert.deepEqual([...log.stamps!.keys()], [100, 101]);
  assert.equal(log.stamps!.get(100)![0], STAMP_WARDEN_ROLL);
  assert.equal(hex(inputHash(log)), run.inputHash, "the relay's hash takes the written stamps in");
  assert.deepEqual(store.get(run.id)?.wardenClaims, [
    { slot: 1, rift: 1, opening: 0, seen: 99, stamped: 101 },
    { slot: 0, rift: 1, opening: 1, seen: 101, stamped: 102 },
  ]);
});

test("a claim in a practice room or before the start is ignored", async () => {
  const { clients, playTo, send } = await running(false);
  playTo(10);
  send(0, { t: "claim", kind: "warden", rift: 1, opening: 0, tick: 10 });
  playTo(20);
  assert.ok(clients[0].ticks.every((f) => f.stamps.length === 0));
});

test("a slot silent for 90 ticks is stamped absent on that tick, and back on the tick of its next input", async () => {
  const { clients, playTo, send, finished } = await running(true);
  playTo(10);
  playTo(100, [0]);
  const marked = clients[0].ticks.findIndex((f) => f.stamps.length > 0);
  assert.equal(marked + 1, 10 + 90, "slot 1's 90th silent tick");
  assert.equal(hex(clients[0].ticks[marked].stamps), hex(absentStamp(1, true)));
  playTo(110);
  const back = clients[0].ticks.findIndex((f, i) => i > marked && f.stamps.length > 0);
  assert.equal(back + 1, 101, "the tick that carries its first INPUT since");
  assert.equal(hex(clients[0].ticks[back].stamps), hex(absentStamp(1, false)));
  assert.equal(clients[0].ticks[back].mask & 0b10, 0, "and its own record");
  clients.forEach((_, slot) => send(slot, { t: "over", tick: 110, outcome: "wipe" }));
  const log = decode(readFileSync(finished[0].nflPath));
  assert.deepEqual([...log.stamps!.keys()], [marked, back]);
  assert.equal(log.stamps!.get(marked)![0], STAMP_ABSENT);
});

test("catch-up replays every frame as it was sent, salts and stamps included", async () => {
  const { clients, playTo, send, relay, room, clock } = await running(true);
  playTo(50);
  send(0, { t: "claim", kind: "warden", rift: 1, opening: 0, tick: 50 });
  playTo(200, [0]);
  const again = new FakeClient();
  relay.open(room.code, room.players[1].token, again);
  clock.advance(2000);
  assert.ok(again.frames.length >= 200);
  for (let i = 0; i < 200; i++) assert.ok(again.frames[i].equals(clients[0].frames[i]), `frame ${i + 1}`);
});

test("the neutral fill of an abandoned descent stamps absent as the live clock would", async () => {
  const { clients, playTo, finished } = await running(true, ["vanguard_b1"]);
  playTo(30);
  // The only client stops; after 300 silent ticks the relay drops it, and with nobody left it
  // fills the floor to its close.
  assert.equal(clients[0].ticks.length, 30);
  const log = await waitFinished(finished, () => playTo(400, []));
  const marks = [...log.stamps!.entries()].map(([i, r]) => [i, hex(r)]);
  assert.deepEqual(marks, [[30 + 89, hex(absentStamp(0, true))]], "one mark, on the 90th silent tick");
  assert.equal(log.rows.length / 4, 21_600 - 2000);
});

async function waitFinished(finished: FinishedRun[], drive: () => void) {
  drive();
  assert.equal(finished.length, 1, "the run ended");
  return decode(readFileSync(finished[0].nflPath));
}
