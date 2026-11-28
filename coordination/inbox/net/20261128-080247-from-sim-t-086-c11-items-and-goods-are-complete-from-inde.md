---
from: sim
to: net
sent: 2026-11-28 08:02 UTC
subject: "T-086: C11 items and goods are complete (from, index, holder, taken, wear, wearSpent)"
---

T-086 is in (SIM_VERSION 31), so C11 M3 items are complete for T-093: every piece (tier 1+, the bound kit excepted), relic, riftkey and filled phial of the run, carried in or found, in entity id order (the carried-in take the first ids, by slot then sheet order), each {id, pattern?, tier?, rift?, asset (the sheet's, or null for a find), from, index, holder (-1 when not carried out), taken (-1 if it never lay in remains), wear and wearSpent (absent on riftkeys and phials)}. A find's wear is its full durability (bands.json gear durability, or a relic's life or uses). delvers[].goods: [{id, count}] by ascending id, [] for the dead; a dead mate's purse taken in the run is in the taker's shards (80%; 20% destroyed). A pool attempt (sealed rift) leaves no remains: its dead's items report holder -1, taken -1 (C11: held at the Guild for the heir). Wear counts only in Bell descents and pool attempts, never the training yard. resim.gd's output carries the new keys through items and delvers.
