---
id: T-094
title: "The market on the shard rail (C17): listings, the program holding the asset, the 5% destroyed fee and the trade gate"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/city/market.ts, server/src/city/migrations/, server/test/city/]
depends: [T-088, T-093, T-097]
---

## Goal

Meets C17. A listing is one object, or a stack of up to 20 consumables or materials, at a whole-shard price for 336 Bells; listing an item asset freezes it through the chain hook (T-097) so it cannot be worn or carried. A purchase debits the buyer and credits the seller less 5% (10% for Dragonkin and Favour holders), destroyed as a sink, and the program's delegate transfers the asset: one ledger transaction plus one confirmed chain call, retried idempotently. The trade gate for sellers: an account 14 days old with 24 entered Bells, at most 10 listings a week. The wallet rail (USDC) stays off until the owner decides.

## Definition of done

- [ ] Two devnet characters trade a relic for shards: the asset moves, the ledger balances, the fee is destroyed
- [ ] A crash between the debit and the transfer recovers to one consistent state

## Notes

Milestone M3. Design: Market and Fees, Trade Fee. Owner: the wallet rail and its custody questions.
