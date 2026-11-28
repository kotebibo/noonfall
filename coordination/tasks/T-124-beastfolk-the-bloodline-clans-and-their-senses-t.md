---
id: T-124
title: "Beastfolk: the bloodline clans and their senses, the pact beast by type and stage, and deal.gd v2"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/, game/sim/deal.gd, game/data/races.json]
depends: [T-083]
---

## Goal

Meets C20, C9 M4 and C10 M4's deal v2. deal.gd ports deal v2 (the `bloodline` stream; a Beastfolk's clan packet on top of the floors from the same chips and a Called roll's 4 chips set aside; a Dragonkin's 9 heart chips) and reproduces the regenerated docs/vectors/deal.json from T-131. A Beastfolk sheet's `blood` (`clan`, `called`, `pact`, `beast`): the clan sense as an innate active (15 soul, 900 cooldown, 150 ticks: Night Eyes, Deep Nose, Long Ears or Trail); at stage s the Summon beast (health = owner's max HP x (20 + 10s) / 100, a bite every 60 ticks of weapon base x 10s / 100 piercing, a summon on T-083's frame with its own threat entry counted at half weight, skipped by wardens and lords, the owner's max soul power -10 while it lives, called again 1,800 ticks after a death), the Empower burst (300 ticks of +2s% speed and -2s% recovery inside the caps) or the sharpened Sense; summons last 110% for Beastfolk.

## Definition of done

- [ ] deal_vectors passes on the v2 file; each beast type tested at stages 1 and 5
- [ ] ERR_BLOOD at band I; SIM_VERSION bumped

## Notes

Milestone M4. Design: Beastfolk, Character Creation (deal v2, written in T-112), C20.
- 2026-11-29 (lead, re-split for parallel work): T-112 (lead) is done. deal.gd v2 builds against C10 M4 (contract) with its own cases; joins with chain T-164 and net T-165 through docs/vectors/chain/deal_v2.json (P5) when all land (lead's integration check, T-185). Ids fixed by P11: pact_ember_lynx, pact_tar_bear, pact_snow_hare, pact_slate_wolf; senses night_eyes, deep_nose, long_ears, trail.
