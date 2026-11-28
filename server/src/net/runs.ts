// Run records: what the server knows about each run, from `start` to the verifier's verdict.
// A record lives in memory while its run is pending and in a JSON file beside the run's
// `.nfl` log, so verdicts survive a restart and memory follows only the runs in flight.

import { existsSync, mkdirSync, readFileSync, readdirSync, renameSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { randomBytes } from "node:crypto";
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
  /** The warden claims the relay stamped (C13): the slot that claimed first, the tick it saw (logged only) and the stamp's tick. */
  wardenClaims?: { slot: number; rift: number; opening: number; seen: number; stamped: number }[];
  /** True for a practice run: not locked on chain, not recorded on chain. */
  practice: boolean;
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
    writeAtomic(join(this.dir, `${record.id}.json`), JSON.stringify(record));
    if (record.status === "pending") this.#pending.set(record.id, record);
    else this.#pending.delete(record.id);
  }

  update(id: string, patch: Partial<RunRecord>): RunRecord {
    const current = this.get(id);
    if (!current) throw new Error(`unknown run ${id}`);
    // `undefined` values in the patch delete the field (used to clear `outbox` once written).
    const record = { ...current, ...patch } as RunRecord;
    for (const key of Object.keys(patch) as (keyof RunRecord)[]) {
      if (patch[key] === undefined) delete (record as Record<string, unknown>)[key as string];
    }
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
        console.error(`runs: cannot recover ${name}:`, err);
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
    if (!existsSync(this.dir)) return [];
    const out: { kind: "verified" | "void"; run: VerifiedRun | VoidRun }[] = [];
    for (const name of readdirSync(this.dir)) {
      if (!name.endsWith(".json") || name.endsWith(".chain.json") || name.endsWith(".sheets.json")) continue;
      const id = name.slice(0, -5);
      if (!RUN_ID.test(id)) continue;
      try {
        const record = JSON.parse(readFileSync(join(this.dir, name), "utf8")) as RunRecord;
        if (record.practice === undefined) continue; // historical v1, no outbox discipline
        if (record.practice) continue;
        if (record.status === "pending") continue;
        if (record.chainStatus === "written") continue;
        if (!record.outbox) continue;
        out.push(record.outbox);
      } catch (err) {
        console.error(`runs: cannot read ${name}:`, err);
      }
    }
    return out;
  }
}

/** Write `data` to `path` via a temp file in the same directory and an atomic rename. */
function writeAtomic(path: string, data: string): void {
  const tmp = `${path}.${randomBytes(6).toString("hex")}.tmp`;
  writeFileSync(tmp, data);
  renameSync(tmp, path);
}
