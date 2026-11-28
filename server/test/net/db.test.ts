// The server database (T-060): migrations per lane, a restart that loses no run, queue job or
// lobby, and the backup and restore drill: a restore on a fresh machine brings back every run
// and verdict.

import assert from "node:assert/strict";
import { mkdirSync, readFileSync, writeFileSync, existsSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { createApp, type App } from "../../src/index.ts";
import { ringTs } from "../../src/net/bell.ts";
import { backup, restore } from "../../src/db/backup.ts";
import { migrate, openDatabase, snapshot, transaction } from "../../src/db/db.ts";
import { installTestSeam, resetTestSeam, tempDir } from "./helpers.ts";

const BELL = 987654;

before(() => installTestSeam());
after(() => resetTestSeam());

test("migrations: every lane's numbered files are applied once, in lane order, each in its own transaction", () => {
  const root = tempDir();
  const net = join(root, "net");
  const chain = join(root, "chain");
  mkdirSync(net);
  mkdirSync(chain);
  writeFileSync(join(net, "0001_first.sql"), "CREATE TABLE a (x INTEGER);");
  writeFileSync(join(chain, "0001_first.sql"), "CREATE TABLE b (x INTEGER REFERENCES a (x));");
  writeFileSync(join(chain, "notes.txt"), "not a migration");
  const sources = [{ lane: "net", dir: net }, { lane: "chain", dir: chain }, { lane: "city", dir: join(root, "missing") }];
  const db = openDatabase(":memory:", sources);
  assert.deepEqual((db.prepare("SELECT lane, name FROM schema_migrations ORDER BY rowid").all() as object[]).map((r) => ({ ...r })), [
    { lane: "net", name: "0001_first.sql" },
    { lane: "chain", name: "0001_first.sql" },
  ]);
  assert.deepEqual(migrate(db, sources), [], "nothing twice");
  writeFileSync(join(chain, "0002_broken.sql"), "CREATE TABLE c (x INTEGER); CREATE TABLE oops (;");
  assert.throws(() => migrate(db, sources), /chain\/0002_broken.sql failed/);
  assert.equal(db.prepare("SELECT COUNT(*) AS n FROM sqlite_master WHERE name = 'c'").get()!.n, 0, "a failed file rolls back whole");
  assert.throws(() => transaction(db, () => {
    db.exec("INSERT INTO a VALUES (1)");
    throw new Error("halfway");
  }), /halfway/);
  assert.equal(db.prepare("SELECT COUNT(*) AS n FROM a").get()!.n, 0);
});

test("the net migrations make the tables the server uses", () => {
  const db = openDatabase(":memory:");
  const tables = (db.prepare("SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name").all() as { name: string }[]).map((r) => r.name);
  for (const t of ["accounts", "bells", "chain_jobs", "rooms", "run_characters", "runs", "schema_migrations"]) assert.ok(tables.includes(t), t);
  const copy = join(tempDir(), "copy.db");
  snapshot(db, copy);
  assert.ok(existsSync(copy));
});

// ---------- the server across a restart ----------

const apps: App[] = [];
after(async () => {
  await Promise.all(apps.map((app) => app.close().catch(() => undefined)));
});

async function boot(dataDir: string, wallMs: number) {
  const app = createApp({ dataDir, roomsPerMinute: 0, wall: () => wallMs });
  apps.push(app);
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
  const call = async (path: string, body?: unknown, wallet = "test") => {
    const res = await fetch(base + path, body === undefined ? {} : { method: "POST", body: JSON.stringify(body), headers: { "content-type": "application/json", authorization: `Bearer wallet-${wallet}` } });
    return { status: res.status, body: (await res.json()) as Record<string, unknown> };
  };
  return { app, call };
}

function runRecord(id: string, status: "pending" | "verified" | "void") {
  return {
    id, room: "ABCD", status, rift: 0, bell: BELL, bellOffset: 100, floor: 1, practice: false, seed: "00".repeat(32),
    players: [{ slot: 0, name: "Brannoc", character: "vanguard_b1", wallet: "test" }], sheets: [], startedAt: new Date(0).toISOString(),
    ...(status === "verified" ? { result: { outcome: "timeout", ticks: 100, deaths: 0, bossHp: 0 }, inputHash: "ab".repeat(32), stateHash: "cd".repeat(32), chainStatus: "written" as const } : {}),
  };
}

test("a restart loses no run, queue job, lobby or account", async () => {
  const dataDir = tempDir();
  const wall = ringTs(BELL) * 1000 - 60_000;
  const first = await boot(dataDir, wall);
  const post = await first.call("/api/rooms", { bell: BELL, character: "vanguard_b1" });
  assert.equal(post.status, 201);
  const join = await first.call(`/api/rooms/${post.body.code}/join`, { character: "striker_b1" }, "friend");
  assert.equal(join.status, 200);
  first.app.store.save(runRecord("00000000000000c1", "pending"));
  first.app.store.save(runRecord("00000000000000c2", "verified"));
  await first.app.close();

  const second = await boot(dataDir, wall + 1000);
  const room = await second.call(`/api/rooms/${post.body.code}`);
  assert.equal(room.status, 200, "the party post outlived the restart");
  assert.equal(room.body.bell, BELL);
  assert.equal((room.body.players as unknown[]).length, 2);
  assert.ok(second.app.relay.admits(post.body.code as string, post.body.token as string), "its players reopen their sockets with the same tokens");
  assert.ok(second.app.relay.admits(post.body.code as string, join.body.token as string));
  const pending = await second.call("/api/runs/00000000000000c1");
  assert.equal(pending.body.status, "void", "a run cut by the restart is void");
  const unlocked = second.app.store.get("00000000000000c1");
  assert.ok(unlocked?.outbox?.kind === "void" || unlocked?.chainStatus === "written", "and its characters are queued to be unlocked (or already are)");
  const verified = await second.call("/api/runs/00000000000000c2");
  assert.equal(verified.body.status, "verified");
  assert.equal(verified.body.bell, BELL);
  const account = second.app.db.prepare("SELECT wallet FROM accounts").all() as { wallet: string }[];
  assert.deepEqual(account.map((a) => a.wallet).sort(), ["friend", "test"]);
});

test("the restore drill: a backup restored on a fresh machine brings back every run, verdict and log", async () => {
  const dataDir = tempDir();
  const first = await boot(dataDir, ringTs(BELL) * 1000);
  const ids = ["00000000000000d1", "00000000000000d2", "00000000000000d3"];
  for (const id of ids) {
    first.app.store.save(runRecord(id, id.endsWith("3") ? "void" : "verified"));
    writeFileSync(first.app.store.nflPath(id), Buffer.from(`log of ${id}`));
    writeFileSync(first.app.store.sheetsPath(id), "[]");
  }
  const views = await Promise.all(ids.map((id) => first.call(`/api/runs/${id}`)));
  const backupDir = join(tempDir(), "backup");
  const manifest = backup(first.app.db, dataDir, backupDir);
  assert.equal(manifest.runs, 3);
  assert.equal(manifest.verdicts, 3);
  assert.equal(manifest.logs, 6);
  await first.app.close();

  const fresh = join(tempDir(), "fresh");
  restore(backupDir, fresh);
  assert.throws(() => restore(backupDir, fresh), /restore into an empty data directory/);
  const second = await boot(fresh, ringTs(BELL) * 1000);
  for (const [i, id] of ids.entries()) {
    const view = await second.call(`/api/runs/${id}`);
    assert.deepEqual(view.body, views[i].body, `run ${id} came back as it was`);
    assert.equal(readFileSync(second.app.store.nflPath(id), "utf8"), `log of ${id}`);
  }
  writeFileSync(join(backupDir, "noonfall.db"), "tampered");
  assert.throws(() => restore(backupDir, join(tempDir(), "other")), /does not match its manifest/);
});
