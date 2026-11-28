---
id: T-094
title: "The market on the shard rail (C17): listings, the program holding the asset, the 5% destroyed fee and the trade gate"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 05:05 UTC
touches: [server/src/city/market.ts, server/src/city/migrations/, server/test/city/]
depends: [T-088, T-093, T-097]
---

## Goal

Meets C17. A listing is one object, or a stack of up to 20 consumables or materials, at a whole-shard price for 336 Bells; listing an item asset freezes it through the chain hook (T-097) so it cannot be worn or carried. A purchase debits the buyer and credits the seller less 5% (10% for Dragonkin and Favour holders), destroyed as a sink, and the program's delegate transfers the asset: one ledger transaction plus one confirmed chain call, retried idempotently. The trade gate for sellers: an account 14 days old with 24 entered Bells, at most 10 listings a week. The wallet rail (USDC) stays off until the owner decides.

## Definition of done

- [ ] Two devnet characters trade a relic for shards: the asset moves, the ledger balances, the fee is destroyed (done against the C5 M3 hooks in server/test/city/market.test.ts; the devnet run waits on chain T-097)
- [x] A crash between the debit and the transfer recovers to one consistent state (market.test.ts: sold, delisted and still-listed cases resolved by the sweep from itemState)

## Notes

Milestone M3. Design: Market and Fees, Trade Fee. Owner: the wallet rail and its custody questions.

## Work log

- 2026-11-28 (Konstantine+claude, loan for Alex): server/src/city/market.ts: the board (GET /api/market, cheapest first,
  then oldest, by id, kind and tier, 50 a page), listing goods (a stack of up to 20 consumables or materials, at once) and
  item assets (pending until ItemListed opens them; a one-digit relic, an owed or held asset refused), the fee (5%, 10%
  for a Dragonkin seller, at least 1, destroyed as market_fee), the trade gate (14 days from the wallet's first character,
  24 Bells between its characters, 10 listings a week; 409 gate with the condition), a goods sale in one ledger
  transaction into the buyer's pack or vault, an asset sale with the buyer's leg held while settleSale goes through the
  chain, the seller's legs once it confirms, the reversal when the seller delisted first, recovery of settling listings
  from itemState on the city's sweep, withdrawal (DELETE), expiry after 336 Bells, a seller's death closing its listings
  before its estate, the seller's page (GET /api/characters/:asset/market) and the Assay House's search data.
  Server 407/407 (+1 skipped).
- Waits on: chain T-097 (listItemTx, settleSale, delist, and an itemState(asset) -> {owner, listed} read for recovery; the
  indexer's ItemListed, ItemSold, ItemDelisted into onItemEvent) and T-100 (rolledTs in the view for the gate; until then
  the gate uses the city's first sight of the wallet's characters, or its accounts row).
- 2026-11-28 05:09 UTC: board, listings, fee, gate, goods and asset sales, recovery, expiry; devnet trade waits on chain T-097
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #52); trading against the C5 M3 hooks and the crash recovery are tested. The devnet trade needs chain T-097 and the deploy: moved to T-011.
