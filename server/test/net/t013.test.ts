// T-013: per-attempt seeds (HMAC), the commitment persisted before `start`, and the real-time
// bound the verifier runs before any chain write.
//
// Two groups of tests:
//
// 1. Pure checks (no relay, no resim): deriveAttemptSeed, seedCommitment, checkAttemptBound on
//    a hand-built DecodedLog. These stay honest: they don't rely on the T-038 relay surface.
//
// 2. Regression via verifyRun with a fake seam (and a fake resim): a replayed log whose header
//    seed is from another attempt, and a too-fast log that holds more ticks than wall time let
//    the live span hold. Both must land as void, must not trigger `onRunVerified`, and must
//    unlock the characters through `onRunVoid`. These tests rebuild a FinishedRun by hand (so
//    the test does not depend on the still-in-flight T-038 relay or the T-040 chain queue).
//
// The integration tests expect `seam()`-style accessor (T-038 descent.ts). If a test platform
// has only T-038's staged snapshot and not yet the resolved imports, the integration block is
// skipped with a diagnostic; the pure checks always run.

import assert from "node:assert/strict";
import { createHmac, randomBytes } from "node:crypto";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { config } from "../../src/config.ts";
import {
  checkAttemptBound,
  deriveAttemptSeed,
  seedCommitment,
  SEED_DOMAIN,
  type DecodedLog,
  type LiveSpan,
  type RiftBound,
} from "../../src/net/attempt.ts";
import { encode, TICK_RATE, type NflLog } from "../../src/net/nfl.ts";

const SECRET = "test-secret-" + randomBytes(8).toString("hex");

function withSecret<T>(fn: () => T): T {
  const prev = config.seedSecret;
  (config as unknown as { seedSecret: string }).seedSecret = SECRET;
  try {
    return fn();
  } finally {
    (config as unknown as { seedSecret: string }).seedSecret = prev;
  }
}

/** A single-slot log of `ticks` ticks whose first `liveTicks` rows are non-zero and the rest neutral. */
function buildDecoded(seed: Uint8Array, ticks: number, liveTicks: number, players = 1): DecodedLog {
  const rowSize = players * 4;
  const rows = Buffer.alloc(ticks * rowSize);
  for (let t = 0; t < liveTicks; t++) rows[t * rowSize] = 1; // make live rows non-zero in a legal byte
  return { headerSeed: seed, rift: 0, rowSize, rows, ticks };
}

const SPAN_OK: LiveSpan = { attemptId: "", seedCommit: "", liveTicks: 30, elapsedMs: 1000, reason: "over" };
const RIFT_BOUND: RiftBound = { number: 0, ticks: 5400 };

test("T-013: domain is exactly 'attempt:' and the seed is HMAC-SHA256(secret, domain||runId)", () => {
  assert.equal(SEED_DOMAIN, "attempt:");
  const runId = "0123456789abcdef";
  const expected = createHmac("sha256", SECRET).update(`attempt:${runId}`).digest();
  assert.deepEqual(deriveAttemptSeed(SECRET, runId), expected);
});

test("T-013: deriveAttemptSeed refuses an empty secret (fail-closed, no silent randomness)", () => {
  assert.throws(() => deriveAttemptSeed("", "0123456789abcdef"), /SEED_SECRET/);
});

test("T-013: seedCommitment is SHA-256 of the raw seed bytes", () => {
  const seed = deriveAttemptSeed(SECRET, "abcd" + "0".repeat(12));
  const commit = seedCommitment(seed);
  assert.equal(commit.length, 32);
  // The commitment of two different seeds differs.
  const other = deriveAttemptSeed(SECRET, "ffff" + "0".repeat(12));
  assert.notDeepEqual(seedCommitment(other), commit);
});

test("T-013: checkAttemptBound accepts a log whose decoded header, commitment and live span agree", () => {
  withSecret(() => {
    const attemptId = "1111" + "a".repeat(12);
    const seed = deriveAttemptSeed(SECRET, attemptId);
    const commit = seedCommitment(seed).toString("hex");
    const span: LiveSpan = { attemptId, seedCommit: commit, liveTicks: 30, elapsedMs: 1000, reason: "over" };
    const decoded = buildDecoded(seed, 30, 30);
    assert.equal(checkAttemptBound(span, decoded, RIFT_BOUND), undefined);
    assert.ok(checkAttemptBound(span, { ...decoded, rift: 1 }, RIFT_BOUND));
    assert.ok(checkAttemptBound(span, buildDecoded(seed, 29, 29), RIFT_BOUND));
  });
});

test("T-013: a swapped header seed fails the commitment check even when the HMAC check is bypassed", () => {
  // Scenario: an attacker replaces the log file with one whose header seed is from a different
  // attempt. The commitment bound to this run no longer matches, so the check refuses.
  const attemptId = "2222" + "b".repeat(12);
  const stolen = deriveAttemptSeed(SECRET, "9999" + "c".repeat(12));
  const commit = seedCommitment(deriveAttemptSeed(SECRET, attemptId)).toString("hex");
  const span: LiveSpan = { attemptId, seedCommit: commit, liveTicks: 30, elapsedMs: 1000, reason: "over" };
  const decoded = buildDecoded(stolen, 30, 30);
  const refusal = checkAttemptBound(span, decoded, RIFT_BOUND);
  assert.match(refusal ?? "", /does not match the attempt commitment/);
});

test("T-013: HMAC check catches a log + commitment pair forged from another secret", () => {
  withSecret(() => {
    // The attacker computed a commitment honestly over their own HMAC, but with the wrong secret.
    const attemptId = "3333" + "d".repeat(12);
    const forgedSeed = createHmac("sha256", "other-secret").update(`attempt:${attemptId}`).digest();
    const commit = seedCommitment(forgedSeed).toString("hex");
    const span: LiveSpan = { attemptId, seedCommit: commit, liveTicks: 30, elapsedMs: 1000, reason: "over" };
    const decoded = buildDecoded(forgedSeed, 30, 30);
    const refusal = checkAttemptBound(span, decoded, RIFT_BOUND);
    assert.match(refusal ?? "", /HMAC of this attempt's id/);
  });
});

test("T-013: a too-fast live span (ticks exceed wall time) is refused", () => {
  withSecret(() => {
    const attemptId = "4444" + "e".repeat(12);
    const seed = deriveAttemptSeed(SECRET, attemptId);
    const commit = seedCommitment(seed).toString("hex");
    // Claim 30 minutes of live ticks but only 1 s on the monotonic clock.
    const liveTicks = 30 * 60 * TICK_RATE;
    const span: LiveSpan = { attemptId, seedCommit: commit, liveTicks, elapsedMs: 1000, reason: "over" };
    const decoded = buildDecoded(seed, liveTicks, liveTicks);
    const refusal = checkAttemptBound(span, decoded, { number: 0, ticks: liveTicks });
    assert.match(refusal ?? "", /live ticks/);
  });
});

test("T-013: an entirely-zero neutral suffix after the live prefix is allowed, bounded by the rift", () => {
  withSecret(() => {
    const attemptId = "5555" + "f".repeat(12);
    const seed = deriveAttemptSeed(SECRET, attemptId);
    const commit = seedCommitment(seed).toString("hex");
    const live = 60;
    const total = 5400;
    const span: LiveSpan = { attemptId, seedCommit: commit, liveTicks: live, elapsedMs: 2000, reason: "abandoned" };
    const decoded = buildDecoded(seed, total, live);
    assert.equal(checkAttemptBound(span, decoded, { number: 0, ticks: total }), undefined);
    // A non-zero byte inside the suffix is refused.
    decoded.rows[(live + 10) * decoded.rowSize + 1] = 0x7f;
    const refusal = checkAttemptBound(span, decoded, { number: 0, ticks: total });
    assert.match(refusal ?? "", /past the live prefix/);
  });
});

test("T-013: a log that exceeds the rift's tick limit is refused even if its suffix is neutral", () => {
  withSecret(() => {
    const attemptId = "6666" + "a".repeat(12);
    const seed = deriveAttemptSeed(SECRET, attemptId);
    const commit = seedCommitment(seed).toString("hex");
    const live = 10;
    const decoded = buildDecoded(seed, 100, live);
    const span: LiveSpan = { attemptId, seedCommit: commit, liveTicks: live, elapsedMs: 1000, reason: "over" };
    const refusal = checkAttemptBound(span, decoded, { number: 0, ticks: 50 });
    assert.match(refusal ?? "", /rift's limit/);
  });
});

test("T-013: a missing attemptId or commitment is refused (defence in depth)", () => {
  const seed = Buffer.alloc(32);
  const decoded = buildDecoded(seed, 10, 10);
  assert.match(
    checkAttemptBound({ ...SPAN_OK, attemptId: "" }, decoded, RIFT_BOUND) ?? "",
    /no attempt id/,
  );
  assert.match(
    checkAttemptBound({ ...SPAN_OK, attemptId: "x".repeat(16), seedCommit: "" }, decoded, RIFT_BOUND) ?? "",
    /no seed commitment/,
  );
});

// ---- Integration via verifyRun with a fake seam ----
//
// These exercise the whole T-013 pipeline: decode the actual file on disk, run the pre-chain
// bound check, and prove that a refusal takes the void path AND unlocks through `onRunVoid`
// without ever reaching `onRunVerified`. They read the T-038 descent seam through dynamic
// import so the suite still runs when only the pure checks are compilable.

async function loadT038Harness(): Promise<null | {
  verifyRun: typeof import("../../src/net/verify.ts")["verifyRun"];
  setChainSeam: (next: unknown) => void;
  resetChainSeam?: () => void;
  RunStore: typeof import("../../src/net/runs.ts")["RunStore"];
}> {
  try {
    const descent: Record<string, unknown> = await import("../../src/net/descent.ts");
    const { verifyRun } = await import("../../src/net/verify.ts");
    const { RunStore } = await import("../../src/net/runs.ts");
    const setChainSeam = descent.setChainSeam as (next: unknown) => void;
    const resetChainSeam = descent.resetChainSeam as (() => void) | undefined;
    if (!setChainSeam) return null;
    return { verifyRun, setChainSeam, resetChainSeam, RunStore };
  } catch {
    return null;
  }
}

/** Builds and writes a valid NFL log for an attempt, returning its on-disk paths and header details. */
function writeLog(dir: string, id: string, seed: Uint8Array, rift: number, players: number, ticks: number, liveTicks: number) {
  const sheet = { race: "human", class: "vanguard", level: 1 };
  const sheets = Array.from({ length: players }, () => sheet);
  const rowSize = players * 4;
  const rows = Buffer.alloc(ticks * rowSize);
  for (let t = 0; t < liveTicks; t++) rows[t * rowSize] = 1;
  // We need one 32-byte sheet hash per slot; any 32 bytes satisfy the encoder.
  const sheetHashes = sheets.map(() => Buffer.alloc(32, 7));
  const log: NflLog = { simVersion: config.simVersion, seed: Buffer.from(seed), rift, sheetHashes, rows };
  const nflPath = join(dir, `${id}.nfl`);
  const sheetsPath = join(dir, `${id}.sheets.json`);
  writeFileSync(nflPath, encode(log));
  writeFileSync(sheetsPath, JSON.stringify(sheets));
  return { nflPath, sheetsPath, sheets };
}

test("T-013 integration: a replayed log from another attempt is void and unlocks via onRunVoid", async () => {
  const harness = await loadT038Harness();
  if (!harness) {
    console.warn("T-013 integration: skipping - the T-038 descent seam is not yet resolvable on this branch");
    return;
  }
  const dir = mkdtempSync(join(tmpdir(), "t013-replay-"));
  await withSecret(async () => {
    const attemptId = "a1a1" + "f".repeat(12);
    const otherAttemptId = "b2b2" + "f".repeat(12);
    const stolen = deriveAttemptSeed(SECRET, otherAttemptId);
    const commit = seedCommitment(deriveAttemptSeed(SECRET, attemptId)).toString("hex");
    const { nflPath, sheetsPath, sheets } = writeLog(dir, attemptId, stolen, 0, 1, 30, 30);

    const store = new harness.RunStore(dir);
    store.save({
      id: attemptId, room: "ABCD", status: "pending", rift: 0, practice: false,
      seed: Buffer.from(stolen).toString("hex"), seedCommit: commit,
      players: [{ slot: 0, name: "Brannoc", character: "ASSET_A", wallet: "WALLET_A" }],
      sheets, startedAt: new Date().toISOString(),
    });

    const verifiedCalls: unknown[] = [];
    const voidCalls: unknown[] = [];
    harness.setChainSeam({
      sessionWallet: () => undefined,
      checkCharacter: async () => { throw new Error("not called"); },
      beginDescent: async () => [],
      onRunVerified: async (r: unknown) => { verifiedCalls.push(r); return ["SIG_VERIFIED"]; },
      onRunVoid: async (r: unknown) => { voidCalls.push(r); return ["SIG_UNLOCK"]; },
    });

    try {
      const record = await harness.verifyRun({
        id: attemptId, room: "ABCD", nflPath, sheetsPath,
        inputHash: "00".repeat(32), seed: Buffer.from(stolen).toString("hex"),
        seedCommit: commit, liveTicks: 30, elapsedMs: 1500,
        rift: 0, practice: false,
        players: [{ slot: 0, name: "Brannoc", character: "ASSET_A", wallet: "WALLET_A" }],
        sheets, ticks: 30, reason: "over",
        claims: [{ slot: 0, tick: 30, outcome: "clear" }], hashes: [],
      }, store);
      assert.equal(record.status, "void", "a replayed log must be void");
      assert.match(record.reason ?? "", /attempt commitment|HMAC/);
      assert.equal(verifiedCalls.length, 0, "a replayed log must not be recorded on chain");
      assert.equal(voidCalls.length, 1, "the character must still unlock via onRunVoid");
    } finally {
      harness.resetChainSeam?.();
    }
  });
});

test("T-013 integration: a too-fast log is void and unlocks via onRunVoid; onRunVerified is never called", async () => {
  const harness = await loadT038Harness();
  if (!harness) {
    console.warn("T-013 integration: skipping - the T-038 descent seam is not yet resolvable on this branch");
    return;
  }
  const dir = mkdtempSync(join(tmpdir(), "t013-fast-"));
  await withSecret(async () => {
    const attemptId = "c3c3" + "f".repeat(12);
    const seed = deriveAttemptSeed(SECRET, attemptId);
    const commit = seedCommitment(seed).toString("hex");
    // Claim far more live ticks than the relay's monotonic clock allowed.
    const liveTicks = 5400;
    const { nflPath, sheetsPath, sheets } = writeLog(dir, attemptId, seed, 0, 1, liveTicks, liveTicks);

    const store = new harness.RunStore(dir);
    store.save({
      id: attemptId, room: "ABCD", status: "pending", rift: 0, practice: false,
      seed: Buffer.from(seed).toString("hex"), seedCommit: commit,
      players: [{ slot: 0, name: "Brannoc", character: "ASSET_A", wallet: "WALLET_A" }],
      sheets, startedAt: new Date().toISOString(),
    });

    const verifiedCalls: unknown[] = [];
    const voidCalls: unknown[] = [];
    harness.setChainSeam({
      sessionWallet: () => undefined,
      checkCharacter: async () => { throw new Error("not called"); },
      beginDescent: async () => [],
      onRunVerified: async (r: unknown) => { verifiedCalls.push(r); return ["SIG_VERIFIED"]; },
      onRunVoid: async (r: unknown) => { voidCalls.push(r); return ["SIG_UNLOCK"]; },
    });

    try {
      const record = await harness.verifyRun({
        id: attemptId, room: "ABCD", nflPath, sheetsPath,
        inputHash: "00".repeat(32), seed: Buffer.from(seed).toString("hex"),
        seedCommit: commit, liveTicks, elapsedMs: 1000,
        rift: 0, practice: false,
        players: [{ slot: 0, name: "Brannoc", character: "ASSET_A", wallet: "WALLET_A" }],
        sheets, ticks: liveTicks, reason: "over",
        claims: [{ slot: 0, tick: liveTicks, outcome: "clear" }], hashes: [],
      }, store);
      assert.equal(record.status, "void", "a too-fast log must be void");
      assert.match(record.reason ?? "", /live ticks/);
      assert.equal(verifiedCalls.length, 0, "a too-fast log must not be recorded on chain");
      assert.equal(voidCalls.length, 1, "the character must still unlock via onRunVoid");
    } finally {
      harness.resetChainSeam?.();
    }
  });
});
