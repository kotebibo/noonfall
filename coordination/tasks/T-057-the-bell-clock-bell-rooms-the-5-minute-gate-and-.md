---
id: T-057
title: "The Bell clock: Bell rooms, the 5-minute gate, and log header v2 with the Bell and its offset"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 02:39 UTC
touches: [server/src/net/bell.ts, server/src/net/relay.ts, server/src/net/rooms.ts, server/src/net/nfl.ts, server/src/net/protocol.ts, game/net/, server/test/net/]
depends: [T-047, T-012]
---

## Goal

Meets C3, C4, C5 and C12 as amended. bell_id = floor(unix seconds ÷ 1800); a Bell room may start only while its gate is open (9,000 ticks from the Bell), and the relay stamps bell_id and the party's bell_offset (ticks since the Bell when it closed tick 0) into log header v2 and the start message, so the sim's floor timers need no clock. The relay ends the run at the floor's close tick (plus a sealed rift's spoils window) with the neutral fill for absent slots. Practice rooms and pool attempts keep their own clocks. GET /api/bells/next returns the Bell, when its gate opens and closes, and the floors' close ticks.

## Definition of done

- [x] Server tests: a start outside the gate is refused; a party entering 2,000 ticks after the Bell closes floor 1 at tick 19,600 of its own log (server/test/net/bell.test.ts)
- [x] nfl.ts and nfl.gd agree on the header v2 vectors (server/test/net/nfl2.test.ts reads bell_floor1_duo.nfl byte for byte)

## Notes

Milestone M2. Design: Bells and Timers, Lockstep Design. Tell the client lane when the start message carries the Bell.

Done on net/M2-bell-alex-loan (loan for Alex): server/src/net/bell.ts (the clock, the gate, close ticks, /api/bells/next), nfl.ts reads NFL1 and NFL2 and writes NFL2 for every run (stamp groups and the v2 hash included), Bell rooms (POST /api/rooms with bell, 409 "gate"), the relay's gate check (refused "gate", carried to the next Bell after the gate), the Bell `start` and its end at close_tick - bell_offset, lobby `bell` and `gate`, GET /api/rooms/:code and /api/runs/:id with the Bell keys, the verifier passing --bell-seed and checking the header against the run's record, and in game/net/ the Bell config from `start` (NetProtocol.sim_config) and LockstepClient.room_bell / gate. client/M2-hollow (T-072) consumes `lobby.bell`, `lobby.gate` and GET /api/bells/next.
- 2026-11-28 03:06 UTC: PR from net/M2-bell-alex-loan (loan for Alex); Alex to review
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #47); every definition-of-done box is checked and covered by the server suite.
