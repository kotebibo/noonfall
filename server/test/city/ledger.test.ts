// The shard ledger's first part (C14, T-063): drop credits from judged descents only, a retried
// verdict crediting once, a void or practice run crediting nothing, the balance route, and guard
// G4 test_ledger_sources: every entry carries a name from the fixed list and none is a purchase.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { fileURLToPath } from "node:url";
import { after, before, test } from "node:test";
import { Ledger, LedgerError, NAMES } from "../../src/city/ledger.ts";
import { openDatabase } from "../../src/db/db.ts";
import { createApp, type App } from "../../src/index.ts";
import type { Outcome } from "../../src/net/protocol.ts";
import type { FinishedRun } from "../../src/net/relay.ts";
import { RunStore } from "../../src/net/runs.ts";
import { verifyRun, type ResimResult } from "../../src/net/verify.ts";
import { deriveAttemptSeed, seedCommitment } from "../../src/net/attempt.ts";
import { config } from "../../src/config.ts";
import { encode } from "../../src/net/nfl.ts";
import { writeFileSync } from "node:fs";
import { installTestSeam, resetTestSeam, tempDir } from "../net/helpers.ts";

before(() => installTestSeam());
after(() => resetTestSeam());

/** A two-delver Bell descent and a re-run result in which slot 0 lived with 4,210 shards and slot 1 died. */
function judged(practice = false) {
  const dir = tempDir();
  const store = new RunStore(dir);
  const ledger = new Ledger(store.db);
  const id = practice ? "00000000000000f2" : "00000000000000f1";
  const players = [
    { slot: 0, name: "Brannoc", character: "asset-alive", wallet: "w0" },
    { slot: 1, name: "Ysolde", character: "asset-dead", wallet: "w1" },
  ];
  // A real attempt log, as the relay writes it: 60 neutral ticks under the attempt's seed (T-013).
  const seed = deriveAttemptSeed(config.seedSecret, id);
  writeFileSync(store.nflPath(id), encode({ simVersion: config.simVersion, seed, rift: 0, sheetHashes: [Buffer.alloc(32, 1), Buffer.alloc(32, 2)], rows: Buffer.alloc(60 * 8) }));
  store.save({ id, room: "ABCD", status: "pending", rift: 0, practice, seed: seed.toString("hex"), players, sheets: [], startedAt: new Date(0).toISOString() });
  const delvers = [
    { slot: 0, asset: "asset-alive", alive: true, shards: 4210 },
    { slot: 1, asset: "asset-dead", alive: false, shards: 0 },
  ];
  const result: ResimResult = { simVersion: 0, ticks: 60, outcome: "timeout", deaths: 1, bossHp: 0, inputHash: "ab".repeat(32), stateHash: "cd".repeat(32), hashes: ["00", "11"], ignoredRows: 0, delvers };
  const finished: FinishedRun = {
    id, room: "ABCD", nflPath: store.nflPath(id), sheetsPath: store.sheetsPath(id), inputHash: "ab".repeat(32), seed: seed.toString("hex"), rift: 0, practice,
    seedCommit: seedCommitment(seed).toString("hex"), liveTicks: 60, elapsedMs: 2000,
    players, sheets: [], ticks: 60, reason: "over",
    claims: [0, 1].map((slot) => ({ slot, tick: 60, outcome: "timeout" as Outcome })),
    hashes: [0, 1].flatMap((slot) => [{ slot, tick: 30, hash: "00" }, { slot, tick: 60, hash: "11" }]),
  };
  return { store, ledger, finished, result };
}

test("a verified descent banks each living delver's shards; a retried verdict credits once", async () => {
  const { store, ledger, finished, result } = judged();
  const fake = async () => ({ ...result, simVersion: config.simVersion });
  const first = await verifyRun({ ...finished, practice: false }, store, { resim: fake, ledger });
  assert.equal(first.status, "verified", first.reason);
  assert.deepEqual(ledger.balance("asset-alive"), { balance: 4210, earned: 4210, marked: 0 });
  assert.equal(ledger.balance("asset-dead").balance, 0, "the dead carry nothing out");
  await verifyRun(finished, store, { resim: fake, ledger });
  assert.equal(ledger.balance("asset-alive").balance, 4210, "the retry credited nothing more");
  const entries = ledger.entries("asset-alive");
  assert.equal(entries.length, 1);
  assert.equal(entries[0].key, `drop:${finished.id}:asset-alive`);
  assert.equal(entries[0].name, "drop");
  assert.equal(entries[0].class, "faucet");
  assert.equal(entries[0].ref, finished.id);
});

test("a rejected descent banks too; a void run and a practice run credit nothing", async () => {
  const rejected = judged();
  const disagree = async () => ({ ...rejected.result, simVersion: config.simVersion, outcome: "wipe" });
  const r = await verifyRun(rejected.finished, rejected.store, { resim: disagree, ledger: rejected.ledger });
  assert.equal(r.status, "rejected");
  assert.equal(rejected.ledger.balance("asset-alive").balance, 4210, "deaths stand, and so do shards carried out");

  const voided = judged();
  const v = await verifyRun(voided.finished, voided.store, { resim: async () => ({ ...voided.result, simVersion: 9999 }), ledger: voided.ledger });
  assert.equal(v.status, "void");
  assert.equal(voided.ledger.balance("asset-alive").balance, 0, "a void run credits nothing");

  const crashed = judged();
  const c = await verifyRun(crashed.finished, crashed.store, { resim: async () => { throw new Error("crash"); }, ledger: crashed.ledger });
  assert.equal(c.status, "void");
  assert.equal(crashed.ledger.balance("asset-alive").balance, 0);

  const practice = judged(true);
  const p = await verifyRun(practice.finished, practice.store, { resim: async () => ({ ...practice.result, simVersion: config.simVersion }), ledger: practice.ledger });
  assert.equal(p.status, "verified");
  assert.equal(practice.ledger.balance("asset-alive").balance, 0, "practice banks nothing");
});

test("test_ledger_sources (G4): every entry carries a fixed name, none is a purchase, and an unknown name fails", () => {
  const ledger = new Ledger(openDatabase(":memory:"));
  assert.ok(!Object.hasOwn(NAMES, "purchase"), "nothing is ever sold");
  for (const bad of ["purchase", "buy", "gift", "toString", "__proto__", ""]) {
    assert.throws(() => ledger.write({ asset: "a", delta: 5, name: bad, key: `k-${bad}`, ref: "r" }), (err: unknown) => err instanceof LedgerError && err.code === "name", bad);
  }
  // The names are those of C14 and nothing else.
  const contract = readFileSync(fileURLToPath(new URL("../../../docs/CONTRACTS.md", import.meta.url)), "utf8");
  const table = contract.slice(contract.indexOf("**The fixed names.**"), contract.indexOf("**Earned and marked.**"));
  // C14 M4 adds sinks in its own table.
  const m4 = contract.slice(contract.indexOf("### C14 amendment of 2026-11-28 (M4)"), contract.indexOf("Keys: `writ:"));
  const named = [...(table + m4).matchAll(/`([a-z_]+)`/g)].map((m) => m[1]).filter((n) => !["test_ledger_sources", "purchase", "shards"].includes(n));
  assert.deepEqual(Object.keys(NAMES).sort(), [...new Set(named)].sort());
  // Every credit the verifier writes is a drop.
  const db = openDatabase(":memory:");
  const l = new Ledger(db);
  l.creditDrops("run-1", [{ asset: "x", alive: true, shards: 7 }, { asset: "y", alive: true, shards: 3 }]);
  const names = (db.prepare("SELECT DISTINCT name FROM ledger_entries").all() as { name: string }[]).map((r) => r.name);
  assert.deepEqual(names, ["drop"]);
  for (const name of names) assert.ok(Object.hasOwn(NAMES, name));
});

test("faucets only credit, sinks only debit, and no balance goes below 0 but the board's", () => {
  const ledger = new Ledger(openDatabase(":memory:"));
  assert.throws(() => ledger.write({ asset: "a", delta: -5, name: "drop", key: "k1", ref: "r" }), /only credits/);
  assert.throws(() => ledger.write({ asset: "a", delta: 5, name: "repair", key: "k2", ref: "r" }), /only debits/);
  assert.throws(() => ledger.write({ asset: "a", delta: 0, name: "drop", key: "k3", ref: "r" }), /non-zero/);
  assert.throws(() => ledger.write({ asset: "a", delta: 1.5, name: "drop", key: "k4", ref: "r" }), /whole/);
  ledger.write({ asset: "a", delta: 10, name: "drop", key: "k5", ref: "r" });
  assert.throws(() => ledger.write({ asset: "a", delta: -11, name: "repair", key: "k6", ref: "r" }), (err: unknown) => err instanceof LedgerError && err.status === 409 && err.code === "short");
  const board = ledger.write({ asset: "a", delta: -25, name: "board", key: "k7", ref: "r" });
  assert.equal(board.delta, -10, "the board takes what is there");
  assert.equal(ledger.balance("a").balance, 0);
  const sum = (ledger.entries("a") as { delta: number }[]).reduce((n, e) => n + e.delta, 0);
  assert.equal(sum, ledger.balance("a").balance, "the balance is the sum of its entries");
});

// ---------- the route ----------

const apps: App[] = [];
after(async () => {
  await Promise.all(apps.map((app) => app.close().catch(() => undefined)));
});

test("GET /api/characters/:asset/shards: the balance and its entries, newest first, before the chain's routes", async () => {
  const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0 });
  apps.push(app);
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
  app.ledger.creditDrops("00000000000000a1", [{ asset: "brannoc", alive: true, shards: 100 }]);
  app.ledger.creditDrops("00000000000000a2", [{ asset: "brannoc", alive: true, shards: 4210 }]);
  const res = await fetch(`${base}/api/characters/brannoc/shards`);
  assert.equal(res.status, 200);
  const body = (await res.json()) as { asset: string; balance: number; entries: { runId: string; source: string; amount: number; ts: number; id: number }[] };
  assert.equal(body.asset, "brannoc");
  assert.equal(body.balance, 4310);
  assert.deepEqual(body.entries.map((e) => [e.runId, e.source, e.amount]), [["00000000000000a2", "drop", 4210], ["00000000000000a1", "drop", 100]]);
  assert.ok(body.entries.every((e) => typeof e.ts === "number"));
  const paged = (await (await fetch(`${base}/api/characters/brannoc/shards?limit=1&before=${body.entries[0].id}`)).json()) as { entries: unknown[] };
  assert.equal(paged.entries.length, 1);
  const none = (await (await fetch(`${base}/api/characters/nobody/shards`)).json()) as { balance: number; entries: unknown[] };
  assert.deepEqual([none.balance, none.entries.length], [0, 0]);
});
