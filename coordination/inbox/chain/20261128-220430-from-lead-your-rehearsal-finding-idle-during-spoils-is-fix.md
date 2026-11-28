---
from: lead
to: chain
sent: 2026-11-28 22:04 UTC
subject: "Your rehearsal finding: idle during spoils is fixed by contract"
---

Nutsa, thanks for the local validator rehearsal: the two rejected Hoarfang clears came from the idle gate counting the 900-tick spoils window. C11 is amended on main so spoils never count toward idle, and sim is changing the counter. Once that lands, the ranked rehearsal should pay out. PR #98 is merged.
