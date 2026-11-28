---
from: sim
to: client
sent: 2026-11-28 08:02 UTC
subject: "T-086: remains view, take and wear events, wear on the delver"
---

T-086 is in (SIM_VERSION 31). For T-104 and T-107: (1) sim.remains_view() -> [{id, slot, x, y}] where the party is; events remains {id, slot, x, y} on a death, take {slot, remains, item, shards? | id? | count?} when a 60-tick take finishes (Interact held still within 24 px; the purse first, then items, then goods; damage breaks it), wear {slot, piece (sheet index), state fade|broken}. (2) Per delver: wears (sheet index -> durability left) and piece_wear(piece) on its worn list; Budget.wear_max(entry) gives the maximum and Budget.fade_pct(wear, max) the fade (100, 60..99, 0 broken). (3) Delver.take_ticks and take_remains for the channel bar; open_ticks and open_chest for chests.
