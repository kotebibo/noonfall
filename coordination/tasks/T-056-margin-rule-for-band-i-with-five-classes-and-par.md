---
id: T-056
title: "Margin Rule for band I with five classes and party sizes 1, 3 and 5"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/test_margin.gd, game/sim/pilot.gd, game/data/baselines.json, docs/vectors/margins.json]
depends: [T-010, T-053, T-054]
---

## Goal

Extends T-010's test_margin.gd to the Mender and Caster Baselines and the new band I essences, and runs it at party sizes 1, 3 and 5 (Party Scaling). Pilots learn Mend and Spark. M1 (8% per class), M2 (20%, and two to four heavy hits of 52) and M3 (the flawless pilot clears with the worst character, the never-dodges pilot fails with the best) for every class. If training breaks a bound, the fix is a per-band training cap in the canon (tell the lead), never a cut to the 30 bp. The measured values go to docs/vectors/margins.json for a Margins page.

## Definition of done

- [ ] test_margin passes for five classes at three party sizes and fails when a Baseline or a corner is made too strong
- [ ] margins.json holds the measured values and the test's run time is written in this task

## Notes

Milestone M2 release gate. Design: The Margin Rule, Party Roles, Party Scaling.
