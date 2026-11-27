# net lane log

Newest at the bottom. Only the net lane writes here.

- 2026-11-27 17:09 UTC [alex+claude] T-003 to review: relay tests on a fake clock (ordering, 6-tick repeat, mask, desync, end conditions, log = rows broadcast), verifier tests with real Godot on training_trio, HTTP/WS tests, GDScript LockstepClient/NetProtocol with tests, e2e bots verified (3 bots, 564 ticks, re-run ~300 ms). Relay now keeps sockets open 2 s after end: Godot WebSocketPeer drops frames that arrive with the close. Web build 39.5 MB wasm, 10.3 MB gzipped.
- 2026-11-27 20:43 UTC [alex+codex] T-039: validate room owner, asset, life state and practice flag. CP1 waits on live chain session/character service.
- 2026-11-27 20:56 UTC [alex+claude] T-013 integrated on top of T-038/T-039: HMAC-committed seeds and the real-time bound run before resim; void-only on refusal; non-practice start now needs SEED_SECRET (test seam injects one).
