// The Bell record and the seed scheduler (contract C12, T-058): commitments ahead of the Bell,
// the reveal after its last rebuilt floor, the rift record and its three-Bell cooldown, the
// chain hooks commitBell and revealBell, the verifier's record checks, and GET /api/bells/:id.

import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { copyFileSync, readFileSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { after, before, test } from "node:test";
import { config } from "../../src/config.ts";
import { createApp, type App } from "../../src/index.ts";
import { ringTs } from "../../src/net/bell.ts";
import { BellBook, revealTs } from "../../src/net/bells.ts";
import type { ClientMessage } from "../../src/net/protocol.ts";
import { Relay, type FinishedRun } from "../../src/net/relay.ts";
import type { JoinRequest } from "../../src/net/rooms.ts";
import { RunStore } from "../../src/net/runs.ts";
import { bellSeed, floorSeed, opening, secretFor, serverBellSeed } from "../../src/net/seeds.ts";
import { attemptRefusal, openingRefusal, verifyRun, type ResimResult } from "../../src/net/verify.ts";
import { FakeClient, FakeClock, installTestSeam, resetTestSeam, TEST_SEED_SECRET, tempDir, testSheet } from "./helpers.ts";

const BELL = 987654;
const sha = (data: Uint8Array) => createHash("sha256").update(data).digest("hex");
const atTick = (bell: number, n: number) => ringTs(bell) * 1000 + Math.ceil((n * 1000) / 30);

before(() => installTestSeam());
after(() => resetTestSeam());

test("a revealed seed matches the commitment published before its Bell", () => {
  let now = atTick(BELL - 1, 100);
  const book = new BellBook({ dir: tempDir(), wall: () => now });
  const early = book.view(BELL)!;
  assert.equal(early.revealed, false);
  assert.equal(early.seed, null);
  assert.equal(early.openings, null);
  assert.equal(early.riftCooldown, null, "the cooldown is shown once the Bell rings");
  assert.equal(early.commitment, sha(bellSeed(TEST_SEED_SECRET, BELL)));
  assert.equal(book.view(BELL + 1)?.commitment.length, 64, "committed two Bells ahead");
  assert.equal(book.view(BELL + 2), undefined, "not further");
  now = revealTs(BELL) * 1000 - 1;
  assert.equal(book.view(BELL)!.revealed, false, "not before the ring of the next Bell");
  now = revealTs(BELL) * 1000;
  const late = book.view(BELL)!;
  assert.equal(late.revealed, true);
  assert.equal(sha(Buffer.from(late.seed!, "hex")), early.commitment);
  assert.equal(late.openings!.length, 1);
  const want = opening(floorSeed(Buffer.from(late.seed!, "hex"), 1), 1, late.riftCooldown!);
  assert.deepEqual(late.openings![0], { floor: 1, rift: want.rift, quakeTick: want.quakeTick });
});

test("the rift record: each Bell's cooldown is the rifts that opened in the three before it", () => {
  let now = atTick(BELL, 0);
  const book = new BellBook({ dir: tempDir(), wall: () => now });
  const opened: number[] = [];
  let sawCooldown = false;
  for (let k = 0; k < 24; k++, now += 1800 * 1000) {
    const record = book.record(BELL + k)!;
    let want = 0;
    for (let back = 1; back <= 3; back++) want |= opened[k - back] ?? 0;
    assert.equal(record.riftCooldown, want, `Bell ${BELL + k}`);
    if (want) sawCooldown = true;
    const floor1 = record.openings.find((o) => o.floor === 1)!;
    assert.equal(floor1.number > 0 ? (want >> floor1.number) & 1 : 0, 0, "a rift on cooldown never opens");
    const again = opening(floorSeed(bellSeed(TEST_SEED_SECRET, BELL + k), 1), 1, want);
    assert.equal(floor1.rift, again.rift);
    opened.push(floor1.number > 0 ? 1 << floor1.number : 0);
  }
  assert.ok(sawCooldown, "the test secret opens the Rimehollow at least once in 24 Bells");
  assert.equal(book.genesis, BELL);
});

test("records survive a restart and Bells before the genesis have none", () => {
  const dir = tempDir();
  const now = atTick(BELL, 0);
  const first = new BellBook({ dir, wall: () => now });
  const record = first.record(BELL + 1)!;
  const second = new BellBook({ dir, wall: () => now });
  assert.equal(second.genesis, BELL);
  assert.deepEqual(second.record(BELL + 1), record);
  assert.equal(second.record(BELL - 1), undefined);
});

test("the scheduler commits the next Bells before they ring, retries failures, and reveals at the time", async () => {
  let now = atTick(BELL, 100);
  const commits: number[] = [];
  const reveals: { bell: number; seed: string }[] = [];
  let failNext = true;
  const hooks = {
    async commitBell(bell: number, commitment: Uint8Array) {
      assert.equal(commitment.length, 32);
      if (bell === BELL + 2 && failNext) {
        failNext = false;
        throw new Error("rpc down");
      }
      commits.push(bell);
      return `commit-${bell}`;
    },
    async revealBell(bell: number, seed: Uint8Array) {
      reveals.push({ bell, seed: Buffer.from(seed).toString("hex") });
      return `reveal-${bell}`;
    },
  };
  const book = new BellBook({ dir: tempDir(), wall: () => now, hooks: () => hooks });
  await book.sweep();
  assert.deepEqual(commits, [BELL + 1], "the current Bell has rung (commit_bell would refuse it); +2 failed");
  assert.equal(book.record(BELL + 2)!.commitError, "rpc down");
  await book.sweep();
  assert.deepEqual(commits, [BELL + 1, BELL + 2], "retried on the next pass, never twice");
  assert.equal(book.record(BELL + 2)!.commitError, undefined);
  assert.equal(book.view(BELL + 1)!.tx.commit, `commit-${BELL + 1}`);
  now = revealTs(BELL + 1) * 1000 + 5;
  await book.sweep();
  assert.deepEqual(reveals, [{ bell: BELL + 1, seed: bellSeed(TEST_SEED_SECRET, BELL + 1).toString("hex") }], "the genesis Bell was never committed on chain");
  assert.equal(book.view(BELL + 1)!.tx.reveal, `reveal-${BELL + 1}`);
  await book.sweep();
  assert.equal(reveals.length, 1, "revealed once");
});

test("the secret rotates at its first Bell, and that Bell's commitment comes from the new one", () => {
  const saved = { next: config.seedSecretNext, from: config.seedSecretFrom };
  const c = config as unknown as { seedSecretNext: string; seedSecretFrom: number };
  try {
    c.seedSecretNext = "next season";
    c.seedSecretFrom = BELL + 1;
    assert.equal(secretFor(BELL), TEST_SEED_SECRET);
    assert.equal(secretFor(BELL + 1), "next season");
    assert.equal(serverBellSeed(BELL + 1).toString("hex"), bellSeed("next season", BELL + 1).toString("hex"));
    const book = new BellBook({ dir: tempDir(), wall: () => atTick(BELL, 0) });
    assert.equal(book.view(BELL + 1)!.commitment, sha(bellSeed("next season", BELL + 1)));
  } finally {
    c.seedSecretNext = saved.next;
    c.seedSecretFrom = saved.from;
  }
});

// ---------- the verifier against the record ----------

function fixture(id: number, sheetId: string): JoinRequest {
  return { wallet: `wallet-${id}`, character: sheetId, sheet: testSheet(sheetId) };
}

/** A solo Bell descent that every client abandons, closed out by the relay's neutral fill. */
async function bellRun(bell: number, sheet: string, book: BellBook): Promise<FinishedRun> {
  const clock = new FakeClock();
  const finished: FinishedRun[] = [];
  const relay = new Relay({ store: new RunStore(tempDir()), clock, wall: () => atTick(bell, 2000) + clock.time, bells: book, onEnd: (run) => finished.push(run) });
  const { room, player } = relay.rooms.create(fixture(0, sheet), undefined, false, { bell, floor: 1 });
  const client = new FakeClient();
  relay.open(room.code, player.token, client);
  const send = (message: ClientMessage) => relay.receive(client, Buffer.from(JSON.stringify(message)), false);
  send({ t: "ready", ready: true });
  send({ t: "start" });
  await Promise.resolve();
  await Promise.resolve();
  clock.advance(15_000);
  assert.equal(finished.length, 1, "the abandoned descent was filled to the close");
  return finished[0];
}

test("a log from another Bell or another party is refused before the re-run", async () => {
  const book = new BellBook({ dir: tempDir(), wall: () => atTick(BELL + 3, 2000) });
  const mine = await bellRun(BELL + 3, "vanguard_b1", book);
  assert.equal(attemptRefusal(mine, book), undefined);
  assert.equal(mine.riftCooldown, book.riftCooldown(BELL + 3), "start carried the record's cooldown");
  // Another Bell's log under this run's record.
  const other = await bellRun(BELL + 2, "vanguard_b1", book);
  copyFileSync(other.nflPath, mine.nflPath);
  assert.match(attemptRefusal(mine, book) ?? "", /Bell|seed|offset/);
  // Another party's log of the same Bell.
  const theirs = await bellRun(BELL + 3, "striker_b1", book);
  copyFileSync(theirs.nflPath, mine.nflPath);
  assert.match(attemptRefusal(mine, book) ?? "", /party seed/);
  assert.notEqual(readFileSync(mine.nflPath).length, 0);
  // A run record whose cooldown is not the Bell's.
  assert.match(attemptRefusal({ ...theirs, riftCooldown: (theirs.riftCooldown ?? 0) ^ 2 }, book) ?? "", /cooldown/);
});

test("a re-run whose opening differs from the record is void; one with no opening yet is not checked", async () => {
  const book = new BellBook({ dir: tempDir(), wall: () => atTick(BELL, 2000) });
  const run = await bellRun(BELL, "vanguard_b1", book);
  const want = book.opening(BELL, 1)!;
  const base = { simVersion: config.simVersion, ticks: run.ticks, outcome: "timeout", deaths: 0, bossHp: 0, inputHash: run.inputHash, stateHash: "aa".repeat(32), hashes: [], ignoredRows: 0 } as ResimResult;
  assert.equal(openingRefusal(run, { ...base, opening: null }, book), undefined);
  assert.equal(openingRefusal(run, { ...base, opening: { rift: want.rift, quakeTick: want.quakeTick } }, book), undefined);
  assert.match(openingRefusal(run, { ...base, opening: { rift: "elsewhere", quakeTick: 1 } }, book) ?? "", /opening/);
  const store = new RunStore(tempDir());
  store.save({ id: run.id, room: run.room, status: "pending", rift: 0, bell: BELL, practice: false, seed: run.seed, players: run.players, sheets: run.sheets, startedAt: new Date(0).toISOString() });
  const record = await verifyRun(run, store, { bells: book, resim: async () => ({ ...base, opening: { rift: "elsewhere", quakeTick: 1 } }) });
  assert.equal(record.status, "void");
  assert.match(record.reason ?? "", /opening/);
});

// ---------- GET /api/bells/:id ----------

const apps: App[] = [];
after(async () => {
  await Promise.all(apps.map((app) => app.close()));
});

async function serveAt(wallMs: () => number): Promise<string> {
  const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0, wall: wallMs });
  apps.push(app);
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  return `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
}

test("GET /api/bells/:id: the commitment before, the seed and openings after the reveal", async () => {
  let now = atTick(BELL, 100);
  const base = await serveAt(() => now);
  const get = async (path: string) => {
    const res = await fetch(base + path);
    return { status: res.status, body: (await res.json()) as Record<string, unknown> };
  };
  const before = await get(`/api/bells/${BELL + 1}`);
  assert.equal(before.status, 200);
  assert.deepEqual(Object.keys(before.body).sort(), ["bell", "commitment", "openings", "revealed", "riftCooldown", "seed", "ts", "tx"]);
  assert.equal(before.body.revealed, false);
  assert.equal(before.body.seed, null);
  assert.deepEqual(before.body.tx, { commit: null, reveal: null });
  assert.equal((await get(`/api/bells/${BELL + 3}`)).status, 404);
  assert.equal((await get("/api/bells/soon")).status, 400);
  now = revealTs(BELL + 1) * 1000;
  const after = await get(`/api/bells/${BELL + 1}`);
  assert.equal(after.body.revealed, true);
  assert.equal(sha(Buffer.from(after.body.seed as string, "hex")), before.body.commitment);
  assert.ok(Array.isArray(after.body.openings));
});
