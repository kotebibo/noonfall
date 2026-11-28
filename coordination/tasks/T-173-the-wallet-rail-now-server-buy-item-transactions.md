---
id: T-173
title: "The wallet rail now (server): buy_item transactions, listing rails, the USDC test mint and the season's Bell reaping"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/chain/market.ts, server/src/chain/bells.ts, server/src/chain/fake.ts, server/scripts/, server/test/chain/]
depends: [T-157]
---

## Goal

Shared goal (with T-172 and T-146, from T-148): SOL and USDC item trades and the season's Bell reaping, as P7 fixes them. This half: the server's chain client: listItemTx with the rail, the buy route's buy_item transaction for the buyer's wallet (with any missing associated token account created in the same transaction), the indexer seeing ItemBought (the listing sold, the asset railBought for T-146's marked shards), a season job that sends close_bell for every reapable Bell idempotently, and deploy.ts making the devnet USDC test mint and NOONFALL_USDC_MINT.

## Definition of done

- [ ] On the fake: a SOL and a USDC listing sell through buy_item, the listing reads sold and the asset is railBought; the reaping job closes only reapable Bells and a rerun closes nothing
- [ ] fake.ts passes docs/vectors/chain/wallet_rail.json once committed

## Notes

- Builds against C6, C17 and P7 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/wallet_rail.json once chain commits it (parallel work amendment, P2); joins with T-172 (chain, program) when both land (lead's integration check, T-184).
- Works with T-146 (net: the routes, the gate and marked shards) in the same lane.
- Split from T-148 on 2026-11-29; the other half is T-172 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
