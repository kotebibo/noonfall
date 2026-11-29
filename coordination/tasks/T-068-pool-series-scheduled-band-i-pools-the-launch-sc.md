---
id: T-068
title: "Pool series: scheduled band I pools, the launch schedule and the retire rule"
lane: chain
status: done
owner: ""
claimed: 
touches: [server/src/chain/pools.ts, server/src/chain/schedule.ts, server/scripts/, server/test/chain/]
depends: [T-018, T-022]
---

## Goal

The launch schedule of Rift Passes: the server creates four pools a day (band I, the Rimehollow, party sizes 1 and 3, Copper and Silver, open 24 hours) and settles each on time; a pool type is added when its nearest neighbour averaged 12 or more complete parties over 7 days and retired when it refunded on 4 of the last 7. Pools carry sim_version (T-022) and refuse entries when the server's SIM_VERSION moves while a pool is open. Devnet only.

## Definition of done

- [ ] A week of scheduled pools runs on devnet with settlements and refunds, each with paid + rake = stakes
- [ ] Unit tests for the schedule's add and retire rules

## Notes

Milestone M2. Design: Rift Passes, Payout Examples. Owner: stakes stay devnet SOL until the legal answers (M9).
- 2026-11-28 22:49 UTC: moved to net as T-174 (re-split for parallel work: net holds all of server/)
