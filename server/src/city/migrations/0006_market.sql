-- The market on the shard rail (C17, T-094). A listing is one item asset, or a stack of up to 20
-- of one consumable or material, for 336 Bells. `state`: pending (an asset whose list_item the
-- owner has not signed yet), open, settling (the buyer's leg is held while settle_sale goes
-- through the chain), sold, closed.
CREATE TABLE market_listings (
  listing TEXT PRIMARY KEY,
  seller TEXT NOT NULL,
  seller_wallet TEXT NOT NULL,
  kind TEXT NOT NULL,
  item TEXT,
  id TEXT NOT NULL,
  count INTEGER NOT NULL,
  tier INTEGER NOT NULL DEFAULT 0,
  price INTEGER NOT NULL,
  fee INTEGER NOT NULL,
  state TEXT NOT NULL,
  buyer TEXT,
  buyer_wallet TEXT,
  listed_bell INTEGER NOT NULL,
  expires_bell INTEGER NOT NULL,
  made INTEGER NOT NULL,
  settled INTEGER,
  tx TEXT
);
CREATE INDEX market_listings_board ON market_listings (state, price, made);
CREATE INDEX market_listings_seller ON market_listings (seller, state);
CREATE INDEX market_listings_wallet ON market_listings (seller_wallet, listed_bell);

-- Every sale, for the Assay House's search (a kind's last 20 sales, C15).
CREATE TABLE market_sales (
  n INTEGER PRIMARY KEY AUTOINCREMENT,
  listing TEXT NOT NULL,
  id TEXT NOT NULL,
  count INTEGER NOT NULL,
  price INTEGER NOT NULL,
  bell INTEGER NOT NULL,
  ts INTEGER NOT NULL
);
CREATE INDEX market_sales_id ON market_sales (id, n);
