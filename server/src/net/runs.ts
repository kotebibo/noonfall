// Run records: what the server knows about each run, from `start` to the verifier's verdict.
// A record lives in memory while its run is pending and in a JSON file beside the run's
// `.nfl` log, so verdicts survive a restart and memory follows only the runs in flight.

import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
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
  /** True for a practice run: not locked on chain, not recorded on chain. */
  practice: boolean;
  seed: string;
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
}

/** Run ids are 16 hex characters. Checked before an id is used as a file name. */
const RUN_ID = /^[0-9a-f]{16}$/;

/** What `GET /api/runs/:id` answers: the fields of contract C5 always present, then the rest of the record. */
export function runView(record: RunRecord) {
  const { status, result = null, inputHash = null, stateHash = null, reason = null, tx = null, sheets = [], records = [], chainStatus = null, chainAttempts = 0, chainError = null, ...rest } = record;
  return { status, result, inputHash, stateHash, reason, tx, sheets, records, chainStatus, chainAttempts, chainError, ...rest };
}

export class RunStore {
  dir: string;
  #pending = new Map<string, RunRecord>();

  constructor(dir: string) {
    this.dir = dir;
    mkdirSync(dir, { recursive: true });
  }

  /** Where the relay writes a run's merged input log. */
  nflPath(id: string): string {
    return join(this.dir, `${id}.nfl`);
  }

  /** Where the relay writes a run's sheets file, beside its `.nfl` (contract C3). */
  sheetsPath(id: string): string {
    return join(this.dir, `${id}.sheets.json`);
  }

  save(record: RunRecord): void {
    writeFileSync(join(this.dir, `${record.id}.json`), JSON.stringify(record));
    if (record.status === "pending") this.#pending.set(record.id, record);
    else this.#pending.delete(record.id);
  }

  update(id: string, patch: Partial<RunRecord>): RunRecord {
    const current = this.get(id);
    if (!current) throw new Error(`unknown run ${id}`);
    const record = { ...current, ...patch };
    this.save(record);
    return record;
  }

  get(id: string): RunRecord | undefined {
    if (!RUN_ID.test(id)) return undefined;
    const pending = this.#pending.get(id);
    if (pending) return pending;
    const path = join(this.dir, `${id}.json`);
    if (!existsSync(path)) return undefined;
    const record = JSON.parse(readFileSync(path, "utf8")) as RunRecord;
    // Pending on disk but not in memory: the process that was relaying it is gone.
    if (record.status === "pending") return { ...record, status: "void", reason: "the server restarted during this run" };
    return record;
  }

  /**
   * Finds every record on disk that was still `pending` from a previous process, marks it void
   * with the restart reason, and returns the new records. The caller hands each to the chain
   * queue so the characters are unlocked with `abandon_descent` (contract C5, T-040).
   */
  recoverPending(): RunRecord[] {
    if (!existsSync(this.dir)) return [];
    const recovered: RunRecord[] = [];
    for (const name of readdirSync(this.dir)) {
      if (!name.endsWith(".json") || name.endsWith(".chain.json") || name.endsWith(".sheets.json")) continue;
      const id = name.slice(0, -5);
      if (!RUN_ID.test(id) || this.#pending.has(id)) continue;
      try {
        const record = JSON.parse(readFileSync(join(this.dir, name), "utf8")) as RunRecord;
        if (record.status !== "pending") continue;
        const voided: RunRecord = { ...record, status: "void", reason: "the server restarted during this run" };
        this.save(voided);
        recovered.push(voided);
      } catch (err) {
        console.error(`runs: cannot recover ${name}:`, err);
      }
    }
    return recovered;
  }
}
