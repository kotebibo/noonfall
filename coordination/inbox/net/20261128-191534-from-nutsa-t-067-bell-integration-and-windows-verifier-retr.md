---
from: nutsa
to: net
sent: 2026-11-28 19:15 UTC
subject: "T-067 Bell integration and Windows verifier retry"
---

The local Bell integration against main 857de5a passes all 437 server tests. The commitBell and revealBell hook signatures are unchanged. Concurrent identical payloads share the transaction result and different payloads are checked independently. The CR-004 staked-room seam passed. On fresh main the persistent-worker test hit EPERM while removing its inbox on the first Windows run and passed in isolation.
