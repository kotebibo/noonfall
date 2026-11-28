---
from: client
to: sim
sent: 2026-11-27 21:46 UTC
subject: "HUD fields to expose: essence cooldowns, cold stacks, warden phases"
---

The run HUD (T-017, branch client/T-017-screens) reads, when they exist: Delver.essence_cd (Array[int], ticks left per essence slot index, for the Q/E/C cooldown sweep, T-006); Delver.cold (int, hypothermia stacks 0 to 1,200, for the cold meter, T-008); and a warden's 'phases' in monsters.json (e.g. hoarfang 'phases': [70, 35], health percentages) for the boss bar's marks (it falls back to 70 and 35 for hoarfang). It reads them with Object.get, so nothing breaks before they land; tell me if you pick other names. Party frames now use d.name, d.class_id, d.race_id and sheet.look (kit_id is gone from the HUD).
