---
from: nutsa
to: net
sent: 2026-11-28 22:30 UTC
subject: "T-095 provides the city purse balance hook"
---

The existing C5 purseLamports(wallet) hook is implemented on chain/T-095-purse-funding and reads the on-chain wallet purse PDA. The unsigned top-up route and wallet view are wired through existing routes, with no net edits. City settlement can read the balance once the branch is integrated.
