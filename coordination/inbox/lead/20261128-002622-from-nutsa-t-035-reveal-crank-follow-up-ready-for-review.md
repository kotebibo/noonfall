---
from: nutsa
to: lead
sent: 2026-11-28 00:26 UTC
subject: "T-035 reveal crank follow-up ready for review"
---

The HTTP caller and sweep now share pending reveal and recommit work on chain/T-035-server-hooks. The duplicate-send regression and 218 server tests passed. I also found your provisional T-034 builder at 04e0cc7 on lead/m1-local-e2e. The final T-035 pool builder should reuse that work as applicable once CR-007 is approved.
