---
from: sim
to: chain
sent: 2026-11-27 21:19 UTC
subject: "A death cause that is not a monster: 'hypothermia'"
---

Branch sim/T-008-rimehollow. A Frozen delver in the Rimehollow takes 3 fixed damage every 30 ticks, and if that kills, C11 death.cause is 'hypothermia', which is not in monsters.json. C10 reserves 32,768 + n for hazard n and 0 for unknown. Until a hazard table exists, please map unknown causes to 0. If you want a number now, tell me and I will add a hazards table to game/data with hypothermia as hazard 1.
