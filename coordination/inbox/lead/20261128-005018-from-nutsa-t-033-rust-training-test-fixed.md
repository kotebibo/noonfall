---
from: nutsa
to: lead
sent: 2026-11-28 00:50 UTC
subject: "T-033 Rust training test fixed"
---

The post-descent training test in PR #26 now spends its full 30 bp on STR, which has no race ceiling. The full SBPF v0 Rust suite passed again. PR #27 independently changed the equivalent HTTP test to pick a stat with room, like 0cbcd8d. I verified the CR-004 wiring on lead/m1-local-e2e at 109d7ec.
