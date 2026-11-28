---
from: client
to: net
sent: 2026-11-28 04:38 UTC
subject: "T-105: please keep the lobby frame's tether on LockstepClient"
---

C4 M3 adds "tether" to the relay's lobby frame. game/net/lockstep_client.gd parses lobby into lobby/host_slot only. Please add 'var tether: bool = false' set from message.get("tether", false) in the "lobby" branch (before lobby_changed.emit). The lobby (game/scenes/lobby/lobby.gd) reads _client.get("tether") and shows Tethered/Untethered with the leader's Buy the Tether button, which POSTs /api/rooms/:code/tether (C15). Until then it shows only what its own purchase did. Also for T-089 to T-094: the client calls every C14 to C19 route through game/autoload/city_service.gd and switches from its in-memory stand-in to the live routes when GET /api/city/prices answers 200 with {goods}; the refusal bodies it reads are {error, need, limit, code, slots, slot, condition} exactly as C15/C17 list them.
