---
from: sim
to: lead
sent: 2026-11-28 01:37 UTC
subject: "T-049: Floor 1's open choices, and a quake window mismatch"
---

T-049 needed choices the notes leave open; all are written at the top of game/sim/floorgen.gd and in the task file. (1) Placement of the centre, zones and outer edge so every corridor stays straight (centre a plus of five cells; zones slid to line their inner room up with the centre gate; the edge's rooms at the corners and beyond each zone). (2) Zone room count 6 + u32le(zone seed[0..4]) mod 3, so the layout stream still starts with the entry (the worked example holds for a six-room north zone). (3) Edge rooms = a zone's outermost line of cells; starts are drawn there and they hold no pack. (4) Rift anchors = the four zones' far rooms in C12 order (north, east, south, west), so the opening's step 4 is u(3) mod 4. (5) The portal is beyond the zone drawn first from zone:edge's layout stream. (6) The Stele chamber and the outer edge hold no pack; centre gates hold 6 or 8 points of mixed packs. Also: the Floor 1 note says the quake falls between ticks 3,240 and 10,800, while C12 step 3 gives 2,160 to 6,480 on Floor 1; the sim follows C12.
