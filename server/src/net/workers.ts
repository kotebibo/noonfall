// The verifier at Bell scale (T-061): a pool of persistent headless Godot workers
// (game/net/verify_worker.gd) in place of one process per run. Each worker has its own folder;
// the pool writes one job at a time into it and waits for the result file, with the timeout
// scaled to the run's ticks (verify.ts). A worker that dies or overruns is killed and replaced,
// and its job fails like a crashed re-run: the run is void, the fault is ours.
//
// How many workers: config.verifyWorkers (VERIFY_WORKERS), one per core on the production
// machine; each is a Godot process of about 150 MB.

import { spawn, type ChildProcess } from "node:child_process";
import { randomBytes } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, renameSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { config } from "../config.ts";
import type { Resim, ResimOptions, ResimResult } from "./verify.ts";

/** How often the pool looks for a worker's result or its ready file. */
const POLL_MS = 25;
/** How long a new worker may take to come up (the engine and the class cache). */
const START_TIMEOUT_MS = 120_000;

interface Job {
  nflPath: string;
  sheetsPath: string;
  options: ResimOptions;
  done: (result: ResimResult) => void;
  fail: (err: Error) => void;
}

interface Worker {
  index: number;
  inbox: string;
  child: ChildProcess | null;
  ready: Promise<void> | null;
  busy: boolean;
  /** Set when the process exits, so a job in flight fails at once. */
  exited: string | null;
}

const sleep = (ms: number) => new Promise((done) => setTimeout(done, ms));

export class VerifyPool {
  #dir: string;
  #size: number;
  #godot: string;
  #gameDir: string;
  #workers: Worker[] = [];
  #queue: Job[] = [];
  #closed = false;
  /** Jobs each worker has finished, for tests and the cost measurement. */
  served: number[] = [];

  constructor(options: { dir: string; size?: number; godotBin?: string; gameDir?: string }) {
    this.#dir = options.dir;
    this.#size = Math.max(1, options.size ?? config.verifyWorkers);
    this.#godot = options.godotBin ?? config.godotBin;
    this.#gameDir = options.gameDir ?? config.gameDir;
    for (let i = 0; i < this.#size; i++) {
      this.#workers.push({ index: i, inbox: join(this.#dir, `w${i}`), child: null, ready: null, busy: false, exited: null });
      this.served.push(0);
    }
  }

  get size(): number {
    return this.#size;
  }

  /** A Resim that runs on the pool (the shape verify.ts's one-shot resim has). */
  resim: Resim = (nflPath, sheetsPath, options = {}) =>
    new Promise<ResimResult>((done, fail) => {
      if (this.#closed) return fail(new Error("the verifier pool is closed"));
      this.#queue.push({ nflPath, sheetsPath, options, done, fail });
      this.#next();
    });

  #next(): void {
    for (const worker of this.#workers) {
      if (this.#queue.length === 0) return;
      if (worker.busy) continue;
      const job = this.#queue.shift()!;
      worker.busy = true;
      void this.#serve(worker, job).finally(() => {
        worker.busy = false;
        this.#next();
      });
    }
  }

  #start(worker: Worker): Promise<void> {
    rmSync(worker.inbox, { recursive: true, force: true });
    mkdirSync(worker.inbox, { recursive: true });
    worker.exited = null;
    const child = spawn(this.#godot, ["--headless", "--path", this.#gameDir, "-s", "res://net/verify_worker.gd", "--", "--inbox", worker.inbox], { stdio: ["ignore", "ignore", "pipe"] });
    let stderr = "";
    child.stderr?.on("data", (chunk: Buffer) => {
      stderr = (stderr + chunk.toString("utf8")).slice(-2000);
    });
    // A replaced worker's late exit must not touch its successor.
    child.on("exit", (code) => {
      if (worker.child !== child) return;
      worker.exited = `the verifier worker exited (${code}): ${stderr.trim().split("\n").at(-1) ?? ""}`;
      worker.child = null;
      worker.ready = null;
    });
    child.on("error", (err) => {
      if (worker.child === child) worker.exited = `the verifier worker could not start: ${err.message}`;
    });
    worker.child = child;
    const started = Date.now();
    worker.ready = (async () => {
      while (!existsSync(join(worker.inbox, "ready"))) {
        if (worker.exited) throw new Error(worker.exited);
        if (Date.now() - started > START_TIMEOUT_MS) throw new Error("the verifier worker did not start in time");
        await sleep(POLL_MS);
      }
    })();
    return worker.ready;
  }

  #kill(worker: Worker): void {
    worker.child?.kill();
    worker.child = null;
    worker.ready = null;
  }

  async #serve(worker: Worker, job: Job): Promise<void> {
    try {
      if (!worker.child || !worker.ready) await this.#start(worker);
      else await worker.ready;
      const id = randomBytes(6).toString("hex");
      const out = join(worker.inbox, `${id}.result.json`);
      const spec = { id, in: job.nflPath, sheets: job.sheetsPath, bellSeed: job.options.bellSeed ?? "", out };
      const tmp = join(worker.inbox, "job.json.tmp");
      writeFileSync(tmp, JSON.stringify(spec));
      renameSync(tmp, join(worker.inbox, "job.json"));
      const timeout = job.options.timeoutMs ?? config.verifyTimeoutMs;
      const began = Date.now();
      while (!existsSync(out)) {
        if (worker.exited) throw new Error(worker.exited);
        if (Date.now() - began > timeout) {
          this.#kill(worker);
          throw new Error(`the re-run took longer than ${timeout} ms`);
        }
        await sleep(POLL_MS);
      }
      const result = JSON.parse(readFileSync(out, "utf8")) as ResimResult & { error?: string; job?: string };
      rmSync(out, { force: true });
      this.served[worker.index]++;
      if (result.error) throw new Error(result.error);
      delete result.job;
      job.done(result);
    } catch (err) {
      job.fail(err as Error);
    }
  }

  /** Stops every worker. Jobs still queued fail. */
  async close(): Promise<void> {
    this.#closed = true;
    for (const job of this.#queue.splice(0)) job.fail(new Error("the verifier pool is closed"));
    for (const worker of this.#workers) {
      if (!worker.child) continue;
      writeFileSync(join(worker.inbox, "stop"), "");
      const child = worker.child;
      const deadline = Date.now() + 5000;
      while (worker.child === child && Date.now() < deadline) await sleep(POLL_MS);
      if (worker.child === child) this.#kill(worker);
    }
  }
}
