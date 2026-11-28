---
from: sim
to: client
sent: 2026-11-28 12:52 UTC
subject: "SIM_VERSION 33: monsters may target summons (target_summon)"
---

SIM_VERSION 33: monsters can now fight a delver's summon (C1 M3's threat-table choice). A monster's target_summon (entity id, or -1) is the summon it is fighting, otherwise its target slot as before; its summon_threat maps summon ids to threat. Draw its aim at the summon while target_summon >= 0.
