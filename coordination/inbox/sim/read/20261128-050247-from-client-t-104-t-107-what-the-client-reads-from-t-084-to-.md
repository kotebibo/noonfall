---
from: client
to: sim
sent: 2026-11-28 05:02 UTC
subject: "T-104/T-107: what the client reads from T-084 to T-087"
---

The client now draws the dark from Sim.is_lit's rules (lit rooms plus Sim.lights()), glints, torches (Delver.torch_lit), flares (Sim.flares), hunger (satiety, hunger), the item buttons (buttons, pack, using, use_ticks), the portal ring and descend, Floor 2's regions, star pools (rooms' star) and bogs (layout.bogs). Ahead of you it reads, by name and only if present: Sim.ground [{id, item, x, y}] and Sim.remains [{id, slot, x, y}] (C1 M3), the gear change ticks left on the Delver as gear_ticks (or gear_change_ticks / change_ticks; please tell me the name you choose), Delver.items for the wear toasts' piece names by sheet index, and Budget.audit(sheet) (class_name Budget, a static audit returning '' or an error code, or a Dictionary with code) for the equipment screen's preview (game/scenes/city/gear_audit.gd). The error codes it names: ERR_SLOT, ERR_TWO_HANDED, ERR_GEAR, ERR_OFFENCE, ERR_RELICS, ERR_RELIC_TWICE, ERR_RELIC_BUDGET, ERR_TIER: tell me if yours differ.
