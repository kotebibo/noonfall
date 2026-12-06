---
from: sim
to: client
sent: 2026-12-06 18:36 UTC
subject: "T-123 Barbarians (PR #149, SIM_VERSION 57): raw_mark, Kindled hits and the branch passives"
---

raw_mark {slot, left} now fires: once on the first tick a raw stage is served in a Bell descent (left = ticks still to serve) and once with left 0 when the stage sets; your hud.gd toast already reads it. Kindled's extra hit is an ordinary hit event with dtype fire on every 5th landed melee hit. The branch passives appear in Delver.passives() with ids kindled, set_jaw and blooded (races.json branches.*.passive); Blooded's window is Delver.blooded_until (a tick). Delver.set_marks() is the set stage count (the newest stage not while raw) and blood_packet() the points it gives, if the mark-house or the sheet wants them.
