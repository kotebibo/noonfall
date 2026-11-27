// The verifier (contract C5). `judge` is tested on its own; the rest re-runs the shared vector
// training_trio.nfl with real headless Godot and must reproduce docs/vectors/vectors.json.
// Without Godot those tests are skipped: set GODOT_BIN to the Godot 4.7.2 console binary.

import assert from "node:assert/strict";
import { writeFileSync } from "node:fs";
import { join } from "node:path";
import { test } from "node:test";
import { config } from "../../src/config.ts";
import type { Outcome } from "../../src/net/protocol.ts";
import type { FinishedRun } from "../../src/net/relay.ts";
import { RunStore } from "../../src/net/runs.ts";
import { godotAvailable, judge, resim, verifyRun, type ResimResult } from "../../src/net/verify.ts";
import { tempDir, vectors, VECTORS_DIR, type VectorRun } from "./helpers.ts";

const trio = vectors.runs.find((run) => run.file === "training_trio.nfl")!;
const trioPath = join(VECTORS_DIR, trio.file);
const skip = godotAvailable() ? false : `Godot cannot be started at ${config.godotBin}; set GODOT_BIN to run the headless re-run tests`;

/** What the relay would hand over had a vector run been played through it by honest clients. */
function finishedFrom(run: VectorRun): FinishedRun {
  const { result } = run;
  // hashes[i] belongs to tick 30 * (i + 1), except the last, which belongs to the final tick.
  const hashTick = (i: number) => Math.min(30 * (i + 1), result.ticks);
  return {
    id: "00000000000000aa",
    room: "ABCD",
    nflPath: join(VECTORS_DIR, run.file),
    inputHash: result.inputHash,
    seed: run.seed,
    players: run.kits.map((kit, slot) => ({ slot, name: `P${slot}`, kit })),
    ticks: result.ticks + result.ignoredRows,
    reason: "over",
    claims: run.kits.map((_, slot) => ({ slot, tick: result.ticks, outcome: result.outcome as Outcome })),
    hashes: run.kits.flatMap((_, slot) => result.hashes.map((hash, i) => ({ slot, tick: hashTick(i), hash }))),
  };
}

function storeWith(finished: FinishedRun): RunStore {
  const store = new RunStore(tempDir());
  store.save({ id: finished.id, room: finished.room, status: "pending", rift: 0, class: 0, seed: finished.seed, players: finished.players, startedAt: new Date(0).toISOString() });
  return store;
}

test("judge confirms a run that agrees with the re-run in every respect", () => {
  assert.equal(judge(finishedFrom(trio), trio.result), undefined);
});

test("judge names the first disagreement", () => {
  const honest = finishedFrom(trio);
  const cases: [string, Partial<FinishedRun>, Partial<ResimResult>, RegExp][] = [
    ["another sim version", {}, { simVersion: 99 }, /sim version 99/],
    ["another input hash", { inputHash: "00".repeat(32) }, {}, /input hash/],
    ["nobody finished", { claims: [] }, {}, /no client reported/],
    ["clients disagree", { claims: [honest.claims[0], { ...honest.claims[1], outcome: "wipe" }] }, {}, /different results/],
    ["another outcome", {}, { outcome: "wipe" }, /reported clear at tick 563, the re-run gives wipe/],
    ["another tick", {}, { ticks: 562 }, /the re-run gives clear at tick 562/],
    ["one hash differs", { hashes: [...honest.hashes.slice(0, 5), { slot: 2, tick: 180, hash: "0000000000000000" }] }, {}, /slot 2 at tick 180/],
    ["a hash past the end", { hashes: [{ slot: 0, tick: 600, hash: trio.result.hashes[0] }] }, {}, /slot 0 at tick 600/],
    ["an off-schedule hash before the end", { hashes: [{ slot: 1, tick: 100, hash: trio.result.hashes[0] }] }, {}, /slot 1 at tick 100/],
  ];
  for (const [name, run, result, reason] of cases) {
    assert.match(judge({ ...honest, ...run }, { ...trio.result, ...result }) ?? "verified", reason, name);
  }
});

test("judge takes a final hash on a multiple of 30 once", () => {
  const result: ResimResult = { ...trio.result, ticks: 540, hashes: trio.result.hashes.slice(0, 18) };
  const run = { ...finishedFrom(trio), claims: [{ slot: 0, tick: 540, outcome: "clear" as Outcome }], hashes: [{ slot: 0, tick: 540, hash: result.hashes[17] }] };
  assert.equal(judge(run, result), undefined);
});

test("the headless re-run of training_trio.nfl reproduces vectors.json", { skip }, async () => {
  assert.deepEqual(await resim(trioPath, trio.kits), trio.result);
});

test("verifyRun marks an honest run verified and stores the re-run's verdict", { skip }, async () => {
  const finished = finishedFrom(trio);
  const store = storeWith(finished);
  const record = await verifyRun(finished, store);
  assert.equal(record.status, "verified", record.reason);
  const { outcome, ticks, deaths, bossHp, stateHash } = trio.result;
  assert.deepEqual(record.result, { outcome, ticks, deaths, bossHp });
  assert.equal(record.stateHash, stateHash);
  assert.ok(typeof record.verifyMs === "number" && record.verifyMs >= 0);
  assert.equal(store.get(finished.id)?.status, "verified", "the verdict is stored");
});

test("verifyRun rejects a run in which one client reported a hash the re-run does not reach", { skip }, async () => {
  const finished = finishedFrom(trio);
  finished.hashes[40] = { ...finished.hashes[40], hash: "0123456789abcdef" };
  const record = await verifyRun(finished, storeWith(finished));
  assert.equal(record.status, "rejected");
  assert.match(record.reason ?? "", /does not match the re-run/);
  assert.equal(record.stateHash, trio.result.stateHash, "the re-run's own result is kept beside the verdict");
});

test("the re-run refuses a malformed file, the wrong number of kits and the wrong kits", { skip }, async () => {
  const junk = join(tempDir(), "junk.nfl");
  writeFileSync(junk, "this is not a run log");
  await assert.rejects(resim(junk, ["striker"]), /not an NFL1 file/);
  await assert.rejects(resim(trioPath, ["striker"]), /expected 3 kits, got 1/);
  await assert.rejects(resim(trioPath, ["striker", "striker", "ranger"]), /loadout hash mismatch in slot 0/);
});
