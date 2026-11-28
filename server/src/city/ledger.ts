// The shard ledger (contract C14). Noonshards are one off-chain currency: one balance per
// character, in whole shards, never negative, always the sum of its entries. Every entry carries
// one of the fixed names below (guard G4, test_ledger_sources: nothing is ever sold, so there is
// no `purchase`) and a unique idempotency key: a write whose key exists changes nothing and
// returns the first entry.
//
// Every balance holds `earned` and `marked`. Marked shards come only from the wallet rail, which
// stays off until the owner decides (ROADMAP owner decision 12), so in M3 nothing credits a
// marked shard; the rules are kept all the same (C14): a debit spends marked shards first, a
// transfer carries its mix to the receiver, and only earned shards pay the Tithe (G7).
//
// Writers: the verifier's `drop` credits (T-063), `settleRun`'s board, and every city service
// (C15, C17, C18, C19), each inside one database transaction with its own tables (rule 2).

import { bellAt } from "../net/bell.ts";
import { transaction, type Database } from "../db/db.ts";
import { CityError } from "./errors.ts";

export type EntryClass = "faucet" | "sink" | "transfer" | "reversal";

/** The fixed names (C14) and their class. Anything else is refused. */
export const NAMES: Readonly<Record<string, EntryClass>> = {
  drop: "faucet",
  assay: "faucet",
  bounty: "faucet",
  quest: "faucet",
  sale: "transfer",
  inheritance: "transfer",
  reversal: "reversal",
  board: "sink",
  goods: "sink",
  tether: "sink",
  repair: "sink",
  mend: "sink",
  deletion: "sink",
  cure: "sink",
  appraisal: "sink",
  search: "sink",
  vault_slots: "sink",
  heirloom_seal: "sink",
  market_fee: "sink",
  salvage_duty: "sink",
  redeem_fee: "sink",
  death_duty: "sink",
  tithe: "sink",
  // C14 M4: a lord's writ for a room's Bell, split like the Tether (T-127); the race halls and
  // the temple's lift of a lasting mark (T-128).
  writ: "sink",
  marks: "sink",
  pact: "sink",
  feed: "sink",
  words: "sink",
  mark_lift: "sink",
};

export const FAUCETS = Object.keys(NAMES).filter((n) => NAMES[n] === "faucet");
export const SINKS = Object.keys(NAMES).filter((n) => NAMES[n] === "sink");
export const TRANSFERS = Object.keys(NAMES).filter((n) => NAMES[n] === "transfer");

/** A week is 336 Bells (C14): week w is Bells 336w to 336w + 335. */
export const WEEK_BELLS = 336;

export interface Entry {
  id: number;
  asset: string;
  delta: number;
  class: EntryClass;
  name: string;
  key: string;
  ref: string;
  bell: number;
  /** The part of `delta` that is earned; the rest is marked. */
  earned: number;
  ts: number;
}

export interface Balance {
  balance: number;
  earned: number;
  marked: number;
}

/** A refusal with the HTTP status a service answers it with (C14 rule 3: 409 short, with need). */
export class LedgerError extends CityError {}

export interface Write {
  asset: string;
  /** Signed shards, never 0. */
  delta: number;
  name: string;
  key: string;
  ref: string;
  /**
   * The marked part of a credit. Only a transfer's credit leg (carrying its debit's mix) or, with
   * the wallet rail on, a faucet may carry one; 0 otherwise.
   */
  marked?: number;
  /**
   * A Tithe taken from a dead character's estate (C19 step 2): earned shards first, then
   * marked. Every other Tithe is paid from earned shards only.
   */
  estate?: boolean;
}

export interface LedgerOptions {
  /** The wallet rail (owner decision 12): off in M3, so no faucet credits a marked shard. */
  walletRail?: boolean;
}

export class Ledger {
  #db: Database;
  #wall: () => number;
  #walletRail: boolean;

  constructor(db: Database, wall: () => number = Date.now, options: LedgerOptions = {}) {
    this.#db = db;
    this.#wall = wall;
    this.#walletRail = options.walletRail ?? false;
  }

  get db(): Database {
    return this.#db;
  }

  /** The current Bell, as entries record it. */
  bell(): number {
    return bellAt(this.#wall());
  }

  /** Runs `fn` as one transaction (or a savepoint inside one): all its entries or none (C14 rule 2). */
  atomic<T>(fn: () => T): T {
    return transaction(this.#db, fn);
  }

  entry(key: string): Entry | undefined {
    return this.#db.prepare("SELECT * FROM ledger_entries WHERE key = ?").get(key) as unknown as Entry | undefined;
  }

  entryById(id: number): Entry | undefined {
    return this.#db.prepare("SELECT * FROM ledger_entries WHERE id = ?").get(id) as unknown as Entry | undefined;
  }

  /**
   * Writes one entry and its balance in a transaction, or returns the entry already written
   * under its key. Refuses an unknown name, a zero or fractional delta, a faucet that debits, a
   * sink that credits, and a debit that would take the balance below 0 (`board` instead takes
   * what is there; the Tithe is paid from earned shards only). Returns undefined only for a
   * board that found nothing to take.
   */
  write(w: Write): Entry {
    const cls = Object.hasOwn(NAMES, w.name) ? NAMES[w.name] : undefined;
    if (!cls) throw new LedgerError(400, "name", `"${w.name}" is not a ledger name`);
    if (!Number.isSafeInteger(w.delta) || w.delta === 0) throw new LedgerError(400, "delta", "a ledger entry moves a whole, non-zero number of shards");
    if (cls === "faucet" && w.delta < 0) throw new LedgerError(400, "delta", `${w.name} only credits`);
    if (cls === "sink" && w.delta > 0) throw new LedgerError(400, "delta", `${w.name} only debits`);
    if (cls === "reversal") throw new LedgerError(400, "name", "a reversal is written only by reverse()");
    if (!w.asset || !w.key || !w.ref) throw new LedgerError(400, "entry", "an entry names its asset, its key and what it belongs to");
    const marked = w.marked ?? 0;
    if (!Number.isSafeInteger(marked) || marked < 0 || (marked > 0 && (w.delta < marked || (cls === "faucet" && !this.#walletRail) || cls === "sink"))) {
      throw new LedgerError(400, "marked", "only the wallet rail or a transfer's credit leg carries marked shards");
    }
    return transaction(this.#db, () => {
      const existing = this.entry(w.key);
      if (existing) return existing;
      const balance = this.balance(w.asset);
      let delta = w.delta;
      let earned: number;
      if (delta > 0) {
        earned = delta - marked;
      } else if (w.name === "tithe" && w.estate) {
        if (balance.balance + delta < 0) throw new LedgerError(409, "short", `${-delta} shards are needed and ${balance.balance} are banked`, { need: -delta, balance: balance.balance });
        earned = -Math.min(balance.earned, -delta);
      } else if (w.name === "tithe") {
        // Only earned shards pay the Tithe (C14, C18, G7).
        if (balance.earned + delta < 0) throw new LedgerError(409, "short", `the Tithe takes earned shards only: ${-delta} are needed and ${balance.earned} are earned`, { need: -delta, balance: balance.earned });
        earned = delta;
      } else {
        if (balance.balance + delta < 0) {
          if (w.name !== "board") throw new LedgerError(409, "short", `${-delta} shards are needed and ${balance.balance} are banked`, { need: -delta, balance: balance.balance });
          // Board takes what is there and forgives the rest (Currency and Prices rule 3).
          delta = -balance.balance;
          if (delta === 0) return { id: 0, asset: w.asset, delta: 0, class: cls, name: w.name, key: w.key, ref: w.ref, bell: 0, earned: 0, ts: 0 };
        }
        // A debit spends marked shards first.
        const fromMarked = Math.min(balance.marked, -delta);
        earned = delta + fromMarked;
      }
      return this.#insert(w.asset, delta, cls, w.name, w.key, w.ref, earned);
    });
  }

  #insert(asset: string, delta: number, cls: EntryClass, name: string, key: string, ref: string, earned: number): Entry {
    const now = this.#wall();
    const info = this.#db
      .prepare("INSERT INTO ledger_entries (asset, delta, class, name, key, ref, bell, earned, ts) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)")
      .run(asset, delta, cls, name, key, ref, bellAt(now), earned, Math.floor(now / 1000));
    this.#db
      .prepare("INSERT INTO ledger_balances (asset, earned, marked) VALUES (?, ?, ?) ON CONFLICT (asset) DO UPDATE SET earned = earned + excluded.earned, marked = marked + excluded.marked")
      .run(asset, earned, delta - earned);
    return this.entryById(Number(info.lastInsertRowid))!;
  }

  /**
   * A transfer between two balances (`sale`, `inheritance`): the debit leg from `from`, the
   * credit leg to `to` carrying the debit's mix, in one transaction. Each leg has its own key.
   */
  transfer(t: { name: string; from: string; to: string; amount: number; fromKey: string; toKey: string; ref: string }): { debit: Entry; credit: Entry } {
    if (NAMES[t.name] !== "transfer") throw new LedgerError(400, "name", `"${t.name}" is not a transfer`);
    return transaction(this.#db, () => {
      const debit = this.write({ asset: t.from, delta: -t.amount, name: t.name, key: t.fromKey, ref: t.ref });
      const credit = this.write({ asset: t.to, delta: -debit.delta, name: t.name, key: t.toKey, ref: t.ref, marked: debit.earned - debit.delta });
      return { debit, credit };
    });
  }

  /**
   * Undoes one debit exactly (C14 rule 5: a service that failed after its debit): the same
   * shards, with the same mix, back to the same balance. Keyed by the debit, so twice is once.
   */
  reverse(debitId: number): Entry {
    return transaction(this.#db, () => {
      const key = `reversal:${debitId}`;
      const existing = this.entry(key);
      if (existing) return existing;
      const debit = this.entryById(debitId);
      if (!debit || debit.delta >= 0 || debit.class === "reversal") throw new LedgerError(400, "reversal", `entry ${debitId} is not a debit`);
      return this.#insert(debit.asset, -debit.delta, "reversal", "reversal", key, String(debitId), -debit.earned);
    });
  }

  balance(asset: string): Balance {
    const row = this.#db.prepare("SELECT earned, marked FROM ledger_balances WHERE asset = ?").get(asset) as { earned: number; marked: number } | undefined;
    const earned = row?.earned ?? 0;
    const marked = row?.marked ?? 0;
    return { balance: earned + marked, earned, marked };
  }

  /** A character's entries, newest first, `limit` at a time before the entry `before`. */
  entries(asset: string, options: { before?: number; limit?: number } = {}): Entry[] {
    const limit = Math.max(1, Math.min(200, options.limit ?? 50));
    return this.#db
      .prepare("SELECT * FROM ledger_entries WHERE asset = ? AND id < ? ORDER BY id DESC LIMIT ?")
      .all(asset, options.before ?? Number.MAX_SAFE_INTEGER, limit) as unknown as Entry[];
  }

  /**
   * The drop credits of a judged run (C11, C14 rule 4, T-063): each living delver's carried
   * shards, keyed by run and asset, so a retried verdict credits once. Returns what was written.
   */
  creditDrops(runId: string, delvers: unknown[] | undefined): Entry[] {
    const out: Entry[] = [];
    for (const d of delvers ?? []) {
      const delver = d as { asset?: unknown; alive?: unknown; shards?: unknown };
      const shards = typeof delver.shards === "number" && Number.isSafeInteger(delver.shards) ? delver.shards : 0;
      if (delver.alive !== true || shards <= 0 || typeof delver.asset !== "string" || !delver.asset) continue;
      out.push(this.write({ asset: delver.asset, delta: shards, name: "drop", key: `drop:${runId}:${delver.asset}`, ref: runId }));
    }
    return out;
  }

  /** The sum of every balance after Bell `toBell` closed: every entry written up to it. */
  stock(toBell: number): number {
    const row = this.#db.prepare("SELECT COALESCE(SUM(delta), 0) AS s FROM ledger_entries WHERE bell <= ?").get(toBell) as { s: number };
    return Number(row.s);
  }

  /** The characters that entered a Bell of week w (non-practice Bell runs). */
  active(week: number): number {
    const row = this.#db
      .prepare("SELECT COUNT(DISTINCT rc.character) AS n FROM run_characters rc JOIN runs r ON r.id = rc.run_id WHERE r.bell BETWEEN ? AND ? AND r.bell > 0 AND COALESCE(r.practice, 0) = 0")
      .get(week * WEEK_BELLS, week * WEEK_BELLS + WEEK_BELLS - 1) as { n: number };
    return Number(row.n);
  }

  /**
   * The weekly report of C14 (`GET /api/economy/week/:w`). `levers` is the lever order and the
   * levers pulled so far, from prices.ts; pulling one stays the lead's call.
   */
  weekReport(week: number, levers: { order: readonly string[]; pulled: readonly string[] }) {
    const fromBell = week * WEEK_BELLS;
    const toBell = fromBell + WEEK_BELLS - 1;
    const rows = this.#db
      .prepare("SELECT name, class, SUM(delta) AS total, SUM(CASE WHEN delta > 0 THEN delta ELSE 0 END) AS credited FROM ledger_entries WHERE bell BETWEEN ? AND ? GROUP BY name, class")
      .all(fromBell, toBell) as { name: string; class: EntryClass; total: number; credited: number }[];
    const faucets = Object.fromEntries(FAUCETS.map((n) => [n, 0])) as Record<string, number>;
    const sinks = Object.fromEntries(SINKS.map((n) => [n, 0])) as Record<string, number>;
    const transfers = Object.fromEntries(TRANSFERS.map((n) => [n, 0])) as Record<string, number>;
    let reversals = 0;
    for (const r of rows) {
      if (r.class === "faucet") faucets[r.name] = Number(r.total);
      else if (r.class === "sink") sinks[r.name] = -Number(r.total);
      else if (r.class === "transfer") transfers[r.name] = Number(r.credited);
      else reversals += Number(r.total);
    }
    const perActive = (w: number) => {
      const active = this.active(w);
      return active > 0 ? Math.floor(this.stock(w * WEEK_BELLS + WEEK_BELLS - 1) / active) : 0;
    };
    const stock = this.stock(toBell);
    const active = this.active(week);
    const stockPerActive = active > 0 ? Math.floor(stock / active) : 0;
    const before = week >= 4 ? perActive(week - 4) : 0;
    // In hundredths of a percent, truncated toward zero.
    const change4w = before > 0 ? Math.trunc(((stockPerActive - before) * 10_000) / before) : 0;
    let lever: string | null = null;
    if (change4w > 200) lever = levers.order.find((l) => !levers.pulled.includes(l)) ?? null;
    else if (change4w < -200) lever = levers.pulled.at(-1) ?? null;
    return { week, fromBell, toBell, stock, active, faucets, sinks, transfers, reversals, stockPerActive, change4w, lever };
  }
}

/** The C5 `GET /api/characters/:asset/shards` body, with C14's added fields. */
export function shardsView(ledger: Ledger, asset: string, options: { before?: number; limit?: number } = {}) {
  const { balance, earned, marked } = ledger.balance(asset);
  const entries = ledger.entries(asset, options).map((e) => ({
    id: e.id,
    runId: e.name === "drop" || e.name === "board" ? e.ref : null,
    source: e.name,
    name: e.name,
    class: e.class,
    amount: e.delta,
    ref: e.ref,
    bell: e.bell,
    ts: e.ts,
  }));
  return { asset, balance, earned, marked, entries };
}
