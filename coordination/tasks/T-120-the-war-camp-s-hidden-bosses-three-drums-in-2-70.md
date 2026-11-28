---
id: T-120
title: "The war camp's hidden bosses: three drums in 2,700 ticks, the Orc Warchief (War Cry, the banner, Loom), the Overlord on one Bell in eight, and the Orc Warchief essence"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/, game/data/floors.json, game/data/monsters.json, game/data/essences.json, game/data/devices.json]
depends: [T-082, T-083]
---

## Goal

Meets C7 M4, C13 M4 and C1 M4. Floor 2's war camp in the Shale Waste: three war-drums (120 health each, devices) at its corners, each kept by an Orc Shaman pack; breaking all three within 2,700 ticks of the first calls the chief out of the long tent 150 ticks later, else the camp stays quiet that Bell. The Overlord answers when u32le(child(floor seed, 'camp')[0..4]) mod 8 is 0, with the black banner from the start. Warden health by the party row, the yard leash (no living delver in the yard for 300 ticks: back to full, the drums spent), Hide, War Cry's marks and shaman calls, the shaman ward, the War Banner, Loom and the 14,400-tick enrage. Loot through the `chief` claim and its warden_roll (C13 M4): essence and relic at 33% (the Overlord 66%), no riftkey, the relic from floors.json's camp list. The Orc Warchief essence.

## Definition of done

- [ ] The drum window and the Overlord draw tested; the yard leash resets him
- [ ] A stamped chief roll applies on the kill in a Bell test log; SIM_VERSION bumped

## Notes

Milestone M4. Design: Boss - The Orc Warchief, Floor 2 - The False Sky (fixed in T-112: three drums in one camp), Orc Warchief Essence. Hidden bosses are not lords: no writ, no regalia.
- 2026-11-29 (lead, re-split for parallel work): T-112 (lead) is done. Ids fixed by P11: orc_warchief and orc_overlord with cleave, skull_splitter, war_cry, war_banner, loom and shaman_ward; events drum and the chief claim (C1 M4, C13 M4; net's T-127 already sends the claim) and boss_state loom and banner. Joins with client T-136 at T-185.
