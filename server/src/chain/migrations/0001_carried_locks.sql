CREATE TABLE chain_carried_locks (
  run_id TEXT NOT NULL,
  character TEXT NOT NULL,
  assets TEXT NOT NULL,
  PRIMARY KEY (run_id, character)
);
