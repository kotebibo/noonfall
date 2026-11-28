---
id: T-012
title: "Reconnect and catch-up, absent and dropped slots, background tabs"
lane: net
status: done
owner: "alex+claude"
claimed: 2026-11-27 20:32 UTC
touches: [server/src/net/relay.ts, game/net/lockstep_client.gd]
depends: [T-003, T-038]
---

## Goal

The rules in the design note Desync and Disconnect Rules: absent after 90 silent ticks, dropped after 300, reconnect by replaying missed ticks. With characters on chain it matters more: a dropped delver stands still, can die, and that death is written for ever (C4: pulling the plug is not an exit). Plan - Alex R8, hours 28 to 29; rung 3 of the Fallback Ladder cuts it if the forced-drop test fails at hours 29 and 34.

## Definition of done

- [x] Killing and restarting a client mid-run ends in a verified run with that character's result written (to the local chain adapter, 2026-11-28; on devnet once T-035 merges)

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Unchanged in scope; the stakes of a drop rose with permanent death on chain.
- 2026-11-28: Reconnect integrated on top of T-038 and T-039. The relay admits a same-token reopen while a room is running: `open()` sends `hello`, re-sends the live run's `start`, then a catch-up timer replays every closed TICK at CATCHUP_BATCH / CATCHUP_INTERVAL_MS ≈ 480 ticks/s. The old socket is force-replaced (code 4001). A slot silent for ABSENT_TICKS (90) stops receiving TICK frames; one more at DROPPED_TICKS (300) and its socket is force-closed with code CLOSE_DROPPED (4003), but the slot stays reserved (C4: pulling the plug is not an exit). The run no longer ends when every socket disconnects: it keeps closing neutral rows until the 30-min MAX_TICKS or until every connected slot reports `over`.
- Client (game/net/lockstep_client.gd): LockstepClient stores the room code and token; on a non-fatal close during RUNNING it enters a RECONNECTING phase, reopens the same WebSocket with exponential backoff (0.5 s doubling to 8 s, capped at 6 tries), and discards its sim when the relay's replayed `start` arrives, rebuilding deterministically from seed and sheets. The row queue is capped at MAX_QUEUED_ROWS to bound memory on a long hidden-tab stall; MAX_STEPS_PER_FRAME keeps per-frame work bounded. CLOSE_VIOLATION (1008) and CLOSE_REPLACED (4001) are treated as fatal so a replaced socket does not get into a tug-of-war.
- Tests (actual evidence):
  - `pnpm --filter @noonfall/server test` → 98 pass, 0 fail (ran Godot GDScript net tests via GODOT_BIN).
  - server/test/net/reconnect.test.ts covers: ABSENT_TICKS stops the stream, an input from an absent slot restarts catch-up, DROPPED_TICKS force-closes while the slot stays reserved, a reconnect with the same token replays from tick 1 and is caught up to live, a reconnect + two `over` claims ends the run verified, catch-up frames carry the live substituted mask, catch-up is bounded to CATCHUP_BATCH per interval, and every socket going silent does not end the run.
  - game/net/tests/net_tests.gd test `client_reconnect_replays_from_start` runs the live→drop→reconnect→catch-up path in LockstepClient and asserts the reconnected sim's state_hash equals the pre-drop sim's state_hash; bounded retries tested too (58 checks total, all pass).
  - `tools/test-sim.sh` → ALL SIM TESTS PASSED (447 checks).
- Devnet dependency: none. The chain seam is untouched; T-040 (descent hooks) and T-013 (per-attempt HMAC seed) are not required. The result write path still uses the relay's random run seed as placed by T-039.
- Browser entry point persistence (sessionStorage {code, token}) belongs to T-014 (the inbox/client message from 2026-11-27 states the helper contract: `open(code, token, server)` as already defined). No lobby UI changed in this task.
- Follow-ups: T-040 will plumb the descent lock through the reconnect path (nothing to change in net); T-013 will swap the run seed.
- 2026-11-27 21:09 UTC: Three real Godot clients completed 5,400 ticks after slot 1 was killed at tick 61 and relaunched with the same room token. All final hashes matched the independent headless verifier. A real devnet record requires T-033/T-035.
- 2026-11-28 01:08 UTC: Checked against main on loan (Konstantine+claude for Alex): reconnect.test.ts and net_tests client_reconnect_replays_from_start pass; node server/src/net/e2e.ts --players 3 --restart-client --descent on net/T-039-alex-loan: slot 1 killed after tick 61 and restarted, VERIFIED at tick 5400, every bot's state hash equals the re-run's, three character results delivered to the local chain adapter (chainStatus written). The devnet write itself arrives with T-035.
