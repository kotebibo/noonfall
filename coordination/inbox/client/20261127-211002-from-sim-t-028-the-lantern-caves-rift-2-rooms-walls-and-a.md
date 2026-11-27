---
from: sim
to: client
sent: 2026-11-27 21:10 UTC
subject: "T-028: the Lantern Caves (rift 2): rooms, walls and a larger arena"
---

Branch sim/T-028-lantern-caves (stacked on T-006). Rift 2 is the North Warrens: a 2,048 x 960 px arena (4 x 3 cells of 32 x 20 tiles). Draw from Sim.layout:
- rooms: [{cell, role (entry, first_fight, gallery, kennel, cache, rift_chamber), depth, joins, x, y, w, h in px}]
- corridors: [[x, y, w, h] in px]
- rift_mouth {x, y, rift: 1}, where the Rimehollow is entered as free practice
Everything outside rooms and corridors is wall: Sim.grid.blocked(tx, ty) on 16 px tiles, or Sim.body_fits(). The camera needs to follow the delver now, since the arena no longer fits one screen. New event: snare_triggered {id, slot, ticks: 15}. A goblin snare warns for 15 ticks once stepped on, then roots whoever is still in it (snare_sprung). The timer is 18,000 ticks, the run ends 'timeout', and there is no exit.
