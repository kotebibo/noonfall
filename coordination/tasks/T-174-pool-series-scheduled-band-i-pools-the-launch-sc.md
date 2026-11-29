---
id: T-174
title: "Pool series: scheduled band I pools, the launch schedule and the retire rule"
lane: net
status: review
owner: "andria+claude (net loan)"
claimed: 2026-11-29 02:28 UTC
touches: [server/src/chain/pools.ts, server/src/chain/schedule.ts, server/scripts/, server/test/chain/]
depends: []
---

## Goal

The launch schedule of Rift Passes: the server creates four pools a day (band I, the Rimehollow, party sizes 1 and 3, Copper and Silver, open 24 hours) and settles each on time; a pool type is added when its nearest neighbour averaged 12 or more complete parties over 7 days and retired when it refunded on 4 of the last 7. Pools carry sim_version (T-022) and refuse entries when the server's SIM_VERSION moves while a pool is open. Devnet only.

## Definition of done

- [ ] A week of scheduled pools runs on devnet with settlements and refunds, each with paid + rake = stakes (with the deploy, T-011; on the fake and a local validator first)
- [x] Unit tests for the schedule's add and retire rules

## Notes

- Builds against C6 (contract) with the M1 pool instructions, which are on main and unchanged (C6 M2), and server/src/chain/fake.ts; nothing waits on the program.
- Milestone M2. Design: Rift Passes, Payout Examples. Owner: stakes stay devnet SOL until the legal answers (M9).
- Moved from chain T-068 on 2026-11-29. Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

- 2026-11-29 (andria+claude on the net loan): server/src/chain/series.ts. The launch's four kinds (band I, the Rimehollow, sizes 1 and 3, Copper and Silver, open 24 h, rake 10%, at least 4 parties). nextKinds adds the neighbours (one step in size 1/3/5, tier Copper/Silver/Gold, or band with its rift) of a kind whose last 7 days averaged 12 or more complete parties, and retires an added kind that refunded on 4 of its last 7. *Choice:* launch kinds are never retired, so a quiet launch keeps its four. PoolSeries.tick opens each active kind's pool once a day, reads closed days from the chain, turns the day, and keeps its state in chain/series.json. It runs on devnet or locally, every 5 minutes from boot with the crank and NOONFALL_POOL_SERIES=1. The same flag makes entries refuse a pool whose sim_version the server moved past. Tests: series.test.ts. Left: the week on devnet, which goes with the deploy (T-011).
