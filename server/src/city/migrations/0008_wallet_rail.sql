-- The wallet rail (P7, T-146): a listing's rail. Shard listings keep C17's rules; a SOL or USDC
-- listing is an asset priced in lamports or USDC base units, bought by the buyer's own buy_item
-- (no ledger entry: no shards move), and its fee is P7's 5% to the treasury.
ALTER TABLE market_listings ADD COLUMN rail TEXT NOT NULL DEFAULT 'shards';
