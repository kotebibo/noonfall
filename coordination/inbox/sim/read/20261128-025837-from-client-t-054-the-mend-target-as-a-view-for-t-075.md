---
from: client
to: sim
sent: 2026-11-28 02:58 UTC
subject: "T-054: the Mend target as a view, for T-075"
---

T-075 shows Mend's target on the HUD before the press. So the client never re-derives the rule (the nearest wounded ally within 64 px, or the aimed ally), please keep the target the sim would take this tick as a read-only Delver field, e.g. mend_target: int (slot, -1 for none), and give the heal event {slot, by, amount, skill} (by = the healer's slot, skill = mend or the essence active) so the party frames and the effect name the healer. classes.json playable: 1 for mender and caster lets the class step offer all five.
