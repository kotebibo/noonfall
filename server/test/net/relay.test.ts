// The lockstep relay of contract C4, driven by a clock the tests move by hand and three fake
// clients: the tick schedule, how rows are merged and substituted, desync detection, how a run
// ends, and that the `.nfl` it writes holds exactly the rows it broadcast.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { after, before, test } from "node:test";
import { config } from "../../src/config.ts";
import { installTestSeam, resetTestSeam, testSheet, FakeClient, FakeClock, tempDir } from "./helpers.ts";
import { CLASS_OPEN, decode, inputHash, MAX_TICKS } from "../../src/net/nfl.ts";
import { encodeHash, encodeInput, type ClientMessage } from "../../src/net/protocol.ts";
import { CLOSE_NORMAL, CLOSE_REPLACED, CLOSE_VIOLATION, END_LINGER_MS, INPUT_LEAD, Relay, REPEAT_TICKS, type FinishedRun } from "../../src/net/relay.ts";
import { sheetHash } from "../../src/net/sheets.ts";
import { RunStore } from "../../src/net/runs.ts";
import type { JoinRequest } from "../../src/net/rooms.ts";

const TRIO = ["vanguard_b1", "striker_b1", "ranger_b1"];
const NEUTRAL = [0, 0, 0, 0];
const hex = (data: Uint8Array) => Buffer.from(data).toString("hex");

before(() => installTestSeam());
after(() => resetTestSeam());

function fixture(id: number, sheetId: string): JoinRequest {
  return { wallet: `wallet-${id}`, character: sheetId, sheet: testSheet(sheetId) };
}

/** A relay on a hand-moved clock, and a lobby with one connected, ready client per sheet. */
function lobby(sheets: string[] = TRIO, practice: boolean = false) {
  const clock = new FakeClock();
  const store = new RunStore(tempDir());
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store, clock, onEnd: (run) => finished.push(run) });
  const { room, player: host } = relay.rooms.create(fixture(0, sheets[0]), 0, practice);
  const players = [host, ...sheets.slice(1).map((s, i) => relay.rooms.join(room.code, fixture(i + 1, s)).player)];
  const clients = players.map((player) => {
    const client = new FakeClient();
    relay.open(room.code, player.token, client);
    return client;
  });
  const send = (slot: number, message: ClientMessage) => relay.receive(clients[slot], Buffer.from(JSON.stringify(message)), false);
  const input = (slot: number, record: number[], tick = 0) => relay.receive(clients[slot], encodeInput(tick, Uint8Array.from(record)), true);
  const hashFrame = (slot: number, tick: number, hash16: string) => relay.receive(clients[slot], encodeHash(tick, hash16), true);
  const toTick = (n: number) => clock.advance(Math.floor((n * 1000) / 30) - clock.time);
  sheets.forEach((_, slot) => send(slot, { t: "ready", ready: true }));
  return { clock, store, finished, relay, room, clients, send, input, hash: hashFrame, toTick };
}

/** The same, with the host's `start` already sent at time 0. Yields twice so the async start resolves. */
async function running(sheets: string[] = TRIO, practice: boolean = false) {
  const setup = lobby(sheets, practice);
  setup.send(0, { t: "start" });
  await Promise.resolve();
  await Promise.resolve();
  return setup;
}

test("start reaches every client with the party, the seed and the lead", async () => {
  const { clients, room, store } = await running();
  const starts = clients.map((c) => c.last("start"));
  assert.ok(starts.every((s) => s !== undefined), `starts: ${JSON.stringify(starts)}`);
  const start = starts[0]!;
  assert.match(start.seed, /^[0-9a-f]{64}$/);
  assert.match(start.runId, /^[0-9a-f]{16}$/);
  assert.equal(start.party.length, TRIO.length);
  for (let slot = 0; slot < TRIO.length; slot++) {
    assert.equal(start.party[slot].slot, slot);
    assert.equal(start.party[slot].character, TRIO[slot]);
    assert.equal((start.party[slot].sheet as { asset?: string }).asset, TRIO[slot]);
  }
  assert.equal(start.simVersion, config.simVersion);
  assert.equal("rift" in start && start.rift, 0);
  assert.ok(!("bell" in start), "a rift run's start has none of the Bell keys");
  assert.equal(start.lead, INPUT_LEAD);
  assert.ok(starts.every((s) => JSON.stringify(s) === JSON.stringify(start)));
  assert.deepEqual(clients.map((c) => c.last("hello")?.slot), [0, 1, 2]);
  assert.equal(room.state, "running");
  assert.equal(room.runId, start.runId);
  assert.equal(store.get(start.runId)?.status, "pending");
});

test("tick N closes at t0 + N * 1000 / 30 ms, and a late timer closes every tick it owes, in order", async () => {
  const { clock, clients } = await running();
  clock.advance(32);
  assert.equal(clients[0].ticks.length, 0);
  clock.advance(1);
  assert.equal(clients[0].ticks.length, 1);
  clock.advance(1000 - 33);
  assert.equal(clients[0].ticks.length, 30);
  clock.stall(500);
  assert.equal(clients[0].ticks.length, 45);
  for (const client of clients) {
    assert.deepEqual(
      client.ticks.map((t) => t.tick),
      Array.from({ length: 45 }, (_, i) => i + 1),
    );
  }
});

test("a row holds each slot's latest input since the previous close, in slot order", async () => {
  const { input, toTick, clients } = await running();
  input(0, [1, 10, 0, 0]);
  input(0, [2, 20, 1, 0]);
  input(1, [3, 30, 0, 0]);
  input(2, [4, 40, 0, 8], 999);
  toTick(1);
  const [first] = clients[0].ticks;
  assert.equal(hex(first.row), "02140100" + "031e0000" + "04280008");
  assert.equal(first.mask, 0);
});

test("a silent slot repeats its last record for six ticks, then goes neutral", async () => {
  const { input, toTick, clients } = await running();
  const held = [5, 64, 2, 0];
  input(1, held);
  for (let tick = 1; tick <= 12; tick++) {
    input(0, [1, tick, 0, 0]);
    input(2, [9, tick, 0, 0]);
    if (tick === 11) input(1, [7, 7, 0, 0]);
    toTick(tick);
  }
  const ticks = clients[0].ticks;
  const slot1 = (tick: number) => [...ticks[tick - 1].row.subarray(4, 8)];
  assert.deepEqual(slot1(1), held);
  for (let tick = 2; tick <= 1 + REPEAT_TICKS; tick++) assert.deepEqual(slot1(tick), held);
  for (let tick = 2 + REPEAT_TICKS; tick <= 10; tick++) assert.deepEqual(slot1(tick), NEUTRAL);
  assert.deepEqual(slot1(11), [7, 7, 0, 0]);
  assert.deepEqual(slot1(12), [7, 7, 0, 0]);
});

test("a slot that has never sent anything is neutral and marked from the first tick", async () => {
  const { toTick, clients } = await running();
  toTick(3);
  assert.deepEqual(
    clients[0].ticks.map((t) => [hex(t.row), t.mask]),
    [1, 2, 3].map(() => ["000000000000000000000000", 0b111]),
  );
});

test("two different hashes for one tick raise one desync, sent to everyone", async () => {
  const { hash, toTick, clients, send, finished } = await running();
  toTick(60);
  hash(0, 30, "aaaaaaaaaaaaaaaa");
  hash(1, 30, "aaaaaaaaaaaaaaaa");
  assert.ok(clients.every((c) => c.all("desync").length === 0));
  hash(2, 30, "bbbbbbbbbbbbbbbb");
  assert.ok(clients.every((c) => JSON.stringify(c.all("desync")) === '[{"t":"desync","tick":30}]'));
  for (let slot = 0; slot < 3; slot++) send(slot, { t: "over", tick: 60, outcome: "timeout" });
  assert.equal(finished[0].hashes.length, 3);
});

test("a HASH for an unclosed tick or a repeated tick breaks the protocol", async () => {
  const cases: [string, (s: Awaited<ReturnType<typeof running>>) => void][] = [
    ["a tick not yet closed", (s) => s.hash(0, 60, "0000000000000000")],
    ["the same tick twice", (s) => (s.hash(0, 30, "0000000000000000"), s.hash(0, 30, "0000000000000000"))],
  ];
  for (const [name, act] of cases) {
    const setup = await running();
    setup.toTick(30);
    act(setup);
    assert.equal(setup.clients[0].closed?.code, CLOSE_VIOLATION, name);
    assert.equal(setup.clients[1].closed, null, `${name}: only the sender is dropped`);
  }
});

test("a malformed frame or an `over` for an unclosed tick drops only that client", async () => {
  const setup = await running();
  setup.toTick(5);
  setup.input(1, [17, 0, 0, 0]);
  assert.equal(setup.clients[1].closed?.code, CLOSE_VIOLATION);
  setup.send(2, { t: "over", tick: 6, outcome: "clear" });
  assert.equal(setup.clients[2].closed?.code, CLOSE_VIOLATION);
  assert.equal(setup.clients[0].closed, null);
  setup.toTick(6);
  assert.equal(setup.clients[0].ticks.length, 6);
});

test("the run ends when every connected client has sent `over`, and the log holds exactly the rows broadcast", async () => {
  const { input, toTick, clients, send, finished, store, clock } = await running();
  for (let tick = 1; tick <= 100; tick++) {
    if (tick % 7 !== 0) input(0, [(tick >> 3) % 17, tick & 255, tick & 15, (tick >> 2) & 15]);
    if (tick % 3 === 0) input(1, [tick % 17, 255 - tick, 1, 0]);
    if (tick < 40) input(2, [16, 128, 0, 1]);
    toTick(tick);
  }
  send(0, { t: "over", tick: 95, outcome: "timeout" });
  send(1, { t: "over", tick: 95, outcome: "timeout" });
  toTick(101);
  assert.equal(finished.length, 0);
  send(2, { t: "over", tick: 95, outcome: "timeout" });

  assert.equal(finished.length, 1);
  const run = finished[0];
  const start = clients[0].last("start")!;
  assert.equal(run.id, start.runId);
  assert.equal(run.reason, "over");
  assert.equal(run.ticks, 101);
  assert.deepEqual(run.claims, [0, 1, 2].map((slot) => ({ slot, tick: 95, outcome: "timeout" })));

  const log = decode(readFileSync(run.nflPath));
  const broadcast = Buffer.concat(clients[0].ticks.map((t) => t.row));
  assert.ok(Buffer.from(log.rows).equals(broadcast));
  assert.equal(hex(log.seed), start.seed);
  assert.deepEqual(log.sheetHashes.map(hex), TRIO.map((s) => hex(sheetHash(testSheet(s)))));
  assert.equal(log.simVersion, config.simVersion);
  assert.equal(log.rift, 0);
  const header = readFileSync(run.nflPath).subarray(0, 44);
  assert.equal(header[42], CLASS_OPEN);
  assert.equal(hex(inputHash(log)), run.inputHash);
  assert.equal(store.get(run.id)?.inputHash, run.inputHash);
  // The sheets file was written beside the log.
  const sheets = JSON.parse(readFileSync(run.sheetsPath, "utf8")) as unknown[];
  assert.equal(sheets.length, 3);

  assert.ok(clients.every((c) => c.closed === null));
  clock.advance(END_LINGER_MS);
  assert.ok(clients.every((c) => c.closed?.code === CLOSE_NORMAL));
});

test("a client that disconnects is not waited for, and its slot is substituted", async () => {
  const { relay, input, toTick, clients, send, finished } = await running();
  input(2, [3, 3, 0, 0]);
  toTick(1);
  relay.closed(clients[2]);
  toTick(20);
  assert.equal(clients[0].ticks[19].mask & 0b100, 0b100);
  assert.deepEqual([...clients[0].ticks[19].row.subarray(8)], NEUTRAL);
  send(0, { t: "over", tick: 20, outcome: "wipe" });
  assert.equal(finished.length, 0);
  send(1, { t: "over", tick: 20, outcome: "wipe" });
  assert.equal(finished[0]?.reason, "over");
  assert.equal(finished[0].claims.length, 2);
});

test("a descent closes when the last client leaves and includes the full neutral tail", async () => {
  const { relay, toTick, clients, finished, room } = await running();
  toTick(10);
  for (const client of clients) relay.closed(client);
  assert.equal(finished.length, 1);
  assert.equal(finished[0].reason, "abandoned");
  assert.equal(finished[0].ticks, 5400);
  assert.equal(room.state, "ended");
});

test("a silent descent settles at its rift limit", async () => {
  const { clock, finished, clients } = await running(["striker_b1"]);
  clock.advance(31 * 60_000);
  assert.equal(finished.length, 1);
  assert.equal(finished[0].reason, "abandoned");
  assert.equal(finished[0].ticks, 5400);
  // The silent slot goes absent at ABSENT_TICKS, so its socket stops receiving TICK frames there.
  assert.ok(clients[0].ticks.length < MAX_TICKS, "the absent slot does not receive every tick");
  assert.ok(clients[0].ticks.length > 0, "the slot did receive the ticks before it went absent");
});

test("the lobby is broadcast on every change, and a second socket for a token replaces the first", () => {
  const { relay, room, clients } = lobby(["vanguard_b1", "striker_b1"]);
  const lobbyRows = clients[0].last("lobby");
  assert.ok(lobbyRows);
  assert.equal(lobbyRows.players.length, 2);
  assert.equal(lobbyRows.players[1].character, "striker_b1");

  const again = new FakeClient();
  relay.open(room.code, room.players[1].token, again);
  assert.equal(clients[1].closed?.code, CLOSE_REPLACED);
  assert.deepEqual(again.last("hello"), { t: "hello", room: room.code, slot: 1 });
  relay.closed(clients[1]);
  assert.equal(room.players.length, 2);
});

test("a ready that changes nothing is not broadcast (two bots once echoed a lobby until their sockets dropped)", () => {
  const { clients, send } = lobby(["vanguard_b1", "striker_b1"]);
  const before = clients.map((c) => c.all("lobby").length);
  for (let i = 0; i < 20; i++) send(1, { t: "ready", ready: true });
  assert.deepEqual(clients.map((c) => c.all("lobby").length), before);
  send(1, { t: "ready", ready: false });
  assert.deepEqual(clients.map((c) => c.all("lobby").length), before.map((n) => n + 1));
  assert.equal(clients[0].last("lobby")?.players[1].ready, false);
});

test("without a chain seam, a descent room is `refused`, not crashed", async () => {
  resetTestSeam();
  try {
    const setup = await running(TRIO);
    const refused = setup.clients[0].all("refused");
    assert.equal(refused.length, 1);
    assert.match(refused[0].reason, /not wired|unavailable|service/);
    assert.equal(setup.room.state, "lobby");
  } finally {
    installTestSeam();
  }
});

test("a practice room starts without going through the chain seam", async () => {
  resetTestSeam();
  try {
    const setup = await running(TRIO, true);
    assert.ok(setup.clients[0].last("start"), "a practice start does not need a chain hook");
  } finally {
    installTestSeam();
  }
});

test("final claims can arrive after the last rift tick without adding rows", async () => {
  const { clock, send, input, toTick, finished } = await running(["striker_b1"]);
  for (let tick = 1; tick <= 5400; tick++) {
    input(0, [0, 0, 0, 0]);
    toTick(tick);
  }
  clock.advance(100);
  assert.equal(finished.length, 0);
  send(0, { t: "over", tick: 5400, outcome: "timeout" });
  assert.equal(finished[0].reason, "over");
  assert.equal(finished[0].ticks, 5400);
});
