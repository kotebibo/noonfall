// The durable chain recording queue of contract C5. The verifier hands every finished run to it;
// it calls `onRunVerified` or `onRunVoid` on the chain seam, retries with backoff when the chain
// is unreachable, and survives a server restart so a run written before the crash is not lost.
// Jobs live in the server database's chain_jobs table (T-060), the run store's database.
//
// Idempotency is the seam's: every chain call carries the runId as its descent id (C6
// `begin_descent(descent_id)`, `record_descent(record)`; `abandon_descent` is unconditional), so
// a replay converges on-chain. The queue only promises at-least-once delivery per run.
//
// Public shape through the run record (C5): the records view adds `chainStatus` ("writing" while
// the queue is retrying, "written" once every transaction has gone through), the attempt count
// and the last error. Callers read `writing` to show the "writing" state to a client.

import { existsSync, readFileSync, readdirSync, rmSync } from "node:fs";
import { join } from "node:path";
import type { Database } from "../db/db.ts";
import type { ChainSeam, VerifiedRun, VoidRun } from "./descent.ts";
import type { RunStore } from "./runs.ts";

export type ChainJob =
  | { kind: "verified"; run: VerifiedRun }
  | { kind: "void"; run: VoidRun };

interface Persisted {
  runId: string;
  kind: "verified" | "void";
  run: VerifiedRun | VoidRun;
  attempts: number;
  lastError?: string;
}

/** A timer the queue can wait on; the real one is setTimeout, tests stand in a fake clock. */
export interface QueueClock {
  setTimer(fn: () => void, ms: number): unknown;
  clearTimer(timer: unknown): void;
}

export const realQueueClock: QueueClock = {
  setTimer: (fn, ms) => setTimeout(fn, ms),
  clearTimer: (t) => clearTimeout(t as NodeJS.Timeout),
};

/** Exponential backoff with a 1 s floor and a 10 min cap, so a long outage does not spin. */
export function backoffMs(attempts: number): number {
  const base = Math.min(600_000, 1000 * 2 ** Math.min(attempts, 10));
  return base;
}

export interface ChainQueueOptions {
  /** Where the slice kept one `.chain.json` per job; any left there are moved into the database once. */
  dir?: string;
  seam: ChainSeam;
  store: RunStore;
  clock?: QueueClock;
  /** Called when a job finally gives up, so a test can observe failure without waiting indefinitely. */
  onFail?: (job: Persisted) => void;
}

export class ChainQueue {
  #dir?: string;
  #db: Database;
  #seam: ChainSeam;
  #store: RunStore;
  #clock: QueueClock;
  #onFail?: (job: Persisted) => void;
  #jobs = new Map<string, Persisted>();
  #timers = new Map<string, unknown>();
  #running = new Set<string>();
  #inFlight = new Set<Promise<void>>();
  #stopped = false;

  constructor(options: ChainQueueOptions) {
    this.#dir = options.dir;
    this.#seam = options.seam;
    this.#store = options.store;
    this.#clock = options.clock ?? realQueueClock;
    this.#onFail = options.onFail;
    this.#db = options.store.db;
  }

  /**
   * Reads every persisted job from the queue directory and schedules each one for a retry; then
   * reconciles with the run store so terminal records whose outbox never made it into a `.chain.json`
   * (crash between the verdict write and `queue.submit`) are re-submitted now. Ignores historical
   * v1 records (practice undefined) and anything already written.
   */
  resume(): void {
    this.#importLegacy();
    const rows = this.#db.prepare("SELECT run_id, kind, run, attempts, last_error FROM chain_jobs ORDER BY updated_at, run_id").all() as {
      run_id: string;
      kind: "verified" | "void";
      run: string;
      attempts: number;
      last_error: string | null;
    }[];
    for (const row of rows) {
      try {
        const job: Persisted = { runId: row.run_id, kind: row.kind, run: JSON.parse(row.run), attempts: row.attempts, ...(row.last_error ? { lastError: row.last_error } : {}) };
        // A crash after recording the receipt can leave the already delivered job behind.
        if (this.#store.get(job.runId)?.chainStatus === "written") {
          this.#delete(job.runId);
          continue;
        }
        this.#jobs.set(job.runId, job);
        this.#schedule(job.runId, 0);
      } catch (err) {
        console.error(`chainQueue: cannot read the job of ${row.run_id}:`, err);
      }
    }
    for (const outbox of this.#store.pendingChainOutbox()) {
      if (this.#jobs.has(outbox.run.runId)) continue;
      this.submit(outbox);
    }
  }

  /** Enqueues (or replaces) a job for `runId`. The run record is marked `writing` straight away. */
  submit(job: ChainJob): void {
    if (this.#stopped) return;
    const runId = job.run.runId;
    const existing = this.#jobs.get(runId);
    const persisted: Persisted = { runId, kind: job.kind, run: job.run, attempts: existing?.attempts ?? 0 };
    this.#jobs.set(runId, persisted);
    this.#persist(persisted);
    this.#store.update(runId, { chainStatus: "writing", chainAttempts: persisted.attempts });
    this.#schedule(runId, 0);
  }

  /** Resolves once every attempt already under way has finished (after `stop()`, before the database closes). */
  async drain(): Promise<void> {
    while (this.#inFlight.size > 0) await Promise.allSettled([...this.#inFlight]);
  }

  /** Queue size, for tests and health checks. */
  get size(): number {
    return this.#jobs.size;
  }

  /** True once `stop()` has been called. New work is refused and retries are not scheduled. */
  get stopped(): boolean {
    return this.#stopped;
  }

  /**
   * Cancels every scheduled timer so the process can exit. Any job already inside `#run` finishes
   * its current attempt (so an in-flight chain call is not torn down mid-write), but on return it
   * will not reschedule a retry and `submit` refuses new work. The persisted jobs stay, so the
   * next process resumes them cleanly.
   */
  stop(): void {
    this.#stopped = true;
    for (const timer of this.#timers.values()) this.#clock.clearTimer(timer);
    this.#timers.clear();
  }

  /** Jobs the slice left as files in `dir`: into the table, then off the disk. */
  #importLegacy(): void {
    if (!this.#dir || !existsSync(this.#dir)) return;
    for (const name of readdirSync(this.#dir)) {
      if (!name.endsWith(".chain.json")) continue;
      try {
        this.#persist(JSON.parse(readFileSync(join(this.#dir, name), "utf8")) as Persisted);
        rmSync(join(this.#dir, name), { force: true });
      } catch (err) {
        console.error(`chainQueue: cannot import ${name}:`, err);
      }
    }
  }

  #persist(job: Persisted): void {
    this.#db
      .prepare(
        `INSERT INTO chain_jobs (run_id, kind, run, attempts, last_error, updated_at) VALUES (?, ?, ?, ?, ?, ?)
         ON CONFLICT (run_id) DO UPDATE SET kind = excluded.kind, run = excluded.run, attempts = excluded.attempts,
           last_error = excluded.last_error, updated_at = excluded.updated_at`,
      )
      .run(job.runId, job.kind, JSON.stringify(job.run), job.attempts, job.lastError ?? null, new Date().toISOString());
  }

  #delete(runId: string): void {
    this.#db.prepare("DELETE FROM chain_jobs WHERE run_id = ?").run(runId);
  }

  /** The jobs waiting in the database, for tests and the health view. */
  persisted(): string[] {
    return (this.#db.prepare("SELECT run_id FROM chain_jobs ORDER BY run_id").all() as { run_id: string }[]).map((r) => r.run_id);
  }

  #remove(runId: string): void {
    this.#delete(runId);
    this.#jobs.delete(runId);
    const timer = this.#timers.get(runId);
    if (timer !== undefined) {
      this.#clock.clearTimer(timer);
      this.#timers.delete(runId);
    }
  }

  #schedule(runId: string, ms: number): void {
    if (this.#stopped) return;
    const existing = this.#timers.get(runId);
    if (existing !== undefined) this.#clock.clearTimer(existing);
    const timer = this.#clock.setTimer(() => {
      this.#timers.delete(runId);
      const attempt = this.#run(runId);
      this.#inFlight.add(attempt);
      void attempt.finally(() => this.#inFlight.delete(attempt));
    }, ms);
    this.#timers.set(runId, timer);
  }

  async #run(runId: string): Promise<void> {
    if (this.#running.has(runId)) return;
    const job = this.#jobs.get(runId);
    if (!job) return;
    this.#running.add(runId);
    try {
      const records = job.kind === "verified" ? await this.#seam.onRunVerified(job.run as VerifiedRun, (job.run as VerifiedRun).actions ?? {}) : await this.#seam.onRunVoid(job.run as VoidRun);
      // The outbox is cleared in the same atomic write that marks the record `written`.
      this.#store.update(runId, { records: records ?? [], tx: records?.[0], chainStatus: "written", chainAttempts: job.attempts + 1, chainError: undefined, outbox: undefined });
      this.#remove(runId);
    } catch (err) {
      if (this.#stopped) {
        // A retry after `stop()` would race the next process which will resume the persisted file.
        this.#running.delete(runId);
        return;
      }
      job.attempts += 1;
      job.lastError = (err as Error).message;
      this.#persist(job);
      this.#store.update(runId, { chainAttempts: job.attempts, chainError: job.lastError });
      // Never give up for an at-least-once promise; the runbook cancels the job if needed.
      this.#onFail?.(job);
      this.#schedule(runId, backoffMs(job.attempts));
    } finally {
      this.#running.delete(runId);
    }
  }
}
