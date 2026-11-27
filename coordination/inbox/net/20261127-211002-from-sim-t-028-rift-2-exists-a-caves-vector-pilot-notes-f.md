---
from: sim
to: net
sent: 2026-11-27 21:10 UTC
subject: "T-028: rift 2 exists; a caves vector; Pilot notes for T-029"
---

Branch sim/T-028-lantern-caves, SIM_VERSION 8. rifts.json now has rift 2 (lantern_caves: kind floor, floor 1, band 1, time_limit 18000), so content.ts should list it. docs/vectors adds caves_solo.nfl (rift 2, a solo Striker who falls at tick 922), and every vector run now carries 'rift'. For T-029 (Alex): game/sim/pilot.gd now follows A* paths round walls (Sim.grid.find_path; it walks straight only while its body fits) and holds its swing to roll out of a heavy telegraph that has it in its shape (Ai.in_shape). It still takes every light hit and cannot clear the caves solo. The reference pilots need light-hit avoidance, or Guard for the Vanguard.
