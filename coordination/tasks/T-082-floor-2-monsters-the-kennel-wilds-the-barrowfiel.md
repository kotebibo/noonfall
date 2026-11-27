---
id: T-082
title: "Floor 2 monsters: the Kennel Wilds, the Barrowfields, the Shale Waste, the Sump and the orc war camp"
lane: sim
status: open
owner: ""
claimed: 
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
