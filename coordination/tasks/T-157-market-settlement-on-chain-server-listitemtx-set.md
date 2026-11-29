---
id: T-157
title: "Market settlement on chain (server): listItemTx, settleSale and delist on the queue"
lane: net
status: review
owner: "alex+codex"
claimed: 2026-11-29 00:35 UTC
touches: [server/src/chain/market.ts, server/src/chain/hooks.ts, server/src/chain/fake.ts, server/test/chain/]
depends: []
---

## Goal

Shared goal (with T-156, from T-097): C17's chain half. This half: the server: the hooks listItemTx, settleSale and delist for T-094's market (the C5 seam, now inside the net lane), on the durable queue and idempotent on retry (a closed listing whose buyer owns the asset reads as done).

## Definition of done

- [x] The hooks are idempotent on retry, and the market's settling recovery (C17, step 4) passes against the fake
- [ ] fake.ts passes docs/vectors/chain/market.json once committed

## Notes

- Builds against C6 M3 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/market.json once chain commits it (parallel work amendment, P2); joins with T-156 (chain, program) when both land (lead's integration check, T-184).
- T-094's devnet acceptance (two characters trade a relic) stays in T-011.
- Split from T-097 on 2026-11-29; the other half is T-156 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

- The contract does not specify the refusal for a delist signed by neither the seller nor the authority; the fake uses `Unauthorized`. The listing stores the seller character asset, as does the ItemListed event.

- City listing IDs are decimal u64 when wholly numeric; all other IDs use the first eight SHA-256 bytes read little-endian. Numeric IDs outside u64 are refused.
- Closed-listing retries return the latest successful asset signature; a missing signature is a 503. A delist retry requires the asset to exist and be thawed. Market authority writes are serialised in memory per asset; the city settling sweep supplies restart recovery. Core AssetV1 owner and freeze delegates are decoded from the Core account for real RPC reads.
- 2026-11-29 00:44 UTC: Fake list_item, settle_sale, delist and the Listing; hooks listItemTx (authority co-signed), settleSale and delist (a closed listing reads as done), itemState; C17 step 4 recovery passes its three paths against the fake; 561 pass, 0 fail; market.json waits on chain

- 2026-11-29 (review, andria+claude on the net loan): box 1 reviewed (list, settle and delist idempotent on retry and under concurrent retries; the C17 settling recovery completes landed and unsent sales and reverses a delisted one). Box 2 waits on chain's market.json (market-vectors.test.ts). Stays in review for it.
