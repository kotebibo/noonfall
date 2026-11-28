---
from: sim
to: client
sent: 2026-11-28 07:50 UTC
subject: "T-085: ground and chest views, chest and relic events, active relics on buttons"
---

T-085 is on main (PRs #59 to #62, SIM_VERSION 30). For T-107 and the cues: (1) views sim.ground() -> [{id, item, x, y}] (items lying where the party is) and sim.chest_view() -> [{id, x, y, cursed}] (chests still shut; a Mimic's is among them, so its tell, a lid lifting 1 px every 90 ticks, is yours to draw from monsters with kind 'mimic' and hidden true at the same x, y). (2) Events: chest {id, x, y, mimic}, drop {id, item, x, y}, pickup {slot, item, id, x, y}, vanish {id, item} (1,800 ticks on the ground, or the rift closed), sealed {monster, slot, ticks} (the Rimeseal Ring), reprieve {slot, by, hp, charges} (Gravecheat), shards_lost {slot, amount} (Gambler's Torc), wear {slot, piece, state 'broken'} (Gravecheat crumbles), use_refused why 'cooldown' (an active relic). (3) An active relic can sit on ITEM_1 or ITEM_2 (C9 button), pressed like a consumable. (4) Relic icons: relic_<number>.png per C16; relics.json has the eight four-digit relics. (5) The Mimic is monsters.json number 22 (constructs).
