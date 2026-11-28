-- Dunmarrow (C15, C16, C19): each character's city state, the item registry, the Assay House's
-- stock, the sales the house waits on the chain for, and the runs already settled.

-- One row per character the city has seen. `worn`, `pack`, `buttons` and `vault` are JSON (C15's
-- shapes); `bound` counts the stacks of the class start still held (never sold, listed or banked).
CREATE TABLE city_characters (
  asset TEXT PRIMARY KEY,
  wallet TEXT NOT NULL,
  race TEXT,
  class TEXT,
  worn TEXT NOT NULL,
  pack TEXT NOT NULL,
  buttons TEXT NOT NULL,
  vault TEXT NOT NULL,
  vault_slots INTEGER NOT NULL DEFAULT 30,
  heirloom TEXT,
  bound TEXT NOT NULL DEFAULT '{}',
  dead INTEGER NOT NULL DEFAULT 0,
  updated INTEGER NOT NULL
);
CREATE INDEX city_characters_wallet ON city_characters (wallet);

-- The registry (C16): one row per item asset (keyed by its address, owed ones included) and per
-- good piece (keyed g:<n>). `asset` is 1 for an item asset. `extra` holds a phial's essence and
-- colour or a riftkey's rift; `origin` and `signatures` are JSON.
CREATE TABLE registry (
  key TEXT PRIMARY KEY,
  asset INTEGER NOT NULL,
  kind TEXT NOT NULL,
  id TEXT NOT NULL,
  pattern TEXT,
  tier INTEGER NOT NULL DEFAULT 0,
  number INTEGER NOT NULL DEFAULT 0,
  wear INTEGER NOT NULL DEFAULT 0,
  durability INTEGER NOT NULL DEFAULT 0,
  repairs INTEGER NOT NULL DEFAULT 0,
  state TEXT NOT NULL,
  character TEXT,
  wallet TEXT,
  heirloom INTEGER NOT NULL DEFAULT 0,
  appraised INTEGER NOT NULL DEFAULT 0,
  extra TEXT NOT NULL DEFAULT '{}',
  origin TEXT NOT NULL DEFAULT '{}',
  signatures TEXT NOT NULL DEFAULT '[]',
  updated INTEGER NOT NULL
);
CREATE INDEX registry_character ON registry (character, state);
CREATE INDEX registry_wallet ON registry (wallet, state);

-- Every change of a row's wear, repairs or state, so the wear in any sheet traces to runs and repairs.
CREATE TABLE registry_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  key TEXT NOT NULL,
  change TEXT NOT NULL,
  wear INTEGER,
  repairs INTEGER,
  state TEXT,
  ref TEXT,
  ts INTEGER NOT NULL
);
CREATE INDEX registry_history_key ON registry_history (key, id);

-- The numbers of good pieces, g:<n>.
CREATE TABLE goods_seq (
  n INTEGER PRIMARY KEY AUTOINCREMENT,
  made INTEGER NOT NULL
);

-- What the Assay House holds to resell at list (it resells goods only, C15): stacks by id, pieces by ref.
CREATE TABLE assay_stock (
  key TEXT PRIMARY KEY,
  id TEXT NOT NULL,
  ref TEXT,
  count INTEGER NOT NULL
);

-- An item asset sold to the Assay House or salvaged: the burn the owner signs, and what lands when it confirms.
CREATE TABLE pending_burns (
  item TEXT PRIMARY KEY,
  character TEXT NOT NULL,
  wallet TEXT NOT NULL,
  why TEXT NOT NULL,
  amount INTEGER NOT NULL,
  goods TEXT NOT NULL DEFAULT '[]',
  key TEXT NOT NULL,
  made INTEGER NOT NULL
);

-- Runs whose city settlement (C15 "at the verdict") is written, so a verdict judged again settles once.
CREATE TABLE city_settled (
  run_id TEXT PRIMARY KEY,
  actions TEXT NOT NULL,
  ts INTEGER NOT NULL
);
