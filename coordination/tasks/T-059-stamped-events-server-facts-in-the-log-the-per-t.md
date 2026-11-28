---
id: T-059
title: "Stamped events: server facts in the log, the per-tick salt and the warden-roll claim"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 02:58 UTC
touches: [server/src/net/relay.ts, server/src/net/stamps.ts, server/src/net/nfl.ts, server/src/net/protocol.ts, game/net/lockstep_client.gd, game/net/protocol.gd, server/test/net/]
depends: [T-057, T-047]
---

## Goal

Meets C3, C4 and C13. The relay writes stamped events into the .nfl body and the TICK frame in the C13 layout. The first kinds: salt (4 bytes of HMAC(salt key, Bell, party, tick) on every tick, its key committed before the Bell) and warden_roll (the three draws of Rift Loot Rolls from SHA-256(Bell seed, "warden", rift, opening, party)), stamped on the next closed tick after a client sends {"t":"claim","kind":"warden","tick":N}. The relay never simulates: a stamp the sim refuses (no dead warden) is harmless and a second claim is ignored. Clients step the stamps with their tick; the verifier re-runs with them.

## Definition of done

- [x] Paired replay with stamps: two clients and the headless re-run agree; a run with a forged claim re-runs to no roll (server/test/net/paired.test.ts with game/net/tests/paired_replay.gd)
- [x] Log size and bandwidth per tick measured for a 21,600-tick floor and written in this task (below)

## Notes

Milestone M2. Design: Seeded Generation, Rift Loot Rolls, Lockstep Design.

Done on net/M2-bell-alex-loan (loan for Alex): server/src/net/stamps.ts; the relay salts every TICK of a Bell descent (salt key child(bell seed, "salt:" + slot-0 asset), never written), stamps a `warden_roll` on the next closed tick after the first `claim` for a rift and opening (later ones and claims in rift runs ignored; each claim logged on the run record as `wardenClaims`), stamps `absent` at a slot's 90th silent tick and back on the tick that carries its next INPUT (in every run, and in the neutral fill of an abandoned descent as the live clock would), writes the stamps into the log body and the input hash, and catch-up replays every frame byte for byte. game/net: NetProtocol.decode_tick reads the salt and the stamp list (an unknown kind or length is a malformed frame), LockstepClient hands Sim.step the salt record first and then the written ones, fails a salted run's frame without a salt, and sends `claim` on the sim's `claim` event.

**Measured (2026-11-28, nfl.ts and protocol.ts, five players, a 21,600-tick Floor 1):**

| What | Size |
|---|---|
| TICK frame, five players, salted | 30 B (26 unsalted; 39 with a warden_roll; + 2 B WebSocket header) |
| Downstream per client | 32 B x 30 = 960 B/s; 691 kB for the whole floor |
| Upstream per client | INPUT 9 B + 6 B masked WebSocket header = 450 B/s, plus a 19 B HASH each second |
| Relay out for a party of five | 4.8 kB/s |
| Log, every row different (worst case) | 453,867 B (21.0 B a tick) |
| Log, inputs held 3 ticks | 151,488 B (7.0 B a tick) |
| Log, inputs held 10 ticks | 45,627 B (2.1 B a tick) |
| Stamps | 3 B + payload each: 9 B a warden_roll, 5 B an absent mark |

The salt adds 4 B to every frame (13 %) and nothing to the log. Real pilot logs sit between the held-3 and held-10 rows (the duo vector is 4 B a tick); gzip of real logs is still to be measured on T-061's retention.
- 2026-11-28 03:06 UTC: PR from net/M2-bell-alex-loan (loan for Alex); Alex to review
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #47); every definition-of-done box is checked and covered by the server suite.
