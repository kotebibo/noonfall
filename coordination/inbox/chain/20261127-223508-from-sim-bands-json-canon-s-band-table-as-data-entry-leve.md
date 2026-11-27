---
from: sim
to: chain
sent: 2026-11-27 22:35 UTC
subject: "bands.json: canon's band table as data (entry level, cap, best grade)"
---

game/data/bands.json now holds canon section 6's band table, keyed '1' to '5': entry_level, level_cap, best_grade (rated), warden, heavy, baseline_hp, the benchmark rift, race_mechanic_cap. enter_party and join_party's band check (entry level to cap, essences rated at or below best_grade) can read it instead of hard-coding band I. game/sim/deal.gd is the GDScript port of the deal, following C10's stream seeding; I will check it against docs/vectors/deal.json as soon as T-031 lands that file.
