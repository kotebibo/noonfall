-- The shard ledger (C14; its first part is T-063's drop credits). One balance per character,
-- always the sum of its entries; every entry carries one of the fixed names and a unique
-- idempotency key, so a retried write changes nothing.

CREATE TABLE ledger_entries (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  asset TEXT NOT NULL,
  delta INTEGER NOT NULL CHECK (delta != 0),
  class TEXT NOT NULL CHECK (class IN ('faucet', 'sink', 'transfer', 'reversal')),
  name TEXT NOT NULL,
  key TEXT NOT NULL UNIQUE,
  ref TEXT NOT NULL,
  bell INTEGER NOT NULL,
  earned INTEGER NOT NULL,
  ts INTEGER NOT NULL
);
CREATE INDEX ledger_entries_asset ON ledger_entries (asset, id);

CREATE TABLE ledger_balances (
  asset TEXT PRIMARY KEY,
  earned INTEGER NOT NULL DEFAULT 0,
  marked INTEGER NOT NULL DEFAULT 0
);
