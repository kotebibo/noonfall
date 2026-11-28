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
import { baseline } from "../../src/net/sheets.ts";
import { godotAvailable, judge, resim, verifyRun, type ResimResult } from "../../src/net/verify.ts";
import { tempDir, vectors, VECTORS_DIR, type VectorRun } from "./helpers.ts";

const trio = vectors.runs.find((run) => run.file === "training_trio.nfl")!;
const trioPath = join(VECTORS_DIR, trio.file);
const trioSheetsPath = join(tempDir(), "training_trio.sheets.json");
writeFileSync(trioSheetsPath, JSON.stringify(trio.sheets.map((id) => baseline(id)!)));

const skip = godotAvailable() ? false : `Godot cannot be started at ${config.godotBin}; set GODOT_BIN to run the headless re-run tests`;

/** What the relay would hand over had a vector run been played through it by honest clients. */
function finishedFrom(run: VectorRun, sheetsPath: string): FinishedRun {
  const { result } = run;
  const hashTick = (i: number) => Math.min(30 * (i + 1), result.ticks);
  return {
    id: "00000000000000aa",
    room: "ABCD",
    nflPath: join(VECTORS_DIR, run.file),
    sheetsPath,
    inputHash: result.inputHash,
    seed: run.seed,
    rift: run.rift ?? 0,
    practice: true,
    players: run.sheets.map((sheetId, slot) => ({ slot, name: `P${slot}`, character: sheetId, wallet: "" })),
    sheets: run.sheets.map((id) => baseline(id)!),
    ticks: result.ticks + result.ignoredRows,
    reason: "over",
    claims: run.sheets.map((_, slot) => ({ slot, tick: result.ticks, outcome: result.outcome as Outcome })),
    hashes: run.sheets.flatMap((_, slot) => result.hashes.map((hash, i) => ({ slot, tick: hashTick(i), hash }))),
  };
}

function storeWith(finished: FinishedRun): RunStore {
  const store = new RunStore(tempDir());
  store.save({
    id: finished.id,
    room: finished.room,
    status: "pending",
    rift: 0,
    practice: finished.practice,
    seed: finished.seed,
    players: finished.players,
    sheets: finished.sheets,
    startedAt: new Date(0).toISOString(),
  });
  return store;
}

test("judge confirms a run that agrees with the re-run in every respect", () => {
  assert.equal(judge(finishedFrom(trio, trioSheetsPath), trio.result).kind, "verified");
});

test("judge names the first disagreement", () => {
  const honest = finishedFrom(trio, trioSheetsPath);
  const cases: [string, Partial<FinishedRun>, Partial<ResimResult>, RegExp][] = [
    ["another sim version", {}, { simVersion: 99 }, /sim version 99/],
    ["another input hash", { inputHash: "00".repeat(32) }, {}, /input hash/],
    ["nobody finished", { claims: [] }, {}, /no client reported/],
    ["clients disagree", { claims: [honest.claims[0], { ...honest.claims[1], outcome: "wipe" }] }, {}, /different results/],
    ["another outcome", {}, { outcome: "wipe" }, /re-run gives wipe/],
    ["another tick", {}, { ticks: trio.result.ticks - 1 }, /the re-run gives/],
    ["one hash differs", { hashes: honest.hashes.map((h) => (h.slot === 2 && h.tick === 180 ? { ...h, hash: "0000000000000000" } : h)) }, {}, /slot 2 at tick 180/],
    ["a hash past the end", { hashes: honest.hashes.concat({ slot: 0, tick: trio.result.ticks + 60, hash: trio.result.hashes[0] }) }, {}, /slot 0 at tick/],
  ];
  for (const [name, run, result, reason] of cases) {
    const v = judge({ ...honest, ...run }, { ...trio.result, ...result });
    assert.notEqual(v.kind, "verified", name);
    assert.match((v as { reason: string }).reason, reason, name);
  }
});

test("the headless re-run of training_trio.nfl reproduces vectors.json", { skip }, async () => {
  const result = await resim(trioPath, trioSheetsPath);
  assert.equal(result.simVersion, trio.result.simVersion);
  assert.equal(result.outcome, trio.result.outcome);
  assert.equal(result.ticks, trio.result.ticks);
  assert.equal(result.inputHash, trio.result.inputHash);
  assert.equal(result.stateHash, trio.result.stateHash);
});

test("verifyRun marks an honest run verified and stores the re-run's verdict", { skip }, async () => {
  const finished = finishedFrom(trio, trioSheetsPath);
  const store = storeWith(finished);
  const record = await verifyRun(finished, store);
  assert.equal(record.status, "verified", record.reason);
  assert.equal(record.result?.outcome, trio.result.outcome);
  assert.equal(record.result?.ticks, trio.result.ticks);
  assert.equal(record.stateHash, trio.result.stateHash);
  assert.ok(typeof record.verifyMs === "number" && record.verifyMs >= 0);
  assert.equal(store.get(finished.id)?.status, "verified");
});

test("verifyRun rejects a run whose hashes disagree with the re-run", { skip }, async () => {
  const finished = finishedFrom(trio, trioSheetsPath);
  finished.hashes[40] = { ...finished.hashes[40], hash: "0123456789abcdef" };
  const record = await verifyRun(finished, storeWith(finished));
  assert.equal(record.status, "rejected");
  assert.match(record.reason ?? "", /does not match the re-run/);
  assert.equal(record.stateHash, trio.result.stateHash);
});

test("a malformed file is void, not rejected", { skip }, async () => {
  const junk = join(tempDir(), "junk.nfl");
  writeFileSync(junk, "this is not a run log");
  await assert.rejects(resim(junk, trioSheetsPath), /not an NFL1 or NFL2 file/);
});

test("the headless re-run of the Bell vector with --bell-seed reproduces vectors.json (C5 as amended for M2)", { skip }, async () => {
  const bell = (vectors as unknown as { bellRuns: (VectorRun & { bellSeed: string })[] }).bellRuns[0];
  const sheetsPath = join(tempDir(), "bell.sheets.json");
  writeFileSync(sheetsPath, JSON.stringify(bell.sheets.map((id) => baseline(id)!)));
  const result = await resim(join(VECTORS_DIR, bell.file), sheetsPath, { bellSeed: bell.bellSeed, timeoutMs: 120_000 });
  assert.equal(result.inputHash, bell.result.inputHash);
  assert.equal(result.stateHash, bell.result.stateHash);
  assert.equal(result.outcome, bell.result.outcome);
  assert.equal(result.ticks, bell.result.ticks);
  assert.equal(result.bell, (bell.result as { bell?: number }).bell);
  await assert.rejects(resim(join(VECTORS_DIR, bell.file), sheetsPath), /--bell-seed/, "a Bell descent needs the seed");
  await assert.rejects(resim(join(VECTORS_DIR, bell.file), sheetsPath, { bellSeed: "00".repeat(32) }), /floor 1 of this Bell/);
});
