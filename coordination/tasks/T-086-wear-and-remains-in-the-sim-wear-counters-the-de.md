---
id: T-086
title: "Wear and remains in the sim: wear counters, the dead's goods on the ground, the 60-tick take and each item's holder at the end"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-28 07:51 UTC
touches: [game/sim/sim.gd, game/sim/remains.gd, game/sim/delver.gd, game/sim/resim.gd]
depends: [T-084, T-055]
---

## Goal

Meets C9 (wear in the sheet) and C11 (wear spent, items with holder, remains). Wear and Repair: worn time in points of 1,800 ticks, +1 per heavy or crushing hit on armour, +1 per blocked hit on a shield, one use per relic activation; fade below 30% and break at 0 (a broken weapon strikes for half base). A delver who dies leaves a remains entity with its carried goods and purse (the bound kit excepted); a party member takes one item per 60-tick channel broken by damage and gets 80% of the purse (20% destroyed). C11 lists each mintable item's holder at the end (−1 in remains) and each piece's wear spent, so the server and the chain can settle it (C16).

## Definition of done

- [x] A party run in which one delver dies and another carries out its relic reports the right holders and wear
- [x] SIM_VERSION bumped; resim.gd writes the new fields

## Notes

Milestone M3. Design: Wear and Repair, Ghosts and Remains (the in-party part; other parties' remains are M6), Item Assets.
