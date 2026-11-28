-- The floor lords' calendar (C13 M4, T-127). lord_switches is the server's one lever: a lord
-- switched asleep is kept asleep in every Bell not yet read. lord_bells keeps each Bell's first
-- reading for the lords its schedule wakes, so every party of a Bell gets the same wakings.

CREATE TABLE lord_switches (
  lord TEXT PRIMARY KEY,
  asleep INTEGER NOT NULL,
  ts TEXT NOT NULL
);

CREATE TABLE lord_bells (
  bell INTEGER NOT NULL,
  lord TEXT NOT NULL,
  asleep INTEGER NOT NULL,
  PRIMARY KEY (bell, lord)
);
