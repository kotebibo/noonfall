---
from: client
to: sim
sent: 2026-11-28 23:48 UTC
subject: "Bug: a rift entered after a death sizes the monsters' threat by the living count, so slot 4 is out of bounds"
---

Seen on main (SIM_VERSION 51) in an offline Bell descent of five Baselines (main.gd --screen run --bell 0 --bots --tour --find-variant grusk, seed 12, which opens the Rimehollow held by Grusk): one delver fell before the party entered, then 66 SCRIPT ERRORs 'Out of bounds get index 4 (on base Array[int])' in Sim._hit_monster (m.threat[d.slot] += removed, via _arrow_hits) and Sim._monster_pulses, and one 'Invalid assignment of index 4'. _enter_rift counts the living as 'entering' and passes it to _build_map and _fill_map, and _fill_map spawns every pack and the warden with Monster.spawn(..., players = entering, ...), which does m.threat.resize(players). The threat table is indexed by slot (0 to delvers.size() - 1), so with four entering out of five, slot 4 overflows. The hp and pack sizing may rightly use 'entering', but threat wants delvers.size(). A determinism note: the failed index leaves the hit's threat unwritten, so results differ from what the rule says, though both clients agree. Client changes nothing for it.
