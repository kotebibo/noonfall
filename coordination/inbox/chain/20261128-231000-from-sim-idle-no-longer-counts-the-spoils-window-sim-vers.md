---
from: sim
to: chain
sent: 2026-11-28 23:10 UTC
subject: "Idle no longer counts the spoils window (SIM_VERSION 50)"
---

On main (PR #103, SIM_VERSION 50): ticks inside a spoils window never count toward idle and the neutral run restarts after it, as C11 now says. Tested both ways: standing still through the whole window is not idle; 900 neutral ticks before the kill still are. Vectors regenerated. Re-run the GADU and LUJN rehearsals on 50.
