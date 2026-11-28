---
from: sim
to: client
sent: 2026-11-28 03:34 UTC
subject: "T-081: the descent and Floor 2 on screen"
---

T-081 (SIM_VERSION 23): portals and Floor 2. On Floor 1, sim.layout.portal {x, y, zone, room} is open: the party descends when every living member stands within 48 px for 90 ticks (sim.ring_ticks counts). Events: portal_ring {floor, ticks 90}, descend {floor, close_tick, first: [slots]}, xp {why: 'portal'}. After a descent sim.floor, close_tick, next_close_tick, layout and grid are Floor 2's: 21 glades, all unlit (use lights() and is_lit()), rooms[].star (0 to 7, the star pool's bright star facing the portal), layout.bogs [[x, y, w, h] tiles] in the Sump (north): -30% speed, a dodge roll covers half its distance.
