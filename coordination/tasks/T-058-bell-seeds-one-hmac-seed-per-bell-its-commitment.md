---
id: T-058
title: "Bell seeds: one HMAC seed per Bell, its commitment before the Bell, the reveal after its last rebuilt floor, and party seeds"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 02:54 UTC
touches: [server/src/net/seeds.ts, server/src/net/verify.ts, server/src/net/attempt.ts, server/src/index.ts, server/test/net/]
depends: [T-057, T-013]
---

## Goal

Meets C12. bell_seed = HMAC-SHA256(SEED_SECRET, "bell:" + bell_id); SHA-256 of it is published at GET /api/bells/:id before the Bell (and posted on chain through the chain hook commitBell once T-067 lands); the seed is revealed after the last rebuilt floor of that Bell closes (54,000 ticks). A client receives a zone's seed only when its party enters the zone (Seeded Generation), or the floor seed if T-047 chose the simpler rule. Party seed = child(bell seed, "party:" + id). The verifier recomputes the seeds from the secret and refuses a log whose header or seeds do not match; attempt seeds stay for practice and the free ladder. The secret rotates each season with the next commitment published first.

## Definition of done

- [x] Tests: a revealed seed matches its commitment; a log from another Bell or party is refused before the re-run (server/test/net/bells.test.ts)
- [x] A public script recomputes a Bell's floors from the revealed seed and gets the same layout hash as the sim (game/net/bell_floors.gd, checked in game/net/tests/net_tests.gd)

## Notes

Milestone M2. Design: Seeded Generation, Verification Pipeline.

Done on net/M2-bell-alex-loan (loan for Alex): server/src/net/bells.ts keeps one record per Bell (commitment, floor openings, rift cooldown from the three Bells before, chain signatures) and runs the schedule every 30 s: commitBell for the next two Bells before they ring, revealBell at the ring of the Bell after. Both hooks light up when chain/hooks.ts exports them (T-067); until then commitments and seeds are public at GET /api/bells/:id only. The relay sends the record's rift cooldown in `start`; the verifier refuses (void) a log whose header or cooldown is not the record's, and a re-run whose `opening` is not the record's (not checked while the sim reports `opening: null`, until T-052). The secret rotates with SEED_SECRET_NEXT and SEED_SECRET_FROM. Choice: the record starts at the first Bell this server recorded (its genesis); Bells before it count as having opened nothing. Records are JSON files under dataDir/bells until T-060.
- 2026-11-28 03:06 UTC: PR from net/M2-bell-alex-loan (loan for Alex); Alex to review
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #47); every definition-of-done box is checked and covered by the server suite.
