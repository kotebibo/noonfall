// The verifier (contract C5): re-runs a finished run's log with headless Godot, the same
// simulation the players ran, and marks the run verified only when the re-run agrees with
// everything the clients reported. The relay never simulates, so this is the only judge.

import { execFile, spawnSync } from "node:child_process";
import { randomBytes } from "node:crypto";
import { readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";
import { onRunVerified } from "../chain/hooks.ts";
import { config } from "../config.ts";
import { HASH_EVERY } from "./protocol.ts";
import type { FinishedRun } from "./relay.ts";
import type { RunRecord, RunStore } from "./runs.ts";

const run = promisify(execFile);

/** What game/sim/resim.gd writes for a log it could replay. */
export interface ResimResult {
  simVersion: number;
  ticks: number;
  outcome: string;
  deaths: number;
  bossHp: number;
  inputHash: string;
  stateHash: string;
  /** The first 8 bytes of the state hash at ticks 30, 60, 90 and so on, and at the last tick. */
  hashes: string[];
  /** Rows in the log after the simulation had already ended. */
  ignoredRows: number;
}

/** True when the configured Godot binary can be started. */
export function godotAvailable(): boolean {
  return spawnSync(config.godotBin, ["--version"], { timeout: 20_000 }).status === 0;
}

// One re-run at a time keeps the relay's ticks on schedule on a small machine.
let queue: Promise<unknown> = Promise.resolve();

/** Re-runs a `.nfl` file headless, exactly as contract C5 states. Rejects with the script's own error for a file it cannot replay. */
export function resim(nflPath: string, kits: string[], timeoutMs: number = config.verifyTimeoutMs): Promise<ResimResult> {
  const task = queue.then(async () => {
    const out = join(tmpdir(), `noonfall-resim-${randomBytes(6).toString("hex")}.json`);
    // Missing or unreadable means the re-run died before writing: the caller reports the process error instead.
    const read = (): (ResimResult & { error?: string }) | undefined => {
      try {
        return JSON.parse(readFileSync(out, "utf8")) as ResimResult & { error?: string };
      } catch {
        return undefined;
      }
    };
    try {
      const args = ["--headless", "--path", config.gameDir, "-s", "res://sim/resim.gd", "--", "--in", nflPath, "--kits", kits.join(","), "--out", out];
      await run(config.godotBin, args, { timeout: timeoutMs });
      const result = read();
      if (!result) throw new Error("the re-run wrote no result");
      return result;
    } catch (err) {
      // resim.gd exits 1 with {"error": "..."} for a bad log: report that, not the command line.
      const failed = read();
      throw failed?.error ? new Error(failed.error) : err;
    } finally {
      rmSync(out, { force: true });
    }
  });
  queue = task.catch(() => undefined);
  return task;
}

/** The re-run's hash for a tick a client reported, if the re-run has one. */
function hashAt(result: ResimResult, tick: number): string | undefined {
  if (tick % HASH_EVERY === 0) return tick <= result.ticks ? result.hashes[tick / HASH_EVERY - 1] : undefined;
  return tick === result.ticks && result.outcome !== "running" ? result.hashes.at(-1) : undefined;
}

/** Why the re-run does not confirm what the clients reported, or undefined when it confirms all of it. */
export function judge(finished: FinishedRun, result: ResimResult): string | undefined {
  if (result.simVersion !== config.simVersion) return `the re-run used sim version ${result.simVersion}, the server expects ${config.simVersion}`;
  if (result.inputHash !== finished.inputHash) return "the re-run and the relay disagree about the input hash";
  const claim = finished.claims[0];
  if (!claim) return "no client reported a result";
  if (finished.claims.some((c) => c.tick !== claim.tick || c.outcome !== claim.outcome)) return "the clients reported different results";
  if (result.outcome !== claim.outcome || result.ticks !== claim.tick) {
    return `the clients reported ${claim.outcome} at tick ${claim.tick}, the re-run gives ${result.outcome} at tick ${result.ticks}`;
  }
  for (const { slot, tick, hash } of finished.hashes) {
    if (hashAt(result, tick) !== hash) return `the state hash from slot ${slot} at tick ${tick} does not match the re-run`;
  }
  return undefined;
}

/** Judges a finished run and stores the verdict. Never rejects: a failure of the re-run itself is a rejected run. */
export async function verifyRun(finished: FinishedRun, store: RunStore): Promise<RunRecord> {
  const started = performance.now();
  let result: ResimResult;
  try {
    // A run nobody finished has nothing to confirm, so it is not worth a Godot process.
    if (finished.claims.length === 0) throw new Error("no client reported a result");
    result = await resim(
      finished.nflPath,
      finished.players.map((p) => p.kit),
    );
  } catch (err) {
    return store.update(finished.id, { status: "rejected", reason: (err as Error).message });
  }
  const { outcome, ticks, deaths, bossHp, stateHash } = result;
  const verdict = { result: { outcome, ticks, deaths, bossHp }, stateHash, verifyMs: Math.round(performance.now() - started) };
  const reason = judge(finished, result);
  if (reason) return store.update(finished.id, { status: "rejected", reason, ...verdict });

  let tx: string | undefined;
  try {
    const { id, room, players, inputHash, seed } = finished;
    tx = await onRunVerified({ runId: id, room, players, outcome, ticks, deaths, inputHash, stateHash, seed });
  } catch (err) {
    // The verdict belongs to the re-run: a failure on the chain side does not undo it.
    console.error(`run ${finished.id}: onRunVerified failed:`, err);
  }
  return store.update(finished.id, { status: "verified", tx, ...verdict });
}
