-- The bank and the estate (C19, T-090), and the calendar the city keeps (C18).

-- The heir wallet (the owner's own until name_heir, C10 M3), the Bells the character has entered
-- (bells_entered, counted from the chain's view and each settled Bell descent), and when the
-- city first saw it (an heir's character is the wallet's next one after a death).
ALTER TABLE city_characters ADD COLUMN heir TEXT;
ALTER TABLE city_characters ADD COLUMN bells INTEGER NOT NULL DEFAULT 0;
ALTER TABLE city_characters ADD COLUMN made INTEGER NOT NULL DEFAULT 0;

-- What passes at a death, one row per dead character (C19 steps 3 to 5). `state`: waiting (for
-- the heir's character), open (passed), sealed (owing duty), forfeit. `goods` is the vault's
-- goods (and the pack's for a death in the city) at the death, JSON.
CREATE TABLE estates (
  dead TEXT PRIMARY KEY,
  name TEXT NOT NULL DEFAULT '',
  wallet TEXT NOT NULL,
  heir_wallet TEXT NOT NULL,
  heir TEXT,
  state TEXT NOT NULL,
  cause TEXT NOT NULL,
  signature TEXT,
  shards INTEGER NOT NULL,
  goods TEXT NOT NULL,
  assayed INTEGER NOT NULL,
  duty INTEGER NOT NULL,
  owed INTEGER NOT NULL,
  tithe_goods TEXT NOT NULL DEFAULT '[]',
  made INTEGER NOT NULL,
  settled INTEGER
);
CREATE INDEX estates_heir_wallet ON estates (heir_wallet, state);

-- Pieces a dead delver carried in that are held at the Guild (C19 "remains within the party"):
-- `held` for the finder's choice, then `kept` or `returned`; a returned piece (or one from a
-- death in a sealed rift, `sealed` 1) waits for the dead one's heir: `redeemed` or `forfeit`.
CREATE TABLE guild_finds (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  dead TEXT NOT NULL,
  finder TEXT,
  finder_wallet TEXT,
  item TEXT NOT NULL,
  is_asset INTEGER NOT NULL,
  assay INTEGER NOT NULL,
  state TEXT NOT NULL,
  sealed INTEGER NOT NULL DEFAULT 0,
  heirloom INTEGER NOT NULL DEFAULT 0,
  run_id TEXT NOT NULL,
  made INTEGER NOT NULL
);
CREATE INDEX guild_finds_finder ON guild_finds (finder, state);
CREATE INDEX guild_finds_dead ON guild_finds (dead, state);
