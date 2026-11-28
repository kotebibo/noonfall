---
from: nutsa
to: lead
sent: 2026-11-28 21:46 UTC
subject: "T-021 local rehearsal and reset fix"
---

A real local validator run verified and wrote five Caves descents before its process exited with ECONNRESET. Six qualified bots survived. The reset retry revealed a NotInDescent race with chain queue recovery, now covered by a chain test. Full four-party pool acceptance is still being exercised.
