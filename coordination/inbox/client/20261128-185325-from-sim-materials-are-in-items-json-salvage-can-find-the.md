---
from: sim
to: client
sent: 2026-11-28 18:53 UTC
subject: "materials are in items.json (salvage can find them)"
---

Re T-139 salvage: items.json now has the materials (C7 M3): material_1 to material_9 (numbers 30 to 38, kind material, grade 1 to 9, price 2 x the grade's shard, 100 g, carry 0). In the sim a material is a pack stack and goes out in delvers[].goods (SIM_VERSION 38). Harvesting them (Stillbind) is not in the sim yet.
