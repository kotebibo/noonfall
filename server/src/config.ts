// Runtime settings. Everything comes from the environment so the same code runs on a
// developer's machine and in a container without edits.

import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

/** Where the team's Windows machines keep the Godot console binary. */
const DEFAULT_GODOT = "D:/dev/tools/godot/Godot_v4.7.2-stable_win64_console.exe";

/** A path given relative to this file, as an operating-system path. */
function local(relative: string): string {
  return fileURLToPath(new URL(relative, import.meta.url));
}

const gameDir = process.env.GAME_DIR ?? local("../../game/");

/**
 * The server never simulates, but it stamps every log with the version the clients run.
 * Reading it from the simulation keeps one source of truth when the sim lane bumps it.
 */
function readSimVersion(): number {
  const match = /^const SIM_VERSION := (\d+)/m.exec(readFileSync(join(gameDir, "sim", "sim.gd"), "utf8"));
  if (!match) throw new Error("cannot find SIM_VERSION in game/sim/sim.gd");
  return Number(match[1]);
}

export const config = {
  port: Number(process.env.PORT ?? 8787),
  /** Godot binary used to re-run recorded runs (contract C5). */
  godotBin: process.env.GODOT_BIN ?? (existsSync(DEFAULT_GODOT) ? DEFAULT_GODOT : "godot"),
  /** The Godot project: the simulation scripts and the content data. */
  gameDir,
  /** Run logs and run records. Git-ignored. */
  dataDir: process.env.DATA_DIR ?? local("../.data/"),
  /** The exported web build, served at the site root. */
  webDir: process.env.WEB_DIR ?? local("../../build/web/"),
  simVersion: readSimVersion(),
  /** Largest JSON request body accepted. Every body in contract C5 is a few fields. */
  maxBodyBytes: 4096,
  /** Rooms one address may create per minute; 0 switches the limit off. */
  roomsPerMinute: Number(process.env.ROOMS_PER_MINUTE ?? 10),
  /** Behind a proxy the socket address is the proxy's: take the first x-forwarded-for hop instead. */
  trustProxy: process.env.TRUST_PROXY === "1",
  /** A headless re-run that takes longer than this is abandoned and the run rejected. */
  verifyTimeoutMs: Number(process.env.VERIFY_TIMEOUT_MS ?? 60_000),
  /**
   * Added to the timeout for each tick of the log (T-061): a five-player Floor 1 costs about
   * 2.3 ms a tick on average and 12.5 ms at worst, so 8 ms leaves room on a slower machine.
   */
  verifyMsPerTick: Number(process.env.VERIFY_MS_PER_TICK ?? 8),
  /**
   * Persistent headless verifiers (T-061): one per core on the production machine, each a Godot
   * process of about 150 MB. 0 re-runs each log in a process of its own, as the slice did.
   */
  verifyWorkers: Number(process.env.VERIFY_WORKERS ?? 1),
  /**
   * Shared secret the relay HMACs the attempt id with to derive every non-practice seed (T-013).
   * Non-practice `start` refuses when this is empty, in every environment: a dev machine that
   * wants descents sets it explicitly (tests inject their own). Practice rooms are free to run
   * without one because they never lock a character and never record on chain.
   */
  seedSecret: process.env.SEED_SECRET ?? "",
  /**
   * The next season's secret and the first Bell it seeds (C12, T-058). Set both well before that
   * Bell so its commitment, made two Bells ahead, already comes from the new secret.
   */
  seedSecretNext: process.env.SEED_SECRET_NEXT ?? "",
  seedSecretFrom: Number(process.env.SEED_SECRET_FROM ?? 0),
  /**
   * The nightly backup (T-060): the folder it is written to (off when empty), the hour (UTC) it
   * runs at, and the command that ships the folder to object storage (BACKUP_DIR set to it).
   */
  backupDir: process.env.BACKUP_DIR ?? "",
  backupHour: Number(process.env.BACKUP_HOUR ?? 3),
  backupCommand: process.env.BACKUP_COMMAND ?? "",
  /**
   * The key that signs admin requests (T-064), 64 hex: by default the public half of the
   * authority keypair the chain lane reads; this overrides it.
   */
  adminPublicKey: process.env.NOONFALL_ADMIN_PUBKEY ?? "",
};
