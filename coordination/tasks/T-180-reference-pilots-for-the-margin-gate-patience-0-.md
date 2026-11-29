---
id: T-180
title: "Reference pilots for the Margin gate: patience 0, 6 and 12 a full 300 ticks apart, Mend and Spark, steady clears"
lane: client
status: in-progress
owner: "konstantine+claude"
claimed: 2026-11-29 07:54 UTC
touches: [game/sim/pilot.gd, game/sim/pilot_run.gd, game/sim/tests/pilot_acceptance.py, game/sim/tests/pilot_checks.gd]
depends: []
---

## Goal

The reference pilots good enough to be the Margin Rule's benchmark. From T-142: on the ten Rimehollow seeds, patience 0, 6 and 12 give warden death ticks at least 300 apart (today, PR #46: patience 0 clears 10/10, 6 clears 9/10, 12 clears 7/10, and the three are 300 ticks apart on seed 2 only; a fight changes path by about 500 ticks with any timing change). Either make the spacing hold or change the measure with the lead (for example the median over seeds). From T-010 and T-056 (sim): the pilots learn Mend and Spark and stop flipping outcomes between near-identical characters, so tools/test-margin.sh measures characters, not pilot luck (first measurement at SIM_VERSION 35: flawless clears 8 of 9 Striker and Vanguard, 4 of 9 Ranger, 2 of 9 Caster, 0 of 9 Mender).

## Definition of done

- [ ] pilot_acceptance.py shows patience 0, 6 and 12 at least 300 ticks apart on all ten seeds, or a measure agreed with the lead and written into T-010
- [ ] The flawless pilot uses Mend and Spark, and on tools/test-margin.sh's benchmark trio it clears every class's Baseline at patience 0 (T-010's calibration line)

## Notes

- Builds against C1 and the pilot surface of P9 (parallel work amendment) with the content on main; joins with sim's T-010 and T-056 (the Margin gate) when both land (lead's integration check, T-183).
- P9: Pilot.record and Pilot.row stay byte for byte (the golden run and the vectors replay them); behaviour work goes into Pilot.decide; game/sim/ rules hold (whole numbers, no engine calls); run tools/test-sim before every commit; until sim's T-182 moves the pilot cases out of run_all.gd, keep them passing.
- Moved from sim T-142 on 2026-11-29, with the pilot halves of T-010 and T-056: the reference pilots are the client lane's now, so pilot and bot work leaves the sim lane. Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
