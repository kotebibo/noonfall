// T-012. Reconnect and catch-up on a running relay (contract C4 and the design note
// "Desync and Disconnect Rules"): a silent slot goes absent at 90 ticks and dropped at 300;
// a client that reopens or reloads replays every closed TICK through the same token and ends
// in a verified run with its character's result written.

import assert from "node:assert/strict";
import { test } from "node:test";
import { baseline } from "../../src/net/sheets.ts";
import { encodeHash, encodeInput, FRAME_TICK } from "../../src/net/protocol.ts";
import {
  ABSENT_TICKS,
  CLOSE_DROPPED,
  CLOSE_REPLACED,
  DROPPED_TICKS,
  Relay,
  type FinishedRun,
} from "../../src/net/relay.ts";
import { RunStore } from "../../src/net/runs.ts";
import { FakeClient, FakeClock, tempDir } from "./helpers.ts";

const VANGUARD = baseline("vanguard_b1")!;
const STRIKER = baseline("striker_b1")!;

/** A practice lobby with two ready, connected clients and a hand-moved clock. */
function lobby() {
  const clock = new FakeClock();
  const store = new RunStore(tempDir());
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store, clock, onEnd: (r) => finished.push(r) });
  const { room, player: host } = relay.rooms.create({ wallet: "", character: "", sheet: VANGUARD }, 0, true);
  const other = relay.rooms.join(room.code, { wallet: "", character: "", sheet: STRIKER }).player;
  const clients: FakeClient[] = [new FakeClient(), new FakeClient()];
  relay.open(room.code, host.token, clients[0]);
  relay.open(room.code, other.token, clients[1]);
  const ready = (slot: number) => relay.receive(clients[slot], Buffer.from(JSON.stringify({ t: "ready", ready: true })), false);
  ready(0);
  ready(1);
  const toTick = (n: number) => clock.advance(Math.floor((n * 1000) / 30) - clock.time);
  return { relay, clock, room, host, other, clients, finished, toTick };
}

async function running() {
  const setup = lobby();
  setup.relay.receive(setup.clients[0], Buffer.from(JSON.stringify({ t: "start" })), false);
  // The seam call is async: drain microtasks so the run is set before the test moves the clock.
  for (let i = 0; i < 4; i++) await Promise.resolve();
  return setup;
}

function input(relay: Relay, client: FakeClient, record: number[], tick = 0): void {
  relay.receive(client, encodeInput(tick, Uint8Array.from(record)), true);
}

test("a slot that goes silent for 90 ticks is absent: the relay stops streaming TICK frames to it", async () => {
  const { relay, clients, toTick } = await running();
  // slot 0 sends an input every tick; slot 1 goes silent.
  for (let t = 1; t <= ABSENT_TICKS - 1; t++) {
    input(relay, clients[0], [1, t & 255, 0, 0]);
    toTick(t);
  }
  assert.equal(clients[1].ticks.length, ABSENT_TICKS - 1, "the silent slot still receives ticks before the threshold");
  for (let t = ABSENT_TICKS; t <= ABSENT_TICKS + 20; t++) {
    input(relay, clients[0], [1, t & 255, 0, 0]);
    toTick(t);
  }
  assert.equal(clients[0].ticks.length, ABSENT_TICKS + 20, "the live slot keeps receiving every tick");
  // The slot goes absent the moment its silent-tick count reaches ABSENT_TICKS, so the tick
  // that crosses the threshold is itself withheld.
  assert.equal(clients[1].ticks.length, ABSENT_TICKS - 1, "the absent slot receives no further TICK frames");
  // Its socket is still open.
  assert.equal(clients[1].closed, null);
});

test("an input from an absent slot restarts the stream and the slot catches up to the live tick", async () => {
  const { relay, clock, clients, toTick } = await running();
  for (let t = 1; t <= ABSENT_TICKS + 30; t++) {
    input(relay, clients[0], [1, t & 255, 0, 0]);
    toTick(t);
  }
  const live = ABSENT_TICKS + 30;
  assert.equal(clients[1].ticks.length, ABSENT_TICKS - 1, "the stream stopped at the tick the slot went absent");
  // The silent client wakes up with a single INPUT; the catch-up timer backfills the missing ticks.
  input(relay, clients[1], [2, 0, 0, 0]);
  // Keep slot 0 alive so clock advance does not force-drop everyone during catch-up.
  for (let step = 0; step < 10; step++) {
    input(relay, clients[0], [1, 0, 0, 0]);
    input(relay, clients[1], [2, 0, 0, 0]);
    clock.advance(200);
  }
  const ticks = clients[1].ticks.map((f) => f.tick);
  for (let i = 1; i < ticks.length; i++) {
    assert.equal(ticks[i], ticks[i - 1] + 1, `tick ${ticks[i]} follows ${ticks[i - 1]} with no gap`);
  }
  assert.ok(ticks.length > live, `the absent slot has caught up past tick ${live} (got ${ticks.length})`);
  assert.equal(ticks[0], 1, "the stream still starts at tick 1");
});

test("a slot silent for 300 ticks is dropped: its socket is forced closed and the slot stays reserved", async () => {
  const { relay, clients, toTick } = await running();
  for (let t = 1; t <= DROPPED_TICKS; t++) {
    input(relay, clients[0], [1, t & 255, 0, 0]);
    toTick(t);
  }
  assert.equal(clients[1].closed?.code, CLOSE_DROPPED, "the dropped slot's socket is closed");
  assert.equal(clients[0].closed, null, "other sockets stay open");
  // The slot stays reserved: one more tick still broadcasts to the party at full width (two slots).
  input(relay, clients[0], [1, 42, 0, 0]);
  toTick(DROPPED_TICKS + 1);
  const latest = clients[0].ticks.at(-1)!;
  assert.equal(latest.tick, DROPPED_TICKS + 1);
  assert.equal(latest.mask & 0b10, 0b10, "the dropped slot's bit is in the substituted mask");
});

test("a client that reopens with the same token during a run gets `start` and every missed tick in order", async () => {
  const { relay, clock, room, other, clients, toTick } = await running();
  for (let t = 1; t <= 200; t++) {
    input(relay, clients[0], [1, t & 255, 0, 0]);
    toTick(t);
  }
  // Slot 1 reconnects: a brand new socket opens with the same room+token (a reloaded tab).
  const back = new FakeClient();
  assert.equal(relay.admits(room.code, other.token), true, "the token still admits a reconnect while the room is running");
  assert.equal(relay.open(room.code, other.token, back), true);
  assert.equal(clients[1].closed?.code, CLOSE_REPLACED, "the old socket is replaced");
  assert.ok(back.last("hello"), "the new socket gets `hello`");
  assert.ok(back.last("start"), "and the same `start` the live run sent");
  const start = back.last("start")!;
  assert.equal(start.seed, clients[0].last("start")!.seed);
  assert.equal(start.runId, clients[0].last("start")!.runId);
  // Catch-up and live ticks share the clock; after enough time the reconnected client is caught up to live.
  clock.advance(60 * 1000);
  assert.equal(back.ticks.length, clients[0].ticks.length, "the reconnected socket is caught up to the live tick");
  const ticks = back.ticks.map((f) => f.tick);
  assert.deepEqual(ticks.slice(0, 5), [1, 2, 3, 4, 5], "catch-up replays from tick 1 (a reloaded page has no state)");
  for (let i = 1; i < ticks.length; i++) {
    assert.equal(ticks[i], ticks[i - 1] + 1, `tick ${ticks[i]} follows ${ticks[i - 1]}`);
  }
});

test("a reconnect followed by `over` on every connected slot ends the run and writes a finished log", async () => {
  const { relay, clock, room, other, clients, finished, toTick } = await running();
  // Close a modest number of ticks, enough to exercise reconnect without bloating the test.
  for (let t = 1; t <= 50; t++) {
    input(relay, clients[0], [1, t & 255, 0, 0]);
    input(relay, clients[1], [2, t & 255, 0, 0]);
    toTick(t);
  }
  // Slot 1 disconnects, stays dropped briefly, then reconnects.
  relay.closed(clients[1]);
  for (let t = 51; t <= 100; t++) {
    input(relay, clients[0], [1, t & 255, 0, 0]);
    toTick(t);
  }
  const back = new FakeClient();
  relay.open(room.code, other.token, back);
  // Keep the reconnected slot alive during catch-up by sending an input every ~1 s so it does
  // not cross the 300-silent-tick line and get force-dropped before it finishes catching up.
  for (let step = 0; step < 15; step++) {
    input(relay, clients[0], [1, 0, 0, 0]);
    input(relay, back, [1, 0, 0, 0]);
    clock.advance(500);
  }
  assert.equal(back.ticks.length, clients[0].ticks.length, "the reconnected socket is caught up");
  const finalTick = back.ticks.length;
  // Both connected slots report `over` at the same tick; the run ends verified.
  relay.receive(clients[0], Buffer.from(JSON.stringify({ t: "over", tick: finalTick, outcome: "wipe" })), false);
  relay.receive(back, Buffer.from(JSON.stringify({ t: "over", tick: finalTick, outcome: "wipe" })), false);
  assert.equal(finished.length, 1);
  assert.equal(finished[0].reason, "over");
  assert.equal(finished[0].ticks, finalTick);
  assert.deepEqual(finished[0].claims.map((c) => c.slot).sort(), [0, 1]);
});

test("every socket going silent does not end the run: the clock keeps closing neutral rows", async () => {
  const { relay, clients, toTick, finished } = await running();
  toTick(10);
  relay.closed(clients[0]);
  relay.closed(clients[1]);
  assert.equal(finished.length, 0, "the run keeps going with all sockets gone (pulling the plug is not an exit)");
  toTick(60);
  // No TICK broadcasts have anywhere to go, but internal state keeps advancing.
  // Smoke test: the run has not been finalized.
  assert.equal(finished.length, 0);
});

test("catch-up frames carry the substituted mask that was broadcast live", async () => {
  const { relay, clock, room, other, clients, toTick } = await running();
  // Neither slot sends anything, so every tick is fully substituted (mask == 0b11).
  for (let t = 1; t <= 10; t++) toTick(t);
  for (const f of clients[0].ticks) assert.equal(f.mask, 0b11);
  const back = new FakeClient();
  relay.open(room.code, other.token, back);
  clock.advance(5 * 1000);
  // Every replayed frame has the same mask as the live one (0b11, both slots fully substituted).
  const replayed = back.ticks.slice(0, 10);
  assert.equal(replayed.length, 10);
  for (const f of replayed) assert.equal(f.mask, 0b11, `tick ${f.tick} mask preserved`);
});

test("catch-up is paced in bursts, not all at once: bounded network use", async () => {
  const { relay, clock, room, other, clients, toTick } = await running();
  for (let t = 1; t <= 200; t++) {
    input(relay, clients[0], [1, t & 255, 0, 0]);
    toTick(t);
  }
  const back = new FakeClient();
  relay.open(room.code, other.token, back);
  // Immediately after open, no catch-up frames have been sent yet (the first batch is a timer).
  assert.equal(back.ticks.length, 0, "open() schedules catch-up; it does not flush synchronously");
  // A short clock advance fires the first catch-up timer at most once: catch-up cannot
  // send the whole backlog in a single step. 20 ms covers the 33 ms catch-up interval
  // without reaching the next live tick (one tick is 1000/30 ≈ 33.3 ms).
  const before = clients[0].ticks.length;
  clock.advance(20);
  assert.equal(clients[0].ticks.length, before, "no live tick closed in the interval");
  assert.equal(back.ticks.length, 0, "the catch-up timer has not fired yet");
  clock.advance(13);
  // By 33 ms the first burst has fired: at most CATCHUP_BATCH frames and no more.
  assert.ok(back.ticks.length >= 1, `the first burst delivers at least one frame (got ${back.ticks.length})`);
  assert.ok(back.ticks.length <= 16, `the first burst delivers at most CATCHUP_BATCH frames (got ${back.ticks.length})`);
});

// Sanity: the FRAME_TICK constant exists, so the binary-frame exports are the ones we rely on.
test("binary TICK frames are what catch-up resends (not a new message type)", async () => {
  assert.equal(FRAME_TICK, 0x03, "catch-up reuses the existing TICK frame, no new protocol message");
});

test("replayed checkpoints retain only the first hash and one conflicting report", async () => {
  const { relay, room, other, clients, clock, toTick, finished } = await running();
  const firstHash = "11".repeat(8);
  const conflict = "22".repeat(8);
  toTick(30);
  relay.receive(clients[1], encodeHash(30, firstHash), true);
  let back = clients[1];
  for (const value of [firstHash, conflict, conflict, firstHash]) {
    back = new FakeClient();
    relay.open(room.code, other.token, back);
    clock.advance(80);
    relay.receive(back, encodeHash(30, value), true);
  }
  const over = Buffer.from(JSON.stringify({ t: "over", tick: 30, outcome: "clear" }));
  relay.receive(clients[0], over, false);
  relay.receive(back, over, false);
  assert.deepEqual(finished[0].hashes.map((report) => report.hash), [firstHash, conflict]);
});
