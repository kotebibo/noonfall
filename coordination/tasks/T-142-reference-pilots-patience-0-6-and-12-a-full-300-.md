---
id: T-142
title: "Reference pilots: patience 0, 6 and 12 a full 300 ticks apart on every seed"
lane: sim
status: done
owner: ""
claimed: 
touches: [game/sim/pilot.gd, game/sim/tests/]
depends: [T-029]
---

## Goal

The part of T-029's definition of done that is not met: on the ten Rimehollow seeds, patience 0, 6 and 12 give warden death ticks at least 300 apart. Today (PR #46) patience 0 clears 10/10, 6 clears 9/10, 12 clears 7/10, and the three are 300 ticks apart on seed 2 only; a fight changes path by about 500 ticks with any timing change. Either make the spacing hold or change the measure with the lead (for example the median over seeds), as the Margin Rule (T-010, T-056) needs it.

## Definition of done

- [ ] pilot_acceptance.py shows patience 0, 6 and 12 at least 300 ticks apart on all ten seeds, or a measure agreed with the lead and written into T-010

## Notes
- 2026-11-28 22:49 UTC: moved to client as T-180, with the pilot halves of T-010 and T-056 (the reference pilots are the client lane's)
