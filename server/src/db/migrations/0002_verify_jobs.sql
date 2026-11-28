-- Finished runs waiting for their headless re-run (T-061). A run whose log was closed is not
-- lost by a restart: its job is here, and the verifier picks it up again at start.

CREATE TABLE verify_jobs (
  run_id TEXT PRIMARY KEY,
  finished TEXT NOT NULL,            -- the FinishedRun the relay handed over, JSON
  created_at TEXT NOT NULL
);
