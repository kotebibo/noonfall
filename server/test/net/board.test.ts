// The Bell party board (C4 and C5 as amended for M2, T-062): posts bound to a Bell, started at
// its gate in the order they were made when everyone is ready, solo descents first-class, the
// lock at the gate, a party that misses it carried to the next Bell, and nobody joining a party
// already inside.

import assert from "node:assert/strict";
import type { AddressInfo } from "node:net";
import { after, before, test } from "node:test";
import { createApp, type App } from "../../src/index.ts";
import { GATE_TICKS, ringTs } from "../../src/net/bell.ts";
import type { DescentLock } from "../../src/net/descent.ts";
import type { BellStart, ClientMessage } from "../../src/net/protocol.ts";
import { Relay, type FinishedRun } from "../../src/net/relay.ts";
import { RoomError, type JoinRequest, type Room } from "../../src/net/rooms.ts";
import { RunStore } from "../../src/net/runs.ts";
import { FakeClient, FakeClock, installTestSeam, resetTestSeam, tempDir, testSheet } from "./helpers.ts";

const BELL = 987654;
const atTick = (bell: number, n: number) => ringTs(bell) * 1000 + Math.ceil((n * 1000) / 30);
const IDS = ["vanguard_b1", "striker_b1", "ranger_b1", "mender_b1", "caster_b1"];

let locks: DescentLock[] = [];
before(() => installTestSeam({
  async beginDescent(lock) {
    locks.push(lock);
    return lock.characters.map((c) => testSheet(c.split("#")[0]));
  },
  async checkCharacter(wallet, asset) {
    const sheet = { ...testSheet(asset.split("#")[0]), asset };
    return { asset, owner: wallet, state: "alive", level: 2, sheet };
  },
}));
after(() => resetTestSeam());

/** A sheet whose asset is unique, so many parties can share the Baselines. */
function member(n: number, id: string): JoinRequest {
  const asset = `${id}#${n}`;
  return { wallet: `wallet-${n}`, character: asset, sheet: { ...testSheet(id), asset } };
}

function board(wallStart: number) {
  const clock = new FakeClock();
  let wall = wallStart;
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store: new RunStore(tempDir()), clock, wall: () => wall + clock.time, onEnd: (run) => finished.push(run) });
  let n = 0;
  const clients = new Map<Room, FakeClient[]>();
  /** A post of `size` players (or a solo descent), every one connected and, unless told, ready. */
  const post = (size: number, options: { solo?: boolean; ready?: boolean } = {}) => {
    const made = relay.rooms.create(member(n++, IDS[0]), undefined, false, { bell: BELL, floor: 1, solo: options.solo });
    wall += 1; // posts are made one after another
    const players = [made.player, ...IDS.slice(1, size).map((id) => relay.rooms.join(made.room.code, member(n++, id)).player)];
    const conns = players.map((p) => {
      const c = new FakeClient();
      relay.open(made.room.code, p.token, c);
      return c;
    });
    const send = (slot: number, m: ClientMessage) => relay.receive(conns[slot], Buffer.from(JSON.stringify(m)), false);
    if (options.ready !== false) conns.forEach((_, slot) => send(slot, { t: "ready", ready: true }));
    clients.set(made.room, conns);
    return { room: made.room, conns, send };
  };
  const setWall = (ms: number) => (wall = ms - clock.time);
  const settle = async () => {
    for (let k = 0; k < 4; k++) await Promise.resolve();
  };
  return { relay, clock, post, setWall, settle, finished, clients };
}

test("a five-player party and three solo players enter one Bell on the same floor seed; a party missing the gate moves to the next Bell", async () => {
  locks = [];
  const b = board(atTick(BELL, -9000));
  const five = b.post(5);
  const solos = [b.post(1, { solo: true }), b.post(1, { solo: true }), b.post(1, { solo: true })];
  const late = b.post(2, { ready: false });
  b.relay.gateTick();
  await b.settle();
  assert.equal(five.room.state, "lobby", "nothing starts before the ring");
  b.setWall(atTick(BELL, 30));
  b.relay.gateTick();
  await b.settle();
  for (const p of [five, ...solos]) assert.equal(p.room.state, "running", `${p.room.code} started at the gate`);
  assert.equal(late.room.state, "lobby", "a party not ready stays a post");
  const starts = [five, ...solos].map((p) => p.conns[0].last("start") as BellStart);
  assert.ok(starts.every((s) => s.seed === starts[0].seed), "every party plays the same floor seed");
  assert.equal(new Set(starts.map((s) => s.partySeed)).size, 4, "each with its own party seed");
  assert.ok(starts.every((s) => s.bell === BELL));
  assert.deepEqual(starts.map((s) => s.tether), [false, true, true, true], "a party that bought no Tether starts untethered; a solo delver always Tethered (C1 M3)");
  assert.deepEqual(locks.map((l) => l.characters.length), [5, 1, 1, 1], "locked at the gate, in the order the posts were made, one lock per party");
  assert.ok(locks.every((l) => l.bell === BELL && l.floor === 1));
  // A late joiner is refused once the party is inside the Hollow.
  assert.throws(() => b.relay.rooms.join(five.room.code, member(99, "ranger_b1")), (err: unknown) => err instanceof RoomError && err.status === 409);
  // The gate closes: the party still waiting is carried to the next Bell, and told so.
  b.setWall(atTick(BELL, GATE_TICKS + 1));
  b.relay.gateTick();
  assert.equal(late.room.bell, BELL + 1);
  assert.equal(late.conns[1].last("lobby")?.bell, BELL + 1);
  // Ready now, it starts at the next Bell's gate, not before.
  late.conns.forEach((_, slot) => late.send(slot, { t: "ready", ready: true }));
  b.relay.gateTick();
  await b.settle();
  assert.equal(late.room.state, "lobby");
  b.setWall(atTick(BELL + 1, 10));
  b.relay.gateTick();
  await b.settle();
  assert.equal(late.room.state, "running");
  assert.equal((late.conns[0].last("start") as BellStart).bell, BELL + 1);
});

test("a solo descent takes nobody else; the gate starts each post once and leaves a refused one to its host", async () => {
  locks = [];
  const b = board(atTick(BELL, 10));
  const solo = b.post(1, { solo: true });
  assert.throws(() => b.relay.rooms.join(solo.room.code, member(50, "striker_b1")), /solo/);
  installTestSeam({
    async beginDescent(lock) {
      locks.push(lock);
      throw new Error("the cluster is busy");
    },
  });
  try {
    const party = b.post(2);
    b.relay.gateTick();
    await b.settle();
    b.relay.gateTick();
    await b.settle();
    assert.equal(locks.length, 2, "one try for each post, never a second from the gate");
    assert.equal(party.room.state, "lobby");
    assert.match(party.conns[0].last("refused")?.reason ?? "", /busy/);
  } finally {
    installTestSeam({
      async beginDescent(lock) {
        locks.push(lock);
        return lock.characters.map((c) => testSheet(c.split("#")[0]));
      },
      async checkCharacter(wallet, asset) {
        return { asset, owner: wallet, state: "alive", level: 2, sheet: { ...testSheet(asset.split("#")[0]), asset } };
      },
    });
  }
});

test("a post with a player who has not opened a socket waits for them at the gate", async () => {
  const b = board(atTick(BELL, 10));
  const made = b.relay.rooms.create(member(70, IDS[0]), undefined, false, { bell: BELL, floor: 1 });
  b.relay.rooms.join(made.room.code, member(71, IDS[1]));
  const c = new FakeClient();
  b.relay.open(made.room.code, made.player.token, c);
  b.relay.receive(c, Buffer.from(JSON.stringify({ t: "ready", ready: true })), false);
  b.relay.gateTick();
  await b.settle();
  assert.equal(made.room.state, "lobby");
});

// ---------- the board over HTTP ----------

const apps: App[] = [];
after(async () => {
  await Promise.all(apps.map((app) => app.close().catch(() => undefined)));
});

test("GET /api/bells/:id/parties: that Bell's open posts, oldest first, never a solo descent", async () => {
  let now = atTick(BELL, -600);
  const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0, wall: () => now++ });
  apps.push(app);
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
  const post = async (body: unknown, wallet: string) => {
    const res = await fetch(`${base}/api/rooms`, { method: "POST", body: JSON.stringify(body), headers: { "content-type": "application/json", authorization: `Bearer wallet-${wallet}` } });
    return (await res.json()) as { code: string };
  };
  const first = await post({ bell: BELL, character: "vanguard_b1#1" }, "a");
  await post({ bell: BELL, character: "striker_b1#2", solo: true }, "b");
  const second = await post({ bell: BELL, character: "ranger_b1#3" }, "c");
  await post({ bell: BELL + 1, character: "mender_b1#4" }, "d");
  const res = await fetch(`${base}/api/bells/${BELL}/parties`);
  assert.equal(res.status, 200);
  const parties = (await res.json()) as { code: string; leader: string; level: number; players: number; ready: boolean }[];
  assert.deepEqual(parties.map((p) => p.code), [first.code, second.code]);
  assert.deepEqual(Object.keys(parties[0]).sort(), ["code", "leader", "level", "players", "ready"]);
  assert.equal(parties[0].players, 1);
  assert.equal(parties[0].ready, false);
  assert.equal(typeof parties[0].leader, "string");
  assert.equal((await fetch(`${base}/api/bells/x/parties`)).status, 400);
});

test("a party whose leader bought the Tether starts Tethered: the lobby says so, start carries it, the header's flag is set (C4 M3)", async () => {
  locks = [];
  const b = board(atTick(BELL, -9000));
  const trio = b.post(3);
  assert.equal(trio.conns[0].last("lobby")?.tether, false, "untethered until it is bought");
  b.relay.tether(trio.room);
  assert.ok(trio.conns.every((c) => c.last("lobby")?.tether === true), "every member sees the Tether");
  b.setWall(atTick(BELL, 30));
  b.relay.gateTick();
  await b.settle();
  assert.equal(trio.room.state, "running");
  assert.equal((trio.conns[0].last("start") as BellStart).tether, true);
  const solo = b.post(1, { solo: true });
  assert.equal(solo.conns[0].last("lobby")?.tether, true, "always true in a solo room");
});
