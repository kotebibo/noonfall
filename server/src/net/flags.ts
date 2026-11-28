// Anti-bot groundwork (T-064, design: Anti-bot and Anti-collusion). The parts that protect the
// pools already live:
//
//   F4  an input hash already in a pool is refused (a copied log: rejected, never ranks); two
//       logs of a pool sharing 95% of their non-neutral rows are flagged
//   idle  a staked run whose result has `idle` true is rejected (C5 as amended for M2)
//   floor every member of a staked party must make at least 100 / (4 x party size) percent of
//       the party's contribution (damage dealt, healing given, damage blocked; C11), else flagged
//
// A flag holds a clear for review (the run is recorded, deaths and XP stand, but it does not
// rank) and never changes a character alone. Per account the server keeps the histogram of
// dodge offsets the re-run reports (C11 `reactions`, once the sim writes it), so F1 and F5 can be
// computed in M9. The thresholds are guesses until real logs exist.
//
// Flags are listed at GET /api/admin/flags for a request signed by the authority key.

import { createPublicKey, verify } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";
import { gunzipSync } from "node:zlib";
import type { IncomingMessage } from "node:http";
import { config } from "../config.ts";
import type { Database } from "../db/db.ts";
import { decode, RECORD_SIZE } from "./nfl.ts";

/** Two logs of a pool sharing this share of their non-neutral rows, tick for tick, are flagged (F4). */
export const SHARED_ROWS = 0.95;
/** Dodge offsets are kept in buckets of this many ticks, from -BUCKETS to +BUCKETS. */
export const REACTION_BUCKET_TICKS = 1;
export const REACTION_BUCKETS = 30;

export interface Flag {
  id: number;
  runId: string;
  kind: "shared_rows" | "contribution";
  detail: string;
  created: string;
}

/** The share of the party's contribution each member must make: 100 / (4 x party size) percent. */
export function contributionFloor(partySize: number): number {
  return 1 / (4 * partySize);
}

/** A delver's contribution (C11): damage dealt, healing given and damage blocked, in HP. */
function contributionOf(delver: unknown): number {
  const c = (delver as { contribution?: { damage?: unknown; healing?: unknown; blocked?: unknown } }).contribution;
  if (!c) return 0;
  const n = (v: unknown) => (typeof v === "number" && Number.isFinite(v) ? v : 0);
  return n(c.damage) + n(c.healing) + n(c.blocked);
}

/** The slots of a party below the contribution floor, or [] when the result has no contributions. */
export function belowFloor(delvers: unknown[] | undefined): number[] {
  if (!delvers || delvers.length < 2) return [];
  if (!delvers.some((d) => (d as { contribution?: unknown }).contribution)) return [];
  const each = delvers.map(contributionOf);
  const total = each.reduce((a, b) => a + b, 0);
  if (total <= 0) return [];
  const floor = contributionFloor(delvers.length);
  return each.flatMap((c, slot) => (c / total < floor ? [slot] : []));
}

/**
 * The share of ticks at which two logs hold the same row, over the ticks where either is not
 * neutral: two parties that stood still are not copies of each other. 0 for logs of different
 * party sizes.
 */
export function sharedRows(a: Uint8Array, b: Uint8Array, rowSize: number): number {
  const ticks = Math.min(a.length, b.length) / rowSize;
  let counted = 0;
  let same = 0;
  for (let t = 0; t < ticks; t++) {
    let neutral = true;
    let equal = true;
    for (let k = t * rowSize; k < (t + 1) * rowSize; k++) {
      if (a[k] !== 0 || b[k] !== 0) neutral = false;
      if (a[k] !== b[k]) equal = false;
    }
    if (neutral) continue;
    counted++;
    if (equal) same++;
  }
  return counted === 0 ? 0 : same / counted;
}

/** A log's expanded rows, from the plain `.nfl` or its compressed copy. */
export function rowsOf(nflPath: string): { rows: Buffer; rowSize: number } | undefined {
  try {
    const bytes = existsSync(nflPath) ? readFileSync(nflPath) : existsSync(`${nflPath}.gz`) ? gunzipSync(readFileSync(`${nflPath}.gz`)) : undefined;
    if (!bytes) return undefined;
    const log = decode(bytes);
    return { rows: Buffer.from(log.rows), rowSize: log.sheetHashes.length * RECORD_SIZE };
  } catch {
    return undefined;
  }
}

export class Flags {
  #db: Database;

  constructor(db: Database) {
    this.#db = db;
  }

  raise(runId: string, kind: Flag["kind"], detail: string): void {
    this.#db.prepare("INSERT INTO flags (run_id, kind, detail, created_at) VALUES (?, ?, ?, ?)").run(runId, kind, detail, new Date().toISOString());
  }

  list(): Flag[] {
    return (this.#db.prepare("SELECT id, run_id, kind, detail, created_at FROM flags ORDER BY id").all() as { id: number; run_id: string; kind: Flag["kind"]; detail: string; created_at: string }[]).map((r) => ({
      id: r.id,
      runId: r.run_id,
      kind: r.kind,
      detail: r.detail,
      created: r.created_at,
    }));
  }

  /** The other judged runs of a pool: their ids and input hashes, from the run records. */
  poolRuns(poolId: string, except: string): { id: string; inputHash?: string }[] {
    const rows = this.#db.prepare("SELECT id, record FROM runs WHERE id != ? AND status IN ('verified', 'rejected')").all(except) as { id: string; record: string }[];
    return rows.flatMap((r) => {
      const record = JSON.parse(r.record) as { poolId?: string; inputHash?: string };
      return record.poolId === poolId ? [{ id: r.id, inputHash: record.inputHash }] : [];
    });
  }

  /**
   * Adds a run's dodge offsets to each player's histogram: delver entries may carry
   * `reactions` (C11, from the re-run's telegraph events: signed ticks between a telegraph's
   * land and the delver's dodge). Nothing is stored while the result has none.
   */
  recordReactions(players: { slot: number; wallet: string }[], delvers: unknown[] | undefined): number {
    let added = 0;
    const bump = this.#db.prepare("INSERT INTO reactions (wallet, bucket, count) VALUES (?, ?, 1) ON CONFLICT (wallet, bucket) DO UPDATE SET count = count + 1");
    for (const d of delvers ?? []) {
      const delver = d as { slot?: unknown; reactions?: unknown };
      const wallet = players.find((p) => p.slot === delver.slot)?.wallet;
      if (!wallet || !Array.isArray(delver.reactions)) continue;
      for (const offset of delver.reactions) {
        if (typeof offset !== "number" || !Number.isInteger(offset)) continue;
        const bucket = Math.max(-REACTION_BUCKETS, Math.min(REACTION_BUCKETS, Math.floor(offset / REACTION_BUCKET_TICKS)));
        bump.run(wallet, bucket);
        added++;
      }
    }
    return added;
  }

  reactions(wallet: string): Record<number, number> {
    const out: Record<number, number> = {};
    for (const r of this.#db.prepare("SELECT bucket, count FROM reactions WHERE wallet = ? ORDER BY bucket").all(wallet) as { bucket: number; count: number }[]) out[r.bucket] = r.count;
    return out;
  }
}

/** The text the authority signs for an admin request (T-064): it is good for 300 s. */
export function adminText(issued: number): string {
  return `Noonfall admin\nissued: ${issued}`;
}

const SPKI_PREFIX = Buffer.from("302a300506032b6570032100", "hex");

/**
 * The authority's ed25519 public key (32 bytes): NOONFALL_ADMIN_PUBKEY (hex) when set, else the
 * second half of the authority keypair the chain lane reads (NOONFALL_AUTHORITY_SECRET or the
 * file at NOONFALL_AUTHORITY_KEYPAIR). Undefined when there is none: the admin routes answer 503.
 */
export function authorityPublicKey(env: NodeJS.ProcessEnv = process.env): Buffer | undefined {
  if (config.adminPublicKey) return Buffer.from(config.adminPublicKey, "hex");
  try {
    const text = env.NOONFALL_AUTHORITY_SECRET ?? (env.NOONFALL_AUTHORITY_KEYPAIR ? readFileSync(env.NOONFALL_AUTHORITY_KEYPAIR, "utf8") : undefined);
    if (!text) return undefined;
    const bytes = JSON.parse(text) as number[];
    return Array.isArray(bytes) && bytes.length === 64 ? Buffer.from(bytes.slice(32)) : undefined;
  } catch {
    return undefined;
  }
}

/** True when the request carries the authority's signature of adminText(issued), issued within 300 s of `nowS`. */
export function adminSigned(req: IncomingMessage, key: Buffer, nowS: number): boolean {
  const issued = Number(req.headers["x-noonfall-issued"]);
  const signature = String(req.headers["x-noonfall-signature"] ?? "");
  if (!Number.isInteger(issued) || Math.abs(nowS - issued) > 300 || !/^[0-9a-f]{128}$/.test(signature)) return false;
  try {
    const publicKey = createPublicKey({ key: Buffer.concat([SPKI_PREFIX, key]), format: "der", type: "spki" });
    return verify(null, Buffer.from(adminText(issued), "utf8"), publicKey, Buffer.from(signature, "hex"));
  } catch {
    return false;
  }
}
