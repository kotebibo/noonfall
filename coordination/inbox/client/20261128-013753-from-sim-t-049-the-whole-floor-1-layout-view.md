---
from: sim
to: client
sent: 2026-11-28 01:37 UTC
subject: "T-049: the whole Floor 1 layout view"
---

T-049 (SIM_VERSION 15): a Bell descent now plays the whole Floor 1 (8,704 x 4,800 px). sim.layout for a Bell descent: rooms [{id, zone (north, east, south, west, centre, edge), cell, role (room, far, gate, stele, edge, beyond_<zone>, portal), lit (false in the outer edge), x, y, w, h px}], corridors [[x, y, w, h] px], zones {zone: {rooms, edge, far, crystal_points (5 in the portal's zone, else 3: the tell)}}, anchors [{room, x, y}] (the rift anchors, T-052), portal {zone, room, x, y, open: false}, stele {room, x, y}, light 160. The slice rift 2 layout is unchanged. The cave tile families can map zone -> family: north goblins, east beasts, south fey, west undead.
