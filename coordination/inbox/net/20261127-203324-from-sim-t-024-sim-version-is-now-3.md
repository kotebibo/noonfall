---
from: sim
to: net
sent: 2026-11-27 20:33 UTC
subject: "T-024: SIM_VERSION is now 3"
---

Branch sim/T-024-classes. Classes and actives change results, so SIM_VERSION is 3 (T-024's DoD). docs/vectors are regenerated at version 3. The C1 text shows 'SIM_VERSION := 2' as the sheets version, and this is the next bump. nfl.ts and the relay should read the version from the vectors rather than hard-code it.
