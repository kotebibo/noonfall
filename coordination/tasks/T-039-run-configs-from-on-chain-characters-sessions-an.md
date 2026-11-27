---
id: T-039
title: "Run configs from on-chain characters: sessions and characters in rooms"
lane: net
status: blocked
owner: "alex+claude"
claimed: 2026-11-27 20:48 UTC
touches: [server/src/net/rooms.ts, server/src/net/relay.ts, server/src/index.ts, server/test/net/]
depends: [T-038, T-035]
---

## Goal

Meets C4, C5 and C9. Room routes need the session header (sessionWallet) and take a character; rooms.ts admits it through checkCharacter (owner, alive, unlocked, in band for a pool room); practice rooms read sheets unlocked and send nothing to the chain; GET /api/rooms/:code shows each member's character. The server never takes a sheet from a client. Plan - Alex R3, hour 6.

## Definition of done

- [ ] CP1: a character rolled on devnet by script walks in a browser through the deployed relay as its C9 sheet and the re-run matches; a room refuses another wallet's character (403) and a dead one (409)

## Notes
- 2026-11-27 20:48 UTC: waits on T-035: seam adapter (ChainSeam + setChainSeam) landed in server/src/net/descent.ts in T-038; blocked until chain exports beginDescent/checkCharacter/sessionWallet/onRunVoid
