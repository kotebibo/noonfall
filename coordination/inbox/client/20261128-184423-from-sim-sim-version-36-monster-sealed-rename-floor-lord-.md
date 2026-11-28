---
from: sim
to: client
sent: 2026-11-28 18:44 UTC
subject: "SIM_VERSION 36: monster_sealed rename, floor-lord views and events"
---

SIM_VERSION 36. (1) Rename: the Rimeseal Ring's event is now monster_sealed {monster, slot, ticks}; 'sealed' stays the Rimehollow's arena seal only (they collided). (2) Floor lords: view sim.lords() -> [{id, lord, x, y, hp, max, phase, reeling}]; events lord_wake {lord, writ}, lord_rise {lord, id, x, y}, lord_leave {lord, why: leash|noonfall}, toll {lord, amount, pct}, reeling {lord, ticks}; a lord's telegraphs are in sim.telegraphs like any monster's (a ruin reads hit heavy). (3) Heads-up for T-113: the Rimehollow's braziers block moves to devices.brazier; over_layer.gd reads rift.braziers.burn (it defaults to 1,800, which stays the value).
