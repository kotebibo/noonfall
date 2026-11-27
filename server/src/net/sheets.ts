// Character sheets (contract C9) on the server side. Until the chain lane lands (T-035), the
// Baseline sheets in game/data/baselines.json stand in for sheets read from character accounts.
// A sheet's hash is used in the `.nfl` header (contract C3) and when the relay writes the
// sheets file beside the log for the verifier to re-run against.

import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { config } from "../config.ts";
import { canonicalJson, NflError } from "./nfl.ts";

export type Sheet = Record<string, unknown>;

let baselineCache: Record<string, Sheet> | null = null;

/** The Baseline sheets keyed by id (for example "vanguard_b1"), used by tests and bots. */
export function baselines(): Record<string, Sheet> {
  if (!baselineCache) {
    baselineCache = JSON.parse(readFileSync(join(config.gameDir, "data", "baselines.json"), "utf8")) as Record<string, Sheet>;
  }
  return baselineCache;
}

/** A Baseline sheet by id, or undefined when the id is unknown. */
export function baseline(id: string): Sheet | undefined {
  return Object.hasOwn(baselines(), id) ? baselines()[id] : undefined;
}

/** SHA-256 of canonical_json(sheet) + "#" + sim version (contract C9), as a 32-byte buffer. */
export function sheetHash(sheet: Sheet, simVersion: number = config.simVersion): Buffer {
  if (!sheet || typeof sheet !== "object") throw new NflError("a sheet is an object");
  return createHash("sha256").update(`${canonicalJson(sheet)}#${simVersion}`, "utf8").digest();
}
