---
id: T-171
title: "Regalia, lordstones and LordFirst (server): recordLordFirst, GET /api/lords/:id/first, and pools for every band I sealed rift"
lane: net
status: in-progress
owner: "andria+claude (net loan)"
claimed: 2026-11-29 03:55 UTC
touches: [server/src/chain/hooks.ts, server/src/chain/records.ts, server/src/chain/pools.ts, server/src/chain/fake.ts, server/test/chain/]
depends: [T-169, T-153, T-174]
---

## Goal

Shared goal (with T-170, from T-134): regalia, lordstones and the world's first lord kills on chain, and pools for every band I sealed rift. This half: the server: the hook recordLordFirst and GET /api/lords/:id/first; the record builder minting kinds 5 and 6 from a writ kill and never from a seized one; pool series (T-174) for sanguine_bastion (3), verdigris_shaft (4), iron_barrow (5) and the Rimehollow (1) at band I, and sanguine_bastion_veyran (6) at band II, each with its issue.

## Definition of done

- [x] Tests on the fake: recordLordFirst once, GET /api/lords/:id/first, kinds 5 and 6 minted from a writ kill only (server/test/chain/lords.test.ts)
- [x] The five pool types scheduled on the fake (series.ts M4_KINDS, behind NOONFALL_POOL_SERIES_M4=1; the Rimehollow's band I pool is a launch kind already)
- [ ] On devnet with the deploy (T-011); fake.ts passes docs/vectors/chain/lords.json once chain commits it

## Notes

- Builds against C6 M4 and C16 M4 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/lords.json once chain commits it (parallel work amendment, P2); joins with T-170 (chain, program) when both land (lead's integration check, T-185).
- Split from T-134 on 2026-11-29; the other half is T-170 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

## Progress (andria+claude, net loan, 2026-11-29)

- layout.ts: the `lords` build flag (off in IDL_FEATURES), LordFirst (216 B, seeds "lord" + u8), its address and decode.
- instructions.ts: record_lord_first and the LordFirstKill event; fake.ts: h_record_lord_first with InvalidLord and LordAlreadyFirst.
- characters.ts: lordFirst(lord) and recordLordFirst (idempotent; a retry or LordAlreadyFirst reads back the writing signature); 503 without the lords flag.
- hooks.ts: recordLordFirst (picked up by city/hooks.ts for writs.ts) and handleLordRequest for GET /api/lords/:id/first (lords.json id or number), already routed by net/descent.ts.
- The record builder already skips seized finds (records.ts buildM3Items); the test proves kinds 5 and 6 mint from a writ kill only.
- Behaviour-neutral until the deploy turns on `lords` and NOONFALL_POOL_SERIES_M4.
