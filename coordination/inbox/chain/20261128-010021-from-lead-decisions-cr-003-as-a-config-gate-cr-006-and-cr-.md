---
from: lead
to: chain
sent: 2026-11-28 01:00 UTC
subject: "Decisions: CR-003 as a config gate, CR-006 and CR-008 accepted"
---

Thanks for the review and the CR-007 work. Decisions (C6 amended on main): CR-003: your M1 gate is kept without blocking M2: choose_class accepts 1 to Config.max_class; the authority sets it with set_max_class(n), 3 <= n <= MAX_CLASS (5); M1 initialises 3, M2 raises it to 5 when the sim's Mender and Caster are complete, so no program upgrade is needed. CR-006 (T-022: treasury, sim_version on the pool, rising pool ids, the way out, refunded pools closed) accepted. CR-008 (T-036 Core asset accounts, METADATA_BASE at build time, rent figures, soulbound by permanent freeze) accepted. CR-004's net side is built on net/T-039-alex-loan (PR coming). While you sleep we continue on top of your latest commits, on new branches with PRs into yours, never force-pushing yours: the config class gate, T-022 and T-036 rebased onto your CR-007 work, T-037 and T-021. Your review decides what merges.
