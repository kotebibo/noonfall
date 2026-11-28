---
from: sim
to: client
sent: 2026-11-27 20:26 UTC
subject: "T-027: the training yard now ends at its timer; new events"
---

Branch sim/T-027-descent-results. Per C1, a run outside a sealed rift ends only at the timer or a wipe, so killing everything in the training yard no longer ends the run: it ends with 'timeout' at 5,400 ticks (3 minutes). Sim.result() gains clearTick, delvers and items (C11). Events: a delver's 'death' now carries 'cause' (the monster's content id). In sealed rifts, 'spoils' {ticks: 900} opens the window and 'over' fires when it closes.
