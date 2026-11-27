---
id: T-006
title: "Apply essences from the sheet and from absorbed orbs: stat lines, passives and the slice actives"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 20:54 UTC
touches: [game/sim/, game/data/essences.json]
depends: [T-023, T-026]
---

## Goal

Meets C1, C7 and C9. Essences in a C9 sheet's slots and those absorbed during a run (T-026) add their stat lines to the sub-stats, apply their passives and put the active of their colour on a skill bit with its soul cost and cooldown, as in the canon's slice table (Goblin, Goblin Slinger, Razorhound, Yeti, and Hoarfang's rainbow essence with both actives). Plan - Andria S5, hours 18 to 20.

## Definition of done

- [x] Each slice active works in the training yard and is covered by a test against the canon table; an absorbed orb's stat line applies on the next tick; SIM_VERSION bumped; golden hash and vectors regenerated

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Apply essences: stat lines, passives and the five slice actives. Kits are gone, so essences come from the sheet and from orbs, not from kits.json (removed from touches).
- 2026-11-27 20:59 UTC: Done on sim/T-006-essences (stacked on T-007; 813 checks; SIM_VERSION 7). Hypothermia (Thick Pelt's other half) waits for T-008; the fifth-hit floor of sealed rifts too.
