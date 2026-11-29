---
id: T-176
title: "The chain at Bell scale: batched locks and records, priority fees and a transaction budget"
lane: net
status: review
owner: "andria+claude (net loan)"
claimed: 2026-11-29 03:08 UTC
touches: [server/src/chain/, server/test/chain/]
depends: []
---

## Goal

At 480 parties a Bell (the Target Audience planning table) the server sends about 2,400 locks and 2,400 records every 30 minutes. Batch begin_descent and record_descent for up to five characters a transaction, add priority fees from recent fees, retry with backoff and idempotency (NotInDescent read as done), and measure compute units and fees per record.

## Definition of done

- [ ] A devnet load test records 500 descents within one Bell with no lost and no double write (a local validator first; devnet with the deploy, T-011)
- [ ] The cost per descent and the CU per batch are written in this task and sent to the lead

## Notes

- Builds against C6 (contract) with the instructions as they are (several in one transaction need no program change) and server/src/chain/fake.ts; if a batch turns out to need a program change, ask the lead for a C6 amendment rather than waiting.
- Milestone M2. Design: Risks row 18, On-chain and Off-chain (costs). Owner: a paid RPC provider and its cost (decision 3).
- Moved from chain T-070 on 2026-11-29. Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

- 2026-11-29 (andria+claude on the net loan): batching up to the packet (pack, T-070) and the record path's idempotency were already there. Added to Web3Adapter: priority fees from getRecentPrioritizationFees on the transaction's writable accounts (the 75th percentile, capped at NOONFALL_PRIORITY_MAX, cached 20 s; on with NOONFALL_PRIORITY_FEES=1), and the cost log (NOONFALL_COST_LOG=1: each confirmed transaction's computeUnitsConsumed and fee read back, summed by instruction names, costReport() giving CU and lamports a transaction). On the fake: 100 descents in parties of five through beginDescent and onRunVerified, with an outage on every third run and every result delivered twice, each character recorded exactly once (characters.test.ts). Left: the 500-descent run on a local validator and devnet, which needs the Solana CLI and the deploy (T-011), and the measured CU and cost per descent, which costReport() gives that run for the lead.
