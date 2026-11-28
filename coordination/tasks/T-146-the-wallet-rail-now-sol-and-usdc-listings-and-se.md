---
id: T-146
title: "The wallet rail now: SOL and USDC listings and settlement in the market routes, marked shards in the ledger"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/city/market.ts, server/src/city/ledger.ts, server/src/city/registry.ts, server/test/city/]
depends: [T-094]
---

## Goal

Owner decision 12 (2026-11-29, docs/ROADMAP.md 'Decided by the owner'): items may sell for SOL or USDC in the in-game market alongside shards; see also decisions 5 and the Bell account reaping. Contract changes go through a request to the lead (C14, C16, C17).

## Definition of done

- [ ] Works on the fake chain and LiteSVM end to end; local suites pass

## Notes
- 2026-11-29 (lead, re-split for parallel work): P7 of the parallel work amendment fixes the contract (listing rails, the buy route, the gate on every rail, railBought and marked shards). The chain client half is T-173 (same lane). Builds against P7 with server/src/chain/fake.ts as T-173 extends it; joins with chain T-172 and client T-147 when they land (lead's integration check, T-184), where it runs on LiteSVM's program end to end.
