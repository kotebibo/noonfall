// T-040: the descent hooks called by the relay (lock before start), by the verifier (verdicts
// and chain records) and by the chain queue (durable, idempotent, at-least-once). Everything
// here goes through public entry points with an injected seam, a fake clock, and the sheets of
// docs/vectors (contract C9) — no fake chain, no changes to server/src/chain.

import assert from "node:assert/strict";
import { readFileSync, readdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { mkdtempSync } from "node:fs";
import { before, after, test } from "node:test";
import { ChainQueue } from "../../src/net/chainQueue.ts";
import type { ChainSeam, VerifiedRun, VoidRun, DescentLock } from "../../src/net/descent.ts";
import { encodeHash } from "../../src/net/protocol.ts";
import type { ClientMessage } from "../../src/net/protocol.ts";
import {
  CLOSE_NORMAL,
  END_LINGER_MS,
  INPUT_LEAD,
  Relay,
  type FinishedRun,
} from "../../src/net/relay.ts";
import { RunStore } from "../../src/net/runs.ts";
import type { Sheet } from "../../src/net/sheets.ts";
import { judge, verifyRun, type ResimResult } from "../../src/net/verify.ts";
import { FakeClient, FakeClock } from "./helpers.ts";
import { config } from "../../src/config.ts";

import { encode } from "../../src/net/nfl.ts";
import { deriveAttemptSeed, seedCommitment } from "../../src/net/attempt.ts";

const originalSecret = config.seedSecret;
before(() => { config.seedSecret = "descent-test-fixture"; });
after(() => { config.seedSecret = originalSecret; });

const VECTORS = JSON.parse(readFileSync(join(import.meta.dirname, "../../../docs/vectors/vectors.json"), "utf8")) as {
  sheets: Record<string, { canonicalJson: string; sheetHash: string }>;
};
const SHEET_IDS = ["vanguard_b1", "striker_b1", "ranger_b1"];
const sheetCache = new Map<string, Sheet>();
const sheetOf = (id: string): Sheet => {
  let s = sheetCache.get(id);
  if (!s) {
    s = JSON.parse(VECTORS.sheets[id].canonicalJson) as Sheet;
    sheetCache.set(id, s);
  }
  return s;
};
const TRAINING_RIFT = 0; // kind=training, time_limit=5400

function tempDir(prefix = "noonfall-t040-"): string {
  return mkdtempSync(join(tmpdir(), prefix));
}

/** Drain the microtask queue until every scheduled callback has run. */
async function flush(): Promise<void> {
  for (let i = 0; i < 10; i++) await new Promise((r) => setImmediate(r));
}

/** A seam that records every call and lets a test control what each one returns. */
function fakeSeam(overrides: Partial<ChainSeam> = {}): ChainSeam & {
  beginCalls: DescentLock[];
  verifiedCalls: VerifiedRun[];
  voidCalls: VoidRun[];
} {
  const beginCalls: DescentLock[] = [];
  const verifiedCalls: VerifiedRun[] = [];
  const voidCalls: VoidRun[] = [];
  return {
    sessionWallet: () => undefined,
    async checkCharacter() {
      throw new Error("not used in this test");
    },
    async beginDescent(lock) {
      beginCalls.push(lock);
      return lock.characters.map((_, i) => sheetOf(SHEET_IDS[i % SHEET_IDS.length]));
    },
    async onRunVerified(run) {
      verifiedCalls.push(run);
      return [`sig-verified-${run.runId}`];
    },
    async onRunVoid(run) {
      voidCalls.push(run);
      return [`sig-void-${run.runId}`];
    },
    ...overrides,
    beginCalls,
    verifiedCalls,
    voidCalls,
  };
}

/** Builds a relay with a chain seam the test can observe, plus helpers to drive it. */
function relayWith(seam: ChainSeam, options: { practice?: boolean; players?: number } = {}) {
  const players = options.players ?? 3;
  const clock = new FakeClock();
  const store = new RunStore(tempDir());
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store, clock, seam, onEnd: (run) => finished.push(run) });
  const roster = Array.from({ length: players }, (_, i) => ({
    wallet: options.practice ? "" : `wallet-${i}`,
    character: options.practice ? "" : `asset-${i}`,
    sheet: sheetOf(SHEET_IDS[i % SHEET_IDS.length]),
  }));
  const { room, player: host } = relay.rooms.create(roster[0], TRAINING_RIFT, options.practice ?? false);
  const joined = [host, ...roster.slice(1).map((r) => relay.rooms.join(room.code, r).player)];
  const clients = joined.map((p) => {
    const c = new FakeClient();
    relay.open(room.code, p.token, c);
    return c;
  });
  const send = (slot: number, message: ClientMessage) =>
    relay.receive(clients[slot], Buffer.from(JSON.stringify(message)), false);
  for (let slot = 0; slot < players; slot++) send(slot, { t: "ready", ready: true });
  const hash = (slot: number, tick: number, hex: string) =>
    relay.receive(clients[slot], encodeHash(tick, hex), true);
  const toTick = (n: number) => clock.advance(Math.floor((n * 1000) / 30) - clock.time);
  return { clock, store, finished, relay, room, clients, send, hash, toTick, joined };
}

// ---------------------------------------------------------------------------
// Relay: the lock before start
// ---------------------------------------------------------------------------

test("a non-practice start calls beginDescent once, sends start with the returned sheets", async () => {
  const seam = fakeSeam();
  const s = relayWith(seam);
  s.send(0, { t: "start" });
  await flush();
  assert.equal(seam.beginCalls.length, 1);
  assert.equal(seam.beginCalls[0].practice, false);
  assert.equal(seam.beginCalls[0].rift, TRAINING_RIFT);
  assert.deepEqual(seam.beginCalls[0].characters, ["asset-0", "asset-1", "asset-2"]);
  const start = s.clients[0].last("start");
  assert.ok(start);
  assert.equal(start!.lead, INPUT_LEAD);
  assert.equal(start!.party.length, 3);
});

test("a practice room never calls beginDescent and uses the sheets the players joined with", async () => {
  const seam = fakeSeam();
  const s = relayWith(seam, { practice: true, players: 2 });
  s.send(0, { t: "start" });
  await Promise.resolve();
  assert.equal(seam.beginCalls.length, 0, "practice skips the chain lock");
  const start = s.clients[0].last("start");
  assert.ok(start);
  assert.equal(start!.party.length, 2);
});

test("two `start` frames during one lock do not fire the lock twice (fixed roster)", async () => {
  let releaseLock!: (sheets: Sheet[]) => void;
  const seam = fakeSeam({
    beginDescent: (lock) =>
      new Promise<Sheet[]>((done) => {
        releaseLock = done;
        (seam as { beginCalls: DescentLock[] }).beginCalls.push(lock);
      }),
  });
  const s = relayWith(seam);
  s.send(0, { t: "start" });
  s.send(0, { t: "start" });
  s.send(0, { t: "start" });
  await Promise.resolve();
  assert.equal(seam.beginCalls.length, 1, "the second start is ignored while the lock is in flight");
  releaseLock(seam.beginCalls[0].characters.map((_, i) => sheetOf(SHEET_IDS[i])));
  await flush();
  assert.ok(s.clients[0].last("start"));
});

test("a failed lock refuses the start and abandons every character through the seam", async () => {
  const seam = fakeSeam({
    async beginDescent(lock) {
      (seam as { beginCalls: DescentLock[] }).beginCalls.push(lock);
      throw new Error("chain unreachable");
    },
  });
  const s = relayWith(seam);
  s.send(0, { t: "start" });
  await flush();
  const refused = s.clients[0].last("refused");
  assert.equal(refused?.reason, "chain unreachable");
  assert.equal(seam.voidCalls.length, 1, "the seam is told to abandon the locks");
  assert.deepEqual(
    seam.voidCalls[0].players.map((p) => p.character),
    ["asset-0", "asset-1", "asset-2"],
  );
  assert.equal(s.room.state, "lobby", "the room stays a lobby after a refused start");
});

test("a seam returning the wrong number of sheets refuses and abandons", async () => {
  const seam = fakeSeam({
    async beginDescent(lock) {
      (seam as { beginCalls: DescentLock[] }).beginCalls.push(lock);
      return [sheetOf("vanguard_b1")]; // only one sheet for a trio
    },
  });
  const s = relayWith(seam);
  s.send(0, { t: "start" });
  await flush();
  assert.ok(s.clients[0].last("refused"));
  assert.equal(seam.voidCalls.length, 1);
});

// ---------------------------------------------------------------------------
// Relay: a pool room's lock names its pool (CR-004)
// ---------------------------------------------------------------------------

test("CR-004: a pool room's lock and its finished run carry roomPool(code).poolId", async () => {
  const asked: string[] = [];
  const seam = fakeSeam({
    roomPool(code) {
      asked.push(code);
      return { poolId: "7", band: 1, partyId: "3" };
    },
  });
  const s = relayWith(seam);
  s.send(0, { t: "start" });
  await flush();
  assert.deepEqual(asked, [s.room.code], "read once, before the lock");
  assert.equal(seam.beginCalls[0].poolId, "7");
  s.toTick(5);
  for (const client of s.clients) s.relay.closed(client);
  assert.equal(s.finished[0].poolId, "7", "the verifier hands the pool on to VerifiedRun and VoidRun");
});

test("CR-004: a room outside a pool, a seam without roomPool and a practice room lock with no pool", async () => {
  const none = fakeSeam({ roomPool: () => undefined });
  const a = relayWith(none);
  a.send(0, { t: "start" });
  await flush();
  assert.equal(none.beginCalls[0].poolId, undefined);

  const old = fakeSeam();
  const b = relayWith(old);
  b.send(0, { t: "start" });
  await flush();
  assert.equal(old.beginCalls[0].poolId, undefined);
  assert.ok(b.clients[0].last("start"));

  let asked = 0;
  const practice = fakeSeam({ roomPool: () => (asked++, { poolId: "7", band: 1, partyId: "3" }) });
  const c = relayWith(practice, { practice: true, players: 1 });
  c.send(0, { t: "start" });
  await flush();
  assert.equal(asked, 0, "a practice room never asks for a pool");
});

test("CR-004: a seam whose roomPool throws refuses the start and locks nothing", async () => {
  const seam = fakeSeam({
    roomPool() {
      throw new Error("pool index unavailable");
    },
  });
  const s = relayWith(seam);
  s.send(0, { t: "start" });
  await flush();
  assert.match(String(s.clients[0].last("refused")?.reason), /pool index unavailable/);
  assert.equal(seam.beginCalls.length, 0);
  assert.equal(s.room.state, "lobby");
  // The host may try again: the room is not stuck in its starting state.
  (seam as { roomPool?: unknown }).roomPool = () => undefined;
  s.send(0, { t: "start" });
  await flush();
  assert.equal(seam.beginCalls.length, 1);
});

test("CR-004: a failed pool lock abandons with the pool named", async () => {
  const seam = fakeSeam({
    roomPool: () => ({ poolId: "9", band: 1, partyId: "1" }),
    async beginDescent() {
      throw new Error("not staked");
    },
  });
  const s = relayWith(seam);
  s.send(0, { t: "start" });
  await flush();
  assert.equal(seam.voidCalls[0].poolId, "9");
});

// ---------------------------------------------------------------------------
// Relay: total disconnect reserves slots and never discards a descent (T-012 + T-040)
// ---------------------------------------------------------------------------

test("the last descent socket closing appends a neutral tail and hands the result to the verifier", async () => {
  const seam = fakeSeam();
  const s = relayWith(seam);
  s.send(0, { t: "start" });
  await flush();
  s.toTick(10);
  for (const client of s.clients) s.relay.closed(client);
  assert.equal(s.finished.length, 1);
  assert.equal(s.finished[0].reason, "abandoned");
  assert.equal(s.finished[0].ticks, 5400);
  assert.equal(seam.voidCalls.length, 0);
});

// ---------------------------------------------------------------------------
// Verifier: the three verdicts of C5
// ---------------------------------------------------------------------------

function sheetHashes(n: number): string[] {
  return SHEET_IDS.slice(0, n).map((id) => VECTORS.sheets[id].sheetHash);
}

function finishedRun(overrides: Partial<FinishedRun> = {}): FinishedRun {
  const players = overrides.players ?? [
    { slot: 0, name: "A", character: "asset-0", wallet: "wallet-0" },
    { slot: 1, name: "B", character: "asset-1", wallet: "wallet-1" },
  ];
  const seed = deriveAttemptSeed(config.seedSecret, "aaaaaaaaaaaaaaaa");
  const nflPath = join(tempDir(), "fixture.nfl");
  writeFileSync(nflPath, encode({ simVersion: config.simVersion, rift: TRAINING_RIFT, seed,
    sheetHashes: sheetHashes(players.length).map((h) => Buffer.from(h, "hex")), rows: Buffer.alloc(players.length * 4 * 60) }));
  return {
    id: "aaaaaaaaaaaaaaaa",
    room: "ABCD",
    nflPath,
    seedCommit: seedCommitment(seed).toString("hex"),
    liveTicks: 60,
    elapsedMs: 2000,
    sheetsPath: "/tmp/noop.sheets.json",
    inputHash: "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
    seed: seed.toString("hex"),
    rift: TRAINING_RIFT,
    practice: false,
    players,
    sheets: players.map((_, i) => sheetOf(SHEET_IDS[i])),
    ticks: 60,
    reason: "over",
    claims: players.map((p) => ({ slot: p.slot, tick: 60, outcome: "clear" as const })),
    hashes: players.flatMap((p) => [
      { slot: p.slot, tick: 30, hash: "1111111111111111" },
      { slot: p.slot, tick: 60, hash: "2222222222222222" },
    ]),
    ...overrides,
  };
}

function resimResult(overrides: Partial<ResimResult> = {}): ResimResult {
  return {
    simVersion: config.simVersion,
    ticks: 60,
    outcome: "clear",
    deaths: 0,
    bossHp: 0,
    inputHash: "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
    stateHash: "aa".repeat(32),
    hashes: ["1111111111111111", "2222222222222222"],
    ignoredRows: 0,
    ...overrides,
  };
}

test("judge: sim version mismatch is void", () => {
  const v = judge(finishedRun(), resimResult({ simVersion: 9999 }));
  assert.equal(v.kind, "void");
});

test("judge: input hash mismatch is void", () => {
  const v = judge(finishedRun(), resimResult({ inputHash: "00".repeat(32) }));
  assert.equal(v.kind, "void");
});

test("judge: no client reported a result is rejected (deaths stand)", () => {
  const v = judge(finishedRun({ claims: [], hashes: [] }), resimResult());
  assert.equal(v.kind, "rejected");
});

test("judge: fewer claims than players is rejected", () => {
  const f = finishedRun();
  const v = judge({ ...f, claims: [f.claims[0]] }, resimResult());
  assert.equal(v.kind, "rejected");
});

test("judge: a slot that skipped a periodic hash is rejected", () => {
  const f = finishedRun();
  const missing = { ...f, hashes: f.hashes.filter((h) => !(h.slot === 1 && h.tick === 30)) };
  const v = judge(missing, resimResult());
  assert.equal(v.kind, "rejected");
  assert.match((v as { reason: string }).reason, /slot 1/);
});

test("judge: every hash and claim matches is verified", () => {
  const v = judge(finishedRun(), resimResult());
  assert.equal(v.kind, "verified");
});

// ---------------------------------------------------------------------------
// verifyRun + chain queue: writing then written, retries on chain errors
// ---------------------------------------------------------------------------

test("verifyRun: a void re-run hands onRunVoid to the queue, which marks `writing` then `written`", async () => {
  const seam = fakeSeam();
  const store = new RunStore(tempDir());
  const clock = { setTimer: (fn: () => void) => { fn(); return 0; }, clearTimer: () => {} };
  const queue = new ChainQueue({ dir: tempDir(), seam, store, clock });
  const f = finishedRun();
  store.save({
    id: f.id, room: f.room, status: "pending", rift: f.rift, practice: false, seed: f.seed,
    players: f.players, sheets: f.sheets, startedAt: new Date().toISOString(),
  });
  const failingResim = async () => { throw new Error("godot timed out"); };
  await verifyRun(f, store, { chain: queue, resim: failingResim });
  await Promise.resolve();
  const record = store.get(f.id);
  assert.equal(record?.status, "void");
  assert.equal(record?.reason, "godot timed out");
  assert.equal(record?.chainStatus, "written");
  assert.equal(seam.voidCalls.length, 1);
  assert.equal(seam.voidCalls[0].runId, f.id);
});

test("verifyRun: a verified re-run submits a VerifiedRun with ranks=true", async () => {
  const seam = fakeSeam();
  const store = new RunStore(tempDir());
  const clock = { setTimer: (fn: () => void) => { fn(); return 0; }, clearTimer: () => {} };
  const queue = new ChainQueue({ dir: tempDir(), seam, store, clock });
  const f = finishedRun();
  store.save({
    id: f.id, room: f.room, status: "pending", rift: f.rift, practice: false, seed: f.seed,
    players: f.players, sheets: f.sheets, startedAt: new Date().toISOString(),
  });
  await verifyRun(f, store, { chain: queue, resim: async () => resimResult() });
  await Promise.resolve();
  const record = store.get(f.id);
  assert.equal(record?.status, "verified");
  assert.equal(record?.chainStatus, "written");
  assert.equal(seam.verifiedCalls.length, 1);
  assert.equal(seam.verifiedCalls[0].ranks, true);
});

test("CR-004: verifyRun hands the run's poolId to onRunVerified and onRunVoid", async () => {
  for (const resim of [async () => resimResult(), async () => { throw new Error("godot timed out"); }]) {
    const seam = fakeSeam();
    const store = new RunStore(tempDir());
    const clock = { setTimer: (fn: () => void) => { fn(); return 0; }, clearTimer: () => {} };
    const queue = new ChainQueue({ dir: tempDir(), seam, store, clock });
    const f = finishedRun({ poolId: "12" });
    store.save({
      id: f.id, room: f.room, status: "pending", rift: f.rift, practice: false, seed: f.seed,
      players: f.players, sheets: f.sheets, startedAt: new Date().toISOString(),
    });
    await verifyRun(f, store, { chain: queue, resim });
    await Promise.resolve();
    const sent = [...seam.verifiedCalls, ...seam.voidCalls];
    assert.equal(sent.length, 1);
    assert.equal(sent[0].poolId, "12");
  }
});

test("verifyRun: a practice run does not call the seam at all", async () => {
  const seam = fakeSeam();
  const store = new RunStore(tempDir());
  const clock = { setTimer: (fn: () => void) => { fn(); return 0; }, clearTimer: () => {} };
  const queue = new ChainQueue({ dir: tempDir(), seam, store, clock });
  const f = finishedRun({ practice: true });
  store.save({
    id: f.id, room: f.room, status: "pending", rift: f.rift, practice: true, seed: f.seed,
    players: f.players, sheets: f.sheets, startedAt: new Date().toISOString(),
  });
  await verifyRun(f, store, { chain: queue, resim: async () => resimResult() });
  assert.equal(seam.verifiedCalls.length, 0);
  assert.equal(seam.voidCalls.length, 0);
});

// ---------------------------------------------------------------------------
// ChainQueue: retry with backoff, idempotent, durable
// ---------------------------------------------------------------------------

test("ChainQueue: a transient failure retries, then succeeds, and writes the signatures", async () => {
  let attempts = 0;
  const seam = fakeSeam({
    async onRunVerified(run) {
      attempts += 1;
      if (attempts < 3) throw new Error("chain unreachable");
      (seam as { verifiedCalls: VerifiedRun[] }).verifiedCalls.push(run);
      return ["sig"];
    },
  });
  const store = new RunStore(tempDir());
  const clock = new FakeClock();
  const queue = new ChainQueue({
    dir: tempDir(),
    seam,
    store,
    clock: { setTimer: (fn, ms) => clock.setTimer(fn, ms), clearTimer: (t) => clock.clearTimer(t) },
  });
  const f = finishedRun();
  store.save({
    id: f.id, room: f.room, status: "pending", rift: f.rift, practice: false, seed: f.seed,
    players: f.players, sheets: f.sheets, startedAt: new Date().toISOString(),
  });
  queue.submit({
    kind: "verified",
    run: {
      runId: f.id, room: f.room, ranks: true, practice: false, rift: f.rift, bell: 0, bellOffset: 0, floor: 0,
      players: f.players, sheets: f.sheets, outcome: "clear", ticks: 60, clearTick: 60,
      deaths: 0, inputHash: f.inputHash, stateHash: "aa".repeat(32), seed: f.seed,
    },
  });
  for (let i = 0; i < 10 && attempts < 3; i++) {
    await Promise.resolve();
    clock.advance(600_000);
    await Promise.resolve();
  }
  assert.equal(attempts, 3);
  const record = store.get(f.id);
  assert.equal(record?.chainStatus, "written");
  assert.deepEqual(record?.records, ["sig"]);
});

test("ChainQueue: a submitted job is persisted so a restart resumes it", async () => {
  const dir = tempDir();
  const storeDir = tempDir();
  const seam = fakeSeam();
  const clock = { setTimer: (fn: () => void, _: number) => { fn(); return 0; }, clearTimer: () => {} };
  const store = new RunStore(storeDir);
  const f = finishedRun();
  store.save({
    id: f.id, room: f.room, status: "void", reason: "r", rift: f.rift, practice: false,
    seed: f.seed, players: f.players, sheets: f.sheets, startedAt: new Date().toISOString(),
  });
  const first = new ChainQueue({
    dir, seam, store, clock: { setTimer: () => 0, clearTimer: () => {} },
  });
  first.submit({
    kind: "void",
    run: { runId: f.id, room: f.room, practice: false, rift: f.rift, players: f.players.map((p) => ({ slot: p.slot, character: p.character, wallet: p.wallet })), reason: "r" },
  });
  // Persisted in the database (T-060)
  assert.deepEqual(first.persisted(), [f.id]);
  const savedJob = store.db.prepare("SELECT * FROM chain_jobs WHERE run_id = ?").get(f.id) as Record<string, string | number>;
  // Simulate restart with a fresh queue, resume() runs it via immediate clock
  const resumed = new ChainQueue({ dir, seam, store, clock });
  resumed.resume();
  await Promise.resolve();
  const record = store.get(f.id);
  assert.equal(record?.chainStatus, "written");
  assert.equal(seam.voidCalls.length, 1);
  assert.deepEqual(resumed.persisted(), [], "a written job leaves the table");
  // Recreate the crash window between the receipt write and deleting the old job.
  store.db.prepare("INSERT INTO chain_jobs (run_id, kind, run, attempts, last_error, updated_at) VALUES (?, ?, ?, ?, ?, ?)")
    .run(savedJob.run_id, savedJob.kind, savedJob.run, savedJob.attempts, savedJob.last_error ?? null, savedJob.updated_at);
  const again = new ChainQueue({ dir, seam, store, clock });
  again.resume();
  await Promise.resolve();
  assert.equal(seam.voidCalls.length, 1);
  assert.deepEqual(again.persisted(), []);
});

// ---------------------------------------------------------------------------
// RunStore: restart recovery
// ---------------------------------------------------------------------------

test("RunStore.recoverPending marks every orphaned pending record void", () => {
  const dir = tempDir();
  const store = new RunStore(dir);
  store.save({
    id: "1111111111111111", room: "ABCD", status: "pending", rift: 0, practice: false,
    seed: "00".repeat(32), players: [], sheets: [], startedAt: new Date().toISOString(),
  });
  store.save({
    id: "2222222222222222", room: "WXYZ", status: "verified", rift: 0, practice: false,
    seed: "00".repeat(32), players: [], sheets: [], startedAt: new Date().toISOString(),
  });
  const fresh = new RunStore(dir);
  const recovered = fresh.recoverPending();
  assert.equal(recovered.length, 1);
  assert.equal(recovered[0].id, "1111111111111111");
  assert.equal(recovered[0].status, "void");
  assert.equal(fresh.get("1111111111111111")?.status, "void");
  assert.equal(fresh.get("2222222222222222")?.status, "verified", "a verified record is untouched");
});

// ---------------------------------------------------------------------------
// T-040 durability review: atomic writes, outbox recovery, clean stop
// ---------------------------------------------------------------------------

test("RunStore.save is one transaction in the database; a pending record from a previous process reads void", () => {
  const dir = tempDir();
  const store = new RunStore(dir);
  store.save({
    id: "aaaaaaaaaaaaaaab", room: "ABCD", status: "pending", rift: 0, practice: false,
    seed: "00".repeat(32), players: [{ slot: 0, name: "A", character: "asset-a", wallet: "w" }], sheets: [], startedAt: new Date().toISOString(),
  });
  const rows = store.db.prepare("SELECT id, status FROM runs").all();
  assert.deepEqual(rows.map((r) => ({ ...r })), [{ id: "aaaaaaaaaaaaaaab", status: "pending" }]);
  assert.deepEqual(store.runsOf("asset-a"), ["aaaaaaaaaaaaaaab"], "its characters are indexed with it");
  for (const n of readdirSync(dir)) assert.ok(!n.endsWith(".json"), `no record file: ${n}`);
  const fresh = new RunStore(dir);
  assert.equal(fresh.get("aaaaaaaaaaaaaaab")?.status, "void", "pending from a previous process reads void");
});

test("RunStore reads the slice's JSON records in once, on its first start on the database", () => {
  const dir = tempDir();
  const legacy = { id: "bbbbbbbbbbbbbbbc", room: "ABCD", status: "verified", rift: 0, practice: false, seed: "00".repeat(32), players: [], sheets: [], startedAt: new Date(0).toISOString() };
  writeFileSync(join(dir, `${legacy.id}.json`), JSON.stringify(legacy));
  writeFileSync(join(dir, `${legacy.id}.sheets.json`), "[]");
  const store = new RunStore(dir);
  assert.equal(store.get(legacy.id)?.status, "verified");
});

test("verifyRun: a crash after the verdict but before queue.submit is recovered on restart", async () => {
  const storeDir = tempDir();
  const queueDir = tempDir();
  const store = new RunStore(storeDir);
  const f = finishedRun();
  store.save({
    id: f.id, room: f.room, status: "pending", rift: f.rift, practice: false, seed: f.seed,
    players: f.players, sheets: f.sheets, startedAt: new Date().toISOString(),
  });
  // No chain queue: verifyRun still writes the terminal verdict + outbox atomically, but the
  // chain submit never happens. This is the exact crash gap under review.
  await verifyRun(f, store, { resim: async () => resimResult() });
  const settled = store.get(f.id);
  assert.equal(settled?.status, "verified");
  assert.equal(settled?.chainStatus, undefined, "no queue ran, so no writing state");
  assert.ok(settled?.outbox, "the outbox was persisted together with the verdict");

  // A fresh process: the queue's resume() must pick the outbox up and deliver.
  const seam = fakeSeam();
  const clock = { setTimer: (fn: () => void) => { fn(); return 0; }, clearTimer: () => {} };
  const fresh = new RunStore(storeDir);
  const queue = new ChainQueue({ dir: queueDir, seam, store: fresh, clock });
  queue.resume();
  await Promise.resolve();
  const after = fresh.get(f.id);
  assert.equal(after?.chainStatus, "written");
  assert.equal(after?.outbox, undefined, "the outbox is cleared when written");
  assert.equal(seam.verifiedCalls.length, 1, "the chain seam is called exactly once");
});

test("relay abandon on failed lock: the record is marked void with an outbox and the queue submits it", async () => {
  const seam = fakeSeam({
    async beginDescent(lock) {
      (seam as { beginCalls: DescentLock[] }).beginCalls.push(lock);
      throw new Error("chain unreachable");
    },
  });
  const storeDir = tempDir();
  const queueDir = tempDir();
  const store = new RunStore(storeDir);
  const clock = new FakeClock();
  const queue = new ChainQueue({ dir: queueDir, seam, store, clock: { setTimer: (fn, ms) => clock.setTimer(fn, ms), clearTimer: (t) => clock.clearTimer(t) } });
  const relay = new Relay({ store, clock, seam, chain: queue, onEnd: () => {} });
  const roster = Array.from({ length: 3 }, (_, i) => ({ wallet: `wallet-${i}`, character: `asset-${i}`, sheet: sheetOf(SHEET_IDS[i]) }));
  const { room, player: host } = relay.rooms.create(roster[0], TRAINING_RIFT, false);
  const joined = [host, ...roster.slice(1).map((r) => relay.rooms.join(room.code, r).player)];
  const clients = joined.map((p) => { const c = new FakeClient(); relay.open(room.code, p.token, c); return c; });
  for (let slot = 0; slot < 3; slot++) relay.receive(clients[slot], Buffer.from(JSON.stringify({ t: "ready", ready: true })), false);
  relay.receive(clients[0], Buffer.from(JSON.stringify({ t: "start" })), false);
  await flush();
  // The pre-persisted pending record was flipped to void with an outbox and queued.
  const voided = store.db.prepare("SELECT id, record FROM runs").all() as { id: string; record: string }[];
  assert.equal(voided.length, 1);
  const rec = JSON.parse(voided[0].record) as { status: string; outbox?: unknown; chainStatus?: string };
  assert.equal(rec.status, "void");
  // Advance the clock so the queue's scheduled-at-0 timer fires.
  clock.advance(1);
  await flush();
  assert.equal(seam.voidCalls.length, 1, "the queue delivered abandon_descent");
  // After success the outbox is cleared and chainStatus is written.
  const after = store.get(voided[0].id);
  assert.equal(after?.chainStatus, "written");
  assert.equal(after?.outbox, undefined);
});

test("ChainQueue.stop cancels retries cleanly: a failure after stop is not rescheduled", async () => {
  let attempts = 0;
  const seam = fakeSeam({
    async onRunVoid(run) {
      attempts += 1;
      throw new Error("chain unreachable");
    },
  });
  const storeDir = tempDir();
  const store = new RunStore(storeDir);
  const f = finishedRun();
  store.save({
    id: f.id, room: f.room, status: "void", reason: "r", rift: f.rift, practice: false,
    seed: f.seed, players: f.players, sheets: f.sheets, startedAt: new Date().toISOString(),
  });
  const clock = new FakeClock();
  const queue = new ChainQueue({
    dir: tempDir(), seam, store,
    clock: { setTimer: (fn, ms) => clock.setTimer(fn, ms), clearTimer: (t) => clock.clearTimer(t) },
  });
  queue.submit({
    kind: "void",
    run: { runId: f.id, room: f.room, practice: false, rift: f.rift, players: f.players.map((p) => ({ slot: p.slot, character: p.character, wallet: p.wallet })), reason: "r" },
  });
  // Let the first attempt run and fail.
  clock.advance(1);
  for (let i = 0; i < 5; i++) await Promise.resolve();
  const seen = attempts;
  assert.ok(seen >= 1);
  queue.stop();
  assert.equal(queue.stopped, true);
  // Advance the clock past every possible backoff: no further attempts fire.
  clock.advance(60 * 60_000);
  for (let i = 0; i < 5; i++) await Promise.resolve();
  assert.equal(attempts, seen, "stop() halts the retry schedule");
  // submit() after stop is a no-op.
  queue.submit({ kind: "void", run: { runId: "bbbbbbbbbbbbbbbb", room: "ZZZZ", practice: false, rift: 0, players: [], reason: "after stop" } });
  assert.equal(seam.voidCalls.length, 0);
});

// Final one: make sure the END_LINGER is used so the smoke doesn't leave timers behind.
test("END_LINGER_MS is still exported", () => assert.equal(typeof END_LINGER_MS, "number"));
test("CLOSE_NORMAL is exported", () => {
  assert.equal(typeof CLOSE_NORMAL, "number");
});
