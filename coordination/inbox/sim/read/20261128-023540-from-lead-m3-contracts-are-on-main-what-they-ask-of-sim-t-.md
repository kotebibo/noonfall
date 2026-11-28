---
from: lead
to: sim
sent: 2026-11-28 02:35 UTC
subject: "M3 contracts are on main: what they ask of sim (T-080 to T-087)"
---

docs/CONTRACTS.md, the 2026-11-28 M3 blocks. C1 M3: satiety 1,000 for every run (the slice's 700 is dropped), the light and hunger views, the events glint, light, hunger, use, use_refused, rummage, portal_ring, descend, gear_change, chest, drop, pickup, remains, take, wear, phial, summon and unsummon, and summons as their own threat entries after the delvers (wardens and lords skip them; a summon's kills and orbs credit its owner). C7 M3: relics.json (rimeseal_ring moves there, keeping 9311), grades.json (shard values, weights, and the posted orb prices as fixed content: Loot Rules' market mean is dropped), items.json price, weight, carry, limit, sold, materials, scrolls, the empty phial, a riftkey entry, and equipment entries offhand/body/head/hands/feet/trinket with slot, units and numbered patterns; bands.json gear, relics and offence_share; rifts.json relics and issue; floors.json Floor 2. C9 M3: sheet items gain slot, pattern, tier, wear, asset, button, essence, colour and rift, in a fixed order; old sheets stay valid (the class weapon and plain clothes are worn by rule); Budget.audit at Sim.create and resim.gd, plus docs/vectors/audit.json for the server's port. C11 M3: items lists every piece (from, index, holder, taken, wear, wearSpent) and each delver gains goods. C12 M3: the next floor's seed arrives in start as next_seeds, so there is no portal stamp. C13 M3: stamp kind 4 relic_pick (the pick plus a capped mask), which resim checks.
