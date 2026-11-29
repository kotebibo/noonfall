// The item registry (contract C16, its off-chain half; net, T-093): one row per item asset, keyed
// by its address (owed ones included), and per good piece, keyed `g:<n>`. Wear changes only
// through a verified result (C11 `wear`), a repair (C15) or a rewind the simulation reports, and
// every change is a history row, so the wear in any sheet traces to runs and repairs.

import type { Database } from "../db/db.ts";

/** `seized` (C16 M4): a floor lord's trophy taken by the Guild at the gate from a writless kill; never minted. */
export type AssetState = "owed" | "free" | "carried" | "listed" | "guild" | "burnt" | "seized";
/** A good piece's states (C16), plus `assay` for one in the Assay House's stock. */
export type GoodState = "pack" | "vault" | "guild" | "lost" | "assay" | "worn";

export interface RegistryRow {
  key: string;
  asset: boolean;
  kind: string;
  id: string;
  pattern: string | null;
  tier: number;
  number: number;
  wear: number;
  durability: number;
  repairs: number;
  state: string;
  character: string | null;
  wallet: string | null;
  heirloom: boolean;
  appraised: boolean;
  extra: Record<string, unknown>;
  origin: Record<string, unknown>;
  signatures: string[];
}

interface Raw {
  key: string;
  asset: number;
  kind: string;
  id: string;
  pattern: string | null;
  tier: number;
  number: number;
  wear: number;
  durability: number;
  repairs: number;
  state: string;
  character: string | null;
  wallet: string | null;
  heirloom: number;
  appraised: number;
  extra: string;
  origin: string;
  signatures: string;
}

function fromRaw(r: Raw): RegistryRow {
  return {
    ...r,
    asset: r.asset === 1,
    heirloom: r.heirloom === 1,
    appraised: r.appraised === 1,
    extra: JSON.parse(r.extra),
    origin: JSON.parse(r.origin),
    signatures: JSON.parse(r.signatures),
  };
}

export type NewRow = Omit<RegistryRow, "key" | "signatures" | "heirloom" | "appraised" | "repairs"> & { key?: string; repairs?: number; signatures?: string[] };

export class Registry {
  #db: Database;
  #wall: () => number;

  constructor(db: Database, wall: () => number) {
    this.#db = db;
    this.#wall = wall;
  }

  saveCarried(runId: string, character: string, assets: string[]): void {
    this.#db.prepare("INSERT OR REPLACE INTO chain_carried_locks (run_id, character, assets) VALUES (?, ?, ?)")
      .run(runId, character, JSON.stringify(assets));
  }

  carried(runId: string, character: string): string[] | undefined {
    const row = this.#db.prepare("SELECT assets FROM chain_carried_locks WHERE run_id = ? AND character = ?")
      .get(runId, character) as { assets: string } | undefined;
    return row ? JSON.parse(row.assets) as string[] : undefined;
  }

  #now(): number {
    return Math.floor(this.#wall() / 1000);
  }

  get(key: string): RegistryRow | undefined {
    const raw = this.#db.prepare("SELECT * FROM registry WHERE key = ?").get(key) as unknown as Raw | undefined;
    return raw ? fromRaw(raw) : undefined;
  }

  /** A new good piece's key, g:<n>. */
  nextGoodKey(): string {
    const info = this.#db.prepare("INSERT INTO goods_seq (made) VALUES (?)").run(this.#now());
    return `g:${Number(info.lastInsertRowid)}`;
  }

  /** Writes a new row (a good piece gets the next g:<n>); an existing key is left as it is. Returns the row. */
  add(row: NewRow, why: string, ref = ""): RegistryRow {
    const key = row.key ?? this.nextGoodKey();
    const existing = this.get(key);
    if (existing) return existing;
    this.#db
      .prepare(
        `INSERT INTO registry (key, asset, kind, id, pattern, tier, number, wear, durability, repairs, state, character, wallet, heirloom, appraised, extra, origin, signatures, updated)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 0, ?, ?, ?, ?)`,
      )
      .run(
        key,
        row.asset ? 1 : 0,
        row.kind,
        row.id,
        row.pattern ?? null,
        row.tier,
        row.number,
        row.wear,
        row.durability,
        row.repairs ?? 0,
        row.state,
        row.character ?? null,
        row.wallet ?? null,
        JSON.stringify(row.extra ?? {}),
        JSON.stringify(row.origin ?? {}),
        JSON.stringify(row.signatures ?? []),
        this.#now(),
      );
    this.#history(key, why, row.wear, row.repairs ?? 0, row.state, ref);
    return this.get(key)!;
  }

  /** Changes fields of a row and records the change. */
  update(key: string, change: Partial<Pick<RegistryRow, "wear" | "repairs" | "state" | "character" | "wallet" | "heirloom" | "appraised" | "durability">>, why: string, ref = "", signature?: string): RegistryRow {
    const row = this.get(key);
    if (!row) throw new Error(`no registry row ${key}`);
    const next = { ...row, ...change };
    const signatures = signature && !row.signatures.includes(signature) ? [...row.signatures, signature] : row.signatures;
    this.#db
      .prepare("UPDATE registry SET wear = ?, repairs = ?, state = ?, character = ?, wallet = ?, heirloom = ?, appraised = ?, durability = ?, signatures = ?, updated = ? WHERE key = ?")
      .run(next.wear, next.repairs, next.state, next.character, next.wallet, next.heirloom ? 1 : 0, next.appraised ? 1 : 0, next.durability, JSON.stringify(signatures), this.#now(), key);
    this.#history(key, why, next.wear, next.repairs, next.state, ref);
    return this.get(key)!;
  }

  /** Merges fields into a row's `extra` (P7's railBought). */
  markExtra(key: string, patch: Record<string, unknown>): RegistryRow {
    const row = this.get(key);
    if (!row) throw new Error(`no registry row ${key}`);
    this.#db.prepare("UPDATE registry SET extra = ?, updated = ? WHERE key = ?").run(JSON.stringify({ ...row.extra, ...patch }), this.#now(), key);
    return this.get(key)!;
  }

  /** A new find's provisional key replaced by its asset address once the chain names it (ItemMinted, ItemOwed). */
  rekey(from: string, to: string): void {
    if (this.get(to)) return;
    this.#db.prepare("UPDATE registry SET key = ? WHERE key = ?").run(to, from);
    this.#db.prepare("UPDATE registry_history SET key = ? WHERE key = ?").run(to, from);
  }

  /** Adds fields to a row's origin (the record that found it: descent and place, C10). */
  setOrigin(key: string, fields: Record<string, unknown>): void {
    const row = this.get(key);
    if (!row) return;
    this.#db.prepare("UPDATE registry SET origin = ? WHERE key = ?").run(JSON.stringify({ ...row.origin, ...fields }), key);
  }

  #history(key: string, change: string, wear: number, repairs: number, state: string, ref: string): void {
    this.#db.prepare("INSERT INTO registry_history (key, change, wear, repairs, state, ref, ts) VALUES (?, ?, ?, ?, ?, ?, ?)").run(key, change, wear, repairs, state, ref, this.#now());
  }

  history(key: string): { change: string; wear: number; repairs: number; state: string; ref: string; ts: number }[] {
    return this.#db.prepare("SELECT change, wear, repairs, state, ref, ts FROM registry_history WHERE key = ? ORDER BY id").all(key) as { change: string; wear: number; repairs: number; state: string; ref: string; ts: number }[];
  }

  /** Rows a wallet or character holds in a state. */
  where(field: "character" | "wallet", value: string, states?: string[]): RegistryRow[] {
    const rows = (this.#db.prepare(`SELECT * FROM registry WHERE ${field} = ? ORDER BY key`).all(value) as unknown as Raw[]).map(fromRaw);
    return states ? rows.filter((r) => states.includes(r.state)) : rows;
  }
}

/** The C16 field view of a row (C5 `registryRow`, read by the chain's item view, T-100). */
export function rowView(row: RegistryRow) {
  return {
    key: row.key,
    kind: row.kind,
    id: row.id,
    pattern: row.pattern,
    tier: row.tier,
    number: row.number,
    wear: row.wear,
    durability: row.durability,
    repairs: row.repairs,
    fade: row.durability > 0 ? Math.floor((row.wear * 100) / row.durability) : 100,
    state: row.state,
    character: row.character,
    wallet: row.wallet,
    heirloom: row.heirloom,
    appraised: row.appraised,
    ...row.extra,
    origin: row.origin,
    signatures: row.signatures,
  };
}
