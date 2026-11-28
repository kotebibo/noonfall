---
id: T-062
title: "The Bell party board: parties bound to the next Bell, ready before the gate, solo first-class, reconnect across the floor"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 03:22 UTC
touches: [server/src/net/rooms.ts, server/src/net/relay.ts, server/src/index.ts, game/net/, server/test/net/]
depends: [T-057, T-060, T-014]
---

## Goal

Meets C4 and C5 as amended. Rooms become party posts for a Bell: the poster is slot 0 and joiners take slots in order; a party locks when it passes the gate (begin_descent for every member, batched where it fits) and nobody joins or leaves inside the Hollow. A solo player enters alone with no post. A party not ready by the gate's close carries over to the next Bell. Every party is Tethered for free until the Guild sells the Tether in M3 (T-091). Reconnect (T-012) holds for the whole floor.

## Definition of done

- [x] A five-player party and three solo players enter one Bell and play the same floor seed; a party missing the gate moves to the next Bell (server/test/net/board.test.ts)
- [x] Server tests cover the lock, the carry-over and a late joiner refused

## Notes

Milestone M2. Design: Parties and Tether, Core Loop.

Done on net/M2-bell-alex-loan (loan for Alex), server side: the relay's gate clock (Relay.gateTick, every second) starts each post bound to the Bell whose gate is open once all its players are connected and ready, in the order the posts were made, once per post and Bell (a refused start is left to its host), and carries every post still waiting to the next Bell when the gate closes (lobby shows the new Bell). Every member is locked by one beginDescent at the gate; nobody joins a running party (409). POST /api/rooms with {"bell", "character", "solo": true} is a solo descent: it takes nobody else and is not on the board. GET /api/bells/:id/parties lists that Bell's open posts, oldest first: {code, leader, level, players, ready}. Lobbies are kept in the database (T-060), so a post outlives a restart. Reconnect holds for the whole floor as in T-012. Choice: `solo` is a field added to C5's POST /api/rooms body (C5 is draft: fields may be added); `leader` is slot 0's name, `level` its level, `players` the count and `ready` true when all are ready. The client's party board screen is T-014/T-072's.
- 2026-11-28 03:38 UTC: PR from net/M2-bell-alex-loan (loan for Alex); Alex to review
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #47); every definition-of-done box is checked and covered by the server suite.
