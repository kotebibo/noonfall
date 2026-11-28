// The verifier at Bell scale (T-061): the durable verify queue (a run closed before a restart is
// still judged after it), logs compressed after their verdict and served at GET
// /api/runs/:id/log, and the pool of persistent headless workers, which must give the same
// result as the one-shot re-run, job after job. The pool tests need Godot.

import assert from "node:assert/strict";
import { copyFileSync, existsSync, readFileSync, writeFileSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { join } from "node:path";
import { gunzipSync } from "node:zlib";
import { after, before, test } from "node:test";
import { config } from "../../src/config.ts";
import { createApp, type App } from "../../src/index.ts";
import type { Outcome } from "../../src/net/protocol.ts";
import type { FinishedRun } from "../../src/net/relay.ts";
import { baseline } from "../../src/net/sheets.ts";
import { compressedPaths, godotAvailable, resim, verifyTimeout, type ResimResult } from "../../src/net/verify.ts";
import { VerifyPool } from "../../src/net/workers.ts";
import { installTestSeam, resetTestSeam, tempDir, vectors, VECTORS_DIR, type VectorRun } from "./helpers.ts";

const skip = godotAvailable() ? false : `Godot cannot be started at ${config.godotBin}; set GODOT_BIN to run the worker pool tests`;
const trio = vectors.runs.find((run) => run.file === "training_trio.nfl")!;

before(() => installTestSeam());
after(() => resetTestSeam());

const apps: App[] = [];
after(async () => {
  await Promise.all(apps.map((app) => app.close().catch(() => undefined)));
});

async function boot(dataDir: string, fakeResim?: (path: string) => Promise<ResimResult>) {
  const app = createApp({ dataDir, roomsPerMinute: 0, ...(fakeResim ? { resim: (path: string) => fakeResim(path) } : {}) });
  apps.push(app);
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  return { app, base: `http://127.0.0.1:${(app.server.address() as AddressInfo).port}` };
}

/** The trio vector as the relay would hand it over, its log and sheets in the app's run folder. */
function stage(app: App, id: string, run: VectorRun = trio): FinishedRun {
  copyFileSync(join(VECTORS_DIR, run.file), app.store.nflPath(id));
  const sheets = run.sheets.map((s) => baseline(s)!);
  writeFileSync(app.store.sheetsPath(id), JSON.stringify(sheets));
  const players = run.sheets.map((s, slot) => ({ slot, name: `P${slot}`, character: s, wallet: "" }));
  app.store.save({ id, room: "ABCD", status: "pending", rift: run.rift ?? 0, practice: true, seed: run.seed, players, sheets, startedAt: new Date(0).toISOString() });
  const { result } = run;
  const hashTick = (i: number) => Math.min(30 * (i + 1), result.ticks);
  app.store.update(id, { end: "over", rows: result.ticks + result.ignoredRows, inputHash: result.inputHash });
  return {
    id, room: "ABCD", nflPath: app.store.nflPath(id), sheetsPath: app.store.sheetsPath(id), inputHash: result.inputHash, seed: run.seed,
    rift: run.rift ?? 0, practice: true, players, sheets, ticks: result.ticks + result.ignoredRows, reason: "over",
    claims: run.sheets.map((_, slot) => ({ slot, tick: result.ticks, outcome: result.outcome as Outcome })),
    hashes: run.sheets.flatMap((_, slot) => result.hashes.map((hash, i) => ({ slot, tick: hashTick(i), hash }))),
  };
}

test("the timeout grows with the run: a whole floor is not cut off", () => {
  assert.equal(verifyTimeout(0), config.verifyTimeoutMs);
  assert.ok(verifyTimeout(21_600) >= config.verifyTimeoutMs + 21_600 * 2.3 * 2, "at least twice the measured mean");
});

test("a run closed before a restart is judged after it; its log is compressed and served", async () => {
  const dataDir = tempDir();
  // The first process closed the run and stored its job, then died before the re-run.
  const first = await boot(dataDir, async () => trio.result);
  const finished = stage(first.app, "00000000000000e1");
  first.app.store.db.prepare("INSERT INTO verify_jobs (run_id, finished, created_at) VALUES (?, ?, ?)").run(finished.id, JSON.stringify(finished), new Date().toISOString());
  await first.app.close();

  const second = await boot(dataDir, async () => trio.result);
  const deadline = Date.now() + 5000;
  while (second.app.store.get(finished.id)?.status === "pending" && Date.now() < deadline) await new Promise((r) => setTimeout(r, 20));
  const record = second.app.store.get(finished.id)!;
  assert.equal(record.status, "verified", record.reason);
  while (existsSync(second.app.store.nflPath(finished.id)) && Date.now() < deadline) await new Promise((r) => setTimeout(r, 20));
  assert.ok(!existsSync(second.app.store.nflPath(finished.id)), "the plain log is gone");
  const gz = compressedPaths(second.app.store, finished.id);
  assert.ok(existsSync(gz.nfl) && existsSync(gz.sheets), "kept compressed");
  assert.ok(gunzipSync(readFileSync(gz.nfl)).equals(readFileSync(join(VECTORS_DIR, trio.file))));
  assert.deepEqual(second.app.db.prepare("SELECT run_id FROM verify_jobs").all(), [], "the job is done");

  const plain = await fetch(`${second.base}/api/runs/${finished.id}/log`, { headers: { "accept-encoding": "identity" } });
  assert.equal(plain.status, 200);
  assert.equal(plain.headers.get("content-type"), "application/octet-stream");
  assert.ok(Buffer.from(await plain.arrayBuffer()).equals(readFileSync(join(VECTORS_DIR, trio.file))), "the .nfl bytes");
  const zipped = await fetch(`${second.base}/api/runs/${finished.id}/log`);
  assert.ok(Buffer.from(await zipped.arrayBuffer()).equals(readFileSync(join(VECTORS_DIR, trio.file))), "fetch undoes the gzip it asked for");
});

test("GET /api/runs/:id/log is 404 until the run has ended", async () => {
  const { app, base } = await boot(tempDir(), async () => trio.result);
  copyFileSync(join(VECTORS_DIR, trio.file), app.store.nflPath("00000000000000e2"));
  app.store.save({ id: "00000000000000e2", room: "ABCD", status: "pending", rift: 0, practice: true, seed: trio.seed, players: [], sheets: [], startedAt: new Date(0).toISOString() });
  assert.equal((await fetch(`${base}/api/runs/00000000000000e2/log`)).status, 404);
  assert.equal((await fetch(`${base}/api/runs/00000000000000ff/log`)).status, 404);
});

// ---------- the pool (Godot) ----------

test("a persistent worker re-runs log after log exactly as the one-shot re-run", { skip }, async () => {
  const dir = tempDir();
  const pool = new VerifyPool({ dir, size: 1 });
  try {
    const sheetsPath = join(dir, "trio.sheets.json");
    writeFileSync(sheetsPath, JSON.stringify(trio.sheets.map((s) => baseline(s)!)));
    const bell = (vectors as unknown as { bellRuns: (VectorRun & { bellSeed: string })[] }).bellRuns[0];
    const bellSheets = join(dir, "bell.sheets.json");
    writeFileSync(bellSheets, JSON.stringify(bell.sheets.map((s) => baseline(s)!)));
    const one = await pool.resim(join(VECTORS_DIR, trio.file), sheetsPath, { timeoutMs: 120_000 });
    const two = await pool.resim(join(VECTORS_DIR, bell.file), bellSheets, { bellSeed: bell.bellSeed, timeoutMs: 120_000 });
    const three = await pool.resim(join(VECTORS_DIR, trio.file), sheetsPath, { timeoutMs: 120_000 });
    assert.equal(one.stateHash, trio.result.stateHash);
    assert.deepEqual(one.hashes, trio.result.hashes);
    assert.equal(two.stateHash, bell.result.stateHash, "a Bell descent with its seed");
    assert.deepEqual(three, one, "the third job, in the same process, is the first again");
    assert.deepEqual(pool.served, [3], "one worker served all three");
    const oneShot = await resim(join(VECTORS_DIR, trio.file), sheetsPath);
    assert.equal(oneShot.stateHash, one.stateHash);
    await assert.rejects(pool.resim(join(dir, "missing.nfl"), sheetsPath), /cannot read/);
    await assert.rejects(pool.resim(join(VECTORS_DIR, bell.file), bellSheets, { bellSeed: bell.bellSeed, timeoutMs: 1 }), /longer than 1 ms/, "an overrun is killed");
    const after = await pool.resim(join(VECTORS_DIR, trio.file), sheetsPath, { timeoutMs: 120_000 });
    assert.equal(after.stateHash, trio.result.stateHash, "a fresh worker replaces the killed one");
  } finally {
    await pool.close();
  }
});

test("a public re-run from the downloaded log and sheets reproduces the verdict's state hash", { skip }, async () => {
  const { app, base } = await boot(tempDir());
  const finished = stage(app, "00000000000000e3");
  app.store.db.prepare("INSERT INTO verify_jobs (run_id, finished, created_at) VALUES (?, ?, ?)").run(finished.id, JSON.stringify(finished), new Date().toISOString());
  await app.close();
  const again = await boot(join(app.store.dir, ".."));
  const deadline = Date.now() + 120_000;
  while (again.app.store.get(finished.id)?.status === "pending" && Date.now() < deadline) await new Promise((r) => setTimeout(r, 100));
  const view = (await (await fetch(`${again.base}/api/runs/${finished.id}`)).json()) as { status: string; stateHash: string; sheets: unknown[] };
  assert.equal(view.status, "verified");
  const dir = tempDir();
  writeFileSync(join(dir, "run.nfl"), Buffer.from(await (await fetch(`${again.base}/api/runs/${finished.id}/log`)).arrayBuffer()));
  writeFileSync(join(dir, "run.sheets.json"), JSON.stringify(view.sheets));
  const mine = await resim(join(dir, "run.nfl"), join(dir, "run.sheets.json"));
  assert.equal(mine.stateHash, view.stateHash);
});
