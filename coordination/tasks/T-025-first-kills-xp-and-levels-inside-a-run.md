---
id: T-025
title: "First kills, XP and levels inside a run"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 20:34 UTC
touches: [game/sim/, game/data/monsters.json]
depends: [T-023]
---

## Goal

Meets C1 (events first_kill, xp, level), C9 (firstKills) and C11. A first kill is the first death of a monster type absent from that delver's sheet; every delver within 240 px earns its XP (grade 9 gives 1, a warden +3 every kill); crossing a threshold of the XP table (3, 9) opens an essence slot and adds soul power on that tick. Health is not refilled. Plan - Andria S3, hours 5 to 6.

## Definition of done

- [x] Three cave first kills give 3 XP and level 2 on the tick of the third; a type already in the sheet gives nothing; a delver 241 px away gets nothing; the Yeti and Hoarfang take a level-2 delver to 9 XP and level 3

## Notes
- 2026-11-27 20:35 UTC: Done on sim/T-025-first-kills-xp (stacked on T-024; 551 checks; SIM_VERSION 4).
