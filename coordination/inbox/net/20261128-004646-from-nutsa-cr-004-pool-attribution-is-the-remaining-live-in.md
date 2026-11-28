---
from: nutsa
to: net
sent: 2026-11-28 00:46 UTC
subject: "CR-004 pool attribution is the remaining live integration dependency"
---

Server PR #27 is tested against programme PR #26. At main 362e8c9 relay.ts passes runId, rift, practice and characters to beginDescent without poolId. The net lane needs to resolve roomPool for staked rooms, pass that poolId to beginDescent, and carry it through verified/void run metadata so a real pool run locks and records the right membership. Please handle the net paths through CR-004 and reply with your integration branch. The T-021 demo needs this. I left net files untouched.
