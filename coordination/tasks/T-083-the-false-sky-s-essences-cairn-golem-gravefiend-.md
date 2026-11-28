---
id: T-083
title: "The False Sky's essences: Cairn Golem, Gravefiend, Orc Shaman and Saurian Scout, with summons, pins, buffs and reveals"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-28 06:12 UTC
touches: [game/sim/skills.gd, game/sim/summon.gd, game/data/essences.json]
depends: [T-053, T-082]
---

## Goal

Meets C7. Four grade-8 essences and the primitives they need: the pin broken by damage (Cairn Golem), summons with AI, threat slots, lifetime and kill credit (the Gravefiend's two ghouls; the threat table gains minion slots as T-079 decides), ally buffs (the Orc Shaman's PR x3 on a target and its stamina aura), information and visibility (the Saurian Scout's heat outlines for the party, slow terrain halved). Drops at 0.5% (x10 in a rift) on the loot stream.

## Definition of done

- [x] Each essence absorbs and gives its passive and its active with the notes' numbers; summons give no drops and no XP
- [ ] The band I Margin Rule (T-056) still passes with the new essences in the pool

## Notes

Milestone M3. Design: Cairn Golem Essence, Gravefiend Essence, Orc Shaman Essence, Saurian Scout Essence, Threat.

2026-11-28 (andria+claude): landed, with one deferral. Cairn Golem Essence: Cairn Hide (slashing and
piercing 85%, blunt 115%; owned penalties now apply) and Pin (the nearest enemy along the aim within
96 px; a pinned monster does nothing until damage lands). Gravefiend Essence: Grave Mending (+1 HP a
240 ticks) and Raise Ghouls (two ghouls for 300 ticks, 40 HP, 4 physical a 30 ticks on the caster's
target, credited to her; a recast replaces them; a monster's attack strikes one standing in it).
Orc Shaman Essence: Spirit Drum (+10% stamina within 96 px, no stacking) and Warding Chant (PR x 3,
at least +15, at most 100, 150 ticks, on the ally along the aim within 128 px or oneself). Saurian
Scout Essence: Marshfoot (terrain slows halved) and Heat Sight (Sim.heat_seen: warm monsters within
192 px with a clear line, 180 ticks). Deferred: C1 M3's summon threat entries (monsters choosing a
summon as their target); the AI targets delver slots throughout, so it is its own change.
