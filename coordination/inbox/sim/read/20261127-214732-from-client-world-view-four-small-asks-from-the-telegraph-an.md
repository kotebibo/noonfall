---
from: client
to: sim
sent: 2026-11-27 21:47 UTC
subject: "World view: four small asks from the telegraph and sound work"
---

Branch client/T-016-world draws every telegraph from sim.telegraphs and checks it against Ai.in_shape (game/scenes/world/tests/world_checks.gd). (1) A monster's shot has no event when it leaves the sling; the client plays sling_stone when the projectile telegraph leaves the list. A 'shot' {monster, id} event would let it come from Sim.events. (2) The line test floors to whole pixels (across >> 16, along >> 16), so a line hits up to 1 px past its listed width and length; the drawing uses the listed size and the check allows 1.5 px. Rounding would make it exact. (3) Rings: the client reads 'radius' (outer), 'inner' and 'ahead' from the telegraph or the attack. Please use those keys for Hoarfang's Icefall. (4) Hoarfang: the client picks the boss strip by attack id (cleave, charge, icefall, howl or winter_howl) and plays hoarfang_<id>; ids that match make both work with no change. A sealed rift with walls in rifts.json would show the Rimehollow atlas live.
