// Shared by the net tests: the vectors of docs/vectors, a clock the tests move by hand, a
// stand-in for a client's socket, and a Baseline-sheet test seam (T-038).

import { mkdtempSync, readFileSync } from "node:fs";
import type { IncomingMessage } from "node:http";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { config } from "../../src/config.ts";
import { baseline, baselines, type Sheet } from "../../src/net/sheets.ts";
import {
  ChainError,
  resetChainSeam,
  setChainSeam,
  type CharacterView,
  type ChainSeam,
  type DescentLock,
  type VerifiedRunNet,
  type VoidRun,
} from "../../src/net/descent.ts";
import { decodeTick, type ServerMessage, type TickFrame } from "../../src/net/protocol.ts";
import type { Clock, Conn } from "../../src/net/relay.ts";
import type { ResimResult } from "../../src/net/verify.ts";

export const VECTORS_DIR = fileURLToPath(new URL("../../../docs/vectors/", import.meta.url));

export interface VectorRun {
  rift?: number;
  file: string;
  fileBytes: number;
  headerHash: string;
  sheets: string[];
  sheetHashes: string[];
  players: number;
  result: ResimResult;
  seed: string;
}

export const vectors = JSON.parse(readFileSync(join(VECTORS_DIR, "vectors.json"), "utf8")) as {
  simVersion: number;
  sheets: Record<string, { canonicalJson: string; sheetHash: string }>;
  runs: VectorRun[];
};

export function vectorFile(run: VectorRun): Buffer {
  return readFileSync(join(VECTORS_DIR, run.file));
}

/** A fresh directory for a test's run logs and records. */
export function tempDir(): string {
  return mkdtempSync(join(tmpdir(), "noonfall-test-"));
}

export class FakeClock implements Clock {
  time = 0;
  #timers: { at: number; fn: () => void }[] = [];

  now(): number {
    return this.time;
  }

  setTimer(fn: () => void, ms: number): unknown {
    const timer = { at: this.time + ms, fn };
    this.#timers.push(timer);
    return timer;
  }

  clearTimer(timer: unknown): void {
    this.#timers = this.#timers.filter((t) => t !== timer);
  }

  advance(ms: number): void {
    const end = this.time + ms;
    for (;;) {
      const next = this.#timers.filter((t) => t.at <= end).sort((a, b) => a.at - b.at)[0];
      if (!next) break;
      this.clearTimer(next);
      this.time = Math.max(this.time, next.at);
      next.fn();
    }
    this.time = end;
  }

  stall(ms: number): void {
    this.time += ms;
    this.advance(0);
  }
}

/** One client's socket as the relay sees it. */
export class FakeClient implements Conn {
  messages: ServerMessage[] = [];
  ticks: TickFrame[] = [];
  /** Every binary frame as it arrived, for byte-for-byte comparisons. */
  frames: Buffer[] = [];
  closed: { code: number; reason: string } | null = null;
  #players = 0;

  send(data: string | Uint8Array): void {
    if (typeof data !== "string") {
      this.frames.push(Buffer.from(data));
      this.ticks.push(decodeTick(data, this.#players));
      return;
    }
    const message = JSON.parse(data) as ServerMessage;
    if (message.t === "start") this.#players = message.party.length;
    this.messages.push(message);
  }

  close(code: number, reason: string): void {
    this.closed = { code, reason };
  }

  all<T extends ServerMessage["t"]>(t: T): Extract<ServerMessage, { t: T }>[] {
    return this.messages.filter((m): m is Extract<ServerMessage, { t: T }> => m.t === t);
  }

  last<T extends ServerMessage["t"]>(t: T): Extract<ServerMessage, { t: T }> | undefined {
    return this.all(t).at(-1);
  }
}

/**
 * The test seam: treats every Baseline sheet id as a playable character for any wallet (behind
 * an optional authorization: Bearer wallet-<wallet> header). Behind it, beginDescent returns the
 * sheet whose id matches each character asset. Nothing is written to the chain.
 *
 * Call installTestSeam() in a before() hook and resetTestSeam() in after(). Production code
 * never silently falls back to a Baseline sheet.
 */
/** A fixed test secret. The T-013 relay refuses non-practice `start` without one. */
export const TEST_SEED_SECRET = "test-seed-secret-noonfall-net";
let savedSeedSecret: string | undefined;

export function installTestSeam(overrides: Partial<ChainSeam> = {}): void {
  if (savedSeedSecret === undefined) savedSeedSecret = config.seedSecret;
  (config as unknown as { seedSecret: string }).seedSecret = TEST_SEED_SECRET;
  const testSeam: ChainSeam = {
    sessionWallet(req: IncomingMessage) {
      const auth = req.headers["authorization"];
      const text = Array.isArray(auth) ? auth[0] : auth;
      if (typeof text === "string" && text.startsWith("Bearer wallet-")) return text.slice(14);
      return undefined;
    },

    async checkCharacter(wallet: string, asset: string): Promise<CharacterView> {
      const sheet = baseline(asset);
      if (!sheet) throw new ChainError(404, `no such character ${asset}`);
      return { asset, owner: wallet, state: "alive", level: Number(sheet.level ?? 1), sheet };
    },

    async beginDescent(lock: DescentLock): Promise<Sheet[]> {
      const out: Sheet[] = [];
      for (const asset of lock.characters) {
        const sheet = baseline(asset);
        if (!sheet) throw new ChainError(409, `no baseline sheet for ${asset}`);
        out.push(sheet);
      }
      return out;
    },

    async onRunVerified(_run: VerifiedRunNet): Promise<string[]> {
      return [];
    },

    async onRunVoid(_run: VoidRun): Promise<string[]> {
      return [];
    },

    ...overrides,
  };
  setChainSeam(testSeam);
}

export function resetTestSeam(): void {
  resetChainSeam();
  if (savedSeedSecret !== undefined) {
    (config as unknown as { seedSecret: string }).seedSecret = savedSeedSecret;
    savedSeedSecret = undefined;
  }
}

export { baseline, baselines };
export const BASELINE_IDS = ["vanguard_b1", "striker_b1", "ranger_b1"] as const;

export function testSheet(id: string = "vanguard_b1"): Sheet {
  const sheet = baseline(id);
  if (!sheet) throw new Error(`no baseline ${id}`);
  return sheet;
}
