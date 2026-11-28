// The Bell (contracts C4, C5 and C12 as amended for M2): the clock and the gate, the seed tree
// against docs/vectors/bell.json, Bell rooms on the relay (a start outside the gate is refused;
// a party that enters 2,000 ticks after the Bell closes floor 1 at tick 19,600 of its own log),
// and the Bell routes over HTTP.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { config } from "../../src/config.ts";
import { createApp, type App } from "../../src/index.ts";
import {
  bellAt,
  bellSchedule,
  bellTick,
  closeTick,
  descentTicks,
  gate,
  gateClosed,
  gateOpen,
  GATE_TICKS,
  nextBell,
  postableBells,
  ringTs,
  validBellId,
} from "../../src/net/bell.ts";
import { decode, FLAG_BELL, FLAG_TETHERED, tickCount } from "../../src/net/nfl.ts";
import { encodeInput, type BellStart, type ClientMessage } from "../../src/net/protocol.ts";
import { Relay, type FinishedRun } from "../../src/net/relay.ts";
import { floors } from "../../src/net/content.ts";
import type { JoinRequest } from "../../src/net/rooms.ts";
import { RunStore, runView } from "../../src/net/runs.ts";
import { bellSeed, child, commitment, floorSeed, opening, partyFloorSeed, partySeed, salt, saltKey, wardenDraws } from "../../src/net/seeds.ts";
import { attemptRefusal } from "../../src/net/verify.ts";
import { FakeClient, FakeClock, installTestSeam, resetTestSeam, TEST_SEED_SECRET, tempDir, testSheet, VECTORS_DIR } from "./helpers.ts";

const vector = JSON.parse(readFileSync(join(VECTORS_DIR, "bell.json"), "utf8"));
const hex = (data: Uint8Array) => Buffer.from(data).toString("hex");
const BELL = 987654;
/** Unix ms of Bell b's tick n. */
const atTick = (bell: number, n: number) => ringTs(bell) * 1000 + Math.ceil((n * 1000) / 30);

before(() => installTestSeam());
after(() => resetTestSeam());

// ---------- the clock (C12) ----------

test("bell_id is unix seconds / 1800, ringing on the hour and the half hour", () => {
  assert.equal(bellAt(ringTs(BELL) * 1000), BELL);
  assert.equal(bellAt(ringTs(BELL) * 1000 - 1), BELL - 1);
  assert.equal(bellAt(ringTs(BELL + 1) * 1000 - 1), BELL);
  assert.equal(ringTs(BELL) % 1800, 0);
});

test("the gate is open for Bell ticks 0 to 8,999 and only then", () => {
  assert.equal(bellTick(ringTs(BELL) * 1000, BELL), 0);
  assert.equal(bellTick(ringTs(BELL) * 1000 + 1000, BELL), 30);
  assert.ok(!gateOpen(ringTs(BELL) * 1000 - 1, BELL), "before the ring");
  assert.ok(gateOpen(ringTs(BELL) * 1000, BELL), "at the ring");
  assert.ok(gateOpen(atTick(BELL, GATE_TICKS - 1), BELL), "tick 8,999");
  assert.ok(!gateOpen(atTick(BELL, GATE_TICKS), BELL), "tick 9,000");
  assert.ok(gateClosed(atTick(BELL, GATE_TICKS), BELL));
  assert.deepEqual(gate(BELL), { opens: ringTs(BELL), closes: ringTs(BELL) + 300 });
});

test("the next Bell is the one whose gate is open, else the next to ring; a party may post for either", () => {
  assert.equal(nextBell(atTick(BELL, 100)), BELL);
  assert.equal(nextBell(atTick(BELL, GATE_TICKS)), BELL + 1);
  assert.deepEqual(postableBells(atTick(BELL, 100)), [BELL, BELL + 1]);
  assert.deepEqual(postableBells(atTick(BELL, 20_000)), [BELL + 1]);
  assert.ok(validBellId(BELL) && !validBellId(-1) && !validBellId(1.5) && !validBellId(2 ** 32));
});

test("floor 1 closes at Bell tick 21,600; a party in at 2,000 plays 19,600 ticks (C12)", () => {
  assert.equal(closeTick(1), 21_600);
  assert.equal(descentTicks(1, 2000), 19_600);
  assert.equal(descentTicks(1, 7200), 14_400, "the worked example: through the gate at 4:00");
  const schedule = bellSchedule(BELL);
  assert.deepEqual(schedule.floors[0], { floor: 1, closeTick: 21_600, closesTs: ringTs(BELL) + 720 });
  assert.deepEqual(schedule.floors, expectedFloors(BELL), "every floor in floors.json, each closing at ring + closeTick / 30");
});

/** Every floor floors.json lists, so the test follows the data when the sim lane adds a floor. */
function expectedFloors(bell: number): { floor: number; closeTick: number; closesTs: number }[] {
  return floors().map((f) => ({ floor: f.number, closeTick: f.closeTick, closesTs: ringTs(bell) + f.closeTick / 30 }));
}

// ---------- the seed tree against bell.json (C12, C13) ----------

test("the bell seed, its commitment, the floor, party and salt seeds match bell.json", () => {
  const seed = bellSeed(vector.secret, vector.bell);
  assert.equal(hex(seed), vector.bellSeed);
  assert.equal(hex(commitment(seed)), vector.commitment);
  assert.equal(hex(floorSeed(seed, 1)), vector.floor1);
  assert.equal(hex(partySeed(seed, vector.partyId)), vector.partySeed);
  assert.equal(hex(partyFloorSeed(partySeed(seed, vector.partyId), 1)), vector.partyFloor1);
  assert.equal(hex(saltKey(seed, vector.partyId)), vector.saltKey);
  for (const { tick, salt: want } of vector.salts) assert.equal(hex(salt(saltKey(seed, vector.partyId), tick)), want, `salt of tick ${tick}`);
  assert.equal(hex(child(seed, "floor:1")), vector.floor1);
  assert.throws(() => bellSeed("", 1), /SEED_SECRET/);
});

test("the Floor-1 opening matches bell.json, with and without the cooldown bit", () => {
  const floor1 = Buffer.from(vector.floor1, "hex");
  for (const want of vector.floor1Opening) {
    const got = opening(floor1, 1, want.riftCooldown);
    assert.deepEqual(got, { rift: want.rift, number: want.number, quakeTick: want.quakeTick, anchorDraw: want.anchorDraw }, `cooldown ${want.riftCooldown}`);
  }
});

test("the warden draws match bell.json", () => {
  const w = vector.warden;
  assert.deepEqual(wardenDraws(bellSeed(vector.secret, vector.bell), w.rift, w.opening, vector.partyId), [w.essence, w.relic, w.riftkey]);
});

// ---------- Bell rooms on the relay (C4) ----------

const TRIO = ["vanguard_b1", "striker_b1", "ranger_b1"];

function fixture(id: number, sheetId: string): JoinRequest {
  return { wallet: `wallet-${id}`, character: sheetId, sheet: testSheet(sheetId) };
}

/** A Bell lobby on a hand-moved clock whose wall clock starts at `wallMs`. */
function bellLobby(wallMs: number, sheets: string[] = TRIO, bell = BELL) {
  const clock = new FakeClock();
  const store = new RunStore(tempDir());
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store, clock, wall: () => wallMs + clock.time, onEnd: (run) => finished.push(run) });
  const { room, player: host } = relay.rooms.create(fixture(0, sheets[0]), undefined, false, { bell, floor: 1 });
  const players = [host, ...sheets.slice(1).map((s, i) => relay.rooms.join(room.code, fixture(i + 1, s)).player)];
  const clients = players.map((player) => {
    const client = new FakeClient();
    relay.open(room.code, player.token, client);
    return client;
  });
  const send = (slot: number, message: ClientMessage) => relay.receive(clients[slot], Buffer.from(JSON.stringify(message)), false);
  sheets.forEach((_, slot) => send(slot, { t: "ready", ready: true }));
  const start = async () => {
    send(0, { t: "start" });
    await Promise.resolve();
    await Promise.resolve();
  };
  return { clock, store, finished, relay, room, clients, send, start };
}

test("a Bell lobby names its Bell and its gate; a rift lobby has neither", () => {
  const { clients } = bellLobby(atTick(BELL, -600));
  const lobby = clients[0].last("lobby")!;
  assert.equal(lobby.bell, BELL);
  assert.deepEqual(lobby.gate, { opens: ringTs(BELL), closes: ringTs(BELL) + 300 });
  const relay = new Relay({ store: new RunStore(tempDir()), clock: new FakeClock(), onEnd: () => {} });
  const { room, player } = relay.rooms.create(fixture(0, "vanguard_b1"), 0, true);
  const c = new FakeClient();
  relay.open(room.code, player.token, c);
  assert.equal(c.last("lobby")!.bell, null);
  assert.equal(c.last("lobby")!.gate, null);
});

test("a start before the gate opens is refused with gate and the room waits for its Bell", async () => {
  const { clients, room, start } = bellLobby(atTick(BELL, -30));
  await start();
  assert.equal(clients[0].last("refused")?.reason, "gate");
  assert.equal(room.state, "lobby");
  assert.equal(room.bell, BELL);
  assert.equal(clients[0].all("start").length, 0);
});

test("a start after the gate closes is refused with gate and the party is carried to the next Bell", async () => {
  const { clients, room, start } = bellLobby(atTick(BELL, GATE_TICKS + 30));
  await start();
  assert.equal(clients[0].last("refused")?.reason, "gate");
  assert.equal(room.state, "lobby");
  assert.equal(room.bell, BELL + 1);
  assert.equal(clients[1].last("lobby")?.bell, BELL + 1, "everyone sees the new Bell");
});

test("a party entering 2,000 ticks after the Bell gets the Bell keys and closes floor 1 at tick 19,600 of its own log", async () => {
  const { clients, clock, finished, relay, send, store, start } = bellLobby(atTick(BELL, 2000));
  await start();
  const message = clients[0].last("start") as BellStart | undefined;
  assert.ok(message, "start went out");
  assert.ok(!("rift" in message), "a Bell start has no rift");
  const seed = bellSeed(TEST_SEED_SECRET, BELL);
  assert.equal(message.seed, hex(floorSeed(seed, 1)));
  assert.equal(message.partySeed, hex(partySeed(seed, TRIO[0])), "the party id is slot 0's asset");
  assert.equal(message.floor, 1);
  assert.equal(message.bell, BELL);
  assert.equal(message.bellOffset, 2000);
  assert.equal(message.tether, false, "a party of three that bought no Tether starts untethered (C1 M3, C4 M3)");
  assert.equal(message.riftCooldown, 0);
  assert.equal(typeof message.salted, "boolean");
  assert.equal(message.simVersion, config.simVersion);
  assert.ok(clients.every((c) => JSON.stringify(c.last("start")) === JSON.stringify(message)));

  // Every slot sends a held input each tick; the relay closes ticks to the floor's close and no
  // further, and every client reports over there, at Noonfall.
  const held = encodeInput(0, Uint8Array.of(0, 64, 0, 0));
  for (let n = 1; n <= 19_600; n++) {
    clients.forEach((c) => relay.receive(c, held, true));
    clock.advance(Math.floor((n * 1000) / 30) - clock.time);
  }
  clock.advance(1000);
  assert.equal(clients[0].ticks.length, 19_600, "the relay closed exactly close_tick - bell_offset ticks");
  assert.equal(clients[0].ticks.at(-1)!.tick, 19_600);
  assert.equal(finished.length, 0, "the run waits for the clients' over");
  clients.forEach((_, slot) => send(slot, { t: "over", tick: 19_600, outcome: "timeout" }));
  assert.equal(finished.length, 1);
  assert.equal(finished[0].reason, "over");
  const run = finished[0];
  assert.equal(run.ticks, 19_600);
  assert.equal(run.bell, BELL);
  assert.equal(run.bellOffset, 2000);
  assert.equal(run.floor, 1);
  const log = decode(readFileSync(run.nflPath));
  assert.equal(tickCount(log), 19_600);
  assert.equal(log.version, 2);
  assert.equal(log.flags! & (FLAG_BELL | FLAG_TETHERED), FLAG_BELL, "untethered: the Tethered flag is clear");
  assert.equal(log.bell, BELL);
  assert.equal(log.bellOffset, 2000);
  assert.equal(log.rift, 1, "the place is the floor");
  assert.equal(hex(log.seed), message.seed);
  assert.equal(hex(log.partySeed!), message.partySeed);
  const record = runView(store.get(run.id)!);
  assert.equal(record.bell, BELL);
  assert.equal(record.bellOffset, 2000);
  assert.equal(record.floor, 1);
  assert.equal(typeof record.salted, "boolean");
  assert.equal(attemptRefusal(run), undefined, "the log agrees with the run's own record");
});

test("the Bell lock passes bell and floor, never a rift", async () => {
  const locks: unknown[] = [];
  installTestSeam({
    async beginDescent(lock) {
      locks.push(lock);
      return lock.characters.map((c) => testSheet(c));
    },
  });
  try {
    const { start } = bellLobby(atTick(BELL, 10));
    await start();
    assert.equal(locks.length, 1);
    const lock = locks[0] as Record<string, unknown>;
    assert.equal(lock.bell, BELL);
    assert.equal(lock.floor, 1);
    assert.ok(!("rift" in lock));
  } finally {
    installTestSeam();
  }
});

test("a reconnect inside a Bell descent gets the same Bell start", async () => {
  const { clients, clock, relay, room, start } = bellLobby(atTick(BELL, 500));
  await start();
  clock.advance(1000);
  const again = new FakeClient();
  relay.open(room.code, room.players[1].token, again);
  assert.equal(JSON.stringify(again.last("start")), JSON.stringify(clients[1].last("start")));
});

test("a tampered Bell log is void before the re-run", async () => {
  const { clock, finished, start } = bellLobby(atTick(BELL, 2000), ["vanguard_b1"]);
  await start();
  clock.advance(Math.ceil((19_600 * 1000) / 30) + 5000);
  const run = finished[0];
  assert.equal(attemptRefusal(run), undefined);
  assert.match(attemptRefusal({ ...run, bellOffset: 1999 }) ?? "", /offset/);
  assert.match(attemptRefusal({ ...run, bell: BELL + 1 }) ?? "", /Bell/);
  assert.match(attemptRefusal({ ...run, riftCooldown: 2 }) ?? "", /cooldown/);
  assert.match(attemptRefusal({ ...run, players: [{ ...run.players[0], character: "striker_b1" }] }) ?? "", /party seed/);
});

// ---------- the routes (C5) ----------

const apps: App[] = [];
after(async () => {
  await Promise.all(apps.map((app) => app.close()));
});

async function serveAt(wallMs: number): Promise<string> {
  const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0, wall: () => wallMs });
  apps.push(app);
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  return `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
}

async function call(base: string, path: string, body?: unknown) {
  const res = await fetch(base + path, body === undefined ? {} : { method: "POST", body: JSON.stringify(body), headers: { "content-type": "application/json", authorization: "Bearer wallet-test" } });
  return { status: res.status, body: (await res.json()) as Record<string, unknown> };
}

test("GET /api/bells/next: the open Bell, its gate, its commitment and the floors' closes", async () => {
  const base = await serveAt(atTick(BELL, 100));
  const res = await call(base, "/api/bells/next");
  assert.equal(res.status, 200);
  assert.deepEqual(res.body, {
    bell: BELL,
    ts: ringTs(BELL),
    gate: { opens: ringTs(BELL), closes: ringTs(BELL) + 300 },
    floors: expectedFloors(BELL),
    commitment: hex(commitment(bellSeed(TEST_SEED_SECRET, BELL))),
  });
  const later = await call(await serveAt(atTick(BELL, GATE_TICKS)), "/api/bells/next");
  assert.equal(later.body.bell, BELL + 1, "after the gate, the next Bell");
});

test("POST /api/rooms with bell: a post for the open or next Bell, 409 gate for any other", async () => {
  const base = await serveAt(atTick(BELL, 100));
  const made = await call(base, "/api/rooms", { bell: BELL, character: "vanguard_b1" });
  assert.equal(made.status, 201, JSON.stringify(made.body));
  const view = await call(base, `/api/rooms/${made.body.code}`);
  assert.equal(view.body.bell, BELL);
  assert.equal(view.body.rift, 0);
  assert.equal((await call(base, "/api/rooms", { bell: BELL + 1, character: "striker_b1" })).status, 201);
  const old = await call(base, "/api/rooms", { bell: BELL - 1, character: "ranger_b1" });
  assert.equal(old.status, 409);
  assert.deepEqual(old.body, { error: "gate" });
  assert.equal((await call(base, "/api/rooms", { bell: BELL + 2, character: "ranger_b1" })).status, 409);
  assert.equal((await call(base, "/api/rooms", { bell: BELL, rift: 0, character: "ranger_b1" })).status, 400);
  assert.equal((await call(base, "/api/rooms", { bell: BELL, practice: true, character: "ranger_b1" })).status, 400);
  assert.equal((await call(base, "/api/rooms", { bell: "soon", character: "ranger_b1" })).status, 400);
  const rift = await call(base, "/api/rooms", { rift: 0, practice: true, character: "ranger_b1" });
  assert.equal((await call(base, `/api/rooms/${rift.body.code}`)).body.bell, null);
});
