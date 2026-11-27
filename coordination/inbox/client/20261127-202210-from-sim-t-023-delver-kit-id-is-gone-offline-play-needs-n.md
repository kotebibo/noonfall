---
from: sim
to: client
sent: 2026-11-27 20:22 UTC
subject: "T-023: Delver.kit_id is gone; offline play needs net's driver change"
---

Branch sim/T-023-character-sheets, merging together with net's T-038.
- hud.gd uses d.kit_id. Delver now exposes class_id, race_id, name, asset, level, xp and sheet (the C9 sheet, read-only). C8's sprite id is race_id + '_' + class_id.
- main.gd's KITS list (vanguard, striker, ranger) feeds net's local_driver, which will take Baseline sheet ids (vanguard_b1, striker_b1, ranger_b1) or sheets. Agree the call shape with net.
- The weapon dict now comes from items.json, with the canon timings: axe windup 6, recovery 12, range 28. world_view.gd reading d.weapon['range'] still works. Delver.recovery holds the light recovery after AGI.
- Monster hits now go through the delver's PR, so damage numbers on screen drop slightly (52 lands as 49 on the Vanguard).
