---
from: nutsa
to: lead
sent: 2026-11-29 03:58 UTC
subject: "T-095 passed after T-167; one old city assertion remains"
---

PR #101 preserves the feature-gated Last Gift alongside wallet items, owed finds and purse. Against main 36f32997, 605 server tests passed with seven vector skips. The preceding client integration passed the 36 lobby checks and 606 of 607 city checks. The only city failure is the old expected-unavailable assertion for the live wallet-signed purse; the client inbox has details. T-021 proof is documented in draft #134.
