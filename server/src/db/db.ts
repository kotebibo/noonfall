// The server database (T-060): one SQLite file on the data volume, through node:sqlite (built
// into Node 24, so no new dependency). It replaces the slice's JSON files for runs and verdicts,
// the chain queue, the Bell record, lobby rooms and accounts. The `.nfl` logs and their sheets
// stay files beside it (they are kept compressed for the life of the characters, T-061).
//
// Migrations are numbered SQL files, applied once each in order and recorded in
// schema_migrations. Every lane keeps its own folder, so no lane edits another's schema:
//
//   net    server/src/db/migrations/      runs, chain jobs, Bells, rooms, accounts
//   chain  server/src/chain/migrations/   (the chain lane's tables)
//   city   server/src/city/migrations/    the shard ledger and the city (C14, C15)
//
// A file is NNNN_name.sql. Lanes are applied in the order above, each lane's files in order, and
// each file in its own transaction: a file that fails rolls back and stops the server.

import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { DatabaseSync } from "node:sqlite";

export type Database = DatabaseSync;

/** The migration folders, by lane, in the order they are applied. */
export interface MigrationSource {
  lane: string;
  dir: string;
}

const src = (relative: string) => fileURLToPath(new URL(relative, import.meta.url));

export const MIGRATION_SOURCES: MigrationSource[] = [
  { lane: "net", dir: src("./migrations/") },
  { lane: "chain", dir: src("../chain/migrations/") },
  { lane: "city", dir: src("../city/migrations/") },
];

const MIGRATION_FILE = /^\d{4}_[a-z0-9_]+\.sql$/;

/** Opens (creating if needed) the database at `path` and applies every pending migration. ":memory:" works too. */
export function openDatabase(path: string, sources: MigrationSource[] = MIGRATION_SOURCES): Database {
  if (path !== ":memory:") mkdirSync(dirname(path), { recursive: true });
  const db = new DatabaseSync(path);
  db.exec("PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL; PRAGMA foreign_keys = ON; PRAGMA busy_timeout = 5000;");
  migrate(db, sources);
  return db;
}

/** Applies the migrations not yet recorded. Returns what it applied, as "lane/name". */
export function migrate(db: Database, sources: MigrationSource[] = MIGRATION_SOURCES): string[] {
  db.exec("CREATE TABLE IF NOT EXISTS schema_migrations (lane TEXT NOT NULL, name TEXT NOT NULL, applied TEXT NOT NULL, PRIMARY KEY (lane, name))");
  const done = new Set((db.prepare("SELECT lane, name FROM schema_migrations").all() as { lane: string; name: string }[]).map((r) => `${r.lane}/${r.name}`));
  const applied: string[] = [];
  const record = db.prepare("INSERT INTO schema_migrations (lane, name, applied) VALUES (?, ?, ?)");
  for (const { lane, dir } of sources) {
    if (!existsSync(dir)) continue;
    for (const name of readdirSync(dir).filter((n) => MIGRATION_FILE.test(n)).sort()) {
      if (done.has(`${lane}/${name}`)) continue;
      const sql = readFileSync(join(dir, name), "utf8");
      db.exec("BEGIN IMMEDIATE");
      try {
        db.exec(sql);
        record.run(lane, name, new Date().toISOString());
        db.exec("COMMIT");
      } catch (err) {
        db.exec("ROLLBACK");
        throw new Error(`migration ${lane}/${name} failed: ${(err as Error).message}`);
      }
      applied.push(`${lane}/${name}`);
    }
  }
  return applied;
}

let savepoints = 0;

/**
 * Runs `fn` inside one transaction: all of it is written or none. Inside another transaction it
 * is a savepoint, so a city service can write several ledger entries and its own tables as one
 * unit (C14 rule 2) and a refusal part-way undoes only its own part.
 */
export function transaction<T>(db: Database, fn: () => T): T {
  if (db.isTransaction) {
    const name = `sp${++savepoints}`;
    db.exec(`SAVEPOINT ${name}`);
    try {
      const out = fn();
      db.exec(`RELEASE ${name}`);
      return out;
    } catch (err) {
      db.exec(`ROLLBACK TO ${name}`);
      db.exec(`RELEASE ${name}`);
      throw err;
    }
  }
  db.exec("BEGIN IMMEDIATE");
  try {
    const out = fn();
    db.exec("COMMIT");
    return out;
  } catch (err) {
    db.exec("ROLLBACK");
    throw err;
  }
}

/**
 * A consistent copy of the live database at `to` (VACUUM INTO), safe while the server writes:
 * the nightly backup takes this file, not the live one (T-060).
 */
export function snapshot(db: Database, to: string): void {
  mkdirSync(dirname(to), { recursive: true });
  rmSync(to, { force: true });
  db.prepare("VACUUM INTO ?").run(to);
}
