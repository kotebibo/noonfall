// Backups of the server's data (T-060): a consistent snapshot of the database (VACUUM INTO, safe
// while the server writes) and a copy of every run's log and sheets, into one folder, which a
// command then ships to object storage. Which storage, and what it costs, is the owner's
// decision, so the upload is whatever BACKUP_COMMAND says (for example
// `rclone sync "$BACKUP_DIR" store:noonfall`), run with BACKUP_DIR set to the folder.
//
//   node src/db/backup.ts backup  --data <DATA_DIR> --to <folder>
//   node src/db/backup.ts restore --from <folder> --data <empty DATA_DIR>
//
// A restore puts the database and the logs back into a data directory that has no database yet;
// the server then starts on it as on its own (the restore drill in docs/TEAM_SETUP.md).

import { execFile } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { join } from "node:path";
import { DatabaseSync } from "node:sqlite";
import { parseArgs, promisify } from "node:util";
import { openDatabase, snapshot, type Database } from "./db.ts";

const run = promisify(execFile);

/** The database file inside a data directory, and the folder of its logs. */
export const DB_FILE = "noonfall.db";
export const RUNS_DIR = "runs";
/** What a log folder holds: the `.nfl` logs (compressed or not) and their sheets. */
const LOG_FILE = /^[0-9a-f]{16}\.(nfl|nfl\.gz|sheets\.json|sheets\.json\.gz)$/;

export interface BackupManifest {
  /** ISO time of the snapshot. */
  at: string;
  /** SHA-256 of the database snapshot. */
  db: string;
  runs: number;
  verdicts: number;
  logs: number;
}

function sha256File(path: string): string {
  return createHash("sha256").update(readFileSync(path)).digest("hex");
}

/**
 * Writes a backup of `db` and the logs under `dataDir` into `to`: the snapshot as noonfall.db,
 * each log and sheets file copied once (a file already there with the same size is kept, so the
 * nightly copy only adds the day's runs), and backup.json describing it.
 */
export function backup(db: Database, dataDir: string, to: string): BackupManifest {
  mkdirSync(join(to, RUNS_DIR), { recursive: true });
  const dbPath = join(to, DB_FILE);
  snapshot(db, dbPath);
  let logs = 0;
  const runsDir = join(dataDir, RUNS_DIR);
  if (existsSync(runsDir)) {
    for (const name of readdirSync(runsDir)) {
      if (!LOG_FILE.test(name)) continue;
      const from = join(runsDir, name);
      const dest = join(to, RUNS_DIR, name);
      const size = statSync(from).size;
      if (!existsSync(dest) || statSync(dest).size !== size) copyFileSync(from, dest);
      logs++;
    }
  }
  const copy = new DatabaseSync(dbPath, { readOnly: true });
  const runs = (copy.prepare("SELECT COUNT(*) AS n FROM runs").get() as { n: number }).n;
  const verdicts = (copy.prepare("SELECT COUNT(*) AS n FROM runs WHERE status != 'pending'").get() as { n: number }).n;
  copy.close();
  const manifest: BackupManifest = { at: new Date().toISOString(), db: sha256File(dbPath), runs, verdicts, logs };
  writeFileSync(join(to, "backup.json"), JSON.stringify(manifest, null, 2));
  return manifest;
}

/** Ships a backup folder with BACKUP_COMMAND (a shell command; BACKUP_DIR holds the folder). */
export async function ship(command: string, folder: string): Promise<void> {
  if (!command) return;
  const shell = process.platform === "win32" ? ["cmd", ["/c", command]] : ["sh", ["-c", command]];
  await run(shell[0] as string, shell[1] as string[], { env: { ...process.env, BACKUP_DIR: folder }, timeout: 30 * 60_000 });
}

/**
 * Puts a backup folder back into `dataDir`, which must not have a database yet (a fresh machine
 * or an emptied volume). Checks the snapshot against its manifest first.
 */
export function restore(from: string, dataDir: string): BackupManifest {
  const manifest = JSON.parse(readFileSync(join(from, "backup.json"), "utf8")) as BackupManifest;
  if (sha256File(join(from, DB_FILE)) !== manifest.db) throw new Error("the backup's database does not match its manifest");
  if (existsSync(join(dataDir, DB_FILE))) throw new Error(`${join(dataDir, DB_FILE)} exists: restore into an empty data directory`);
  mkdirSync(join(dataDir, RUNS_DIR), { recursive: true });
  copyFileSync(join(from, DB_FILE), join(dataDir, DB_FILE));
  const logs = join(from, RUNS_DIR);
  if (existsSync(logs)) {
    for (const name of readdirSync(logs)) if (LOG_FILE.test(name)) copyFileSync(join(logs, name), join(dataDir, RUNS_DIR, name));
  }
  return manifest;
}

if (import.meta.main) {
  const { positionals, values } = parseArgs({ allowPositionals: true, options: { data: { type: "string" }, to: { type: "string" }, from: { type: "string" } } });
  const [action] = positionals;
  if (action === "backup" && values.data && values.to) {
    const db = openDatabase(join(values.data, DB_FILE));
    console.log(JSON.stringify(backup(db, values.data, values.to)));
    db.close();
  } else if (action === "restore" && values.from && values.data) {
    console.log(JSON.stringify(restore(values.from, values.data)));
  } else {
    console.error("usage: backup.ts backup --data <DATA_DIR> --to <folder> | restore --from <folder> --data <DATA_DIR>");
    process.exit(2);
  }
}
