---
id: T-174
title: "Pool series: scheduled band I pools, the launch schedule and the retire rule"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/chain/pools.ts, server/src/chain/schedule.ts, server/scripts/, server/test/chain/]
depends: []
---

## Goal

The launch schedule of Rift Passes: the server creates four pools a day (band I, the Rimehollow, party sizes 1 and 3, Copper and Silver, open 24 hours) and settles each on time; a pool type is added when its nearest neighbour averaged 12 or more complete parties over 7 days and retired when it refunded on 4 of the last 7. Pools carry sim_version (T-022) and refuse entries when the server's SIM_VERSION moves while a pool is open. Devnet only.

## Definition of done

- [ ] A week of scheduled pools runs on devnet with settlements and refunds, each with paid + rake = stakes (with the deploy, T-011; on the fake and a local validator first)
- [ ] Unit tests for the schedule's add and retire rules

## Notes

- Builds against C6 (contract) with the M1 pool instructions, which are on main and unchanged (C6 M2), and server/src/chain/fake.ts; nothing waits on the program.
- Milestone M2. Design: Rift Passes, Payout Examples. Owner: stakes stay devnet SOL until the legal answers (M9).
- Moved from chain T-068 on 2026-11-29. Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
