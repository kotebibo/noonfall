# client lane log

Newest at the bottom. Only the client lane writes here.

- 2026-11-27 20:28 UTC [client] T-014 lobby scene: created game/scenes/lobby/ (lobby.gd, lobby.tscn), wired Online menu entries in main.gd. Uses current kit-era C4 fallback; renders character fields if the server adds them. Refused message handling is a BLOCKER: LockstepClient._on_message ignores t='refused' (net lane, T-038); the scene cannot see refusals until the net lane surfaces them as a signal.
- 2026-11-27 20:34 UTC [client] T-014: rewrote the lobby to the amended C4/C5 — wallet sign-in only, Bearer on /api/rooms via a local HTTPRequest helper, rift/stake/pool pickers, pool entry signed by Wallet.sign_and_send(), refused signal consumed via has_signal() so it plugs in with net/T-038 without a cross-lane edit. ProjectSettings application/config/version shown as the build SHA. Offline path in main.gd untouched. Verified with GODOT_BIN=Godot 4.7.2: import clean, sim tests pass (ALL SIM TESTS PASSED, 118 checks), --autostart smoke clears.
