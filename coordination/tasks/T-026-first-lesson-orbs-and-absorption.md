---
id: T-026
title: "First-lesson orbs and absorption"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 20:36 UTC
touches: [game/sim/, game/data/essences.json]
depends: [T-025]
---

## Goal

Meets C1 (events orb, absorb), C9 and C11. A delver's first kill of each grade-9 type drops that type's orb for that delver alone (owner slot, 1,800 ticks); it is absorbed by touch into the first free slot with the colour that picks its active, and passes through with no free slot or a shared skill. Normal drops (0.5%, x10 in a rift) use an Rng stream. Inside a sealed rift orbs go to the killing-blow delver and are held for the spoils window (T-008). Plan - Andria S3, hours 5 to 6.

## Definition of done

- [x] A solo cave run offers exactly three orbs, one per type, each visible only to its owner; a level-1 delver absorbs one and a second after reaching level 2; a full slot lets an orb pass; each absorbed essence appears in C11 with its slot and colour

## Notes
- 2026-11-27 20:38 UTC: Done on sim/T-026-orbs (stacked on T-025; SIM_VERSION 5). The cave DoD is tested in an arena with the three cave types until T-028 builds the Lantern Caves.
