// The verifier (contract C5): re-runs a finished run's log with headless Godot, the same
// simulation the players ran, and settles on one of three verdicts.
//
//   verified  - the re-run replayed and matches every claim and every hash
//   rejected  - the re-run replayed but disagrees with the clients (desync, no claim, idle
//               member, a missing per-slot periodic hash): deaths stand
//   void      - the re-run could not replay the log (a bad log, a sim version or input hash
//               mismatch, a crash, a timeout, a relay fault): nothing changes on chain
//
// A Bell descent (C5 and C12 as amended for M2) is re-run with `--bell-seed`, the seed the
// server derives from its secret. Before the re-run its header is checked against the run's own
// record (the Bell, the offset, the rift cooldown, the floor seed and the party seed); a mismatch
// is void, because the fault is ours.
//
// The verdict is handed to the durable chain queue, which calls the seam's `onRunVerified` /
// `onRunVoid` and retries with backoff so a chain outage shows `writing` and recovers rather
// than losing the record.

import { execFile, spawnSync } from "node:child_process";
import { randomBytes } from "node:crypto";
import { existsSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { gzipSync } from "node:zlib";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";
import { config } from "../config.ts";
import type { ChainQueue } from "./chainQueue.ts";
import type { VerifiedRun, VoidRun } from "./descent.ts";
import { checkAttemptBound, checkLiveSpan, type DecodedLog, type LiveSpan, type RiftBound } from "./attempt.ts";
import { closeTick } from "./bell.ts";
import type { BellBook } from "./bells.ts";
import type { ItemActions, SettleRun } from "../city/city.ts";
import type { Ledger } from "../city/ledger.ts";
import { belowFloor, rowsOf, sharedRows, SHARED_ROWS, type Flags } from "./flags.ts";
import { riftByNumber } from "./content.ts";
import { decode, FLAG_BELL, FLAG_SALTED, FLAG_TETHERED, MAX_TICKS, NflError, RECORD_SIZE, type NflLog } from "./nfl.ts";
import { floorSeed, offeringOpening, partySeed, serverBellSeed } from "./seeds.ts";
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
  /** The Bell keys of the result (C1 as amended for M2). Optional for a re-run of an older build. */
  bell?: number;
  floor?: number;
  opening?: unknown;
  rifts?: unknown[];
  idle?: boolean;
  ignoredStamps?: number;
  /** C1 M4: the floor lords met (`[{lord, riseTick, killTick, writ, tolls}]`) and a Stele offering. */
  lords?: unknown[];
  stele?: unknown;
}

/** True when the configured Godot binary can be started. */
export function godotAvailable(): boolean {
  return spawnSync(config.godotBin, ["--version"], { timeout: 20_000 }).status === 0;
}

// One re-run at a time keeps the relay's ticks on schedule on a small machine.
let queue: Promise<unknown> = Promise.resolve();

/**
 * How long a re-run of `ticks` ticks may take: the base timeout plus a per-tick allowance, so a
 * whole Floor-1 descent (21,600 ticks, about 50 s on one core) is not cut off (T-061).
 */
export function verifyTimeout(ticks: number): number {
  return config.verifyTimeoutMs + Math.max(0, ticks) * config.verifyMsPerTick;
}

export interface ResimOptions {
  timeoutMs?: number;
  /** The Bell seed, 64 hex, for a Bell descent (C5 `--bell-seed`). */
  bellSeed?: string;
}

/** Re-runs a `.nfl` file headless, exactly as contract C5 states. Rejects with the script's own error for a file it cannot replay. */
export type Resim = (nflPath: string, sheetsPath: string, options?: ResimOptions) => Promise<ResimResult>;

export const resim: Resim = (nflPath, sheetsPath, options = {}) => {
  const timeoutMs = options.timeoutMs ?? config.verifyTimeoutMs;
  const task = queue.then(async () => {
    const out = join(tmpdir(), `noonfall-resim-${randomBytes(6).toString("hex")}.json`);
    const read = (): (ResimResult & { error?: string }) | undefined => {
      try {
        return JSON.parse(readFileSync(out, "utf8")) as ResimResult & { error?: string };
      } catch {
        return undefined;
      }
    };
    try {
      const args = ["--headless", "--path", config.gameDir, "-s", "res://sim/resim.gd", "--", "--in", nflPath, "--sheets", sheetsPath, "--out", out];
      if (options.bellSeed) args.push("--bell-seed", options.bellSeed);
      await run(config.godotBin, args, { timeout: timeoutMs });
      const result = read();
      if (!result) throw new Error("the re-run wrote no result");
      return result;
    } catch (err) {
      const failed = read();
      throw failed?.error ? new Error(failed.error) : err;
    } finally {
      rmSync(out, { force: true });
    }
  });
  queue = task.catch(() => undefined);
  return task;
};

/** The re-run's hash for a tick a client reported, if the re-run has one. */
function hashAt(result: ResimResult, tick: number): string | undefined {
  if (tick % HASH_EVERY === 0) return tick <= result.ticks ? result.hashes[tick / HASH_EVERY - 1] : undefined;
  return tick === result.ticks && result.outcome !== "running" ? result.hashes.at(-1) : undefined;
}

export type Verdict = { kind: "verified" } | { kind: "rejected"; reason: string } | { kind: "void"; reason: string };

/**
 * Settles the verdict for a finished run and its re-run: void when the re-run could not confirm
 * the log's own fixity (sim version, input hash), rejected when it replayed but the clients and
 * the re-run disagree, verified when every claim and every periodic hash matches.
 */
export function judge(finished: FinishedRun, result: ResimResult): Verdict {
  // Void: the log the relay wrote cannot be judged against the clients' claims.
  if (result.simVersion !== config.simVersion) {
    return { kind: "void", reason: `the re-run used sim version ${result.simVersion}, the server expects ${config.simVersion}` };
  }
  if (result.inputHash !== finished.inputHash) {
    return { kind: "void", reason: "the re-run and the relay disagree about the input hash" };
  }
  // Rejected: the re-run replayed, but the party did not finish, disagreed, or skipped a hash.
  const claim = finished.claims[0];
  if (!claim) return { kind: "rejected", reason: "no client reported a result" };
  if (finished.claims.some((c) => c.tick !== claim.tick || c.outcome !== claim.outcome)) {
    return { kind: "rejected", reason: "the clients reported different results" };
  }
  if (finished.players.length !== finished.claims.length) {
    return { kind: "rejected", reason: `only ${finished.claims.length} of ${finished.players.length} slots reported a result` };
  }
  if (result.outcome !== claim.outcome || result.ticks !== claim.tick) {
    return { kind: "rejected", reason: `the clients reported ${claim.outcome} at tick ${claim.tick}, the re-run gives ${result.outcome} at tick ${result.ticks}` };
  }
  // Every player must have reported every periodic hash the re-run produced, and the last one.
  const expected = expectedHashTicks(result);
  for (const player of finished.players) {
    const theirs = new Set(finished.hashes.filter((h) => h.slot === player.slot).map((h) => h.tick));
    for (const tick of expected) {
      if (!theirs.has(tick)) return { kind: "rejected", reason: `slot ${player.slot} did not report a hash for tick ${tick}` };
    }
  }
  for (const { slot, tick, hash } of finished.hashes) {
    if (hashAt(result, tick) !== hash) return { kind: "rejected", reason: `the state hash from slot ${slot} at tick ${tick} does not match the re-run` };
  }
  return { kind: "verified" };
}

/** Every tick a client should have reported a HASH for, given the re-run's length and outcome. */
function expectedHashTicks(result: ResimResult): number[] {
  const ticks: number[] = [];
  for (let t = HASH_EVERY; t <= result.ticks; t += HASH_EVERY) ticks.push(t);
  if (result.outcome !== "running" && result.ticks > 0 && (ticks.at(-1) ?? 0) !== result.ticks) ticks.push(result.ticks);
  return ticks;
}

export interface VerifyOptions {
  /** The chain recording queue. Set at startup; T-040 tests inject a fake queue. */
  chain?: ChainQueue;
  /** Replaces the headless re-run, for tests that cannot or should not run Godot. */
  resim?: Resim;
  /** The Bell record a Bell descent is checked against, before and after its re-run (T-058). */
  bells?: BellBook;
  /** The shard ledger the living delvers' carried shards are credited to (C14, T-063). */
  ledger?: Ledger;
  /** The anti-bot checks of staked runs and the reaction histograms (T-064). */
  flags?: Flags;
  /**
   * The city's settlement at the verdict (C5 M3 `settleRun`): the ledger's drop and board, the
   * pack, the registry, the Tithe and the deaths. It returns the item actions onRunVerified
   * writes. Without it only the drop is credited (T-063).
   */
  settle?: (run: SettleRun) => ItemActions | Promise<ItemActions>;
}

/** The Bell seed of a Bell descent, from the server's secret (C12), as 64 hex; undefined for a rift run. */
export function runBellSeed(finished: FinishedRun): string | undefined {
  if (!finished.bell) return undefined;
  return serverBellSeed(finished.bell).toString("hex");
}

/**
 * A Bell descent's header against the run's own record (C5 as amended for M2): the Bell, the
 * offset, the floor, the flags, the rift cooldown, the floor seed and the party seed, then the
 * live span against the floor's close tick. Any mismatch is ours: the run is void.
 */
function bellRefusal(finished: FinishedRun, log: NflLog, decoded: DecodedLog, bells?: BellBook): string | undefined {
  if (!config.seedSecret) return "the server has no SEED_SECRET to check a Bell descent with";
  const flags = log.flags ?? 0;
  if (log.version !== 2 || !(flags & FLAG_BELL)) return "the log is not a Bell descent";
  const bell = finished.bell ?? 0;
  const bellOffset = finished.bellOffset ?? 0;
  const floor = finished.floor ?? 0;
  if (log.bell !== bell) return `the log's Bell ${log.bell} is not the run's ${bell}`;
  if (log.bellOffset !== bellOffset) return `the log's Bell offset ${log.bellOffset} is not the run's ${bellOffset}`;
  if (log.rift !== floor) return `the log's floor ${log.rift} is not the run's ${floor}`;
  if (log.riftCooldown !== (finished.riftCooldown ?? 0)) return `the log's rift cooldown ${log.riftCooldown} is not the Bell's ${(finished.riftCooldown ?? 0)}`;
  if (bells) {
    const record = bells.record(bell);
    if (!record) return `the server holds no record of Bell ${bell}`;
    if (record.riftCooldown !== (finished.riftCooldown ?? 0)) return `the run's rift cooldown is not Bell ${bell}'s record (${record.riftCooldown})`;
  }
  if (Boolean(flags & FLAG_TETHERED) !== (finished.tether ?? true)) return `the log's Tethered flag is not the run's (${finished.tether ?? true})`;
  if (Boolean(flags & FLAG_SALTED) !== (finished.salted ?? false)) return "the log's salted flag is not the run's";
  const seed = serverBellSeed(bell);
  if (!floorSeed(seed, floor).equals(Buffer.from(log.seed))) return `the log's seed is not floor ${floor} of Bell ${bell}`;
  const party = finished.players[0]?.character ?? "";
  if (!partySeed(seed, party).equals(Buffer.from(log.partySeed ?? []))) return "the log's party seed is not the party's";
  let limit: number;
  try {
    limit = closeTick(floor) - bellOffset;
  } catch (err) {
    return (err as Error).message;
  }
  return checkLiveSpan({ liveTicks: finished.liveTicks ?? 0, elapsedMs: finished.elapsedMs ?? 0, reason: finished.reason }, decoded, limit);
}

/** Check the NFL header and paced rows before running Godot or recording a descent. */
export function attemptRefusal(finished: FinishedRun, bells?: BellBook): string | undefined {
  if (finished.practice) return undefined;
  if (!finished.bell && !finished.seedCommit) return "the run record has no seed commitment";
  let decoded: DecodedLog;
  let log: NflLog;
  try {
    const bytes = readFileSync(finished.nflPath);
    log = decode(bytes);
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
  if (finished.bell) return bellRefusal(finished, log, decoded, bells);
  if ((log.flags ?? 0) !== 0) return "a rift run's log carries Bell flags";
  const info = riftByNumber(finished.rift);
  const riftTicks = info ? info.timeLimit + (info.kind === "sealed" ? SPOILS_TICKS : 0) : MAX_TICKS;
  const span: LiveSpan = {
    attemptId: finished.id,
    seedCommit: finished.seedCommit ?? "",
    liveTicks: finished.liveTicks ?? 0,
    elapsedMs: finished.elapsedMs ?? 0,
    reason: finished.reason,
  };
  const rift: RiftBound = { number: finished.rift, ticks: riftTicks };
  return checkAttemptBound(span, decoded, rift);
}

/**
 * Judges a finished run and stores the verdict. Never rejects: a failure of the re-run itself is
 * a void run. Hands the chain work to the durable queue (which may retry for a long time).
 */
export async function verifyRun(finished: FinishedRun, store: RunStore, options: VerifyOptions = {}): Promise<RunRecord> {
  const doResim = options.resim ?? resim;
  const started = performance.now();
  let result: ResimResult | undefined;
  let voidReason: string | undefined;
  try {
    voidReason = attemptRefusal(finished, options.bells);
    if (!voidReason) result = await doResim(finished.nflPath, finished.sheetsPath, { timeoutMs: verifyTimeout(finished.ticks), bellSeed: runBellSeed(finished) });
  } catch (err) {
    voidReason = (err as Error).message;
  }

  if (!result) {
    const reason = voidReason ?? "the re-run failed";
    const outbox = finished.practice ? undefined : voidOutbox(finished, reason);
    const record = store.update(finished.id, { status: "void", reason: voidReason, outbox });
    if (outbox) options.chain?.submit(outbox);
    return record;
  }

  const opened = finished.bell ? openingRefusal(finished, result, options.bells) : undefined;
  let verdict: Verdict = opened ? { kind: "void", reason: opened } : judge(finished, result);
  // The pool's anti-bot rules (T-064): an idle member or a copied log keeps a staked run from
  // ranking (rejected); a near copy or a member under the contribution floor is flagged, which
  // holds the clear for review and changes no character.
  let held = false;
  if (verdict.kind !== "void" && finished.poolId && !finished.practice) {
    const refusal = stakedRefusal(finished, result, options.flags);
    if (refusal && verdict.kind === "verified") verdict = { kind: "rejected", reason: refusal };
    held = options.flags ? raiseFlags(finished, result, options.flags) : false;
  }
  if (verdict.kind !== "void" && !finished.practice) options.flags?.recordReactions(finished.players, result.delvers);
  const { outcome, ticks, deaths, bossHp, stateHash, clearTick, delvers, items } = result;
  const resultView = {
    outcome, ticks, deaths, bossHp, clearTick: clearTick ?? 0, delvers: delvers ?? [], items: items ?? [],
    bell: result.bell ?? finished.bell ?? 0, floor: result.floor ?? finished.floor ?? 0, opening: result.opening ?? null,
    rifts: result.rifts ?? [], idle: result.idle ?? false, ignoredStamps: result.ignoredStamps ?? 0,
    ...(result.lords ? { lords: result.lords } : {}), ...(result.stele !== undefined ? { stele: result.stele } : {}),
  };
  const verifyMs = Math.round(performance.now() - started);

  if (verdict.kind === "void") {
    const outbox = finished.practice ? undefined : voidOutbox(finished, verdict.reason);
    const record = store.update(finished.id, { status: "void", reason: verdict.reason, result: resultView, stateHash, verifyMs, outbox });
    if (outbox) options.chain?.submit(outbox);
    return record;
  }

  const status: "verified" | "rejected" = verdict.kind;
  const reason = verdict.kind === "rejected" ? verdict.reason : undefined;
  let outbox: { kind: "verified"; run: VerifiedRun } | undefined;
  if (!finished.practice) {
    const verifiedRun: VerifiedRun = {
      runId: finished.id,
      room: finished.room,
      ranks: status === "verified" && !held,
      practice: finished.practice,
      poolId: finished.poolId,
      rift: finished.rift,
      bell: finished.bell ?? 0,
      bellOffset: finished.bellOffset ?? 0,
      floor: finished.bell ? (result.floor ?? finished.floor ?? 0) : 0,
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
    outbox = { kind: "verified", run: verifiedRun };
  }
  // The city settles the verdict before it is stored (C5 M3, C14 rule 4): the shards each living
  // delver carried out are banked, its board paid and its goods returned, keyed by run, so a
  // verdict written again settles nothing more, and a failure here leaves the verify job queued,
  // to be judged again. Its item actions ride on the outbox to onRunVerified (C16).
  if (!finished.practice) {
    if (options.settle) {
      const actions = await options.settle({ runId: finished.id, status, bell: finished.bell ?? 0, rift: finished.rift, poolId: finished.poolId, players: finished.players, sheets: finished.sheets, delvers, items, inputHash: finished.inputHash, lords: result.lords });
      if (outbox && Object.keys(actions).length) outbox.run.actions = actions;
    } else options.ledger?.creditDrops(finished.id, delvers);
  }
  // The terminal verdict and its outbox are written in one atomic update: a crash before the
  // next `queue.submit` leaves the record settled WITH an outstanding job the queue picks up
  // on the next startup via `pendingChainOutbox`.
  const record = store.update(finished.id, { status, reason, result: resultView, stateHash, verifyMs, outbox, ...(held ? { held: true } : {}) });
  if (outbox) options.chain?.submit(outbox);
  return record;
}

/** Why a staked run may not rank, or undefined (C5 as amended for M2, T-064 F4). */
export function stakedRefusal(finished: FinishedRun, result: ResimResult, flags?: Flags): string | undefined {
  if (result.idle === true) return "an idle member";
  if (flags && finished.poolId && flags.poolRuns(finished.poolId, finished.id).some((r) => r.inputHash === finished.inputHash)) {
    return "this input hash is already in the pool: a copied log";
  }
  return undefined;
}

/** Raises the flags of a staked run (T-064); true when any was raised and the clear is held. */
function raiseFlags(finished: FinishedRun, result: ResimResult, flags: Flags): boolean {
  let raised = false;
  const mine = rowsOf(finished.nflPath);
  if (mine && finished.poolId) {
    const dir = finished.nflPath.slice(0, finished.nflPath.length - `${finished.id}.nfl`.length);
    for (const other of flags.poolRuns(finished.poolId, finished.id)) {
      const theirs = rowsOf(`${dir}${other.id}.nfl`);
      if (!theirs || theirs.rowSize !== mine.rowSize) continue;
      const share = sharedRows(mine.rows, theirs.rows, mine.rowSize);
      if (share >= SHARED_ROWS) {
        flags.raise(finished.id, "shared_rows", `shares ${Math.round(share * 1000) / 10}% of its rows with run ${other.id}`);
        raised = true;
      }
    }
  }
  const low = belowFloor(result.delvers);
  if (low.length > 0) {
    flags.raise(finished.id, "contribution", `slots ${low.join(", ")} under ${Math.round(10000 / (4 * finished.players.length)) / 100}% of the party's contribution`);
    raised = true;
  }
  return raised;
}

/**
 * After the re-run of a Bell descent: the opening the simulation drew for its entry floor must be
 * the record's (C5 as amended for M2); a mismatch is ours, so the run is void. A re-run that
 * reports no opening (the sim before T-052 always does) is not checked yet.
 */
export function openingRefusal(finished: FinishedRun, result: ResimResult, bells?: BellBook): string | undefined {
  if (!bells || result.opening === undefined || result.opening === null) return undefined;
  let want = bells.opening(finished.bell ?? 0, finished.floor ?? 0);
  const got = result.opening as { rift?: unknown; quakeTick?: unknown };
  if (!want) return `the server holds no opening for floor ${finished.floor} of Bell ${finished.bell}`;
  if (result.stele !== undefined && result.stele !== null) {
    const stele = result.stele as { favours?: unknown };
    if (typeof stele.favours !== "string") return "the re-run's Stele offering is invalid";
    const record = bells.record(finished.bell ?? 0);
    if (!record) return "the server holds no Bell record for the Stele offering";
    const redraw = offeringOpening(floorSeed(serverBellSeed(record.bell), finished.floor ?? 0), finished.floor ?? 0, record.riftCooldown, stele.favours);
    if (redraw) want = { floor: want.floor, rift: redraw.rift, number: redraw.number, quakeTick: redraw.quakeTick };
  }
  if (got.rift !== want.rift || got.quakeTick !== want.quakeTick) {
    return `the re-run's opening (${String(got.rift)} at ${String(got.quakeTick)}) is not the Bell record's (${String(want.rift)} at ${String(want.quakeTick)})`;
  }
  return undefined;
}

/** Where a run's log and sheets are kept once compressed (T-061). */
export function compressedPaths(store: RunStore, id: string): { nfl: string; sheets: string } {
  return { nfl: `${store.nflPath(id)}.gz`, sheets: `${store.sheetsPath(id)}.gz` };
}

/**
 * Compresses a judged run's log and sheets in place (`.gz` beside, the plain files removed): they
 * are kept for as long as any of the run's characters exists and served at GET /api/runs/:id/log
 * for the public re-run (C5 as amended for M2, T-061).
 */
export function compressLogs(store: RunStore, id: string): void {
  const plain = { nfl: store.nflPath(id), sheets: store.sheetsPath(id) };
  const gz = compressedPaths(store, id);
  for (const key of ["nfl", "sheets"] as const) {
    if (!existsSync(plain[key])) continue;
    const tmp = `${gz[key]}.${randomBytes(4).toString("hex")}.tmp`;
    writeFileSync(tmp, gzipSync(readFileSync(plain[key]), { level: 9 }));
    rmSync(gz[key], { force: true });
    writeFileSync(gz[key], readFileSync(tmp));
    rmSync(tmp, { force: true });
    rmSync(plain[key], { force: true });
  }
}

/** A run's log as kept: the plain `.nfl` while it waits for its verdict, its gzip after. */
export function keptLog(store: RunStore, id: string): { gzip: boolean; bytes: Buffer } | undefined {
  if (existsSync(store.nflPath(id))) return { gzip: false, bytes: readFileSync(store.nflPath(id)) };
  const gz = compressedPaths(store, id).nfl;
  return existsSync(gz) ? { gzip: true, bytes: readFileSync(gz) } : undefined;
}

/**
 * The durable verification queue (T-061): every run the relay closes is written to the
 * database's verify_jobs before its re-run, so a restart resumes the verification of a finished
 * run instead of voiding it. The re-runs themselves go through `resim` (the worker pool on the
 * server); when one is judged, its log and sheets are compressed and the job is done.
 */
export class VerifyQueue {
  #store: RunStore;
  #options: VerifyOptions;
  #inFlight = new Set<Promise<unknown>>();
  #closed = false;

  constructor(store: RunStore, options: VerifyOptions = {}) {
    this.#store = store;
    this.#options = options;
  }

  /** The runs whose verification a previous process left unfinished. */
  stored(): string[] {
    return (this.#store.db.prepare("SELECT run_id FROM verify_jobs ORDER BY created_at, run_id").all() as { run_id: string }[]).map((r) => r.run_id);
  }

  /** Persists the job and starts it. */
  enqueue(finished: FinishedRun): Promise<RunRecord | undefined> {
    this.#store.db
      .prepare("INSERT INTO verify_jobs (run_id, finished, created_at) VALUES (?, ?, ?) ON CONFLICT (run_id) DO UPDATE SET finished = excluded.finished")
      .run(finished.id, JSON.stringify(finished), new Date().toISOString());
    return this.#start(finished);
  }

  /** Starts every stored job again (call after RunStore.recoverPending skipped them). */
  resume(): void {
    const rows = this.#store.db.prepare("SELECT run_id, finished FROM verify_jobs ORDER BY created_at, run_id").all() as { run_id: string; finished: string }[];
    for (const row of rows) {
      const finished = JSON.parse(row.finished) as FinishedRun;
      this.#store.adopt(finished.id);
      void this.#start(finished);
    }
  }

  #start(finished: FinishedRun): Promise<RunRecord | undefined> {
    const job = (async () => {
      try {
        const record = await verifyRun(finished, this.#store, this.#options);
        if (this.#closed) return record;
        compressLogs(this.#store, finished.id);
        this.#store.db.prepare("DELETE FROM verify_jobs WHERE run_id = ?").run(finished.id);
        return record;
      } catch (err) {
        if (!this.#closed) console.error(`run ${finished.id}: verification failed:`, err);
        return undefined;
      }
    })();
    this.#inFlight.add(job);
    void job.finally(() => this.#inFlight.delete(job));
    return job;
  }

  /** Lets the re-runs under way finish; nothing new is written after. */
  async close(): Promise<void> {
    await Promise.allSettled([...this.#inFlight]);
    this.#closed = true;
  }
}

function voidOutbox(finished: FinishedRun, reason: string): { kind: "void"; run: VoidRun } {
  return {
    kind: "void",
    run: {
      runId: finished.id,
      room: finished.room,
      practice: finished.practice,
      poolId: finished.poolId,
      rift: finished.rift,
      ...(finished.bell ? { bell: finished.bell, floor: finished.floor } : {}),
      players: finished.players.map((p) => ({ slot: p.slot, character: p.character, wallet: p.wallet })),
      reason,
    },
  };
}
