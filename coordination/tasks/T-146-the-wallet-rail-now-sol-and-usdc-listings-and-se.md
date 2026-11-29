---
id: T-146
title: "The wallet rail now: SOL and USDC listings and settlement in the market routes, marked shards in the ledger"
lane: net
status: review
owner: "andria+claude (net loan)"
claimed: 2026-11-29 02:07 UTC
touches: [server/src/city/market.ts, server/src/city/ledger.ts, server/src/city/registry.ts, server/test/city/]
depends: [T-094]
---

## Goal

Owner decision 12 (2026-11-29, docs/ROADMAP.md 'Decided by the owner'): items may sell for SOL or USDC in the in-game market alongside shards; see also decisions 5 and the Bell account reaping. Contract changes go through a request to the lead (C14, C16, C17).

## Definition of done

- [ ] Works on the fake chain and LiteSVM end to end; local suites pass

## Notes
- 2026-11-29 (lead, re-split for parallel work): P7 of the parallel work amendment fixes the contract (listing rails, the buy route, the gate on every rail, railBought and marked shards). The chain client half is T-173 (same lane). Builds against P7 with server/src/chain/fake.ts as T-173 extends it; joins with chain T-172 and client T-147 when they land (lead's integration check, T-184), where it runs on LiteSVM's program end to end.

- 2026-11-29 (andria+claude on the net loan): the city half on branch net/T-146-wallet-rail-routes-alex-loan, on top of T-173 (PR #120). Done: market_listings.rail (migration 0008); POST /api/characters/:asset/market takes rail (shards, sol, usdc), refusing goods off the shard rail (409 rail) and prices under the rail's limits (409 price), with P7's 5% fee on SOL and USDC; GET /api/market ?rail= (one rail a page, shards by default, each listing with its rail); POST /api/market/:listing/buy on a SOL or USDC listing answers 200 {transaction} (buy_item for the session's wallet, replayed by request id) and writes no ledger entry; ItemBought closes the listing and marks the registry row railBought; a later shard sale or assay of a railBought asset credits marked shards only (the ledger's walletRail on with NOONFALL_WALLET_RAIL=1); the gate counts every rail. Tests: test/city/wallet_rail.test.ts. Left for the join (T-184): LiteSVM end to end with chain T-172 and the client's T-147. Held from main until after the submission.
