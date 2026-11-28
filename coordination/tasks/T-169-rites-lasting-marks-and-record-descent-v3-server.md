---
id: T-169
title: "Rites, lasting marks and record_descent v3 (server): the v3 record builder, warden ratings, liftMark and the view"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/chain/records.ts, server/src/chain/catalogue.ts, server/src/chain/hooks.ts, server/src/chain/sheet.ts, server/src/chain/fake.ts, server/test/chain/]
depends: [T-155]
---

## Goal

Shared goal (with T-168, from T-133): rites, lasting marks and record_descent v3. This half: the server: the record builder moves to v3 with the upgrade (as at M2 and M3) from C11 M4's rites, marks, rawServed, keyed rifts and upgrade entries; ratedGrade reads essences.json warden.rated for a rainbow of a normal essence with a warden entry (sim's message to chain of 2026-11-28 22:30, the warden Burrow Gnome rates 7); the hook liftMark; the view and sheetOf with rites and marks.

## Definition of done

- [ ] Builder tests from a C11 M4 result with rites, marks, rawServed and an upgrade entry; the warden Burrow Gnome rates 7
- [ ] fake.ts passes docs/vectors/chain/record_v3.json once committed

## Notes

- Builds against C6 M4 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/record_v3.json once chain commits it (parallel work amendment, P2); joins with T-168 (chain, program) when both land (lead's integration check, T-185).
- Server to sim: builds against C11 M4 (contract) with the recorded logs and result fixtures in docs/vectors/ and a hand-written result in server/test/ for rawServed (sim T-123 not landed); joins with T-123 when both land (lead's integration check, T-185).
- Split from T-133 on 2026-11-29; the other half is T-168 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
