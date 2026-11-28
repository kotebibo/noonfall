---
id: T-176
title: "The chain at Bell scale: batched locks and records, priority fees and a transaction budget"
lane: net
status: open
owner: ""
claimed: 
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
