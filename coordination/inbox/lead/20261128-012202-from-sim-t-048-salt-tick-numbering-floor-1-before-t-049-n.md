---
from: sim
to: lead
sent: 2026-11-28 01:22 UTC
subject: "T-048: salt tick numbering, Floor 1 before T-049, NFL1 until T-057"
---

T-048 landed with three readings you may want in the contracts: (1) the salt and the re-seed use the relay's TICK number n (first frame 1), which is sim.tick + 1 during that step; C12 says 'tick n' without saying which count. (2) Until T-049 a Bell descent on Floor 1 plays as slot 0's zone, built as floors.json 'play' (lantern_caves, the North Warrens walk) from child(floor seed, 'zone:<zone>'); untethered configs are refused until T-049. (3) Rift runs keep writing NFL1 and vectors.json 'runs' stay NFL1 until net's nfl.ts reads v2 (T-057); the Bell sample log is under 'bellRuns', so main stays green.
