# net lane log

Newest at the bottom. Only the net lane writes here.

- 2026-11-27 17:09 UTC [alex+claude] T-003 to review: relay tests on a fake clock (ordering, 6-tick repeat, mask, desync, end conditions, log = rows broadcast), verifier tests with real Godot on training_trio, HTTP/WS tests, GDScript LockstepClient/NetProtocol with tests, e2e bots verified (3 bots, 564 ticks, re-run ~300 ms). Relay now keeps sockets open 2 s after end: Godot WebSocketPeer drops frames that arrive with the close. Web build 39.5 MB wasm, 10.3 MB gzipped.
- 2026-11-27 20:46 UTC [net] T-041: bot_client.gd (--url --code --wallet --patience) signs in via a bot_sign.ts helper (ed25519 over a Solana keypair), joins with the wallet's living character, drives LockstepClient. Secrets stay in the helper's process. Tests cover CLI validation and sign-in handshake against a mock C5 server. Live demo blocked on T-039, T-029 and T-021.
- 2026-11-27 20:43 UTC [alex+codex] T-039: validate room owner, asset, life state and practice flag. CP1 waits on live chain session/character service.
- 2026-11-27 20:31 UTC [alex+codex] T-011 builds and runs in Docker. Local Godot 4.7.2 bot matched the container verifier. Public Fly acceptance outstanding.
- 2026-11-27 20:45 UTC [alex+codex] T-038 ready for coordinated review with T-023 and T-027. All three Godot clients and verifier matched at 5400 ticks.
- 2026-11-27 20:48 UTC [net] T-038 done: content.ts kits gone, sheet-based nfl.ts (class=1 only), rooms carry wallet+character+sheet, relay writes <run>.sheets.json and calls beginDescent via net-side seam adapter in descent.ts (fails closed with no chain hooks), verify.ts has void verdict + --sheets. 70 server tests pass, gdscript tests pass, sim tests pass, e2e bot verified at tick 5400 (training timeout). T-039/T-040 claimed and blocked pending T-035.
- 2026-11-27 20:53 UTC [net] T-012 reconnect integrated on T-039/T-038; ABSENT/DROPPED thresholds held; client-side replay-from-start verified by state-hash match in net_tests.gd; server+sim suites green.
