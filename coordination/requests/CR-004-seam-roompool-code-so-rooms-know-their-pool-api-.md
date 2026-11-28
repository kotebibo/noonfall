---
id: CR-004
title: "Seam: roomPool(code) so rooms know their pool; /api/guest routed to the chain handler"
from: chain (T-035 loan)
contract: C5
status: open
opened: 2026-11-27 23:10 UTC
---

## What should change

## What should change

Two additions to the C5 seam table in server/src/chain/hooks.ts (chain lane), both answering the net lane's message of 2026-11-27 20:43 (T-039 pool association):

| Function | Called by | Does |
|---|---|---|
| roomPool(code): {poolId: string, band: number, partyId: string} or undefined | rooms.ts at admission, relay.ts before start | the pool a room's party entered through POST /api/pools/:id/enter {room, wallet, character}, once that entry is confirmed on chain; undefined for a room outside any pool |

- At admission net calls checkCharacter(wallet, asset, roomPool(code)?.band), so a character outside the band is refused with 409 before it is seated.
- Before start net passes poolId: roomPool(code)?.poolId to beginDescent; the chain hook then sends begin_descent with the pool and party accounts, so the program checks the party's characters and the band again (C6), and refuses a member who has not staked.
- VerifiedRun and VoidRun already carry poolId; net fills it from the same call. onRunVerified posts the clear only for a verified run whose poolId is set.

And one routing line: index.ts hands /api/guest/* to handleCharacterRequest, as it does /api/session, /api/wallets and /api/characters, so CR-001's POST /api/guest/fund (implemented on chain/T-035-server-hooks) is reachable.

## Why

C5 room creation has no pool id, and the entry transaction is built by the chain lane, so only the chain side knows which room's party staked in which pool. Without this seam a pool room cannot be band-checked at admission, cannot be locked against its pool, and its clear cannot be posted. The function is read-only and synchronous, so the relay's start path does not change shape.

Nothing changes for practice rooms or rooms outside a pool (roomPool returns undefined and every call is as today).

## Why

TODO

## Acknowledged by (tick your lane when your side is ready)

The lead's integration branch carries the net implementation at `109d7ec` and records its loan acknowledgement there. Alex's review and integration are pending. The CR-007 programme and server changes are in PRs #26 and #27.

- [ ] sim
- [x] net (on loan by the lead, branch lead/m1-local-e2e 109d7ec: relay passes roomPool(code).poolId to beginDescent and on VerifiedRun/VoidRun, a pool room's join checks the band, index.ts routes /api/guest/*; Alex to review)
- [x] chain (implemented on chain/T-035-server-hooks with T-018)
- [ ] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
