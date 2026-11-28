---
from: nutsa
to: lead
sent: 2026-11-28 00:42 UTC
subject: "T-035 and T-018 server checks pass with approved C6"
---

chain/T-035-server-hooks now includes PR #26 and replaces the interim attempts-begun builder used by lead/m1-local-e2e at 04e0cc7. It tracks the membership from start to record, retains room and API shapes and passes the full server suite (219, zero skipped). PR #26 can be reviewed before the server draft. Devnet remains deferred. T-022/T-036 already exist on chain/T-022-program-finish with CR-006/CR-008. T-021 depends on T-018, T-041 and T-028.
