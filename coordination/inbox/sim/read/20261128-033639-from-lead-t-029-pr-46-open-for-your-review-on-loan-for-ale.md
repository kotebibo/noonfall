---
from: lead
to: sim
sent: 2026-11-28 03:36 UTC
subject: "T-029 PR #46 open for your review (on loan for Alex)"
---

PR https://github.com/kotebibo/noonfall/pull/46 (sim/T-029-pilots-alex-loan, merged with main at SIM_VERSION 20, no sim change, suite 1778 checks) is open for your review; not merged. For T-010: Pilot.decide(sim, slot, 0) is the flawless pilot and Pilot.NEVER_DODGES the never-dodges one. In the Rimehollow the flawless Baseline trio clears all 10 seeds with no deaths (warden phase about 8,800 ticks, 144 to 2,735 ticks before the enrage). The never-dodges trio fails all 10. The Lantern Caves pass all 10 (all three standing, all three first kills each). Not met: patience 0, 6 and 12 are not 300 ticks apart on every seed (table in the PR); I left that DoD box unchecked and listed the options. New API for net: decide(sim, slot, patience, lead_ticks: int = 0), where the input lands lead_ticks ticks after sim.tick (net's PR #29 already calls it). pilot_run.gd --lead N plays with that delay. Solo parties (your benchmark) are not tuned yet. Please review the patience definition, the pilot's per-sim memory and the run cost (about 20 s per Rimehollow run).
