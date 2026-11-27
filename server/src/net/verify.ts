// The verifier (contract C5): re-runs a finished run's log with headless Godot, the same
// simulation the players ran, and marks the run verified only when the re-run agrees with
// everything the clients reported. The relay never simulates, so this is the only judge.
//
// Three verdicts:
//   verified  - re-run replayed and matches every claim and hash
//   rejected  - re-run replayed but disagrees (desync, no claim, idle member)
//   void      - re-run could not replay (bad log, sim version mismatch, crash, timeout)

import { execFile, spawnSync } from "node:child_process";
import { randomBytes } from "node:crypto";
import { readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";
import { seam, type VerifiedRunNet, type VoidRun } from "./descent.ts";
import { config } from "../config.ts";
import { checkAttemptBound, type DecodedLog, type LiveSpan, type RiftBound } from "./attempt.ts";
import { riftByNumber } from "./content.ts";
import { decode, MAX_TICKS, NflError, RECORD_SIZE } from "./nfl.ts";
import { HASH_EVERY } from "./protocol.ts";
import { SPOILS_TICKS, type FinishedRun } from "./relay.ts";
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
  /** The tick the warden fell, 0 if it did not (contract C1 / C11). Optional until T-027 lands. */
  clearTick?: number;
  /** Per-delver results (contract C11). Optional until T-027. */
  delvers?: unknown[];
  /** Per-item results (contract C11). Optional until T-027. */
  items?: unknown[];
}

/** True when the configured Godot binary can be started. */
export function godotAvailable(): boolean {
  return spawnSync(config.godotBin, ["--version"], { timeout: 20_000 }).status === 0;
}

// One re-run at a time keeps the relay's ticks on schedule on a small machine.
let queue: Promise<unknown> = Promise.resolve();

/** Re-runs a `.nfl` file headless, exactly as contract C5 states. Rejects with the script's own error for a file it cannot replay. */
export function resim(nflPath: string, sheetsPath: string, timeoutMs: number = config.verifyTimeoutMs): Promise<ResimResult> {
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
      const args = ["--headless", "--path", config.gameDir, "-s", "res://sim/resim.gd", "--", "--in", nflPath, "--sheets", sheetsPath, "--out", out];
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

/**
 * T-013: the pre-chain attempt bound. Decodes the on-disk NFL file (so a tampered log cannot
 * sneak past by matching metadata-vs-metadata), looks up the rift's tick limit, and runs the
 * commitment + real-time + neutral-suffix checks of attempt.ts. Returns the refusal reason or
 * undefined. Practice runs are skipped (never locked, never recorded).
 */
export function attemptRefusal(finished: FinishedRun): string | undefined {
  if (finished.practice) return undefined;
  if (!finished.seedCommit) return "the run record has no seed commitment";
  let decoded: DecodedLog;
  try {
    const bytes = readFileSync(finished.nflPath);
    const log = decode(bytes);
    const rowSize = log.sheetHashes.length * RECORD_SIZE;
    decoded = {
      headerSeed: log.seed,
      rift: log.rift,
      rowSize,
      rows: log.rows,
      ticks: log.rows.length / rowSize,
    };
  } catch (err) {
    return `the log on disk could not be decoded: ${err instanceof NflError ? err.message : (err as Error).message}`;
  }
  const info = riftByNumber(finished.rift);
  const riftTicks = info ? info.timeLimit + (info.kind === "sealed" ? SPOILS_TICKS : 0) : MAX_TICKS;
  const span: LiveSpan = {
    attemptId: finished.id,
    seedCommit: finished.seedCommit,
    liveTicks: finished.liveTicks ?? 0,
    elapsedMs: finished.elapsedMs ?? 0,
    reason: finished.reason,
  };
  const rift: RiftBound = { number: finished.rift, ticks: riftTicks };
  return checkAttemptBound(span, decoded, rift);
}

/** Judges a finished run and stores the verdict. Never rejects: a failure of the re-run itself is a void run. */
export async function verifyRun(finished: FinishedRun, store: RunStore): Promise<RunRecord> {
  const started = performance.now();

  // T-013: run the commitment and real-time check before resim or any chain write. A refusal
  // here is a void run, but the chain still gets `onRunVoid` so the character unlocks through
  // `abandon_descent`; no `record_descent` is sent for an attempt whose log did not belong to it.
  const refusal = attemptRefusal(finished);
  if (refusal) {
    const record = store.update(finished.id, { status: "void", reason: refusal });
    try {
      const records = await seam().onRunVoid({
        runId: finished.id,
        room: finished.room,
        practice: finished.practice,
        rift: finished.rift,
        players: finished.players.map((p) => ({ slot: p.slot, character: p.character, wallet: p.wallet })),
        reason: refusal,
      });
      return store.update(finished.id, { records });
    } catch (chainErr) {
      console.error(`run ${finished.id}: onRunVoid failed:`, chainErr);
      return record;
    }
  }

  let result: ResimResult;
  try {
    // A run nobody finished has nothing to confirm, so it is not worth a Godot process.
    if (finished.claims.length === 0) throw new Error("no client reported a result");
    result = await resim(finished.nflPath, finished.sheetsPath);
  } catch (err) {
    const record = store.update(finished.id, { status: "void", reason: (err as Error).message });
    const voidRun: VoidRun = {
      runId: finished.id,
      room: finished.room,
      practice: finished.practice,
      rift: finished.rift,
      players: finished.players.map((p) => ({ slot: p.slot, character: p.character, wallet: p.wallet })),
      reason: (err as Error).message,
    };
    if (!finished.practice) {
      try {
        const records = await seam().onRunVoid(voidRun);
        return store.update(finished.id, { records });
      } catch (chainErr) {
        console.error(`run ${finished.id}: onRunVoid failed:`, chainErr);
      }
    }
    return record;
  }

  const { outcome, ticks, deaths, bossHp, stateHash, clearTick, delvers, items } = result;
  const resultView = { outcome, ticks, deaths, bossHp, clearTick: clearTick ?? 0, delvers: delvers ?? [], items: items ?? [] };
  const verdict = { result: resultView, stateHash, verifyMs: Math.round(performance.now() - started) };
  const reason = judge(finished, result);
  const status: "verified" | "rejected" = reason ? "rejected" : "verified";

  const verifiedRun: VerifiedRunNet = {
    runId: finished.id,
    room: finished.room,
    ranks: status === "verified",
    practice: finished.practice,
    rift: finished.rift,
    players: finished.players,
    sheets: finished.sheets,
    outcome,
    ticks,
    clearTick: clearTick ?? 0,
    deaths,
    inputHash: finished.inputHash,
    stateHash,
    seed: finished.seed,
    delvers,
    items,
  };
  let records: string[] = [];
  if (!finished.practice) {
    try {
      records = await seam().onRunVerified(verifiedRun);
    } catch (err) {
      // The verdict belongs to the re-run: a failure on the chain side does not undo it.
      console.error(`run ${finished.id}: onRunVerified failed:`, err);
    }
  }
  return store.update(finished.id, { status, reason, tx: records[0], records, ...verdict });
}
