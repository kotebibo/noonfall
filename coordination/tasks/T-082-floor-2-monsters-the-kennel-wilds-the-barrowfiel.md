---
id: T-082
title: "Floor 2 monsters: the Kennel Wilds, the Barrowfields, the Shale Waste, the Sump and the orc war camp"
lane: sim
status: in-progress
owner: "andria+claude"
claimed: 2026-11-28 04:05 UTC
touches: [game/sim/ai.gd, game/sim/monster.gd, game/data/monsters.json]
depends: [T-050, T-081]
---

## Goal

Meets C7. Floor 2's roster with its archetypes: the Sabre Cat (ambusher hidden in the dark; Rake and Pounce), the Werewolf (its Howl wakes beasts within 320 px), the Shale Wyrm (burrows, 60 ticks untargetable, 24-tick telegraph), the Cairn Golem (a disguised cairn; Pin then Crush), the Gravefiend (summoner: two thralls, Grave Mending), Ghouls, the Saurian Scout (shooter with Heat Sight), Slimes, and the war camp (Orc Javelineer at 208 px, Raider with Blood-up, Bonebreaker's Skull Maul, the Shaman's Warding Chant). New archetype code: the summoner and its minion cap, the brute's slam, ambush in the dark. Packs reach 15 for five players: measure the per-tick cost.

## Definition of done

- [ ] Every monster's signature rule has a test with its family note's numbers
- [ ] A five-player Floor 2 run stays inside the per-tick budget of T-061, with the number written in this task

## Notes

Milestone M3. Design: Family - Beasts, Constructs, Undead, Orcs, Scaled, Aberrations; Monster Behaviours. Art: fam_beasts and fam_constructs are generated; the orc and undead families follow.

2026-11-28 (andria+claude): part one landed: the Sabre Cat (hides in the dark, opens with Pounce), the
Werewolf (Howl wakes beasts of any pack within 320 px), the Cairn Golem (a cairn: Cairn Fall, Fist,
Fist, Pin with a 36-tick warning, Crush), the Saurian Scout (shooter; Heat Sight as the scaled family's
trait notices unseen delvers; Marshfoot: bogs slow only delvers anyway), the war camp's Raider,
Bonebreaker (brute) and Javelineer, Blood-up for every orc, Ghouls in the Barrowfields and Slimes in
the Sump; Floor 2's regions hold their packs (6 to 10 points), roaming packs (base 4). Part two: the
Gravefiend (summoner, thralls in the threat table, Grave Mending), the Shale Wyrm (burrow), the Orc
Shaman (caster, Warding Chant), and the five-player per-tick cost.
