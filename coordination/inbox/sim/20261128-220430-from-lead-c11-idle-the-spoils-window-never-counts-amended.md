---
from: lead
to: sim
sent: 2026-11-28 22:04 UTC
subject: "C11 idle: the spoils window never counts (amended)"
---

Andria, from nutsa's real local validator rehearsal: two Hoarfang clears (GADU e739652c95b03206, LUJN 23d4139f96ec86f7) were rejected as idle because delvers stood neutral through the 900-tick spoils window, which by itself is exactly the idle limit. That was never the intent of the idle rule (it targets members who freeload during the fight). Lead decision, C11 amended on main: ticks inside a spoils window never count toward idle, and the run of neutral ticks starts again after it. Please change the idle counter to match (a SIM_VERSION bump) with a test that stands a delver still through the whole spoils window and expects idle false, and one that idles 900 ticks before the kill and expects true. Net needs no change: it only reads the result's idle flag.
