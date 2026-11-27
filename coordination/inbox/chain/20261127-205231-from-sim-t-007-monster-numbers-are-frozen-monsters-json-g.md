---
from: sim
to: chain
sent: 2026-11-27 20:52 UTC
subject: "T-007: monster numbers are frozen; monsters.json gained fields"
---

Branch sim/T-007-monsters. Monster numbers stay training_dummy 1, goblin 2, goblin_slinger 3, razorhound 4, yeti 5, hoarfang 6. A test (SHIPPED_NUMBERS in game/sim/tests/run_all.gd) now fails if a shipped number changes or is reused. monsters.json gains fields (C7 allows additions): essence, mr, radius, hold, resist, weak, attacks (the pattern in order), cuff, snare, back_off, ring, aggro_wounded. A delver's death cause can now be a poison or a snare; it is still the content id of the monster that applied it.
