---
id: T-024
title: "Classes and their actives: Vanguard, Striker, Ranger"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 20:28 UTC
touches: [game/sim/, game/data/classes.json]
depends: [T-023]
---

## Goal

Meets C1 and C7 (classes.json). Weapon families and the tier-1 class weapons; passives Guard (frontal damage halved, threat x3, 10 stamina per blocked hit), Rear Arc (125% on a monster's rear half) and Steady Aim (115% beyond 96 px); R actives Shield Bash, Sidestep and Pinning Shot with the costs and cooldowns of canon section 5, on a C2 skill bit. Mender and Caster exist as data only (slice 0). Plan - Andria S2, hours 2 to 4.

## Definition of done

- [x] Each passive and active has a test against the canon table (cost, cooldown, shape, effect); Shield Bash interrupts a normal monster's telegraph and not a warden's; SIM_VERSION bumped and vectors regenerated

## Notes
- 2026-11-27 20:33 UTC: Done on sim/T-024-classes (stacked on T-027; 529 checks; SIM_VERSION 3). Leftover combat canon is T-046.
