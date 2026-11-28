// The shard ledger (contract C14; its first part, T-063). Noonshards are one off-chain currency:
// one balance per character, in whole shards, never negative, always the sum of its entries.
// Every entry carries one of the fixed names below (guard G4, test_ledger_sources: nothing is
// ever sold, so there is no `purchase`), and a unique idempotency key: a write whose key exists
// changes nothing and returns the first entry.
//
// In M2 the only writer is the verifier: a `verified` or `rejected` run that is not practice
// credits each living delver's carried shards (C11 `shards`) as `drop`, keyed
// drop:<runId>:<asset>. A void run, a practice run and the dead credit nothing. The city
// services (C15, M3) write through the same module.

import { bellAt } from "../net/bell.ts";
import { transaction, type Database } from "../db/db.ts";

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
};

export interface Entry {
  id: number;
  asset: string;
  delta: number;
  class: EntryClass;
  name: string;
  key: string;
  ref: string;
  bell: number;
  earned: number;
  ts: number;
}

/** A refusal with the HTTP status a service answers it with (C14 rule 3: 409 short). */
export class LedgerError extends Error {
  status: number;
  code: string;
  constructor(status: number, code: string, message: string) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

export interface Write {
  asset: string;
  delta: number;
  name: string;
  key: string;
  ref: string;
}

export class Ledger {
  #db: Database;
  #wall: () => number;

  constructor(db: Database, wall: () => number = Date.now) {
    this.#db = db;
    this.#wall = wall;
  }

  #entry(key: string): Entry | undefined {
    return this.#db.prepare("SELECT * FROM ledger_entries WHERE key = ?").get(key) as unknown as Entry | undefined;
  }

  /**
   * Writes one entry and its balance in a transaction, or returns the entry already written
   * under its key. Refuses an unknown name, a zero or fractional delta, and a debit that would
   * take the balance below 0 (`board` instead takes what is there).
   */
  write(w: Write): Entry {
    const cls = Object.hasOwn(NAMES, w.name) ? NAMES[w.name] : undefined;
    if (!cls) throw new LedgerError(400, "name", `"${w.name}" is not a ledger name`);
    if (!Number.isSafeInteger(w.delta) || w.delta === 0) throw new LedgerError(400, "delta", "a ledger entry moves a whole, non-zero number of shards");
    if (cls === "faucet" && w.delta < 0) throw new LedgerError(400, "delta", `${w.name} only credits`);
    if (cls === "sink" && w.delta > 0) throw new LedgerError(400, "delta", `${w.name} only debits`);
    if (!w.asset || !w.key || !w.ref) throw new LedgerError(400, "entry", "an entry names its asset, its key and what it belongs to");
    return transaction(this.#db, () => {
      const existing = this.#entry(w.key);
      if (existing) return existing;
      const balance = this.balance(w.asset);
      let delta = w.delta;
      if (balance.balance + delta < 0) {
        if (w.name !== "board") throw new LedgerError(409, "short", `the balance is ${balance.balance}, ${-delta} is needed`);
        delta = -balance.balance;
        if (delta === 0) return { id: 0, asset: w.asset, delta: 0, class: cls, name: w.name, key: w.key, ref: w.ref, bell: 0, earned: 0, ts: 0 };
      }
      const now = this.#wall();
      // Every shard is earned until the wallet rail exists (C14: marked is 0 in M3).
      const earned = delta;
      const info = this.#db
        .prepare("INSERT INTO ledger_entries (asset, delta, class, name, key, ref, bell, earned, ts) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)")
        .run(w.asset, delta, cls, w.name, w.key, w.ref, bellAt(now), earned, Math.floor(now / 1000));
      this.#db
        .prepare("INSERT INTO ledger_balances (asset, earned, marked) VALUES (?, ?, 0) ON CONFLICT (asset) DO UPDATE SET earned = earned + excluded.earned")
        .run(w.asset, earned);
      return this.#db.prepare("SELECT * FROM ledger_entries WHERE id = ?").get(Number(info.lastInsertRowid)) as unknown as Entry;
    });
  }

  balance(asset: string): { balance: number; earned: number; marked: number } {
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
