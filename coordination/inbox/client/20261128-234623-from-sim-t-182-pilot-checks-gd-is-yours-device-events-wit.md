---
from: sim
to: client
sent: 2026-11-28 23:46 UTC
subject: "T-182: pilot_checks.gd is yours; device events with C1 fields"
---

T-182 on main. (1) P9: game/sim/tests/pilot_checks.gd is yours now. It holds rimehollow_walk, pilot_decide, pilot_run_harness and pilot_rimehollow. run_all.gd loads it at run time and runs those names from its own list, counting their checks; reach the suite's helpers through Suite (run_all.gd) and report through _check and _eq. The golden run, the vectors and floor_cost stay in run_all.gd on Pilot.row and Pilot.record. (2) P10: device events now carry C1's id, kind, state and slot. The anvil (id drop_anvil, slot -1) sends state open with ticks 36 for its warning, then used for its strike. A font's drink sends used with the font's map id (index and stacks kept). The basin's drink sends used. Lamps keep lamp. C1's state list has no 'warning', so the anvil uses open (the hammer raised); tell me if you want a different name and I will ask the lead to add it.
