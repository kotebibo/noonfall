---
id: T-058
title: "Bell seeds: one HMAC seed per Bell, its commitment before the Bell, the reveal after its last rebuilt floor, and party seeds"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/net/seeds.ts, server/src/net/verify.ts, server/src/net/attempt.ts, server/src/index.ts, server/test/net/]
depends: [T-057, T-013]
---

## Goal

Meets C12. bell_seed = HMAC-SHA256(SEED_SECRET, "bell:" + bell_id); SHA-256 of it is published at GET /api/bells/:id before the Bell (and posted on chain through the chain hook commitBell once T-067 lands); the seed is revealed after the last rebuilt floor of that Bell closes (54,000 ticks). A client receives a zone's seed only when its party enters the zone (Seeded Generation), or the floor seed if T-047 chose the simpler rule. Party seed = child(bell seed, "party:" + id). The verifier recomputes the seeds from the secret and refuses a log whose header or seeds do not match; attempt seeds stay for practice and the free ladder. The secret rotates each season with the next commitment published first.

## Definition of done

- [ ] Tests: a revealed seed matches its commitment; a log from another Bell or party is refused before the re-run
- [ ] A public script recomputes a Bell's floors from the revealed seed and gets the same layout hash as the sim

## Notes

Milestone M2. Design: Seeded Generation, Verification Pipeline.
