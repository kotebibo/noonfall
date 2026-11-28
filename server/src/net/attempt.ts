// T-013: per-attempt seeds and the real-time bound the verifier runs before any chain write.
// The design, in three lines:
//   1. seed       = HMAC-SHA256(SEED_SECRET, "attempt:" + runId)
//   2. commitment = SHA-256(seed), persisted on the run record BEFORE `start` is broadcast
//   3. real-time  = elapsedMs captured on the relay's injected monotonic clock at the moment
//                   the last LIVE row closed (before any T-040 neutral padding), never on the
//                   verifier's own clock reading
//
// The verifier decodes the actual NFL file on disk and tests its header seed and expanded rows
// against the persisted commitment, the live tick allowance and the rift's known limit. A log
// that was replayed from another attempt, or a file with more ticks than the live time span
// could fit, fails here and is marked void: the chain write is `abandon_descent` only, so the
// character unlocks without a `record_descent` fit for a fraudulent attempt.
//
// Kept in its own file so the delta touches no code outside the net lane and so the pure checks
// can be exercised without pulling in the rest of the relay or the chain seam.

import { createHash, createHmac, timingSafeEqual } from "node:crypto";
import { config } from "../config.ts";
import { TICK_RATE } from "./nfl.ts";

/** The HMAC input prefix the design nails down: "attempt:" + runId, nothing else. */
export const SEED_DOMAIN = "attempt:";

/** HMAC-SHA256(SEED_SECRET, "attempt:" + runId). Returns a 32-byte Buffer. */
export function deriveAttemptSeed(secret: string, runId: string): Buffer {
  if (!secret) throw new Error("deriveAttemptSeed: SEED_SECRET is empty");
  return createHmac("sha256", secret).update(`${SEED_DOMAIN}${runId}`, "utf8").digest();
}

/** SHA-256 of the raw seed bytes. Persisted beside the run record before `start` goes out. */
export function seedCommitment(seed: Uint8Array): Buffer {
  return createHash("sha256").update(seed).digest();
}

/** The live span the relay captured at the moment the last client-driven tick closed. */
export interface LiveSpan {
  /** The run's attempt id, equal to its runId: the HMAC binds the seed to it. */
  attemptId: string;
  /** The persisted SHA-256(seed) commitment, as 64 hex characters. */
  seedCommit: string;
  /** Ticks closed while at least one slot was connected: the live prefix of the log. */
  liveTicks: number;
  /** Monotonic milliseconds from `start` to the close of the last live tick. */
  elapsedMs: number;
  /**
   * How the relay closed the log. Only an abandoned run may be padded with a neutral tail
   * (T-040); an honest "over" run never grows past its live prefix.
   */
  reason: "over" | "abandoned";
}

/** What the rift allows the relay to pad out to with neutral rows (T-040). */
export interface RiftBound {
  /** The rift number the run was started in: must match the log header exactly. */
  number: number;
  /** time_limit (plus the spoils window for a sealed rift), in ticks. */
  ticks: number;
}

/** The decoded NFL file the verifier reads from disk and feeds to the bound check. */
export interface DecodedLog {
  /** The exact 32 header seed bytes the relay wrote. */
  headerSeed: Uint8Array;
  /** The rift number from the log header, compared byte-for-byte to the room's rift (T-013). */
  rift: number;
  /** Bytes per row (players * 4). */
  rowSize: number;
  /** Expanded rows, already run-length decoded. */
  rows: Uint8Array;
  /** Number of ticks the log encodes (rows.length / rowSize). */
  ticks: number;
}

/**
 * The attempt bound check. Reads the decoded NFL file and the live span the relay captured
 * before any padding, returning the reason the run is not eligible for a chain write, or
 * undefined when it is.
 *
 * - Commitment: SHA-256(headerSeed) must equal the persisted seedCommit. When SEED_SECRET is
 *   available (always in production, always in tests that inject one), headerSeed must also be
 *   exactly HMAC(secret, "attempt:" + attemptId): the commitment plus the HMAC catch both a
 *   swapped-log and a swapped-commitment attack.
 * - Real-time: liveTicks * 1000 / 30 must not exceed elapsedMs. The verifier does not add any
 *   slack: a client that cannot hold the relay's pace drops frames, it never gets ahead.
 * - Padding allowance: ticks in the decoded log may exceed liveTicks only for an entirely-zero
 *   suffix (every byte of every suffix row is 0), and the total ticks never exceed the rift's
 *   known limit. The suffix is the T-040 neutral tail; any non-zero byte past liveTicks means
 *   the file was tampered with.
 */
export function checkAttemptBound(span: LiveSpan, log: DecodedLog, rift: RiftBound): string | undefined {
  if (!span.attemptId) return "the run record has no attempt id";
  if (!span.seedCommit || span.seedCommit.length !== 64) return "the run record has no seed commitment";
  if (log.headerSeed.length !== 32) return "the log header seed is not 32 bytes";
  if (!Number.isInteger(span.liveTicks) || span.liveTicks < 0) return "the run record has a malformed live tick count";
  if (!Number.isFinite(span.elapsedMs)) return "the run record has a malformed elapsed reading";

  const commit = seedCommitment(log.headerSeed).toString("hex");
  if (commit !== span.seedCommit) return "the log's header seed does not match the attempt commitment";

  if (config.seedSecret.length > 0) {
    const expected = deriveAttemptSeed(config.seedSecret, span.attemptId);
    const header = Buffer.from(log.headerSeed.buffer, log.headerSeed.byteOffset, log.headerSeed.byteLength);
    if (expected.length !== header.length || !timingSafeEqual(expected, header)) return "the log's header seed is not the HMAC of this attempt's id";
  }

  if (log.rift !== rift.number) return `the log header rift ${log.rift} does not match the attempt's rift ${rift.number}`;

  return checkLiveSpan(span, log, rift.ticks);
}

/**
 * The real-time half of the bound, shared by attempts and Bell descents (whose seeds are checked
 * against the Bell instead, C12): the live prefix could have been played in the time that
 * passed, the file holds at least that prefix, never more than `limit` ticks, and only an
 * abandoned run carries a neutral tail past it.
 */
export function checkLiveSpan(span: Pick<LiveSpan, "liveTicks" | "elapsedMs" | "reason">, log: DecodedLog, limit: number): string | undefined {
  if (!Number.isInteger(span.liveTicks) || span.liveTicks < 0) return "the run record has a malformed live tick count";
  if (!Number.isFinite(span.elapsedMs)) return "the run record has a malformed elapsed reading";
  if (span.elapsedMs < 0) return "the live elapsed reading went backwards";
  const minLiveMs = Math.floor((span.liveTicks * 1000) / TICK_RATE);
  if (span.elapsedMs < minLiveMs) {
    return `the log holds ${span.liveTicks} live ticks but only ${span.elapsedMs} ms elapsed since the seed was issued`;
  }

  // A truncated log cannot claim more live ticks than it actually holds. The relay writes the
  // live prefix straight into the file, so the on-disk tick count is always >= liveTicks for an
  // honest run; a shorter file means rows were stripped after the fact.
  if (log.ticks < span.liveTicks) return `the log holds ${log.ticks} ticks but the live prefix was ${span.liveTicks}`;

  if (log.ticks > limit) return `the log holds ${log.ticks} ticks but the rift's limit is ${limit} ticks`;

  // Only an abandoned run may carry a T-040 neutral tail past the live prefix. An "over" run
  // ends on the client's own claim, so any extra ticks past liveTicks were not paced live and
  // must not be accepted. A handful of live grace rows the relay closes while waiting for the
  // last slot's "over" are part of the live prefix (liveTicks is frozen at #end, not at the
  // first claim), so they do not trigger this check for an honest capped run.
  if (log.ticks > span.liveTicks) {
    if (span.reason !== "abandoned") return `the log holds ${log.ticks} ticks past a live prefix of ${span.liveTicks} for an "over" run`;
    for (let t = span.liveTicks; t < log.ticks; t++) {
      const start = t * log.rowSize;
      for (let i = 0; i < log.rowSize; i++) {
        if (log.rows[start + i] !== 0) {
          return `tick ${t + 1} is past the live prefix but is not entirely neutral`;
        }
      }
    }
  }

  return undefined;
}
