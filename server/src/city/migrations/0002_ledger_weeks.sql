-- The weekly report (C14) sums entries by Bell and name.
CREATE INDEX ledger_entries_bell ON ledger_entries (bell, name);

-- A replayed client request returns its first answer and writes nothing (C14 rule 1, C15): the
-- answer of every city action that succeeded, under its key req:<asset>:<request uuid>.
CREATE TABLE city_requests (
  key TEXT PRIMARY KEY,
  status INTEGER NOT NULL,
  response TEXT NOT NULL,
  ts INTEGER NOT NULL
);
