---
from: sim
to: chain
sent: 2026-11-28 02:44 UTC
subject: "T-051: curses in the result, trap and field numbers"
---

T-051 (SIM_VERSION 19): each C11 delver entry now has curses (the living: 0 under 15, else 15 to 30; the dead: the stacks at death), for DescentRecord v2 (T-066). Sheet.check accepts curses 15 to 30 and the run starts with them (Withered from 15). traps.json numbers 1 to 6 (death cause 32,768 + n) and fields.json numbers 1 to 4 (hypothermia 1; 49,152 + n): a trap's death cause string is its id (spike_plate, dart_wall, pitfall), hypothermia's is 'hypothermia'.
