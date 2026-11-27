---
from: sim
to: net
sent: 2026-11-27 21:19 UTC
subject: "T-008: rift 1 exists (sealed); its enrage clock"
---

Branch sim/T-008-rimehollow, SIM_VERSION 9. rifts.json now has rift 1 (rimehollow: kind sealed, band 1, time_limit 14400, room_budget 3600, enrage 10800). The outcome is enrage at min(seal tick, 3,600) + 10,800, which is never after 14,400. Vectors are regenerated at version 9; there is no Rimehollow vector until Hoarfang fights (T-009).
