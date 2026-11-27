// Shared by the net tests: the vectors of docs/vectors, a clock the tests move by hand, and
// a stand-in for a client's socket that records what the relay sent it.

import { mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { decodeTick, type ServerMessage, type TickFrame } from "../../src/net/protocol.ts";
import type { Clock, Conn } from "../../src/net/relay.ts";
import type { ResimResult } from "../../src/net/verify.ts";

export const VECTORS_DIR = fileURLToPath(new URL("../../../docs/vectors/", import.meta.url));

export interface VectorRun {
  file: string;
  fileBytes: number;
  headerHash: string;
  kits: string[];
  loadoutHashes: string[];
  players: number;
  result: ResimResult;
  seed: string;
}

export const vectors = JSON.parse(readFileSync(join(VECTORS_DIR, "vectors.json"), "utf8")) as {
  simVersion: number;
  kits: Record<string, { canonicalJson: string; loadoutHash: string }>;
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

  /** Moves time forward, firing every timer at the moment it falls due. */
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

  /** Jumps forward as a stalled process would: nothing fires on the way, then whatever is due fires late. */
  stall(ms: number): void {
    this.time += ms;
    this.advance(0);
  }
}

/** One client's socket as the relay sees it. */
export class FakeClient implements Conn {
  messages: ServerMessage[] = [];
  ticks: TickFrame[] = [];
  closed: { code: number; reason: string } | null = null;
  #players = 0;

  send(data: string | Uint8Array): void {
    if (typeof data !== "string") {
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

  /** Every message of one type, oldest first. */
  all<T extends ServerMessage["t"]>(t: T): Extract<ServerMessage, { t: T }>[] {
    return this.messages.filter((m): m is Extract<ServerMessage, { t: T }> => m.t === t);
  }

  /** The newest message of one type. */
  last<T extends ServerMessage["t"]>(t: T): Extract<ServerMessage, { t: T }> | undefined {
    return this.all(t).at(-1);
  }
}
