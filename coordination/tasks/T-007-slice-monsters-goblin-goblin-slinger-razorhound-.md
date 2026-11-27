---
id: T-007
title: "Slice monsters: Goblin, Goblin Slinger, Razorhound, Yeti"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 20:42 UTC
touches: [game/sim/ai.gd, game/sim/monster.gd, game/data/monsters.json]
depends: [T-023]
---

## Goal

Meets C1 and C7. The four slice monsters with their behaviours (chaser, kiter with projectiles, lunger packs, the Yeti's brute), numbers from the design notes Family - Goblins and Family - Beasts. Each keeps a fixed number in monsters.json, which the chain now stores as the first-kill bit and the death cause, and every death event carries its cause. Plan - Andria S4, hours 8 to 10.

## Definition of done

- [x] Each monster has a test; pack sizes follow the party scaling table; monster numbers are unique, 1 to 511, and marked never to be reused

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Monster numbers now go on chain (C7, C10), so they are frozen once shipped.
- 2026-11-27 20:52 UTC: Done on sim/T-007-monsters (stacked on T-026; 705 checks; SIM_VERSION 6). Shipped numbers are frozen in run_all.gd SHIPPED_NUMBERS.
