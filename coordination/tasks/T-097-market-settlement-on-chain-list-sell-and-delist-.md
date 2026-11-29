---
id: T-097
title: "Market settlement on chain: list, sell and delist through the program's delegates"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/market.ts, server/src/chain/hooks.ts, server/test/chain/]
depends: [T-095]
---

## Goal

Meets C17's chain half. list_item (the owner signs: the program freezes the asset and writes a listing PDA), settle_sale (the authority transfers the asset to the buyer through the Permanent Transfer Delegate and closes the listing; the shards moved in the ledger), delist (the owner: thawed). Hooks listItem, settleSale and delist for the net lane's market (T-094). Unlisted items stay free on third-party Core marketplaces that honour the royalty.

## Definition of done

- [ ] LiteSVM: a listed asset cannot be moved by its owner; settle_sale moves it; delist thaws it
- [ ] The hooks are idempotent on retry

## Notes

Milestone M3. Design: Market and Fees, Trade Fee. Owner: custody of the delegate authority over players' items.
- 2026-11-28 22:49 UTC: split into T-156 (chain, program) and T-157 (net, server)
