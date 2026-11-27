---
id: T-050
title: "Floor 1 monsters: the Ghoul and the undead core, the Burrow Gnome, the Slime and its Split, roaming packs and respawn"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/ai.gd, game/sim/monster.gd, game/sim/combat.gd, game/data/monsters.json]
depends: [T-049, T-007]
---

## Goal

Meets C7 (monsters.json gains archetype, traits, affinity overrides and a data-driven attack list). The rest of Floor 1's roster from the family notes: the Ghoul (undead core: collapse for 90 ticks at 0 HP, core HP 20% of max, fire x150 on the core, a holy killing blow skips it, XP and loot at true death only), the Burrow Gnome (ambusher: hidden outside light and outside 24 + 2 x SIX px, rehides after 300 ticks, its opening strike lost if struck first) and the Slime (anywhere: Split, Corroded −2 PR a stack up to 5, trails −20% speed, blunt and piercing resisted). The family affinity matrix and the Ethereal, Rime and Shade traits as data. Roaming packs walk a seeded loop at half speed, sound a horn 90 ticks before each growth step (members = min(base + 3, base + ticks ÷ G), G = close ÷ 6, base 2 on Floor 1). Respawn: a room pack 3,600 ticks after its last member dies if no delver is within 480 px, else checked every 150 ticks.

## Definition of done

- [ ] Each monster's signature rule has a test with the family note's numbers; first-kill XP and the first-lesson orb work for the Burrow Gnome and the Slime
- [ ] A five-player run of the whole floor stays inside the per-tick budget measured in T-061; the number is written in this task

## Notes

Milestone M2. Design: Family - Undead, Family - Fey, Family - Aberrations, Monster Behaviours, Monster Drops, Damage Types and Affinities. Variants, elder strains and the Named wait for M5.
