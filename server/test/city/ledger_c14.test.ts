// The shard ledger as C14 has it (T-088): the property test (balances always equal the sum of
// their entries under random service traffic, and a replayed request writes once), earned and
// marked shards, transfers and reversals, atomic services, guard G7 (test_tithe_sources), and
// the weekly report with its lever.

import assert from "node:assert/strict";
import { readdirSync, readFileSync, statSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { after, test } from "node:test";
import { Ledger, LedgerError, NAMES, SINKS, WEEK_BELLS, type Entry } from "../../src/city/ledger.ts";
import { LEVER_ORDER, scheduleFaults, SCHEDULE, priceAt, upcoming, modified } from "../../src/city/prices.ts";
import { RACE_TITHE, titheFor } from "../../src/city/tithe.ts";
import { openDatabase, transaction, type Database } from "../../src/db/db.ts";
import { createApp, type App } from "../../src/index.ts";
import { tempDir } from "../net/helpers.ts";

/** A small deterministic generator (mulberry32), so a failure can be replayed from its seed. */
function rng(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function sums(db: Database, asset: string): { delta: number; earned: number } {
  const row = db.prepare("SELECT COALESCE(SUM(delta), 0) AS delta, COALESCE(SUM(earned), 0) AS earned FROM ledger_entries WHERE asset = ?").get(asset) as { delta: number; earned: number };
  return { delta: Number(row.delta), earned: Number(row.earned) };
}

for (const walletRail of [false, true]) {
  test(`property: under random service traffic every balance is the sum of its entries and never negative; a replay writes once${walletRail ? " (wallet rail on: marked shards)" : ""}`, () => {
    for (const seed of [1, 2, 3, 4, 5]) {
      const db = openDatabase(":memory:");
      let clock = 987_654 * 1_800_000;
      const ledger = new Ledger(db, () => clock, { walletRail });
      const next = rng(seed * 7919 + (walletRail ? 1 : 0));
      const pick = <T>(xs: T[]): T => xs[Math.floor(next() * xs.length)];
      const assets = ["a", "b", "c", "d", "e"];
      const written: { key: string; entry: Entry }[] = [];
      const debits: number[] = [];
      let n = 0;
      for (let step = 0; step < 600; step++) {
        clock += Math.floor(next() * 60_000);
        const asset = pick(assets);
        const roll = next();
        const key = `req:${asset}:${seed}-${n++}`;
        try {
          let entry: Entry | undefined;
          if (roll < 0.3) {
            const marked = walletRail && next() < 0.3 ? Math.floor(next() * 50) : 0;
            entry = ledger.write({ asset, delta: 1 + Math.floor(next() * 500) + marked, name: pick(["drop", "assay", "bounty"]), key, ref: "run", marked });
          } else if (roll < 0.6) {
            entry = ledger.write({ asset, delta: -(1 + Math.floor(next() * 400)), name: pick(SINKS), key, ref: "svc" });
            if (entry.id) debits.push(entry.id);
          } else if (roll < 0.75) {
            const to = pick(assets.filter((x) => x !== asset));
            const { debit, credit } = ledger.transfer({ name: pick(["sale", "inheritance"]), from: asset, to, amount: 1 + Math.floor(next() * 300), fromKey: `${key}:from`, toKey: `${key}:to`, ref: key });
            assert.equal(debit.delta + credit.delta, 0, "a transfer's legs sum to 0");
            assert.equal(debit.earned + credit.earned, 0, "a transfer carries its mix");
            written.push({ key: `${key}:from`, entry: debit }, { key: `${key}:to`, entry: credit });
          } else if (roll < 0.85 && debits.length) {
            const id = pick(debits);
            const first = ledger.reverse(id);
            assert.equal(ledger.reverse(id).id, first.id, "a debit is reversed once");
          } else if (written.length) {
            // A replayed request: the same key changes nothing and returns the first entry.
            const old = pick(written);
            const again = ledger.write({ asset: old.entry.asset, delta: old.entry.delta || 1, name: old.entry.name, key: old.key, ref: "replay" });
            assert.equal(again.id, old.entry.id);
          }
          if (entry && entry.id) written.push({ key, entry });
        } catch (err) {
          assert.ok(err instanceof LedgerError && err.code === "short", `only a short balance refuses here: ${(err as Error).message}`);
        }
      }
      for (const asset of assets) {
        const balance = ledger.balance(asset);
        const s = sums(db, asset);
        assert.equal(balance.balance, s.delta, `seed ${seed}: ${asset}'s balance is the sum of its entries`);
        assert.equal(balance.earned, s.earned, `seed ${seed}: ${asset}'s earned shards are the sum of the earned parts`);
        assert.ok(balance.earned >= 0 && balance.marked >= 0, `seed ${seed}: never negative`);
        if (!walletRail) assert.equal(balance.marked, 0, "no marked shard without the wallet rail");
      }
      const dupes = db.prepare("SELECT key, COUNT(*) AS n FROM ledger_entries GROUP BY key HAVING n > 1").all();
      assert.deepEqual(dupes, [], "each key is written once");
      for (const row of db.prepare("SELECT DISTINCT name FROM ledger_entries").all() as { name: string }[]) assert.ok(Object.hasOwn(NAMES, row.name));
    }
  });
}

test("a debit spends marked shards first, a transfer carries its mix, and only earned shards pay the Tithe", () => {
  const db = openDatabase(":memory:");
  const off = new Ledger(db);
  assert.throws(() => off.write({ asset: "a", delta: 100, name: "drop", key: "m0", ref: "r", marked: 40 }), /wallet rail/, "no marked faucet while the rail is off");
  const ledger = new Ledger(db, Date.now, { walletRail: true });
  ledger.write({ asset: "a", delta: 100, name: "drop", key: "m1", ref: "r", marked: 40 });
  assert.deepEqual(ledger.balance("a"), { balance: 100, earned: 60, marked: 40 });
  const fee = ledger.write({ asset: "a", delta: -30, name: "goods", key: "m2", ref: "r" });
  assert.equal(fee.earned, 0, "30 marked shards spent first");
  assert.deepEqual(ledger.balance("a"), { balance: 70, earned: 60, marked: 10 });
  const { credit } = ledger.transfer({ name: "sale", from: "a", to: "b", amount: 20, fromKey: "m3a", toKey: "m3b", ref: "L1" });
  assert.equal(credit.earned, 10, "10 marked and 10 earned pass to the buyer");
  assert.deepEqual(ledger.balance("b"), { balance: 20, earned: 10, marked: 10 });
  assert.throws(() => ledger.write({ asset: "b", delta: -15, name: "tithe", key: "m4", ref: "1" }), (e: unknown) => e instanceof LedgerError && e.code === "short" && e.extra.need === 15, "15 shards are banked but only 10 earned");
  ledger.write({ asset: "b", delta: -10, name: "tithe", key: "m5", ref: "1" });
  assert.deepEqual(ledger.balance("b"), { balance: 10, earned: 0, marked: 10 });
  // A reversal gives back the debit's exact mix.
  ledger.reverse(fee.id);
  assert.deepEqual(ledger.balance("a"), { balance: 80, earned: 50, marked: 30 });
  assert.throws(() => ledger.reverse(credit.id), /not a debit/);
  assert.throws(() => ledger.write({ asset: "a", delta: 5, name: "reversal", key: "m6", ref: "x" }), /reverse\(\)/);
});

test("a service's entries commit together or not at all, and a nested refusal undoes only its own part", () => {
  const db = openDatabase(":memory:");
  const ledger = new Ledger(db);
  ledger.write({ asset: "a", delta: 1000, name: "drop", key: "t0", ref: "r" });
  assert.throws(() =>
    ledger.atomic(() => {
      ledger.write({ asset: "a", delta: -600, name: "goods", key: "t1", ref: "r" });
      ledger.write({ asset: "a", delta: -600, name: "goods", key: "t2", ref: "r" });
    }),
  );
  assert.equal(ledger.balance("a").balance, 1000, "neither debit stands");
  assert.equal(ledger.entry("t1"), undefined);
  ledger.atomic(() => {
    ledger.write({ asset: "a", delta: -100, name: "goods", key: "t3", ref: "r" });
    assert.throws(() => transaction(db, () => ledger.write({ asset: "a", delta: -5000, name: "goods", key: "t4", ref: "r" })));
    ledger.write({ asset: "a", delta: -100, name: "search", key: "t5", ref: "r" });
  });
  assert.equal(ledger.balance("a").balance, 800);
});

test("test_tithe_sources (G7): titheFor alone computes the Tithe, by C18's table, and only tithe.ts writes it", () => {
  // C18's table: Year 1, Year 2 and Year 9 and later for each race.
  const expected: Record<string, [number, number, number]> = {
    human: [48_000, 72_000, 240_000],
    barbarian: [72_000, 108_000, 360_000],
    dwarf: [60_000, 90_000, 300_000],
    beastfolk: [60_000, 90_000, 300_000],
    elf: [60_000, 90_000, 300_000],
    dragonkin: [0, 0, 0],
  };
  for (const [race, [y1, y2, y9]] of Object.entries(expected)) {
    assert.deepEqual([titheFor(1, race), titheFor(2, race), titheFor(9, race), titheFor(30, race)], [y1, y2, y9, y9], race);
  }
  assert.deepEqual(Object.fromEntries(Object.entries(RACE_TITHE).map(([r, v]) => [r, v.deferrals])), { human: 0, barbarian: 0, dwarf: 0, beastfolk: 2, elf: 3, dragonkin: 0 });
  // No other server file writes a `tithe` entry or carries the Tithe's base.
  const root = fileURLToPath(new URL("../../src/", import.meta.url));
  const files: string[] = [];
  const walk = (dir: string) => {
    for (const name of readdirSync(dir)) {
      const path = join(dir, name);
      if (statSync(path).isDirectory()) walk(path);
      else if (name.endsWith(".ts")) files.push(path);
    }
  };
  walk(root);
  for (const file of files) {
    const text = readFileSync(file, "utf8");
    const rel = file.slice(root.length).replaceAll("\\", "/");
    if (rel === "city/tithe.ts") continue;
    assert.ok(!/name:\s*"tithe"/.test(text), `${rel} writes a tithe entry: only tithe.ts may`);
    assert.ok(!/\b(60_000|60000)\b[^\n]*\b(30_000|30000)\b/.test(text), `${rel} computes a Tithe: only titheFor may`);
    assert.ok(!/function titheFor/.test(text), `${rel} defines another titheFor`);
  }
});

test("prices.ts: every service price has a step from Bell 0, changes are announced a week ahead, modifiers round up", () => {
  assert.deepEqual(scheduleFaults(), []);
  assert.equal(priceAt("board", 987_654), 400);
  const later = [...SCHEDULE, { name: "board", price: 500, fromBell: 1000, announced: 664 }];
  assert.deepEqual(scheduleFaults(later), []);
  assert.equal(priceAt("board", 999, later), 400);
  assert.equal(priceAt("board", 1000, later), 500);
  assert.deepEqual(upcoming(700, later), [{ name: "board", price: 500, fromBell: 1000 }]);
  assert.deepEqual(upcoming(600, later), [], "not yet announced");
  assert.equal(scheduleFaults([...SCHEDULE, { name: "board", price: 500, fromBell: 1000, announced: 900 }]).length, 1, "a change with less than a week's notice is a fault");
  assert.equal(modified(400, "barbarian", "board"), 500);
  assert.equal(modified(400, "dragonkin", "board"), 800);
  assert.equal(modified(3000, "dragonkin", "appraisal"), 3000);
  assert.equal(modified(301, "barbarian", "cure"), 377, "376.25 rounds up");
  assert.equal(modified(300, "barbarian", "goods"), 300, "goods are never marked up");
  assert.equal(LEVER_ORDER[0], "assay_rate");
});

/** Puts a Bell run of `characters` into the runs tables, as the run store would. */
function bellRun(db: Database, id: string, bell: number, characters: string[]): void {
  db.prepare("INSERT INTO runs (id, status, practice, bell, started_at, updated_at, record) VALUES (?, 'verified', 0, ?, '', '', '{}')").run(id, bell);
  characters.forEach((c, slot) => db.prepare("INSERT INTO run_characters (run_id, slot, character, wallet) VALUES (?, ?, ?, ?)").run(id, slot, c, `w-${c}`));
}

test("the weekly report: stock, active characters, faucets, sinks and transfers by name, change over four weeks and the lever", () => {
  const db = openDatabase(":memory:");
  let clock = 0;
  const ledger = new Ledger(db, () => clock);
  const at = (bell: number) => (clock = bell * 1_800_000 + 1000);
  const week = 2939;
  const w0 = (week - 4) * WEEK_BELLS;
  // Four weeks ago: two active characters holding 1,000 between them.
  at(w0 + 5);
  bellRun(db, "r0", w0 + 5, ["a", "b"]);
  ledger.write({ asset: "a", delta: 600, name: "drop", key: "k0", ref: "r0" });
  ledger.write({ asset: "b", delta: 400, name: "drop", key: "k1", ref: "r0" });
  // This week: the same two hold 1,060 after a drop, an assay, board, goods and a sale.
  const w = week * WEEK_BELLS;
  at(w + 1);
  bellRun(db, "r1", w + 1, ["a", "b"]);
  ledger.write({ asset: "a", delta: 100, name: "drop", key: "k2", ref: "r1" });
  ledger.write({ asset: "b", delta: 50, name: "assay", key: "k3", ref: "req" });
  ledger.write({ asset: "a", delta: -40, name: "board", key: "k4", ref: "r1" });
  const goods = ledger.write({ asset: "b", delta: -100, name: "goods", key: "k5", ref: "req" });
  ledger.reverse(goods.id);
  ledger.write({ asset: "b", delta: -50, name: "goods", key: "k6", ref: "req" });
  ledger.transfer({ name: "sale", from: "a", to: "b", amount: 300, fromKey: "k7", toKey: "k8", ref: "L" });
  at(w + 335);
  const report = ledger.weekReport(week, { order: LEVER_ORDER, pulled: [] });
  assert.equal(report.fromBell, w);
  assert.equal(report.toBell, w + 335);
  assert.equal(report.stock, 1060);
  assert.equal(report.active, 2);
  assert.deepEqual(report.faucets, { drop: 100, assay: 50, bounty: 0, quest: 0 });
  assert.equal(report.sinks.board, 40);
  assert.equal(report.sinks.goods, 150);
  assert.equal(report.sinks.tithe, 0);
  assert.deepEqual(report.transfers, { sale: 300, inheritance: 0 });
  assert.equal(report.reversals, 100);
  assert.equal(report.stockPerActive, 530);
  assert.equal(report.change4w, 600, "530 against 500 is +6.00%");
  assert.equal(report.lever, "assay_rate", "past +2% the next lever is named");
  assert.equal(ledger.weekReport(week, { order: LEVER_ORDER, pulled: ["assay_rate"] }).lever, "repair_share");
  // A fall past -2% names the last lever pulled, to ease.
  ledger.write({ asset: "b", delta: -500, name: "repair", key: "k9", ref: "x" });
  const fallen = ledger.weekReport(week, { order: LEVER_ORDER, pulled: ["assay_rate", "repair_share"] });
  assert.ok(fallen.change4w < -200);
  assert.equal(fallen.lever, "repair_share");
});

const apps: App[] = [];
after(async () => {
  await Promise.all(apps.map((app) => app.close().catch(() => undefined)));
});

test("GET /api/economy/week/:w and /api/economy/week (the last closed week) are public", async () => {
  const bell = 2940 * WEEK_BELLS + 10;
  const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0, wall: () => bell * 1_800_000 });
  apps.push(app);
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
  app.ledger.write({ asset: "a", delta: 700, name: "drop", key: "x", ref: "r" });
  const last = (await (await fetch(`${base}/api/economy/week`)).json()) as { week: number; closed: boolean; stock: number };
  assert.deepEqual([last.week, last.closed, last.stock], [2939, true, 0]);
  const now = (await (await fetch(`${base}/api/economy/week/2940`)).json()) as { week: number; closed: boolean; stock: number; faucets: { drop: number } };
  assert.deepEqual([now.week, now.closed, now.stock, now.faucets.drop], [2940, false, 700, 700]);
  assert.equal((await fetch(`${base}/api/economy/week/2941`)).status, 404);
  const bad = await fetch(`${base}/api/economy/week/x`);
  assert.equal(bad.status, 400);
  assert.equal(((await bad.json()) as { error: string }).error, "bad_request");
});
