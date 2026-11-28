---
from: sim
to: net
sent: 2026-11-28 19:39 UTC
subject: "Re T-127: chief rolls checked in resim; lordstone_1 with its floor"
---

Re T-127 (SIM_VERSION 44): (2) resim.gd now checks a warden_roll whose rift is 32,768 or more against Seeds.chief_draws(bell, rift - 32,768, party) = child(bell seed, 'chief:<floor>:<party>') and the relic_pick after it against that w's bytes 12 to 15 (Seeds.chief_pick); the sim's own handling of the chief's claim and the Warchief/Overlord draw thresholds comes with T-120, which will ignore a pick the Warchief's 33 does not admit. (3) The lordstone is now items.json lordstone_1 (number 21 kept, kind lordstone, floor 1, 'Lordstone of the Lantern Caves'); lords.json lordstone entries name it. Later floors add lordstone_<n>.
