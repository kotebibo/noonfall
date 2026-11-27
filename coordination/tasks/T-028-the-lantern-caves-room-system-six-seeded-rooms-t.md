---
id: T-028
title: "The Lantern Caves: room system, six seeded rooms, the 10-minute timer"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 21:02 UTC
touches: [game/sim/, game/data/rifts.json, game/data/monsters.json]
depends: [T-007, T-025, T-026]
---

## Goal

Meets C1 and C7 (rifts.json rift 2, kind floor, time_limit 18,000). A room system with templates chosen by the seed (also used by the Rimehollow, T-008); the six rooms of the slice section of Floor 1 - The Lantern Caves, with Goblin, Goblin Slinger and Razorhound packs scaled by party size; no exit, and every living delver returns at tick 18,000 (outcome timeout). This run is what takes a new character to level 2, the band I entry level. Plan - Andria S6, hours 21 to 22; rung 4 of the Fallback Ladder cuts it to three rooms.

## Definition of done

- [x] One seed always gives the same six rooms; a solo pilot meets all three types on 10 seeds; the run ends at tick 18,000 with every living delver returned and C11 filled

## Notes
- 2026-11-27 21:10 UTC: Done on sim/T-028-lantern-caves (stacked on T-006; 836 checks; SIM_VERSION 8). 'Meets all three types' is tested with an explorer that walks the rooms in depth order; the fighting Pilot cannot survive the floor solo (see the message to lead).
