// The durable chain recording queue of contract C5. The verifier hands every finished run to it;
// it calls `onRunVerified` or `onRunVoid` on the chain seam, retries with backoff when the chain
// is unreachable, and survives a server restart so a run written before the crash is not lost.
//
// Idempotency is the seam's: every chain call carries the runId as its descent id (C6
// `begin_descent(descent_id)`, `record_descent(record)`; `abandon_descent` is unconditional), so
// a replay converges on-chain. The queue only promises at-least-once delivery per run.
//
// Public shape through the run record (C5): the records view adds `chainStatus` ("writing" while
// the queue is retrying, "written" once every transaction has gone through), the attempt count
// and the last error. Callers read `writing` to show the "writing" state to a client.

import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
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
  dir: string;
  seam: ChainSeam;
  store: RunStore;
  clock?: QueueClock;
  /** Called when a job finally gives up, so a test can observe failure without waiting indefinitely. */
  onFail?: (job: Persisted) => void;
}

export class ChainQueue {
  #dir: string;
  #seam: ChainSeam;
  #store: RunStore;
  #clock: QueueClock;
  #onFail?: (job: Persisted) => void;
  #jobs = new Map<string, Persisted>();
  #timers = new Map<string, unknown>();
  #running = new Set<string>();

  constructor(options: ChainQueueOptions) {
    this.#dir = options.dir;
    this.#seam = options.seam;
    this.#store = options.store;
    this.#clock = options.clock ?? realQueueClock;
    this.#onFail = options.onFail;
    mkdirSync(this.#dir, { recursive: true });
  }

  /** Reads every persisted job from the queue directory and schedules each one for a retry. */
  resume(): void {
    for (const name of readdirSync(this.#dir)) {
      if (!name.endsWith(".chain.json")) continue;
      try {
        const job = JSON.parse(readFileSync(join(this.#dir, name), "utf8")) as Persisted;
        this.#jobs.set(job.runId, job);
        this.#schedule(job.runId, 0);
      } catch (err) {
        console.error(`chainQueue: cannot read ${name}:`, err);
      }
    }
  }

  /** Enqueues (or replaces) a job for `runId`. The run record is marked `writing` straight away. */
  submit(job: ChainJob): void {
    const runId = job.run.runId;
    const existing = this.#jobs.get(runId);
    const persisted: Persisted = { runId, kind: job.kind, run: job.run, attempts: existing?.attempts ?? 0 };
    this.#jobs.set(runId, persisted);
    this.#persist(persisted);
    this.#store.update(runId, { chainStatus: "writing", chainAttempts: persisted.attempts });
    this.#schedule(runId, 0);
  }

  /** Queue size, for tests and health checks. */
  get size(): number {
    return this.#jobs.size;
  }

  /** Drops every scheduled timer so the process can exit; the persisted files stay. */
  stop(): void {
    for (const timer of this.#timers.values()) this.#clock.clearTimer(timer);
    this.#timers.clear();
  }

  #persist(job: Persisted): void {
    writeFileSync(join(this.#dir, `${job.runId}.chain.json`), JSON.stringify(job));
  }

  #remove(runId: string): void {
    const path = join(this.#dir, `${runId}.chain.json`);
    if (existsSync(path)) rmSync(path, { force: true });
    this.#jobs.delete(runId);
    const timer = this.#timers.get(runId);
    if (timer !== undefined) {
      this.#clock.clearTimer(timer);
      this.#timers.delete(runId);
    }
  }

  #schedule(runId: string, ms: number): void {
    const existing = this.#timers.get(runId);
    if (existing !== undefined) this.#clock.clearTimer(existing);
    const timer = this.#clock.setTimer(() => {
      this.#timers.delete(runId);
      void this.#run(runId);
    }, ms);
    this.#timers.set(runId, timer);
  }

  async #run(runId: string): Promise<void> {
    if (this.#running.has(runId)) return;
    const job = this.#jobs.get(runId);
    if (!job) return;
    this.#running.add(runId);
    try {
      const records = job.kind === "verified" ? await this.#seam.onRunVerified(job.run as VerifiedRun) : await this.#seam.onRunVoid(job.run as VoidRun);
      this.#store.update(runId, { records: records ?? [], tx: records?.[0], chainStatus: "written", chainAttempts: job.attempts + 1, chainError: undefined });
      this.#remove(runId);
    } catch (err) {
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
