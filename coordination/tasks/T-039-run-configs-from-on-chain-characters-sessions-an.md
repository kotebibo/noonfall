---
id: T-039
title: "Run configs from on-chain characters: sessions and characters in rooms"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 00:46 UTC
touches: [server/src/net/rooms.ts, server/src/net/relay.ts, server/src/index.ts, server/test/net/]
depends: [T-038, T-035]
---

## Goal

Meets C4, C5 and C9. Room routes need the session header (sessionWallet) and take a character; rooms.ts admits it through checkCharacter (owner, alive, unlocked, in band for a pool room); practice rooms read sheets unlocked and send nothing to the chain; GET /api/rooms/:code shows each member's character. The server never takes a sheet from a client. Plan - Alex R3, hour 6.

## Definition of done

- [ ] CP1: a character rolled on devnet by script walks in a browser through the deployed relay as its C9 sheet and the re-run matches; a room refuses another wallet's character (403) and a dead one (409)

## Notes
- 2026-11-27 20:43 UTC: Room auth and character checks implemented against C5. CP1 awaits T-035, confirmed pool membership, and the public Fly relay.
- 2026-11-28 01:08 UTC: On loan (Konstantine+claude for Alex), branch net/T-039-alex-loan. The code was already on main: room routes need the session and take a character, checkCharacter at admission (another wallet's character 403, a dead or locked one 409), practice rooms never lock or write, GET /api/rooms/:code shows each member's character. This branch adds the pool-band check at join (CR-004: checkCharacter(wallet, asset, roomPool(code).band)) and a 503 when the pool cannot be read. CP1 (a devnet character through the deployed relay) waits for T-035 (chain/T-035-server-hooks) and T-011. Alex to review.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #29); room auth, 403 and 409 checked in the server suite. Only CP1 on devnet through the deployed relay is left: moved to T-011.
