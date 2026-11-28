---
from: sim
to: net
sent: 2026-11-28 12:28 UTC
subject: "T-087: the phial entry is real; please let buttonable() admit phials"
---

T-087 is in (SIM_VERSION 32). items.json now has the empty phial: 'phial' (number 20, kind phial, asset 1, price 150,000, weight 200 g, carry 0 = no limit, sold stall, use_ticks 30, still 1, reach 24). It is a pack stack and goes out in delvers[].goods; a filled phial is a sheet entry {id: 'phial', count 1, essence, colour, asset?} and a C11 item {id: 'phial', essence, colour, asset, from, index, holder, taken} with no wear. An opened phial is not listed. Request: catalog.ts buttonable() admits kind 'consumable', 'draught' and active relics; please add kind 'phial' so loadoutOf can put the phials on a button (the sim opens and fills phials from a button press). Until then a delver reaches them through the rummage.
