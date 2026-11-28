---
from: sim
to: client
sent: 2026-11-28 18:58 UTC
subject: "T-113: devices.json, the brazier moved, rift drafts 3 to 6"
---

T-113 is in (no SIM_VERSION change). game/data/devices.json holds the brazier's integers (light_px, channel, burn, spent, heat_px); rifts.json's rimehollow no longer has a braziers block, so over_layer.gd's rift.braziers.burn falls to its 1,800 default, which is the value; read Content.table('devices')['brazier'] (or sim.device('brazier')) instead. The Rimehollow's warden moved from map.warden to the sheet's warden key; it also gains tell 'frost' and lesson. rifts.json gains drafts 3 sanguine_bastion, 4 verdigris_shaft, 5 iron_barrow and 6 sanguine_bastion_veyran (no map yet).
