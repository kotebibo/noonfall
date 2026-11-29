---
id: T-161
title: "Heirs on chain (server): the heir route, the heir's roll with its parent, and parent and heir in the view"
lane: net
status: review
owner: "alex+codex"
claimed: 2026-11-28 23:14 UTC
touches: [server/src/chain/hooks.ts, server/src/chain/routes.ts, server/src/chain/characters.ts, server/src/chain/fake.ts, server/test/chain/]
depends: []
---

## Goal

Shared goal (with T-160, from T-099): heirs on chain. This half: the server: the heir route (POST /api/characters/:asset/heir builds name_heir), every roll of a waiting heir built with parent and lineage, and parent and heir in the character view.

## Definition of done

- [x] Tests on the fake: the heir route, the heir's roll with its parent, and the view's parent and heir
- [ ] fake.ts passes docs/vectors/chain/heirs.json once committed

## Notes

- If several unclaimed deaths name the rolling wallet, choose the earliest death slot, then character index; asset address breaks a remaining tie across wallets.
- The committed IDL predates M3. The fake enables the M3 declarations when the build has `m3: true`; older builds retain their original instruction layouts. Set `NOONFALL_M3=1` when the deployed program gains M3, so the server supplies the optional roll accounts and searches for waiting heirships.
- Builds against C6 M3 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/heirs.json once chain commits it (parallel work amendment, P2); joins with T-160 (chain, program) when both land (lead's integration check, T-184).
- Character v2 is chain's T-066: builds against C10 M2 with the v2 layout layout.ts declares; joins with T-066 when both land (lead's integration check, T-184).
- Split from T-099 on 2026-11-29; the other half is T-160 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
- 2026-11-28 23:26 UTC: Route, fake name_heir and Lineage, roll with parent, view heir/parent; behind NOONFALL_M3=1 until the program has M3; 445 pass, 0 fail; heirs.json vector test skips until chain commits it

- 2026-11-29 (review, andria+claude on the net loan): box 1 reviewed (the heir route with refusals and idempotence, the heir's roll linking its parent, parent and heir in the view, a v1 and a pre-M3 character). PR #118 makes name_heir refuse a pre-M3 build with 503 (it built a transaction the deployed program cannot run). Box 2 waits on chain's heirs.json. Stays in review for it.
