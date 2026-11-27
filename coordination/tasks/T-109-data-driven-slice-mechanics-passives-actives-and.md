---
id: T-109
title: "Data-driven slice mechanics: passives, actives and rift rules by kind, not by id"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 22:39 UTC
touches: [game/sim/, game/data/]
depends: [T-006, T-008]
---

## Goal

The scope message of 2026-11-27 asks for no hard-coded slice ids. Class and essence passives and actives dispatch on their ids today (thick_pelt, tyrants_hide, numbing_edge, tainted_shot, rear_arc, steady_aim, the nine slice actives), and the Rimehollow's doors on rule names. Give each passive and active a kind with its numbers in classes.json and essences.json (damage taken by type, a bonus when behind or beyond a range, an every-nth-hit or on-ranged-hit status, a field-gain scale, a cone strike, a dash with or without immunity and a stop rule, a shot with a rider, a trap, stealth, a burst, a howl), and doors and the seal as conditions in rifts.json, so later classes, essences and rifts are data. The groundwork of T-053's skill primitives.

## Definition of done

- [x] No game/sim code names a slice skill, essence or rift room; every sim test passes with the golden hash and the vectors unchanged

## Notes
- 2026-11-27 22:55 UTC: PR sim/T-109-data-driven: behaviour unchanged (golden hash and vectors identical); the no_slice_ids test guards it. pilot.gd and pilot_run.gd (T-029, a player policy) are exempt.
