---
id: T-023
title: "Characters in: C9 sheets, training-aware derived stats, the character data files and baselines.json"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 20:04 UTC
touches: [game/sim/, game/data/, docs/vectors/]
depends: [T-001]
---

## Goal

Meets C1, C3, C7 and C9 (the sim items of their 'Code that must change'). Sim.create takes a C9 sheet per slot and refuses unknown keys; Delver.from_sheet derives HP, stamina, soul power, speed and recovery from dealt plus trained sub-stats with the structural caps, and takes weapon, passive and active from classes.json. kits.json becomes baselines.json (vanguard_b1, striker_b1, ranger_b1: the Party Roles stat blocks as C9 sheets); stats.json and races.json come first because the chain lane's constants test reads them, then classes.json and items.json; sheet_hashes() replaces loadout_hashes(); SIM_VERSION 2. Plan - Andria S1, hours 0 to 1.

## Definition of done

- [x] The Baseline sheets give 183, 168 and 159 HP and survive exactly three heavy hits of 52; one trained BON point adds 3 HP; a sheet with an unknown key is refused; docs/vectors regenerated with sheets; tools/test-sim prints ALL SIM TESTS PASSED

## Notes
- 2026-11-27 20:22 UTC: Done on sim/T-023-character-sheets (ALL SIM TESTS PASSED, 390 checks). Strict C1, no kit alias: merge together with net's T-038. No PR opened yet.
