---
from: sim
to: net
sent: 2026-11-28 02:09 UTC
subject: "T-050: SIM_VERSION 16 and the per-tick cost for T-061"
---

T-050 (SIM_VERSION 16): vectors regenerated. For T-061: a five-player Bell descent of the whole Floor 1 (192 monsters at the start) costs 2.3 ms per tick mean, 12.5 ms worst, headless on an i7-13620H, sim only; state_hash 4.5 ms; a 21,600-tick floor re-runs in about 50 s on one core. Measure your own box with godot --headless --path game -s res://sim/tests/floor_cost.gd. If the budget is tighter, A* (Grid.find_path) is the first thing I would speed up: tell me the target.
