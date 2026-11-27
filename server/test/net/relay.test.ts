// The lockstep relay of contract C4, driven by a clock the tests move by hand and three fake
// clients: the tick schedule, how rows are merged and substituted, desync detection, how a run
// ends, and that the `.nfl` it writes holds exactly the rows it broadcast.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { config } from "../../src/config.ts";
import { decode, inputHash, loadoutHash, MAX_TICKS } from "../../src/net/nfl.ts";
import { encodeHash, encodeInput, type ClientMessage } from "../../src/net/protocol.ts";
import { CLOSE_NORMAL, CLOSE_REPLACED, CLOSE_VIOLATION, END_LINGER_MS, INPUT_LEAD, Relay, REPEAT_TICKS, type FinishedRun } from "../../src/net/relay.ts";
import { RunStore } from "../../src/net/runs.ts";
import { FakeClient, FakeClock, tempDir } from "./helpers.ts";

const TRIO = ["vanguard", "striker", "ranger"];
const NEUTRAL = [0, 0, 0, 0];
const hex = (data: Uint8Array) => Buffer.from(data).toString("hex");

/** A relay on a hand-moved clock, and a lobby with one connected, ready client per kit. */
function lobby(kits: string[] = TRIO) {
  const clock = new FakeClock();
  const store = new RunStore(tempDir());
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store, clock, onEnd: (run) => finished.push(run) });
  const { room, player: host } = relay.rooms.create("Ana");
  const players = [host, ...kits.slice(1).map((_, i) => relay.rooms.join(room.code, `P${i + 1}`).player)];
  const clients = players.map((player) => {
    const client = new FakeClient();
    relay.open(room.code, player.token, client);
    return client;
  });
  const send = (slot: number, message: ClientMessage) => relay.receive(clients[slot], Buffer.from(JSON.stringify(message)), false);
  const input = (slot: number, record: number[], tick = 0) => relay.receive(clients[slot], encodeInput(tick, Uint8Array.from(record)), true);
  const hash = (slot: number, tick: number, hash16: string) => relay.receive(clients[slot], encodeHash(tick, hash16), true);
  /** Moves the clock to the moment tick `n` closes (the run starts at time 0). */
  const toTick = (n: number) => clock.advance(Math.floor((n * 1000) / 30) - clock.time);
  kits.forEach((kit, slot) => {
    send(slot, { t: "kit", kit });
    send(slot, { t: "ready", ready: true });
  });
  return { clock, store, finished, relay, room, clients, send, input, hash, toTick };
}

/** The same, with the host's `start` already sent at time 0. */
function running(kits: string[] = TRIO) {
  const setup = lobby(kits);
  setup.send(0, { t: "start" });
  return setup;
}

test("start reaches every client with the party, the seed and the lead", () => {
  const { clients, room, store } = running();
  const starts = clients.map((c) => c.last("start"));
  assert.ok(starts.every((s) => s !== undefined));
  const start = starts[0]!;
  assert.match(start.seed, /^[0-9a-f]{64}$/);
  assert.match(start.runId, /^[0-9a-f]{16}$/);
  assert.deepEqual(start.party, TRIO.map((kit, slot) => ({ slot, kit })));
  assert.equal(start.simVersion, config.simVersion);
  assert.equal(start.rift, 0);
  assert.equal(start.class, 0);
  assert.equal(start.lead, INPUT_LEAD);
  assert.ok(starts.every((s) => JSON.stringify(s) === JSON.stringify(start)), "everyone gets the same start");
  assert.deepEqual(clients.map((c) => c.last("hello")?.slot), [0, 1, 2]);
  assert.equal(room.state, "running");
  assert.equal(room.runId, start.runId);
  assert.equal(store.get(start.runId)?.status, "pending");
});

test("tick N closes at t0 + N * 1000 / 30 ms, and a late timer closes every tick it owes, in order", () => {
  const { clock, clients } = running();
  clock.advance(32);
  assert.equal(clients[0].ticks.length, 0);
  clock.advance(1);
  assert.equal(clients[0].ticks.length, 1, "tick 1 closes at 33 ms");
  clock.advance(1000 - 33);
  assert.equal(clients[0].ticks.length, 30, "tick 30 closes at exactly 1000 ms");
  clock.stall(500);
  assert.equal(clients[0].ticks.length, 45, "a stalled process catches up at once");
  for (const client of clients) {
    assert.deepEqual(
      client.ticks.map((t) => t.tick),
      Array.from({ length: 45 }, (_, i) => i + 1),
    );
  }
});

test("a row holds each slot's latest input since the previous close, in slot order", () => {
  const { input, toTick, clients } = running();
  input(0, [1, 10, 0, 0]);
  input(0, [2, 20, 1, 0]);
  input(1, [3, 30, 0, 0]);
  input(2, [4, 40, 0, 8], 999); // the tick field is ignored in version 1
  toTick(1);
  const [first] = clients[0].ticks;
  assert.equal(hex(first.row), "02140100" + "031e0000" + "04280008");
  assert.equal(first.mask, 0);
  assert.ok(clients.every((c) => c.ticks.length === 1 && c.ticks[0].row.equals(first.row) && c.ticks[0].mask === 0), "everyone gets the same row");
});

test("a silent slot repeats its last record for six ticks, then goes neutral, with its bit in the mask", () => {
  const { input, toTick, clients } = running();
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
  assert.equal(ticks[0].mask, 0);
  for (let tick = 2; tick <= 1 + REPEAT_TICKS; tick++) {
    assert.deepEqual(slot1(tick), held, `tick ${tick} repeats`);
    assert.equal(ticks[tick - 1].mask, 0b010, `tick ${tick} is marked substituted`);
  }
  for (let tick = 2 + REPEAT_TICKS; tick <= 10; tick++) {
    assert.deepEqual(slot1(tick), NEUTRAL, `tick ${tick} is neutral`);
    assert.equal(ticks[tick - 1].mask, 0b010);
  }
  assert.deepEqual(slot1(11), [7, 7, 0, 0], "an input sent during tick 11's period is applied at its close");
  assert.equal(ticks[10].mask, 0);
  assert.deepEqual(slot1(12), [7, 7, 0, 0], "and repeated once more");
  assert.equal(ticks[11].mask, 0b010);
});

test("a slot that has never sent anything is neutral and marked from the first tick", () => {
  const { toTick, clients } = running();
  toTick(3);
  assert.deepEqual(
    clients[0].ticks.map((t) => [hex(t.row), t.mask]),
    [1, 2, 3].map(() => ["000000000000000000000000", 0b111]),
  );
});

test("two different hashes for one tick raise one desync, sent to everyone", () => {
  const { hash, toTick, clients, send, finished } = running();
  toTick(60);
  hash(0, 30, "aaaaaaaaaaaaaaaa");
  hash(1, 30, "aaaaaaaaaaaaaaaa");
  assert.ok(clients.every((c) => c.all("desync").length === 0), "equal hashes are fine");
  hash(2, 30, "bbbbbbbbbbbbbbbb");
  assert.ok(clients.every((c) => JSON.stringify(c.all("desync")) === '[{"t":"desync","tick":30}]'));
  hash(0, 60, "cccccccccccccccc");
  hash(1, 60, "dddddddddddddddd");
  assert.ok(clients.every((c) => c.all("desync").length === 1), "told once: every later tick differs too");
  for (let slot = 0; slot < 3; slot++) send(slot, { t: "over", tick: 60, outcome: "clear" });
  assert.deepEqual(finished[0].hashes, [
    { slot: 0, tick: 30, hash: "aaaaaaaaaaaaaaaa" },
    { slot: 1, tick: 30, hash: "aaaaaaaaaaaaaaaa" },
    { slot: 2, tick: 30, hash: "bbbbbbbbbbbbbbbb" },
    { slot: 0, tick: 60, hash: "cccccccccccccccc" },
    { slot: 1, tick: 60, hash: "dddddddddddddddd" },
  ]);
});

test("a HASH for an unclosed tick, a repeated tick or after the final hash breaks the protocol", () => {
  const cases: [string, (s: ReturnType<typeof running>) => void][] = [
    ["a tick not yet closed", (s) => s.hash(0, 60, "0000000000000000")],
    ["the same tick twice", (s) => (s.hash(0, 30, "0000000000000000"), s.hash(0, 30, "0000000000000000"))],
    ["after a final, off-schedule hash", (s) => (s.hash(0, 20, "0000000000000000"), s.hash(0, 30, "0000000000000000"))],
  ];
  for (const [name, act] of cases) {
    const setup = running();
    setup.toTick(30);
    act(setup);
    assert.equal(setup.clients[0].closed?.code, CLOSE_VIOLATION, name);
    assert.equal(setup.clients[1].closed, null, `${name}: only the sender is dropped`);
  }
});

test("a malformed frame or an `over` for an unclosed tick drops only that client", () => {
  const setup = running();
  setup.toTick(5);
  setup.input(1, [17, 0, 0, 0]);
  assert.equal(setup.clients[1].closed?.code, CLOSE_VIOLATION);
  setup.send(2, { t: "over", tick: 6, outcome: "clear" });
  assert.equal(setup.clients[2].closed?.code, CLOSE_VIOLATION);
  assert.equal(setup.clients[0].closed, null);
  setup.toTick(6);
  assert.equal(setup.clients[0].ticks.length, 6, "the run goes on for the others");
});

test("the run ends when every connected client has sent `over`, and the log holds exactly the rows broadcast", () => {
  const { input, toTick, clients, send, finished, store, clock } = running();
  // Varied inputs, with runs of equal rows so the log's run-length encoding is exercised.
  for (let tick = 1; tick <= 100; tick++) {
    if (tick % 7 !== 0) input(0, [(tick >> 3) % 17, tick & 255, tick & 15, (tick >> 2) & 15]);
    if (tick % 3 === 0) input(1, [tick % 17, 255 - tick, 1, 0]);
    if (tick < 40) input(2, [16, 128, 0, 1]);
    toTick(tick);
  }
  send(0, { t: "over", tick: 95, outcome: "clear" });
  send(1, { t: "over", tick: 95, outcome: "clear" });
  toTick(101);
  assert.equal(finished.length, 0, "still waiting for slot 2");
  send(2, { t: "over", tick: 95, outcome: "clear" });

  assert.equal(finished.length, 1);
  const run = finished[0];
  const start = clients[0].last("start")!;
  assert.equal(run.id, start.runId);
  assert.equal(run.reason, "over");
  assert.equal(run.ticks, 101);
  assert.deepEqual(run.claims, [0, 1, 2].map((slot) => ({ slot, tick: 95, outcome: "clear" })));
  for (const client of clients) assert.deepEqual(client.last("end"), { t: "end", runId: run.id, ticks: 101, reason: "over" });

  const log = decode(readFileSync(run.nflPath));
  const broadcast = Buffer.concat(clients[0].ticks.map((t) => t.row));
  assert.ok(Buffer.from(log.rows).equals(broadcast), "the log's rows are the rows every client applied");
  assert.ok(clients.every((c) => Buffer.concat(c.ticks.map((t) => t.row)).equals(broadcast)));
  assert.equal(hex(log.seed), start.seed);
  assert.deepEqual(log.loadoutHashes.map(hex), TRIO.map((kit) => hex(loadoutHash(kit))));
  assert.equal(log.simVersion, config.simVersion);
  assert.equal(log.rift, 0);
  assert.equal(log.runClass, 0);
  assert.equal(hex(inputHash(log)), run.inputHash);
  assert.deepEqual(
    { end: store.get(run.id)?.end, rows: store.get(run.id)?.rows, inputHash: store.get(run.id)?.inputHash },
    { end: "over", rows: 101, inputHash: run.inputHash },
  );

  // Sockets stay open briefly so a client can read `end` before the close, and no tick follows.
  assert.ok(clients.every((c) => c.closed === null));
  clock.advance(END_LINGER_MS);
  assert.ok(clients.every((c) => c.closed?.code === CLOSE_NORMAL));
  assert.ok(clients.every((c) => c.ticks.length === 101));
});

test("a client that disconnects is not waited for, and its slot is substituted", () => {
  const { relay, input, toTick, clients, send, finished } = running();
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

test("a run whose clients have all gone is abandoned", () => {
  const { relay, toTick, clients, finished, room } = running();
  toTick(10);
  for (const client of clients) relay.closed(client);
  assert.equal(finished.length, 1);
  assert.equal(finished[0].reason, "abandoned");
  assert.equal(finished[0].ticks, 10);
  assert.deepEqual(finished[0].claims, []);
  assert.equal(room.state, "ended");
});

test("a run nobody finishes stops at thirty minutes", () => {
  const { clock, finished, clients } = running(["striker"]);
  clock.advance(31 * 60_000);
  assert.equal(finished.length, 1);
  assert.equal(finished[0].reason, "abandoned");
  assert.equal(finished[0].ticks, MAX_TICKS);
  assert.equal(clients[0].ticks.length, MAX_TICKS);
});

test("only the host starts, once everyone connected is ready; a player who never connected is left out", () => {
  const clock = new FakeClock();
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store: new RunStore(tempDir()), clock, onEnd: (run) => finished.push(run) });
  const { room, player: host } = relay.rooms.create("Ana");
  const ben = relay.rooms.join(room.code, "Ben").player;
  const cy = relay.rooms.join(room.code, "Cy").player;
  const [a, b] = [new FakeClient(), new FakeClient()];
  relay.open(room.code, host.token, a);
  relay.open(room.code, cy.token, b);
  const send = (conn: FakeClient, message: ClientMessage) => relay.receive(conn, Buffer.from(JSON.stringify(message)), false);

  send(a, { t: "ready", ready: true });
  send(a, { t: "start" });
  assert.equal(room.state, "lobby", "Cy is connected and not ready");
  send(b, { t: "ready", ready: true });
  send(b, { t: "start" });
  assert.equal(room.state, "lobby", "Cy is not the host");
  send(a, { t: "start" });
  assert.equal(room.state, "running");
  assert.deepEqual(a.last("start")?.party, [
    { slot: 0, kit: "vanguard" },
    { slot: 1, kit: "vanguard" },
  ]);
  assert.ok(!room.players.includes(ben), "Ben joined over HTTP but never opened a socket");
  assert.deepEqual(b.last("hello"), { t: "hello", room: room.code, slot: 1 }, "Cy is told her new slot");
  assert.equal(relay.admits(room.code, ben.token), false, "Ben's token no longer opens the room");
});

test("the lobby is broadcast on every change, and a second socket for a token replaces the first", () => {
  const { relay, room, clients, send } = lobby(["vanguard", "striker"]);
  send(1, { t: "kit", kit: "ranger" });
  assert.deepEqual(clients[0].last("lobby"), {
    t: "lobby",
    players: [
      { slot: 0, name: "Ana", kit: "vanguard", ready: true },
      { slot: 1, name: "P1", kit: "ranger", ready: true },
    ],
    host: 0,
  });
  const before = clients[0].all("lobby").length;
  send(1, { t: "kit", kit: "no_such_kit" });
  assert.equal(clients[0].all("lobby").length, before, "an unknown kit changes nothing");

  const again = new FakeClient();
  relay.open(room.code, room.players[1].token, again);
  assert.equal(clients[1].closed?.code, CLOSE_REPLACED);
  assert.deepEqual(again.last("hello"), { t: "hello", room: room.code, slot: 1 });
  relay.closed(clients[1]);
  assert.equal(room.players.length, 2, "the replaced socket closing does not take the player out");
});
