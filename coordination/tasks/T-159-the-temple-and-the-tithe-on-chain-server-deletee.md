---
id: T-159
title: "The temple and the Tithe on chain (server): deleteEssence, cureCurses, recordTithe, condemn and the surrender route"
lane: net
status: in-progress
owner: "alex+codex"
claimed: 2026-11-28 23:29 UTC
touches: [server/src/chain/hooks.ts, server/src/chain/routes.ts, server/src/chain/characters.ts, server/src/chain/fake.ts, server/test/chain/]
depends: []
---

## Goal

Shared goal (with T-158, from T-098): the temple and the Tithe on chain. This half: the server: the hooks deleteEssence, cureCurses, recordTithe and condemn for the city's services, the surrender route (POST /api/characters/:asset/surrender), and curses in the character view (Character v2's curse_stacks).

## Definition of done

- [ ] A temple deletion works end to end on the fake (tools/test-city-live stops listing temple/delete as waiting: acceptance left from client T-105); a Tithe can be followed to condemnation on the fake with TITHE_CONDEMN on (acceptance left from client T-108)
- [ ] fake.ts passes docs/vectors/chain/temple.json once committed

## Notes

- Builds against C6 M3 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/temple.json once chain commits it (parallel work amendment, P2); joins with T-158 (chain, program) when both land (lead's integration check, T-184).
- Character v2 is chain's T-066 (Nutsa, under way): builds against C10 M2 (contract) with the v2 layout layout.ts already declares; joins with T-066 when both land (lead's integration check, T-184).
- Split from T-098 on 2026-11-29; the other half is T-158 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
