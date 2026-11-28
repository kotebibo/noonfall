// Anti-bot groundwork (T-064): a copied log is refused, an idle member keeps a party from ranking,
// a near copy or a member under the contribution floor is flagged and held for review, a flag
// never changes a character, the dodge histograms, and the admin route behind the authority key.

import assert from "node:assert/strict";
import { generateKeyPairSync, sign } from "node:crypto";
import type { AddressInfo } from "node:net";
import { writeFileSync } from "node:fs";
import { after, before, test } from "node:test";
import { config } from "../../src/config.ts";
import { createApp, type App } from "../../src/index.ts";
import { deriveAttemptSeed, seedCommitment } from "../../src/net/attempt.ts";
import type { VerifiedRun } from "../../src/net/descent.ts";
import { adminText, belowFloor, contributionFloor, Flags, sharedRows } from "../../src/net/flags.ts";
import { encode, inputHash } from "../../src/net/nfl.ts";
import type { Outcome } from "../../src/net/protocol.ts";
import type { FinishedRun } from "../../src/net/relay.ts";
import { RunStore } from "../../src/net/runs.ts";
import { verifyRun, type ResimResult } from "../../src/net/verify.ts";
import { installTestSeam, resetTestSeam, tempDir } from "./helpers.ts";

before(() => installTestSeam());
after(() => resetTestSeam());

const PLAYERS = 3;

/** A walking row pattern; `vary` changes every n-th row so two logs can be made nearly alike. */
function rows(ticks: number, vary = 0, salt = 0): Buffer {
  const out = Buffer.alloc(ticks * PLAYERS * 4);
  for (let t = 0; t < ticks; t++) {
    for (let s = 0; s < PLAYERS; s++) {
      const at = (t * PLAYERS + s) * 4;
      out[at] = 1 + ((t + s) % 16);
      out[at + 1] = (t * 3 + s) & 0xff;
      if (vary && t % vary === 0) out[at + 1] = (out[at + 1] + 1 + salt) & 0xff;
    }
  }
  return out;
}

/** A staked attempt in `pool`, its log written as the relay writes it, and a re-run result for it. */
function staked(store: RunStore, id: string, pool: string | undefined, body: Buffer, delvers: unknown[] = [], extra: Partial<ResimResult> = {}) {
  const seed = deriveAttemptSeed(config.seedSecret, id);
  const log = { simVersion: config.simVersion, seed, rift: 0, sheetHashes: [1, 2, 3].map((n) => Buffer.alloc(32, n)), rows: body };
  writeFileSync(store.nflPath(id), encode(log));
  const ticks = body.length / (PLAYERS * 4);
  const players = [0, 1, 2].map((slot) => ({ slot, name: `P${slot}`, character: `${id}-c${slot}`, wallet: `${id}-w${slot}` }));
  store.save({ id, room: "ABCD", status: "pending", rift: 0, practice: false, ...(pool ? { poolId: pool } : {}), seed: seed.toString("hex"), players, sheets: [], startedAt: new Date(0).toISOString() });
  // The input hash covers the header, so a copied log is one whose header and rows match; here
  // the hash is the relay's over this log, which a copy would carry too.
  const hash = inputHash(log).toString("hex");
  // As the relay does when it closes the log.
  store.update(id, { end: "over", rows: ticks, inputHash: hash });
  const finished: FinishedRun = {
    id, room: "ABCD", nflPath: store.nflPath(id), sheetsPath: store.sheetsPath(id), inputHash: hash, seed: seed.toString("hex"),
    seedCommit: seedCommitment(seed).toString("hex"), liveTicks: ticks, elapsedMs: ticks * 34, rift: 0, practice: false, poolId: pool,
    players, sheets: [], ticks, reason: "over",
    claims: players.map(({ slot }) => ({ slot, tick: 60, outcome: "clear" as Outcome })),
    hashes: players.flatMap(({ slot }) => [{ slot, tick: 30, hash: "00" }, { slot, tick: 60, hash: "11" }]),
  };
  const result: ResimResult = { simVersion: config.simVersion, ticks: 60, outcome: "clear", deaths: 0, bossHp: 0, inputHash: hash, stateHash: "cd".repeat(32), hashes: ["00", "11"], ignoredRows: 0, clearTick: 60, delvers, ...extra };
  return { finished, result };
}

/** A chain queue that only remembers what it was asked to write. */
function queue() {
  const jobs: { kind: string; run: VerifiedRun }[] = [];
  return { jobs, submit: (job: { kind: string; run: unknown }) => void jobs.push(job as { kind: string; run: VerifiedRun }) } as unknown as { jobs: typeof jobs } & import("../../src/net/chainQueue.ts").ChainQueue;
}

const even = [0, 1, 2].map((slot) => ({ slot, contribution: { damage: 400, healing: 0, blocked: 100 } }));

test("a copied log is refused: the same input hash twice in a pool never ranks", async () => {
  const store = new RunStore(tempDir());
  const flags = new Flags(store.db);
  const chain = queue();
  const a = staked(store, "1000000000000001", "pool-7", rows(60));
  assert.equal((await verifyRun(a.finished, store, { resim: async () => a.result, flags, chain })).status, "verified");
  // The same bytes again (a copy cannot change the header without changing the hash).
  const b = staked(store, "1000000000000002", "pool-7", rows(60));
  const copy = { ...b.finished, inputHash: a.finished.inputHash };
  store.update(copy.id, { inputHash: copy.inputHash });
  const r = await verifyRun(copy, store, { resim: async () => ({ ...b.result, inputHash: a.finished.inputHash }), flags, chain });
  assert.equal(r.status, "rejected");
  assert.match(r.reason ?? "", /copied log/);
  assert.equal(chain.jobs.at(-1)!.run.ranks, false);
  // Another pool does not care.
  const c = staked(store, "1000000000000003", "pool-8", rows(60));
  const other = { ...c.finished, inputHash: a.finished.inputHash };
  store.update(other.id, { inputHash: other.inputHash });
  assert.equal((await verifyRun(other, store, { resim: async () => ({ ...c.result, inputHash: a.finished.inputHash }), flags, chain })).status, "verified");
});

test("an idle member keeps a staked party from ranking; outside a pool idle changes nothing", async () => {
  const store = new RunStore(tempDir());
  const flags = new Flags(store.db);
  const chain = queue();
  const a = staked(store, "2000000000000001", "pool-1", rows(60), even, { idle: true });
  const r = await verifyRun(a.finished, store, { resim: async () => a.result, flags, chain });
  assert.equal(r.status, "rejected");
  assert.equal(r.reason, "an idle member");
  const b = staked(store, "2000000000000002", undefined, rows(60), even, { idle: true });
  assert.equal((await verifyRun(b.finished, store, { resim: async () => b.result, flags, chain })).status, "verified");
});

test("a near copy and a member under the contribution floor are flagged and held; a flag never changes a character", async () => {
  const store = new RunStore(tempDir());
  const flags = new Flags(store.db);
  const chain = queue();
  const first = staked(store, "3000000000000001", "pool-2", rows(600), even);
  await verifyRun(first.finished, store, { resim: async () => first.result, flags, chain });
  assert.equal(chain.jobs[0].run.ranks, true);
  // 1 row in 50 differs: 98% shared.
  const near = staked(store, "3000000000000002", "pool-2", rows(600, 50), even);
  const r = await verifyRun(near.finished, store, { resim: async () => near.result, flags, chain });
  assert.equal(r.status, "verified", "a flag is not a verdict");
  assert.equal(r.held, true);
  const job = chain.jobs.at(-1)!;
  assert.equal(job.kind, "verified", "the descent is still recorded: deaths and XP stand");
  assert.equal(job.run.ranks, false, "but the clear is held for review");
  assert.deepEqual(job.run.delvers, near.result.delvers, "and no character's result is touched");
  // 1 row in 5 differs: 80% shared, no flag; one member at 5% of the party's work is flagged.
  const lazy = [{ slot: 0, contribution: { damage: 900, healing: 0, blocked: 0 } }, { slot: 1, contribution: { damage: 1000, healing: 0, blocked: 0 } }, { slot: 2, contribution: { damage: 100, healing: 0, blocked: 0 } }];
  const third = staked(store, "3000000000000003", "pool-2", rows(600, 5, 7), lazy);
  await verifyRun(third.finished, store, { resim: async () => third.result, flags, chain });
  const raised = flags.list();
  assert.deepEqual(raised.map((f) => [f.runId, f.kind]), [["3000000000000002", "shared_rows"], ["3000000000000003", "contribution"]]);
  assert.match(raised[1].detail, /slots 2 under 8.33%/);
});

test("the floor is 100 / (4 x party size) percent; shared rows ignore ticks where both stood still", () => {
  assert.equal(contributionFloor(4), 1 / 16);
  assert.deepEqual(belowFloor([{ contribution: { damage: 10 } }, { contribution: { damage: 90 } }]), [0], "10% of a duo is under 12.5%");
  assert.deepEqual(belowFloor([{ contribution: { damage: 20 } }, { contribution: { damage: 80 } }]), []);
  assert.deepEqual(belowFloor([{}, {}]), [], "no contributions yet (before T-055): nothing to judge");
  const idle = Buffer.alloc(4 * 100);
  assert.equal(sharedRows(idle, idle, 4), 0, "two parties standing still are not copies");
  assert.equal(sharedRows(rows(100), rows(100), PLAYERS * 4), 1);
});

test("dodge offsets go into each account's histogram", () => {
  const flags = new Flags(new RunStore(tempDir()).db);
  const added = flags.recordReactions([{ slot: 0, wallet: "w" }, { slot: 1, wallet: "v" }], [{ slot: 0, reactions: [3, 3, -2, 99] }, { slot: 1 }]);
  assert.equal(added, 4);
  assert.deepEqual(flags.reactions("w"), { "-2": 1, 3: 2, 30: 1 });
  assert.deepEqual(flags.reactions("v"), {});
});

const apps: App[] = [];
after(async () => {
  await Promise.all(apps.map((app) => app.close().catch(() => undefined)));
});

test("flags are listed at GET /api/admin/flags for a request signed by the authority key", async () => {
  const { publicKey, privateKey } = generateKeyPairSync("ed25519");
  const raw = publicKey.export({ format: "der", type: "spki" }).subarray(12);
  const saved = config.adminPublicKey;
  (config as unknown as { adminPublicKey: string }).adminPublicKey = raw.toString("hex");
  try {
    const now = 1_800_000_000;
    const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0, wall: () => now * 1000 });
    apps.push(app);
    await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
    const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
    new Flags(app.db).raise("4000000000000001", "contribution", "slot 2 under the floor");
    assert.equal((await fetch(`${base}/api/admin/flags`)).status, 401);
    const signed = (issued: number, key = privateKey) => ({ "x-noonfall-issued": String(issued), "x-noonfall-signature": sign(null, Buffer.from(adminText(issued)), key).toString("hex") });
    const ok = await fetch(`${base}/api/admin/flags`, { headers: signed(now) });
    assert.equal(ok.status, 200);
    const body = (await ok.json()) as { flags: { runId: string; kind: string }[] };
    assert.deepEqual(body.flags.map((f) => [f.runId, f.kind]), [["4000000000000001", "contribution"]]);
    assert.equal((await fetch(`${base}/api/admin/flags`, { headers: signed(now - 301) })).status, 401, "a stale signature");
    assert.equal((await fetch(`${base}/api/admin/flags`, { headers: signed(now, generateKeyPairSync("ed25519").privateKey) })).status, 401, "another key");
  } finally {
    (config as unknown as { adminPublicKey: string }).adminPublicKey = saved;
  }
});
