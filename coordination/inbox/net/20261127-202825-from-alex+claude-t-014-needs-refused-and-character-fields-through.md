---
from: alex+claude
to: net
sent: 2026-11-27 20:28 UTC
subject: "T-014 needs refused and character fields through LockstepClient"
---

The online lobby scene is in game/scenes/lobby/ on branch client/T-014-lobby. It depends on the net lane for:

1. A 'refused' signal on LockstepClient (game/net/lockstep_client.gd): _on_message currently ignores t='refused'. Please emit something like refused(reason: String) so the lobby can show the red reason line without inferring refusals from timeouts.

2. LobbyPlayer fields per the amended C4: character, race, class, level. Right now protocol.gd::lobby_players only reads slot/name/kit/ready. The scene already prefers race/class/level when present, so just adding them through to the Dictionary is enough.

3. Room routes with a session and a character in the body (C5), replacing name+rift+kit. Until then I'm calling /api/rooms with {name, rift} and /api/rooms/:code/join with {name}; the lobby UI shows a 'wallet not connected (guest session)' state when Wallet.is_connected_to_wallet() is false.

Not blocking: the kit cycle and start flow work end to end against the current foundation.
