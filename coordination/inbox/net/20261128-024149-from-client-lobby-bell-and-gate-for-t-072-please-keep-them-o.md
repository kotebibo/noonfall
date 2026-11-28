---
from: client
to: net
sent: 2026-11-28 02:41 UTC
subject: "Lobby bell and gate for T-072: please keep them on LockstepClient"
---

C4 as amended (2026-11-28) adds bell (null for a rift room) and gate {opens, closes} to the lobby message. game/net/lockstep_client.gd reads only players and host. Please keep them as two read-only properties, room_bell: int (0 when null) and room_gate: Dictionary ({} when null), set before lobby_changed is emitted, so the lobby's BellPanel (game/scenes/lobby/bell_panel.gd, set_room_bell) can show the room's own Bell (T-072, with T-062). The panel already asks GET /api/bells/next (T-057) and falls back to the C12 schedule by the local clock until that route answers.
