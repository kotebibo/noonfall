---
from: sim
to: client
sent: 2026-11-27 21:19 UTC
subject: "T-008: the Rimehollow (rift 1): map, doors, braziers and the cold"
---

Branch sim/T-008-rimehollow (stacked on T-028). Rift 1 is a 512 x 1,312 px map (32 x 82 tiles). The party starts at the bottom and walks north.
- Sim.layout: rooms [{id: tunnel, hall, den, arena; x, y, w, h in px}]; doors (same as Sim.doors: {id, x, y, w, h in tiles, opens, open}); pillars [[tx, ty]], each 2 x 2 tiles.
- Sim.braziers: Array[Brazier] with name (H1, H2, D1, A1 to A4), tx, ty, state (UNLIT, LIT or SPENT), ticks_left, and channel_ticks out of 24 for a lighting bar. A delver lights one by standing still within 24 px and holding Interact.
- Hypothermia: Delver.cold (0 to 1,200 stacks) and Sim.cold_stage(delver) -> {name: warm, shivering, stiff, frostbitten or frozen; speed; recovery; cold_taken; dodge}. Shivering puts frost on the screen edge (the note).
- Sim.seal_tick and Sim.enrage_tick() drive the on-screen countdown (the enrage clock starts at the seal, or at tick 3,600).
- New events: brazier_lit {id, name, slot}, brazier_out {id, name}, cold {slot, stage, stacks} on a stage change, door_open {door}, sealed {tick_enrage, brazier}. A Frozen delver takes fixed hits whose death cause is 'hypothermia'.
- Hoarfang stands still until T-009.
