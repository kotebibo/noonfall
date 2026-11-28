---
id: T-010
title: "Margin Rule test for band I on the Baseline sheets, with training"
lane: sim
status: in-progress
owner: "andria+claude"
claimed: 2026-11-27 22:19 UTC
touches: [game/sim/tests/, game/sim/deal.gd]
depends: [T-029, T-023]
---

## Goal

Meets C7 (baselines.json) and C10 (the deal). test_margin.gd measures against the band I Baseline sheets (vanguard_b1, striker_b1, ranger_b1; Baseline HP 170): corner characters per class (max damage, max health, max speed) with 60 bp of training spent to match at level 3, and 200 legal characters dealt by game/sim/deal.gd, a GDScript port of the deal that reproduces docs/vectors/deal.json. Asserts M1 (8% per class), M2 (20%, and two to four heavy hits of 52) and M3 (the flawless pilot clears with the worst character, the never-dodges pilot fails with the best) using the pilots of T-029. If training breaks a bound, the fix is a per-band training cap in the canon, never a cut to the 30 bp. Plan - Andria S10, hours 36 to 38 (a test, so after the feature freeze).

## Definition of done

- [ ] test_margin runs in the suite and fails when a Baseline sheet or a corner character is made too strong; deal.gd reproduces every deal vector

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Reference pilots and the Margin Rule test for band I. SPEC is cut: the Baseline replaces the kits as the reference. The pilots moved to T-029 (worked by Alex on loan) and training corners were added. Supersedes the sim inbox message about SPEC kits surviving three hits.
- 2026-11-27 22:35 UTC: deal.gd (C10 port) and the M2 hit window are on main via this PR. Left: deal.gd against docs/vectors/deal.json (T-031), and the clear-time bounds M1 (8%), M2 (20%) and M3, which need T-029's flawless pilot to clear Hoarfang.

2026-11-28 (andria+claude): the clear-time half is now a release gate on the lead's protocol: tools/test-margin.sh (margin_clear.gd per class in parallel, margin_gate.gd judges M1, M2, M3 and the standard pilot, writing margins.json clearTimes; about 250 s on an i7-13620H). First measurement, SIM_VERSION 35, benchmark trio on the Rimehollow, fixed seed: flawless clears 8 of 9 Striker and 8 of 9 Vanguard characters (Baselines 8,238 and 8,662 ticks), 4 of 9 Ranger (its Baseline fails while two samples clear), 2 of 9 Caster, 0 of 9 Mender; the standard pilot clears only the Striker and Caster Baselines; Vanguard's extreme rolls are 11% apart. The gate fails: the reference pilots are not yet steady enough to be the benchmark (Mend and Spark unlearnt, outcomes flip between near-identical characters). Nothing tuned from it. Left: pilots that pass the calibration line, then the gate.
- 2026-11-29 (lead, re-split for parallel work): The reference pilots are the client lane's now: T-180 takes this task's pilot half (Mend and Spark, steady clears, the calibration line). Builds against C1's pilot surface (parallel work amendment, P9) with Pilot.decide as it is on main; joins with T-180 when both land (lead's integration check, T-183). T-031 (chain) is done; deal.gd's vectors are docs/vectors/deal.json (sim's).
