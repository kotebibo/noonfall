---
id: T-057
title: "The Bell clock: Bell rooms, the 5-minute gate, and log header v2 with the Bell and its offset"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/net/bell.ts, server/src/net/relay.ts, server/src/net/rooms.ts, server/src/net/nfl.ts, server/src/net/protocol.ts, game/net/, server/test/net/]
depends: [T-047, T-012]
---

## Goal

Meets C3, C4, C5 and C12 as amended. bell_id = floor(unix seconds ÷ 1800); a Bell room may start only while its gate is open (9,000 ticks from the Bell), and the relay stamps bell_id and the party's bell_offset (ticks since the Bell when it closed tick 0) into log header v2 and the start message, so the sim's floor timers need no clock. The relay ends the run at the floor's close tick (plus a sealed rift's spoils window) with the neutral fill for absent slots. Practice rooms and pool attempts keep their own clocks. GET /api/bells/next returns the Bell, when its gate opens and closes, and the floors' close ticks.

## Definition of done

- [ ] Server tests: a start outside the gate is refused; a party entering 2,000 ticks after the Bell closes floor 1 at tick 19,600 of its own log
- [ ] nfl.ts and nfl.gd agree on the header v2 vectors

## Notes

Milestone M2. Design: Bells and Timers, Lockstep Design. Tell the client lane when the start message carries the Bell.
