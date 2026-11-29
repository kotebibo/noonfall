-- The program's events, indexed (C5, T-175): one row per event of each confirmed transaction, in
-- order, so GET /api/characters/:asset/history and GET /api/epitaphs answer without walking RPC
-- history; the cursor is the newest transaction indexed, so a restart backfills the gap from it.
CREATE TABLE chain_events (
  seq INTEGER PRIMARY KEY AUTOINCREMENT,
  signature TEXT NOT NULL,
  idx INTEGER NOT NULL,
  slot INTEGER NOT NULL,
  ts INTEGER,
  name TEXT NOT NULL,
  asset TEXT,
  data TEXT NOT NULL,
  UNIQUE (signature, idx)
);
CREATE INDEX chain_events_asset ON chain_events (asset, seq);

CREATE TABLE chain_index_cursor (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  signature TEXT NOT NULL
);

CREATE TABLE epitaphs (
  asset TEXT PRIMARY KEY,
  name TEXT,
  race TEXT,
  class TEXT,
  level INTEGER NOT NULL,
  cause TEXT,
  tick INTEGER NOT NULL,
  input_hash TEXT NOT NULL,
  died_ts INTEGER
);
CREATE INDEX epitaphs_wall ON epitaphs (level DESC, died_ts DESC, asset);
