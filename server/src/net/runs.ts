// Run records: what the server knows about each run, from `start` to the verifier's verdict.
// A record lives in memory while its run is pending and in the server database (T-060), with
// the run's `.nfl` log and sheets beside it as files, so verdicts survive a restart and memory
// follows only the runs in flight.

import { existsSync, mkdirSync, readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { openDatabase, transaction, type Database } from "../db/db.ts";
import type { VerifiedRun, VoidRun } from "./descent.ts";
import type { Sheet } from "./sheets.ts";

export type RunStatus = "pending" | "verified" | "rejected" | "void";

export interface RunPlayer {
  slot: number;
  name: string;
  /** The C10 asset address of the character in this slot; "" for a practice slot. */
  character: string;
  /** The wallet on behalf of which this slot was taken; "" for a practice slot. */
  wallet: string;
}

export interface RunRecord {
  id: string;
  room: string;
  /** Pending while the run is played and until the headless re-run has judged it. */
  status: RunStatus;
  rift: number;
  /** The Bell of a Bell descent (C5 as amended for M2); absent for a rift run. */
  bell?: number;
  /** The Bell tick at which the relay sent `start`. */
  bellOffset?: number;
  /** The entry floor of a Bell descent. */
  floor?: number;
  /** The mask of rifts that could not open this Bell, as the relay sent it (C12). */
  riftCooldown?: number;
  /** The party seed of a Bell descent, 64 hex (the run's `seed` is its floor's seed). */
  partySeed?: string;
  /** True when every TICK frame carried its salt (C3 flag bit 2). */
  salted?: boolean;
  /** A Bell party that started Tethered (C1 M3); absent before M3, when every party was. */
  tether?: boolean;
  /** The warden claims the relay stamped (C13): the slot that claimed first, the tick it saw (logged only) and the stamp's tick. */
  wardenClaims?: { slot: number; rift: number; opening: number; seen: number; stamped: number }[];
  /** The lords stamped awake on the first tick, with the party's writ byte for each (C13 M4). */
  lords?: { lord: string; number: number; writ: boolean }[];
  /** The chief claims the relay stamped (C4 M4). */
  chiefClaims?: { slot: number; floor: number; seen: number; stamped: number }[];
  /** True for a practice run: not locked on chain, not recorded on chain. */
  practice: boolean;
  ladder?: boolean;
  /** The pool the party staked in (CR-004), for the pool's anti-bot checks (T-064). */
  poolId?: string;
  /** True when a flag holds this clear for review: it is recorded but does not rank (T-064). */
  held?: boolean;
  seed: string;
  /** SHA-256(seed) in hex, persisted before `start`; absent on practice records (T-013). */
  seedCommit?: string;
  /** Ticks closed while at least one slot was connected (T-013). Set at the natural end or on T-040's padding entry. */
  liveTicks?: number;
  /** Monotonic ms from `start` to the close of the last live tick (T-013). */
  elapsedMs?: number;
  players: RunPlayer[];
  /** The C9 sheets, in slot order, so anyone can re-run the log. */
  sheets: Sheet[];
  startedAt: string;
  /** Why the relay closed the log. */
  end?: "over" | "abandoned";
  /** Ticks in the log. Can exceed the result's ticks: the relay keeps closing ticks until the clients say the run is over. */
  rows?: number;
  inputHash?: string;
  /** What the headless re-run produced. */
  result?: {
    outcome: string;
    ticks: number;
    deaths: number;
    bossHp: number;
    /** The tick the warden fell, 0 if it did not (contract C1). */
    clearTick?: number;
    /** Per-delver descent results (contract C11). */
    delvers?: unknown[];
    /** Per-item spoils results (contract C11). */
    items?: unknown[];
    /** The Bell keys of the result (C1 as amended for M2): 0 and empty for a rift run. */
    bell?: number;
    floor?: number;
    opening?: unknown;
    rifts?: unknown[];
    idle?: boolean;
    ignoredStamps?: number;
  };
  stateHash?: string;
  /** Why the run was rejected or marked void. */
  reason?: string;
  /** The first transaction that recorded this run on Solana, if one was sent. Kept for compatibility. */
  tx?: string;
  /** The signatures of the `record_descent` or `abandon_descent` transactions sent for this run. */
  records?: string[];
  /** How long the headless re-run took. */
  verifyMs?: number;
  /** The chain recording queue's view (contract C5): "writing" until every transaction has gone through. */
  chainStatus?: "writing" | "written";
  /** How many attempts the queue has made. Reset on success. */
  chainAttempts?: number;
  /** The most recent chain error, while the queue is still retrying. */
  chainError?: string;
  /**
   * The chain-recording job that must still be delivered at least once for this record (T-040).
   * Written atomically with the terminal verdict so a crash between the verdict and the queue's
   * own job file cannot leave the record settled with no outstanding chain work. Cleared on
   * `chainStatus: "written"`. Historical v1 records (with `practice === undefined`) never carry
   * an outbox and are ignored by the recovery pass.
   */
  outbox?: { kind: "verified" | "void"; run: VerifiedRun | VoidRun };
}

/** Run ids are 16 hex characters. Checked before an id is used as a file name. */
const RUN_ID = /^[0-9a-f]{16}$/;

/** What `GET /api/runs/:id` answers: the fields of contract C5 always present, then the rest of the record. */
export function runView(record: RunRecord) {
  // The outbox is internal recovery state; API clients never see it.
  const { status, result = null, inputHash = null, stateHash = null, reason = null, tx = null, sheets = [], records = [], chainStatus = null, chainAttempts = 0, chainError = null, outbox: _outbox, ...rest } = record;
  const bell = { bell: record.bell ?? 0, bellOffset: record.bellOffset ?? 0, floor: record.floor ?? 0, salted: record.salted ?? false };
  return { status, result, inputHash, stateHash, reason, tx, sheets, records, chainStatus, chainAttempts, chainError, ...rest, ...bell };
}

export class RunStore {
  dir: string;
  /** The server database (T-060). A store made with only a directory opens its own beside the logs. */
  readonly db: Database;
  #pending = new Map<string, RunRecord>();

  constructor(dir: string, db?: Database) {
    this.dir = dir;
    mkdirSync(dir, { recursive: true });
    this.db = db ?? openDatabase(join(dir, "runs.db"));
    this.#importLegacy();
  }

  /** Where the relay writes a run's merged input log. */
  nflPath(id: string): string {
    return join(this.dir, `${id}.nfl`);
  }

  /** Where the relay writes a run's sheets file, beside its `.nfl` (contract C3). */
  sheetsPath(id: string): string {
    return join(this.dir, `${id}.sheets.json`);
  }

  /** Writes the record and the characters it carries in one transaction. */
  save(record: RunRecord): void {
    transaction(this.db, () => this.#write(record));
    if (record.status === "pending") this.#pending.set(record.id, record);
    else this.#pending.delete(record.id);
  }

  #write(record: RunRecord): void {
    this.db
      .prepare(
        `INSERT INTO runs (id, status, practice, bell, started_at, updated_at, record) VALUES (?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT (id) DO UPDATE SET status = excluded.status, practice = excluded.practice, bell = excluded.bell,
           updated_at = excluded.updated_at, record = excluded.record`,
      )
      .run(record.id, record.status, record.practice === undefined ? null : record.practice ? 1 : 0, record.bell ?? 0, record.startedAt, new Date().toISOString(), JSON.stringify(record));
    this.db.prepare("DELETE FROM run_characters WHERE run_id = ?").run(record.id);
    const insert = this.db.prepare("INSERT INTO run_characters (run_id, slot, character, wallet) VALUES (?, ?, ?, ?)");
    for (const p of record.players ?? []) if (p.character) insert.run(record.id, p.slot, p.character, p.wallet ?? "");
  }

  update(id: string, patch: Partial<RunRecord>): RunRecord {
    const current = this.get(id);
    if (!current) throw new Error(`unknown run ${id}`);
    // `undefined` values in the patch delete the field (used to clear `outbox` once written).
    const record = { ...current, ...patch } as RunRecord;
    for (const key of Object.keys(patch) as (keyof RunRecord)[]) {
      if (patch[key] === undefined) delete (record as unknown as Record<string, unknown>)[key as string];
    }
    this.save(record);
    return record;
  }

  #read(id: string): RunRecord | undefined {
    const row = this.db.prepare("SELECT record FROM runs WHERE id = ?").get(id) as { record: string } | undefined;
    return row ? (JSON.parse(row.record) as RunRecord) : undefined;
  }

  get(id: string): RunRecord | undefined {
    if (!RUN_ID.test(id)) return undefined;
    const pending = this.#pending.get(id);
    if (pending) return pending;
    const record = this.#read(id);
    if (!record) return undefined;
    // Pending in the database but not in memory: the process that was relaying it is gone.
    if (record.status === "pending") return { ...record, status: "void", reason: "the server restarted during this run" };
    return record;
  }

  /** Takes a pending record from a previous process back as this one's: its verification resumes (T-061). */
  adopt(id: string): void {
    const record = this.#read(id);
    if (record?.status === "pending") this.#pending.set(id, record);
  }

  /** The ids of every run a character took part in, oldest first (T-061, T-063). */
  runsOf(character: string): string[] {
    const rows = this.db
      .prepare("SELECT r.id FROM run_characters c JOIN runs r ON r.id = c.run_id WHERE c.character = ? ORDER BY r.started_at, r.id")
      .all(character) as { id: string }[];
    return rows.map((r) => r.id);
  }

  /** Verified ladder clears, derived from durable verdicts so retries cannot count twice. */
  ladderClears(): RunRecord[] {
    const rows = this.db.prepare("SELECT record FROM runs WHERE status = 'verified' ORDER BY started_at, id").all() as { record: string }[];
    return rows.map((row) => JSON.parse(row.record) as RunRecord).filter((r) => r.ladder === true && !r.practice && !r.poolId && !r.held && (r.result?.clearTick ?? 0) > 0);
  }

  /** Verified ladder clears credited to a character, for the future C26 gate. */
  ladderClearCount(character: string): number {
    return this.ladderClears().filter((r) => r.players.some((p) => p.character === character)).length;
  }

  /**
   * Finds every record that was still `pending` from a previous process, marks it void with the
   * restart reason, and returns the new records. The caller hands each to the chain queue so the
   * characters are unlocked with `abandon_descent` (contract C5, T-040).
   */
  recoverPending(keep: Set<string> = new Set()): RunRecord[] {
    const recovered: RunRecord[] = [];
    const rows = this.db.prepare("SELECT id, record FROM runs WHERE status = 'pending' ORDER BY started_at, id").all() as { id: string; record: string }[];
    for (const row of rows) {
      // A run in `keep` was closed and only waits for its re-run (T-061): it stays pending.
      if (this.#pending.has(row.id) || keep.has(row.id)) continue;
      try {
        const record = JSON.parse(row.record) as RunRecord;
        const reason = "the server restarted during this run";
        const voided: RunRecord = { ...record, status: "void", reason };
        // A real-descent record (practice explicitly false) carries an outbox so the chain queue
        // sees an outstanding abandon_descent on the next resume, even if the caller crashes
        // before it can submit itself. Historical v1 records (practice undefined) are left alone.
        if (record.practice === false) {
          voided.outbox = {
            kind: "void",
            run: {
              runId: record.id,
              room: record.room,
              practice: false,
              rift: record.rift,
              ...(record.bell ? { bell: record.bell, floor: record.floor } : {}),
              players: record.players.map((p) => ({ slot: p.slot, character: p.character, wallet: p.wallet })),
              reason,
            },
          };
        }
        this.save(voided);
        recovered.push(voided);
      } catch (err) {
        console.error(`runs: cannot recover ${row.id}:`, err);
      }
    }
    return recovered;
  }

  /**
   * Terminal records whose outbox is still set: a verified / rejected / void run whose chain job
   * never made it through to `written`. On startup the chain queue re-submits every one of these
   * so a crash between the terminal verdict and `queue.submit` cannot silently lose settlement.
   * Historical v1 records (where `practice` is undefined) are excluded.
   */
  pendingChainOutbox(): { kind: "verified" | "void"; run: VerifiedRun | VoidRun }[] {
    const rows = this.db.prepare("SELECT record FROM runs WHERE status != 'pending' AND practice = 0 ORDER BY started_at, id").all() as { record: string }[];
    const out: { kind: "verified" | "void"; run: VerifiedRun | VoidRun }[] = [];
    for (const row of rows) {
      const record = JSON.parse(row.record) as RunRecord;
      if (record.chainStatus === "written" || !record.outbox) continue;
      out.push(record.outbox);
    }
    return out;
  }

  /**
   * The slice kept one JSON file per run in this directory. On the first start on the database
   * they are read in (and left where they are), so no verdict from before T-060 is lost.
   */
  #importLegacy(): void {
    const { n } = this.db.prepare("SELECT COUNT(*) AS n FROM runs").get() as { n: number };
    if (n > 0 || !existsSync(this.dir)) return;
    const legacy = readdirSync(this.dir).filter((name) => name.endsWith(".json") && !name.endsWith(".chain.json") && !name.endsWith(".sheets.json") && RUN_ID.test(name.slice(0, -5)));
    if (legacy.length === 0) return;
    transaction(this.db, () => {
      for (const name of legacy) {
        try {
          this.#write(JSON.parse(readFileSync(join(this.dir, name), "utf8")) as RunRecord);
        } catch (err) {
          console.error(`runs: cannot import ${name}:`, err);
        }
      }
    });
  }
}
