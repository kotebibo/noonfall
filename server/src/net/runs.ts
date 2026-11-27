// Run records: what the server knows about each run, from `start` to the verifier's verdict.
// A record lives in memory while its run is pending and in a JSON file beside the run's
// `.nfl` log, so verdicts survive a restart and memory follows only the runs in flight.

import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

export type RunStatus = "pending" | "verified" | "rejected";

export interface RunRecord {
  id: string;
  room: string;
  /** Pending while the run is played and until the headless re-run has judged it. */
  status: RunStatus;
  rift: number;
  class: number;
  seed: string;
  players: { slot: number; name: string; kit: string }[];
  startedAt: string;
  /** Why the relay closed the log. */
  end?: "over" | "abandoned";
  /** Ticks in the log. Can exceed the result's ticks: the relay keeps closing ticks until the clients say the run is over. */
  rows?: number;
  inputHash?: string;
  /** What the headless re-run produced. */
  result?: { outcome: string; ticks: number; deaths: number; bossHp: number };
  stateHash?: string;
  /** Why the run was rejected. */
  reason?: string;
  /** The transaction that recorded a verified run on Solana, if one was sent. */
  tx?: string;
  /** How long the headless re-run took. */
  verifyMs?: number;
}

/** Run ids are 16 hex characters. Checked before an id is used as a file name. */
const RUN_ID = /^[0-9a-f]{16}$/;

/** What `GET /api/runs/:id` answers: the fields of contract C5 always present, then the rest of the record. */
export function runView(record: RunRecord) {
  const { status, result = null, inputHash = null, stateHash = null, reason = null, tx = null, ...rest } = record;
  return { status, result, inputHash, stateHash, reason, tx, ...rest };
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
    if (record.status === "pending") return { ...record, status: "rejected", reason: "the server restarted during this run" };
    return record;
  }
}
