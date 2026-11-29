---
id: T-123
title: "Barbarians: six mark stages, Raw Mark, the Ember, Iron and Feral branches, and the gifted essence of a Last Gift"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/, game/sim/budget.gd, game/data/races.json, game/data/statuses.json]
depends: [T-084]
---

## Goal

Meets C20 and C9 M4. A Barbarian sheet's `blood` (`marks` 0 to 6, `branch`, `raw`) applies the stage packets of races.json (stage 1 STR +1 PAIN +2, stage 2 BON +2, each branch step 30 bp: ember SEN-fire +2 RES-fire +2, iron PR +1, feral AGI +2 END +2) except the stage still raw. While `raw` is above 0 the delver carries Raw Mark (max stamina -15%, hit-stun +2 ticks) and each tick alive in a Bell descent serves one tick, reported as C11 `rawServed`. Branch passives once stage 3 has set: Kindled, Set Jaw and Blooded, inside the caps. Budget.audit refuses blood above the race-mechanic cap of a sealed rift's band (ERR_BLOOD). A Last Gift needs nothing new: the gifted essence is slot 0 of a level-1 sheet, which therefore absorbs nothing before level 2; test it.

## Definition of done

- [ ] Packets, Raw Mark and its serving tested; ERR_BLOOD tested at band I's 40 bp
- [ ] SIM_VERSION bumped

## Notes

Milestone M4. Design: Barbarians, Races Overview (the band caps), C20. Raw Mark is served only in Bell descents (T-112).
- 2026-11-29 (lead, re-split for parallel work): T-112 (lead) is done. The sim reads only the sheet's `blood` (C9 M4); the Bloodline account is chain's T-162 and the server's sheetOf net's T-163. rawServed reaches the server through C11 M4: net builds the v3 record against a hand-written result (T-169). Joins at T-185.
