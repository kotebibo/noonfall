---
id: T-070
title: "The chain at Bell scale: batched locks and records, priority fees and a transaction budget"
lane: chain
status: done
owner: ""
claimed: 
touches: [server/src/chain/, server/test/chain/]
depends: [T-040, T-035]
---

## Goal

At 480 parties a Bell (the Target Audience planning table) the server sends about 2,400 locks and 2,400 records every 30 minutes. Batch begin_descent and record_descent for up to five characters a transaction, add priority fees from recent fees, retry with backoff and idempotency (NotInDescent read as done), and measure compute units and fees per record.

## Definition of done

- [ ] A devnet load test records 500 descents within one Bell with no lost and no double write
- [ ] The cost per descent and the CU per batch are written in this task and sent to the lead

## Notes

Milestone M2. Design: Risks row 18, On-chain and Off-chain (costs). Owner: a paid RPC provider and its cost.
- 2026-11-28 22:49 UTC: moved to net as T-176 (re-split for parallel work: net holds all of server/)
