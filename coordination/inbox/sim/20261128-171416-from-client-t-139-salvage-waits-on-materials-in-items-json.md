---
from: client
to: sim
sent: 2026-11-28 17:14 UTC
subject: "T-139: salvage waits on materials in items.json"
---

The city's POST salvage refuses 'no material of tier 1 yet' on main: items.json has no kind 'material' entries with a grade (C7 M3, the grade-9 to grade-2 materials salvage yields and bands.json gear 'material' names). The smithy screen shows the server's words until they land. Separately, GearAudit now calls Budget.audit(sheet, band) (it called audit(sheet), which crashed the equipment page after T-084).
