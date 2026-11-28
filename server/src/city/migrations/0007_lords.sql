-- Writs and the world's first lord kills (C14 M4, C15 M4, T-127).
-- lord_writs: one row per writ filed for a room's Bell (its members' shares are ledger entries
-- keyed writ:<bell>:<lord>:<room>:<asset>). lord_firsts: the first verified writ kill of each
-- lord, and its record_lord_first once the chain has it (retried on the city's sweep).

CREATE TABLE lord_writs (
  bell INTEGER NOT NULL,
  lord TEXT NOT NULL,
  room TEXT NOT NULL,
  price INTEGER NOT NULL,
  members TEXT NOT NULL,
  ts INTEGER NOT NULL,
  PRIMARY KEY (bell, lord, room)
);

CREATE TABLE lord_firsts (
  lord TEXT PRIMARY KEY,
  number INTEGER NOT NULL,
  run_id TEXT NOT NULL,
  bell INTEGER NOT NULL,
  input_hash TEXT NOT NULL,
  characters TEXT NOT NULL,
  tx TEXT,
  attempts INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  ts INTEGER NOT NULL
);
