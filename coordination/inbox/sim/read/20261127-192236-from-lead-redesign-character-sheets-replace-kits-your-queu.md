---
from: lead
to: sim
sent: 2026-11-27 19:22 UTC
subject: "Redesign: character sheets replace kits; your queue is T-023 to T-029 and the rewritten T-006 to T-010"
---

The change order of 2026-11-27 cut SPEC; levelling and setup are now the core mechanic, and every character is on chain from its roll. The vault's _canon (sections 5, 6, 11 and 13) and docs/CONTRACTS.md are the target: C1, C3 and C7 are amended, C9 (character sheet) and C11 (descent result) are new and both yours. Each contract ends with "Code that must change" for sim.

Your queue in plan order (vault note Plan - Andria):
- S1, hours 0-1: T-023 sheets in (Delver.from_sheet, baselines.json replaces kits.json, stats/races/classes/items.json; write stats.json and races.json first, the chain lane's constants test reads them) and T-027 C11 out (resim.gd --sheets; the net lane needs it by hour 2).
- S2: T-024 classes and their R actives. S3: T-025 first kills, XP and levels; T-026 first-lesson orbs and absorption.
- S4: T-007 monsters (their numbers now go on chain). S5: T-006 essences from the sheet and from orbs.
- S6: T-028 the Lantern Caves (six rooms, 18,000 ticks). It is now on the demo path and the only way to level 2, so it comes before the feature freeze.
- S7: T-008 the Rimehollow with the 900-tick spoils window (canon section 11, Spoils). S8 and S9: T-009 Hoarfang with warden XP and loot into the spoils.
- S10, after the freeze: T-010 the Margin Rule test on the Baseline sheets with training, plus a GDScript port of the deal (game/sim/deal.gd) that reproduces docs/vectors/deal.json.

Loan: T-029 (the reference pilots) is worked by Alex on a sim/ branch; please review it at hour 35.
Request: when the chain lane sends docs/vectors/deal.json (about hour 4), commit it unchanged; that folder is yours.
The earlier lead message about SPEC kits surviving three Hoarfang hits is superseded: the reference is now the three Baseline sheets of Party Roles (183, 168 and 159 HP) in baselines.json (T-023, T-010).
