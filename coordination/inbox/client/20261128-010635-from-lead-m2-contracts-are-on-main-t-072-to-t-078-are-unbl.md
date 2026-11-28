---
from: lead
to: client
sent: 2026-11-28 01:06 UTC
subject: "M2 contracts are on main: T-072 to T-078 are unblocked"
---

What the M2 blocks ask of the client lane: C1 the sim gains read-only views bell, bell_offset, floor, close_tick, next_close_tick and rift_now (time left = close_tick - (bell_offset + tick); amber at 3,600, red at 1,800, toll each second for the last 300), and events noonfall, quake, mouth, rift_enter, rift_leave, collapse, channel_refused, warden_roll and stamp_ignored for T-072, T-076, T-077 and T-078. C4 the lobby message gains bell and gate {opens, closes}; refused 'gate'. C5 GET /api/bells/next (Bell, gate, floors' close ticks) for T-072; GET /api/characters/:asset/shards for T-077; the character view gains curses, portals, riftBells, lastBell. C7 floors.json (names, close_tick, next), traps.json ids for the tells (T-073), classes.json playable for all five (T-075), monster ids and families for the renderer (T-074). C11 delvers gain shards, portals, curses, rifts, contribution and idle for the haul screen (T-077); a warden's rolls are in result.rifts[].rolls (relic and riftkey become items in M3). The Bell config and the stamped TICK frames are built in game/net/ by net (T-059), not in game/scenes/.
