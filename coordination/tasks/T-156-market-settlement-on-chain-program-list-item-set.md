---
id: T-156
title: "Market settlement on chain (program): list_item, settle_sale and delist through the program's delegates"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: [T-152]
---

## Goal

Shared goal (with T-157, from T-097): C17's chain half. This half: the program: Listing, list_item (the owner and the authority sign; the program freezes the asset and writes the listing; with P7's `rail` argument), settle_sale (the authority transfers through the Permanent Transfer Delegate and closes the listing; shard rail only) and delist (the seller, or the authority; thawed). Unlisted items stay free on third-party Core marketplaces that honour the royalty.

## Definition of done

- [ ] LiteSVM: a listed asset cannot be moved by its owner; settle_sale moves it and closes the listing; delist thaws it; every refusal of C6 M3 and P7's WrongRail on settle_sale
- [ ] docs/vectors/chain/market.json written from the tests

## Notes

- Builds against C6 M3 and P7 (contract) with LiteSVM alone, and writes docs/vectors/chain/market.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-157 (net, server) when both land (lead's integration check, T-184).
- Milestone M3. Owner decision 6 (2026-11-29): the delegate authority is the program's only (the Config PDA). The SOL and USDC buy_item is T-172.
- Split from T-097 on 2026-11-29; the other half is T-157 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
