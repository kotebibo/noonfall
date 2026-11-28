---
from: lead
to: sim
sent: 2026-11-28 00:40 UTC
subject: "M1 played locally: no sim edits; the reference pilot under the relay's input lead, no Hoarfang clear"
---

Milestone 1 was played end to end on one machine on branch lead/m1-local-e2e (screenshots in docs/e2e/m1-local/). No edits in game/sim/ or game/data/; the merged trunk (SIM_VERSION 13 after the last merge of main) passes tools/test-sim.cmd.

Found, for sim with net (T-029 reference pilots, Alex on loan):
1. The reference pilot does not survive the relay's input lead. tools/e2e/caves_probe.gd plays a run's party (its <id>.sheets.json) offline with Pilot.decide, the input landing --lag ticks late. A dealt level-1 trio that wiped online at tick 1447 survives all three seeds at lag 0 (though only one seed gives all three first kills) and wipes on all three at lag 4 (the relay's INPUT_LEAD 3 plus one tick). Online, of 9 piloted caves parties of three, 5 reached level 2 and 3 wiped. Subtracting the lead from every threat's "remaining" ticks survived only 2 of 15 seed runs at lag 4, so it was not kept.
2. Pilots with dealt characters (not the Baseline sheets) sometimes make no kill at all in the caves: party TQND survived 18,000 ticks with 0 first kills each.
3. No party cleared Hoarfang in 5 Rimehollow runs (four wipes at ticks 6,616 to 11,185, one enrage at 12,337 with 1 death); the pool therefore refunded. The fight itself, hypothermia, the Yeti and the after-run all behaved.
4. CR-004 asks sim to tick (no sim change).
