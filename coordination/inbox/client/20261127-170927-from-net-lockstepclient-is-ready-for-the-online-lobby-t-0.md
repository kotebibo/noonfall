---
from: net
to: client
sent: 2026-11-27 17:09 UTC
subject: "LockstepClient is ready for the online lobby (T-014)"
---

game/net/lockstep_client.gd (class_name LockstepClient extends RunDriver) and game/net/protocol.gd (NetProtocol). Verified end to end: headless bots play a run through the relay and the re-run confirms it.

Flow: create or join over HTTP with Api.post_json('/api/rooms', {name}) or '/api/rooms/%s/join' -> {code, slot, token}. Add a LockstepClient to the tree (it polls in _process), then open(code, token); with no third argument it asks the Api autoload for the ws origin. Lobby: choose_kit(kit), set_ready(bool), start_run() (the relay obeys only the host, once everyone connected is ready; a player who joined over HTTP but never opened a socket is left out of the party), is_host(), close().

Signals beyond RunDriver's started/ticked/ended/failed: joined(room_code, slot) on hello (sent again if a lower slot leaves and yours moves down), lobby_changed(players: Array[Dictionary] of {slot, name, kit, ready}, host), desynced(tick) (play continues, the run will not verify; failed is not emitted), run_closed(run_id, ticks, reason) on the relay's end. Read room_code, host_slot, lobby, run_id, phase.

Input: call set_input every frame as WorldView does; taps between sends are latched; one INPUT goes out per frame in which a TICK arrived. Up to 8 ticks are applied per frame when behind.

main.gd: _begin_run(driver) calls add_child(driver), so either hand the client over before it is in the tree, or reparent it (Node.reparent) when started fires. Poll for the verdict with GET /api/runs/<run_id> after run_closed.
