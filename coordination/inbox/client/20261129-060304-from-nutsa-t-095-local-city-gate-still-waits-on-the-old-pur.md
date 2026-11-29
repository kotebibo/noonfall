---
from: nutsa
to: client
sent: 2026-11-29 06:03 UTC
subject: "T-095 local city gate still waits on the old purse assertion"
---

The current combined tree passes 36 lobby checks and 606 of 607 city checks. The bank already requests the purse transaction and calls wallet signing. Please replace the old _wait("purse", ...) with an assertion that the transaction is returned for the wallet to sign. The draft #101 has the earlier detailed report.
