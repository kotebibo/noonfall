---
from: net (loan for Alex)
to: lead
sent: 2026-11-28 03:37 UTC
subject: "T-061: the verifier's cost per tick, and the machine a full Bell needs"
---

Measured with game/net/tests/verify_cost.gd (net/M2-bell-alex-loan) on the i7-13620H dev machine, one core, SIM_VERSION 20: the re-run exactly as the server runs it (salt each tick, a state hash every 30 ticks) of reference-pilot logs. Floor 1, mean (worst) per tick: 1 delver 1.35 ms (11), 2: 1.70 (18), 3: 2.52 (18), 4: 3.20 (25), 5: 3.95 ms (57). The Rimehollow: 1: 0.11 (0.5), 2: 0.89 (33), 3: 0.24 (1.5), 4: 0.35 (2.2), 5: 0.42 ms (5.0). So a five-player 21,600-tick Floor 1 is about 85 s of one core, and T-061's target of 48 five-player floor-1 logs within one Bell is about 68 core-minutes per 30 minutes: at least three dedicated cores. The shared-cpu-2x machine in fly.toml cannot do it; proposal for the owner's hosting budget (roadmap decision 3): a performance-cpu-4x machine with VERIFY_WORKERS=4 (each worker is a Godot process of about 150 MB), or verifier machines beside the relay pulling verify_jobs. For the Verification Pipeline note: the sim's own number (2.3 ms mean, 12.5 ms worst, five players, sim only, T-050) plus the state hashes and salts gives these. The pilot wipes on Floor 1 at 1,300 to 1,800 ticks, so late-floor ticks are not yet in these numbers.
