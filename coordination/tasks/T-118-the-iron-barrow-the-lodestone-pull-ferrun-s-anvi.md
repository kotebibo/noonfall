---
id: T-118
title: "The Iron Barrow: the lodestone pull, Ferrun's Anvil Verdict and Lodestar, the Quicksilver and Anvil rites, and Ridge Stalker and Ramhorn with their essences"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-28 19:48 UTC
touches: [game/sim/, game/sim/budget.gd, game/data/rifts.json, game/data/monsters.json, game/data/essences.json, game/data/rites.json]
depends: [T-113, T-084]
---

## Goal

Meets C7 M4, C9 M4 and C11 M4. iron_barrow (rift 5): the lodestone pull every 450 ticks (a 30-tick hum, then 48 px over 6 ticks towards the room's stone, cut 1% per WGT point to 50%, 20 blunt within 16 px of it, stopped by walls); the basin and the anvil as devices; rites.json's first two rites, Quicksilver Draught (number 1: MR +3; a 45-tick channel for 40 fixed damage) and the Anvil Rite (number 2: PR +3; standing on the anvil tile when the drop-hammer lands after its 36-tick warning, a 52 physical hit): once per character, one per visit, refused and not spent past the 180 bp rite cap, never in a sealed rift. A sheet's `rites` apply their packets and Budget.audit's ERR_RITES refuses a sheet over 180 bp; C11 `rites` reports a rite taken. Ferrun on warden.gd with his cycle anchored to each hum: Rivet Hammer, Rivet Volley, the Anvil Verdict (Exposed or Hallowed for 150 ticks), Forge Brand and Lodestar. Ridge Stalker and Ramhorn with their essences at 5% inside; Ferrun's roll gives the warden Ramhorn (150 bp, rated 5, band II).

## Definition of done

- [x] The pull and the Verdict tested with the notes' worked figures; a rite taken in a Bell descent reaches C11 and a second dose does nothing
- [x] ERR_RITES tested at the cap; SIM_VERSION bumped

## Notes

Milestone M4. Design: Rift - The Iron Barrow, Boss - Ferrun the Rivet Saint, Hidden Pieces (the rite cap), Ramhorn Essence (warden form), Ridge Stalker Essence. Owner: permanent rites on chain outside the stat budget (T-112).

2026-11-28 (andria+claude): part 1 of 2 on main (SIM_VERSION 46): monsters.json ridge_stalker (29: ambusher, Skewer Shot line 160 x 8) and ramhorn (30: trait immovable: never knocked back or Pinned; Ram Charge line 96 x 16, knockback 48); essences.json ridge_stalker (19: Ambusher's Edge +25% on an enemy targeting nobody; red Skewer Shot through 3 at 120%, blue Scree Burst, yellow Weak Point +10% physical), ramhorn (20: Braced, block 8 stamina; grey Rooted Stance, no knockback or pull for 240 ticks, a roll ends it), ramhorn_warden (21, Ferrun's: 150 bp, rainbow). Next: Ferrun, the map, the pull, the basin and anvil, and rites.

2026-11-28 (andria+claude): part 2 of 2 on main (SIM_VERSION 47): fields.json lodestone_pull (every 450 rift ticks, 30-tick hum, 48 px over 6 ticks towards the room's stone, 1% less per WGT to 50%, walls stop it, 20 blunt within 16 px, Rooted Stance or a negated knockback holds), devices lodestone, basin (45-tick channel, 40 fixed, quicksilver_draught) and anvil (every 300 ticks after a 36-tick warning, 52 physical on its tile, anvil_rite), rites.json (1 quicksilver_draught MR +3, 2 anvil_rite PR +3, 90 bp each), the sheet key rites, ERR_RITES over 180 bp, C11 rites; the iron_barrow sheet (stair, gallery, forge, rivet vault; 810 solo; the vault's solid anvil); Ferrun (monsters 31, radius 23 by the redraw, shapes grown by 7) on warden.gd with his clock on the hum (joining it at the seal), Rivet Hammer, Rivet Volley (4 rivets on a locked line to the wall), the Anvil Verdict (Exposed 150% or Hallowed 50% for 150 ticks), Forge Brand, Lodestar (phase 3: his body pulls) and the Lodestar Hammer. Held: weight 10 in Floor 1's quake draw (it moves every Bell's opening and the example Bell's vectors); the sheet is weight 0, reachable by the Stele and a lordstone.
