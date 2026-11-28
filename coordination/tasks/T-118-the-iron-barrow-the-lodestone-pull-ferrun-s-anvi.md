---
id: T-118
title: "The Iron Barrow: the lodestone pull, Ferrun's Anvil Verdict and Lodestar, the Quicksilver and Anvil rites, and Ridge Stalker and Ramhorn with their essences"
lane: sim
status: in-progress
owner: "Andria+Claude"
claimed: 2026-11-28 19:48 UTC
touches: [game/sim/, game/sim/budget.gd, game/data/rifts.json, game/data/monsters.json, game/data/essences.json, game/data/rites.json]
depends: [T-113, T-084]
---

## Goal

Meets C7 M4, C9 M4 and C11 M4. iron_barrow (rift 5): the lodestone pull every 450 ticks (a 30-tick hum, then 48 px over 6 ticks towards the room's stone, cut 1% per WGT point to 50%, 20 blunt within 16 px of it, stopped by walls); the basin and the anvil as devices; rites.json's first two rites, Quicksilver Draught (number 1: MR +3; a 45-tick channel for 40 fixed damage) and the Anvil Rite (number 2: PR +3; standing on the anvil tile when the drop-hammer lands after its 36-tick warning, a 52 physical hit): once per character, one per visit, refused and not spent past the 180 bp rite cap, never in a sealed rift. A sheet's `rites` apply their packets and Budget.audit's ERR_RITES refuses a sheet over 180 bp; C11 `rites` reports a rite taken. Ferrun on warden.gd with his cycle anchored to each hum: Rivet Hammer, Rivet Volley, the Anvil Verdict (Exposed or Hallowed for 150 ticks), Forge Brand and Lodestar. Ridge Stalker and Ramhorn with their essences at 5% inside; Ferrun's roll gives the warden Ramhorn (150 bp, rated 5, band II).

## Definition of done

- [ ] The pull and the Verdict tested with the notes' worked figures; a rite taken in a Bell descent reaches C11 and a second dose does nothing
- [ ] ERR_RITES tested at the cap; SIM_VERSION bumped

## Notes

Milestone M4. Design: Rift - The Iron Barrow, Boss - Ferrun the Rivet Saint, Hidden Pieces (the rite cap), Ramhorn Essence (warden form), Ridge Stalker Essence. Owner: permanent rites on chain outside the stat budget (T-112).

2026-11-28 (andria+claude): part 1 of 2 on main (SIM_VERSION 46): monsters.json ridge_stalker (29: ambusher, Skewer Shot line 160 x 8) and ramhorn (30: trait immovable: never knocked back or Pinned; Ram Charge line 96 x 16, knockback 48); essences.json ridge_stalker (19: Ambusher's Edge +25% on an enemy targeting nobody; red Skewer Shot through 3 at 120%, blue Scree Burst, yellow Weak Point +10% physical), ramhorn (20: Braced, block 8 stamina; grey Rooted Stance, no knockback or pull for 240 ticks, a roll ends it), ramhorn_warden (21, Ferrun's: 150 bp, rainbow). Next: Ferrun, the map, the pull, the basin and anvil, and rites.
