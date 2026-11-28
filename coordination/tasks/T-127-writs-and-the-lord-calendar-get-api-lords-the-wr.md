---
id: T-127
title: "Writs and the lord calendar: GET /api/lords, the writ for a room's Bell, the lord_wake stamp with its writ byte, poaching, and trophies held for the verdict"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 18:22 UTC
touches: [server/src/city/, server/src/net/relay.ts, server/src/net/rooms.ts, server/test/city/, server/test/net/]
depends: [T-112, T-059, T-091]
---

## Goal

Meets C13 M4, C15 M4, C4 M4 and C14 M4. lords.json's schedule (awake in Bell b when b mod interval = phase) served at GET /api/lords with the next three wakings; POST /api/rooms/:code/writ files a writ for the room's Bell (2 x the shard value of the lord's grade from prices.ts, split like the Tether, sink `writ`; refused not_awake, tether, started and filed) and the lobby gains `writs`. The relay stamps lord_wake on the run's first tick for every waking lord of the entry floor and of next_seeds' floors, in lord-number order, with the room's writ byte: the same wakings for every party of the Bell, and a server switch per lord that may keep it asleep for a whole Bell but never wakes it off schedule. At the verdict a writless kill's regalia and lordstone are `seized` (never minted); a writ kill's are minted by record_descent like any find; recordLordFirst for the world's first writ kill of each lord. The relay also takes the war camp's `chief` claim (C4 M4) and stamps its warden_roll and relic_pick from child(bell seed, 'chief:<floor>:<party>') (C13 M4), and `game/net/` sends the claim on the sim's event.

## Definition of done

- [ ] Server tests: the schedule, the writ split and every refusal, stamps on the first tick with the right writ bytes
- [ ] A seized trophy never reaches the item actions; recordLordFirst called once

## Notes

Milestone M4. Design: Floor Lords, Guild and Delver Grades, City Facilities. Renown lost for poaching arrives with C23 (M6). Owner: writ prices (T-112).
- 2026-11-28 18:55 UTC: Done on net/M4-alex-loan (PR to follow): GET /api/lords, POST /api/rooms/:code/writ (sink writ), lobby writs, lord_wake stamps (kind 5) on the first tick with writ bytes from the LordBook (per-lord switch read once per Bell, POST /api/admin/lords/:lord), the chief claim's warden_roll and relic_pick, seized trophies as registry rows, regalia and lordstones as kinds 5 and 6, recordLordFirst for the first verified writ kill (retried on the sweep; waits on chain T-134's hook). Tests: server/test/net/lords.test.ts, server/test/city/writs.test.ts.
