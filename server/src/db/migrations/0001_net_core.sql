-- The net lane's first tables (T-060): runs and their verdicts, the characters in each run, the
-- chain recording queue, the Bell record, lobby rooms and accounts. A run's whole record (C5
-- GET /api/runs/:id) is kept as JSON; the columns beside it are what queries select on.

CREATE TABLE runs (
  id TEXT PRIMARY KEY,
  status TEXT NOT NULL,              -- pending, verified, rejected, void
  practice INTEGER,                  -- 1, 0, or NULL for a slice-era record
  bell INTEGER NOT NULL DEFAULT 0,   -- 0 for a rift run
  started_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  record TEXT NOT NULL
);
CREATE INDEX runs_status ON runs (status);
CREATE INDEX runs_bell ON runs (bell);

-- Which characters each run carried, so a character's runs (and logs) can be found (T-061, T-063).
CREATE TABLE run_characters (
  run_id TEXT NOT NULL REFERENCES runs (id) ON DELETE CASCADE,
  slot INTEGER NOT NULL,
  character TEXT NOT NULL,
  wallet TEXT NOT NULL,
  PRIMARY KEY (run_id, slot)
);
CREATE INDEX run_characters_character ON run_characters (character);

-- The chain recording queue (C5): one job per run until it is written.
CREATE TABLE chain_jobs (
  run_id TEXT PRIMARY KEY,
  kind TEXT NOT NULL,                -- verified or void
  run TEXT NOT NULL,                 -- the VerifiedRun or VoidRun, JSON
  attempts INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  updated_at TEXT NOT NULL
);

-- The Bell record (C12, T-058): one row per Bell from the server's first.
CREATE TABLE bells (
  bell INTEGER PRIMARY KEY,
  record TEXT NOT NULL
);

-- Lobby rooms (C4, C5): party posts outlive a restart; a running room does not (its run is void).
CREATE TABLE rooms (
  code TEXT PRIMARY KEY,
  bell INTEGER,                      -- NULL for a rift room
  made_at INTEGER NOT NULL,          -- ms on the server's wall clock: posts start in this order
  room TEXT NOT NULL                 -- the room with its players and their tokens, JSON
);

-- Every wallet that has acted on the server, and when (T-060). Sessions are the chain lane's.
CREATE TABLE accounts (
  wallet TEXT PRIMARY KEY,
  first_seen TEXT NOT NULL,
  last_seen TEXT NOT NULL
);
