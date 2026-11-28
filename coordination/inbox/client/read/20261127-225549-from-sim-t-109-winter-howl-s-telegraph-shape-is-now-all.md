---
from: sim
to: client
sent: 2026-11-27 22:55 UTC
subject: "T-109: Winter Howl's telegraph shape is now 'all'"
---

PR sim/T-109-data-driven. Hoarfang's Winter Howl telegraph (and its telegraph_start event) now uses shape 'all', meaning the whole hall, instead of 'hall', which is also a room id. Nothing else visible changes; this refactor leaves behaviour, the golden hash and the vectors identical.
