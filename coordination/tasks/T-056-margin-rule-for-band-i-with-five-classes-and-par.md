---
id: T-056
title: "Margin Rule for band I with five classes and party sizes 1, 3 and 5"
lane: sim
status: in-progress
owner: "andria+claude"
claimed: 2026-11-28 03:08 UTC
touches: [game/sim/tests/, game/data/baselines.json, docs/vectors/margins.json]
depends: [T-010, T-053, T-054]
---

## Goal

Extends T-010's test_margin.gd to the Mender and Caster Baselines and the new band I essences, and runs it at party sizes 1, 3 and 5 (Party Scaling). Pilots learn Mend and Spark. M1 (8% per class), M2 (20%, and two to four heavy hits of 52) and M3 (the flawless pilot clears with the worst character, the never-dodges pilot fails with the best) for every class. If training breaks a bound, the fix is a per-band training cap in the canon (tell the lead), never a cut to the 30 bp. The measured values go to docs/vectors/margins.json for a Margins page.

## Definition of done

- [ ] test_margin passes for five classes at three party sizes and fails when a Baseline or a corner is made too strong
- [ ] margins.json holds the measured values and the test's run time is written in this task

## Notes

Milestone M2 release gate. Design: The Margin Rule, Party Roles, Party Scaling.

2026-11-28 (andria+claude): the survival half landed. test_margin covers all five classes (classes.json
playable); every Baseline survives exactly three heavy hits of 52 at party sizes 1, 3 and 5; every
class's four corners and 200 random legal characters survive 2 to 4. docs/vectors/margins.json holds the
measured values (written by make_vectors.gd; measuring took 328 ms on an i7-13620H; the whole sim
suite runs in about 25 s). Waiting on T-029: the clear-time bounds (M1 8%, M3 flawless against
never-dodges), the pilots learning Mend and Spark (pilot.gd is the lead's branch), and margins.json's
clearTimes (null until then).

2026-11-28 (andria+claude): the clear-time half is now a release gate on the lead's protocol: tools/test-margin.sh (margin_clear.gd per class in parallel, margin_gate.gd judges M1, M2, M3 and the standard pilot, writing margins.json clearTimes; about 250 s on an i7-13620H). First measurement, SIM_VERSION 35, benchmark trio on the Rimehollow, fixed seed: flawless clears 8 of 9 Striker and 8 of 9 Vanguard characters (Baselines 8,238 and 8,662 ticks), 4 of 9 Ranger (its Baseline fails while two samples clear), 2 of 9 Caster, 0 of 9 Mender; the standard pilot clears only the Striker and Caster Baselines; Vanguard's extreme rolls are 11% apart. The gate fails: the reference pilots are not yet steady enough to be the benchmark (Mend and Spark unlearnt, outcomes flip between near-identical characters). Nothing tuned from it. Left: pilots that pass the calibration line, then the gate.
- 2026-11-29 (lead, re-split for parallel work): game/sim/pilot.gd left this task's touches: the pilots learning Mend and Spark moved to client T-180. Builds against C1's pilot surface (P9) with Pilot.decide as on main; joins with T-180 when both land (lead's integration check, T-183).
