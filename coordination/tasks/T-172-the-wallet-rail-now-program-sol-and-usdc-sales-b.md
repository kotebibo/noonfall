---
id: T-172
title: "The wallet rail now (program): SOL and USDC sales by buy_item, and close_bell for the season's reaping"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: [T-156]
---

## Goal

Shared goal (with T-173 and net's T-146, from T-148): owner decision 12 (2026-11-29): items may sell for SOL or USDC in the in-game market alongside shards; and Bell accounts are reaped each season. P7 of the parallel work amendment fixes the contract. This half: the program: list_item's `rail`, buy_item (the buyer signs one transaction that pays the seller price - fee and the treasury the 5% fee in SOL or USDC and moves the asset through the transfer delegate), settle_sale refusing a wallet-rail listing, close_bell, the Listing's `rail` byte, and errors 6105 to 6109.

## Definition of done

- [ ] LiteSVM: a SOL sale and a USDC sale (a test mint) each pay seller and treasury exactly and move the asset in one transaction; every refusal of P7; close_bell refuses an unrevealed or too recent Bell and returns the rent
- [ ] docs/vectors/chain/wallet_rail.json written from the tests

## Notes

- Builds against C6, C17 and P7 (contract) with LiteSVM alone, and writes docs/vectors/chain/wallet_rail.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-173 (net, server) when both land (lead's integration check, T-184).
- Milestone M3 (the market). The legal review M9 planned is still advised before real money moves on mainnet (decision 12).
- Split from T-148 on 2026-11-29; the other half is T-173 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
