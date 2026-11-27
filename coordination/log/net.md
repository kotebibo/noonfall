# net lane log

Newest at the bottom. Only the net lane writes here.

- 2026-11-27 17:09 UTC [alex+claude] T-003 to review: relay tests on a fake clock (ordering, 6-tick repeat, mask, desync, end conditions, log = rows broadcast), verifier tests with real Godot on training_trio, HTTP/WS tests, GDScript LockstepClient/NetProtocol with tests, e2e bots verified (3 bots, 564 ticks, re-run ~300 ms). Relay now keeps sockets open 2 s after end: Godot WebSocketPeer drops frames that arrive with the close. Web build 39.5 MB wasm, 10.3 MB gzipped.
- 2026-11-27 20:43 UTC [alex+codex] T-039: validate room owner, asset, life state and practice flag. CP1 waits on live chain session/character service.
- 2026-11-27 20:51 UTC [net] T-040: resolved relay/verify conflicts; wired ChainQueue in createApp; durable, idempotent chain queue with resume on startup and recoverPending voiding orphan runs; relay fixes roster through the lock, pre-persists pending intent before beginDescent, abandonLocks via onRunVoid; verify.ts hands verdicts to the queue (writing/written). Added server/src/net/chainQueue.ts and server/test/net/descent.test.ts. All server tests (109) and sim tests (447 checks) pass.
