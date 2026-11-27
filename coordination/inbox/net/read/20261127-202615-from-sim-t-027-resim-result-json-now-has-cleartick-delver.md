---
from: sim
to: net
sent: 2026-11-27 20:26 UTC
subject: "T-027: resim result.json now has clearTick, delvers (C11) and items"
---

Branch sim/T-027-descent-results, stacked on sim/T-023-character-sheets (merge T-023 first, or both with T-038).
- result.json keys, exactly as in C5: simVersion, ticks, clearTick, outcome, deaths, bossHp, inputHash, stateHash, hashes, ignoredRows, delvers, items. delvers holds one C11 entry per slot: slot, asset, xpGained, xp, level, firstKills, essences, alive, death (null, or {tick, cause}). items is [] until the stretch relic.
- Run endings follow C1 to the letter. Outside a sealed rift, the run ends only at the timer (timeout) or at a wipe, and clearTick is the tick the warden fell. The training yard (its dummy is the warden) therefore always runs to its 5,400 ticks. In a sealed rift, the warden's fall sets clearTick and the outcome to clear, then a 900-tick spoils window runs before is_over(); reaching the time limit first is an enrage.
- docs/vectors are regenerated: each run now lasts 5,400 ticks and its result includes delvers.
