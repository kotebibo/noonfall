---
id: T-059
title: "Stamped events: server facts in the log, the per-tick salt and the warden-roll claim"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/net/relay.ts, server/src/net/stamps.ts, server/src/net/nfl.ts, server/src/net/protocol.ts, game/net/lockstep_client.gd, game/net/protocol.gd, server/test/net/]
depends: [T-057, T-047]
---

## Goal

Meets C3, C4 and C13. The relay writes stamped events into the .nfl body and the TICK frame in the C13 layout. The first kinds: salt (4 bytes of HMAC(salt key, Bell, party, tick) on every tick, its key committed before the Bell) and warden_roll (the three draws of Rift Loot Rolls from SHA-256(Bell seed, "warden", rift, opening, party)), stamped on the next closed tick after a client sends {"t":"claim","kind":"warden","tick":N}. The relay never simulates: a stamp the sim refuses (no dead warden) is harmless and a second claim is ignored. Clients step the stamps with their tick; the verifier re-runs with them.

## Definition of done

- [ ] Paired replay with stamps: two clients and the headless re-run agree; a run with a forged claim re-runs to no roll
- [ ] Log size and bandwidth per tick measured for a 21,600-tick floor and written in this task

## Notes

Milestone M2. Design: Seeded Generation, Rift Loot Rolls, Lockstep Design.
