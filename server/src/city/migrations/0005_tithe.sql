-- The calendar and the Tithe (C18, T-092): one row per character the Tithe desk has seen.
-- `year` mirrors the chain's tithe_year (the last year settled, paid or deferred). `deferred_*`
-- is a deferred year still owed; `debt_*` an unpaid year in grace (its base and the grace Bells
-- entered); `defer_next` a deferral asked for the year that falls due next; `barred` is the end
-- of grace while condemnation waits for the owner (TITHE_CONDEMN off).
CREATE TABLE tithes (
  asset TEXT PRIMARY KEY,
  year INTEGER NOT NULL DEFAULT 0,
  deferrals INTEGER NOT NULL DEFAULT 0,
  deferred_year INTEGER,
  deferred_amount INTEGER NOT NULL DEFAULT 0,
  defer_next INTEGER,
  debt_year INTEGER,
  debt_base INTEGER NOT NULL DEFAULT 0,
  debt_grace INTEGER NOT NULL DEFAULT 0,
  barred INTEGER NOT NULL DEFAULT 0,
  condemned INTEGER NOT NULL DEFAULT 0,
  updated INTEGER NOT NULL
);

-- Each settled year, paid (amount) or deferred, and its record_tithe on chain once it lands.
CREATE TABLE tithe_years (
  asset TEXT NOT NULL,
  year INTEGER NOT NULL,
  amount INTEGER NOT NULL,
  deferred INTEGER NOT NULL,
  bell INTEGER NOT NULL,
  tx TEXT,
  attempts INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (asset, year)
);
