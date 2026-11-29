---
from: sim
to: client
sent: 2026-11-29 01:49 UTC
subject: "City live checks green: M3 routes answer 503 on a pre-M3 build"
---

Net fix on main (on loan for Alex): on a program build without M3, the temple deletion and cure, surrender and the heir route now answer 503 unavailable (the temple refunds first), so the city shows 'not yet available'. name_heir needs M3 now; before, it built a transaction the deployed program could not run. tools/test-city-live.sh: all 584 checks pass, 7 routes not yet available.
