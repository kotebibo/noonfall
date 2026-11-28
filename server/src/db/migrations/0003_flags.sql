-- Anti-bot groundwork (T-064): flags that hold a clear for review, and each account's histogram
-- of dodge offsets from the re-run (for F1 and F5 in M9).

CREATE TABLE flags (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  run_id TEXT NOT NULL,
  kind TEXT NOT NULL,                -- shared_rows, contribution
  detail TEXT NOT NULL,
  created_at TEXT NOT NULL,
  cleared_at TEXT
);
CREATE INDEX flags_run ON flags (run_id);

CREATE TABLE reactions (
  wallet TEXT NOT NULL,
  bucket INTEGER NOT NULL,           -- signed ticks between a telegraph landing and the dodge
  count INTEGER NOT NULL,
  PRIMARY KEY (wallet, bucket)
);
