// Paired replay with stamps (T-059's definition of done): a two-player Bell descent through the
// relay with a salt on every tick, a slot that goes absent and comes back, and a forged warden
// claim. Both clients' simulations (LockstepClient fed the exact frames each received) and the
// headless re-run of the relay's log must reach the same state hash at every 30th tick, and the
// forged claim must re-run to no roll. Skipped without Godot.

import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { config } from "../../src/config.ts";
import { ringTs } from "../../src/net/bell.ts";
import { encodeInput, type ClientMessage } from "../../src/net/protocol.ts";
import { Relay, type FinishedRun } from "../../src/net/relay.ts";
import type { JoinRequest } from "../../src/net/rooms.ts";
import { RunStore } from "../../src/net/runs.ts";
import { bellSeed } from "../../src/net/seeds.ts";
import { godotAvailable, resim } from "../../src/net/verify.ts";
import { FakeClient, FakeClock, installTestSeam, resetTestSeam, TEST_SEED_SECRET, tempDir, testSheet } from "./helpers.ts";

const skip = godotAvailable() ? false : `Godot cannot be started at ${config.godotBin}; set GODOT_BIN to run the paired replay`;
const BELL = 987654;
const DUO = ["vanguard_b1", "ranger_b1"];
const TICKS = 600;

before(() => installTestSeam());
after(() => resetTestSeam());

function fixture(id: number, sheetId: string): JoinRequest {
  return { wallet: `wallet-${id}`, character: sheetId, sheet: testSheet(sheetId) };
}

/** A deterministic, varied record: walking, turning, a swing now and then. */
function record(slot: number, t: number): number[] {
  const move = 1 + ((t >> 4) + slot * 5) % 16;
  const buttons = t % 37 === 0 ? 1 : t % 53 === 0 ? 4 : 0;
  return [t % 90 < 70 ? move : 0, (t * 3 + slot * 64) & 0xff, buttons, 0];
}

test("two clients and the headless re-run agree on a salted, stamped Bell descent; a forged claim rolls nothing", { skip }, async () => {
  const clock = new FakeClock();
  const store = new RunStore(tempDir());
  const finished: FinishedRun[] = [];
  const wallStart = ringTs(BELL) * 1000 + Math.ceil((2000 * 1000) / 30);
  const relay = new Relay({ store, clock, wall: () => wallStart + clock.time, onEnd: (run) => finished.push(run) });
  const { room, player } = relay.rooms.create(fixture(0, DUO[0]), undefined, false, { bell: BELL, floor: 1 });
  const players = [player, relay.rooms.join(room.code, fixture(1, DUO[1])).player];
  const clients = players.map((p) => {
    const c = new FakeClient();
    relay.open(room.code, p.token, c);
    return c;
  });
  const send = (slot: number, message: ClientMessage) => relay.receive(clients[slot], Buffer.from(JSON.stringify(message)), false);
  clients.forEach((_, slot) => send(slot, { t: "ready", ready: true }));
  send(0, { t: "start" });
  await Promise.resolve();
  await Promise.resolve();
  for (let t = 1; t <= TICKS; t++) {
    // Slot 1 falls silent from tick 200 to 320: stamped absent at its 90th silent tick, back after.
    for (let slot = 0; slot < 2; slot++) if (slot === 0 || t < 200 || t > 320) relay.receive(clients[slot], encodeInput(t, Uint8Array.from(record(slot, t))), true);
    // A forged claim: no rift is open, so the roll stamped on the next tick must be ignored.
    if (t === 400) send(0, { t: "claim", kind: "warden", rift: 1, opening: 0, tick: 400 });
    clock.advance(Math.floor((t * 1000) / 30) - clock.time);
  }
  assert.equal(clients[0].ticks.length, TICKS);
  assert.equal(clients[1].ticks.length, TICKS, "the absent slot was caught up to the live tick");
  clients.forEach((_, slot) => send(slot, { t: "over", tick: TICKS, outcome: "wipe" }));
  assert.equal(finished.length, 1);
  const run = finished[0];
  const stamped = [...clients[0].ticks.entries()].filter(([, f]) => f.stamps.length > 0).map(([i]) => i + 1);
  assert.deepEqual(stamped, [289, 321, 400], "absent, back, and the forged roll (the claim came before tick 400 closed)");

  // Each client's own frames, byte for byte, into a LockstepClient each.
  const dir = tempDir();
  const inputs = clients.map((c, slot) => {
    const path = join(dir, `slot${slot}.json`);
    writeFileSync(path, JSON.stringify({ slot, start: c.last("start"), frames: c.frames.map((f) => f.toString("hex")) }));
    return path;
  });
  const out = join(dir, "clients.json");
  const play = spawnSync(config.godotBin, ["--headless", "--path", config.gameDir, "-s", "res://net/tests/paired_replay.gd", "--", "--in", inputs.join(","), "--out", out], { encoding: "utf8", timeout: 300_000 });
  assert.equal(play.status, 0, `${play.stdout}\n${play.stderr}`);
  assert.doesNotMatch(play.stderr, /SCRIPT ERROR|Parse Error/, play.stderr);
  const sims = JSON.parse(readFileSync(out, "utf8")) as { slot: number; tick: number; hashes: string[]; ignoredStamps: number; phase: string }[];
  for (const sim of sims) {
    assert.equal(sim.phase, "RUNNING", `slot ${sim.slot}`);
    assert.equal(sim.tick, TICKS, `slot ${sim.slot} stepped every tick`);
  }
  assert.deepEqual(sims[1].hashes, sims[0].hashes, "the two clients agree at every 30th tick");

  // The relay's log, re-run headless with the Bell seed the server derives.
  const result = await resim(run.nflPath, run.sheetsPath, { bellSeed: bellSeed(TEST_SEED_SECRET, BELL).toString("hex"), timeoutMs: 300_000 });
  assert.equal(result.inputHash, run.inputHash);
  assert.equal(result.outcome, "running");
  assert.deepEqual(result.hashes, sims[0].hashes, "the re-run agrees with the clients");
  assert.equal(result.ignoredStamps, 1, "the forged roll was ignored");
  assert.equal(sims[0].ignoredStamps, 1);
  assert.deepEqual(result.rifts, [], "and rolled nothing");
});
