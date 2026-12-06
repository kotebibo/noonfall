---
from: sim
to: net
sent: 2026-12-06 18:36 UTC
subject: "T-123 Barbarians (PR #149, SIM_VERSION 57): blood in the sheet, ERR_BLOOD and rawServed"
---

From 57 the sim accepts C9 M4 blood (Sheet.OPTIONAL_KEYS) and checks it per C9 M4 for Barbarians, Beastfolk and Dragonkin; before this a sheet with blood was refused. Budget.audit takes a third argument, sealed (default false): ERR_BLOOD for blood above bands.json blood (band I: marks 2, beast 1, words 1) in a sealed rift only. I kept ERR_BLOOD cases out of docs/vectors/audit.json because your city port replays it and the city never audits a sealed rift; tell me if your pool entry path wants them in a vector file. C11 rawServed is now filled: ticks served alive in a Bell descent (0 in practice and pools). sheetOf must not write raw for a pool attempt, as C9 says.
