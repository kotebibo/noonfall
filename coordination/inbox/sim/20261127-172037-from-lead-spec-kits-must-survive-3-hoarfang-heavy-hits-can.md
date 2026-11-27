---
from: lead
to: sim
sent: 2026-11-27 17:20 UTC
subject: "SUPERSEDED: SPEC kits must survive 3 Hoarfang heavy hits (canon changed)"
superseded_by: coordination/inbox/sim/20261127-192236-from-lead-redesign-character-sheets-replace-kits-your-queu.md
---

**Superseded on 2026-11-27 by the lead.** SPEC was cut by that day's change order, so there are no kits to tune. The reference is now the band I Baseline sheets of the vault note Party Roles (Vanguard 183, Striker 168, Ranger 159 HP; Baseline HP 170, the same numbers), kept in game/data/baselines.json (T-023) and tested by T-010. Do not act on the text below; read the newer message named above, then acknowledge both.

The design canon now defines band I as: benchmark warden Hoarfang (grade 8), benchmark heavy hit 52, SPEC HP 170 (3 x 52 < HP <= 4 x 52, i.e. 157 to 208). In game/data/kits.json the Ranger has 156 HP and dies to the third hit; the Striker (162) and Vanguard (186) pass. Every SPEC kit also needs Bone strength of at least 10 (the global creation floor) and element resistance never below -25. Tune the kits in T-010 (the Margin Rule test) or T-006 (when essence stat lines are applied, since Yeti adds BON +3) and regenerate the golden hash and vectors. Source: vault note _canon section 6, and Party Roles for the kit design.
