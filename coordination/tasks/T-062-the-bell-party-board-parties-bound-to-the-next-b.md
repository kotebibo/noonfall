---
id: T-062
title: "The Bell party board: parties bound to the next Bell, ready before the gate, solo first-class, reconnect across the floor"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/net/rooms.ts, server/src/net/relay.ts, server/src/index.ts, game/net/, server/test/net/]
depends: [T-057, T-060, T-014]
---

## Goal

Meets C4 and C5 as amended. Rooms become party posts for a Bell: the poster is slot 0 and joiners take slots in order; a party locks when it passes the gate (begin_descent for every member, batched where it fits) and nobody joins or leaves inside the Hollow. A solo player enters alone with no post. A party not ready by the gate's close carries over to the next Bell. Every party is Tethered for free until the Guild sells the Tether in M3 (T-091). Reconnect (T-012) holds for the whole floor.

## Definition of done

- [ ] A five-player party and three solo players enter one Bell and play the same floor seed; a party missing the gate moves to the next Bell
- [ ] Server tests cover the lock, the carry-over and a late joiner refused

## Notes

Milestone M2. Design: Parties and Tether, Core Loop.
