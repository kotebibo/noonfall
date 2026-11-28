---
id: T-153
title: "Item assets (C16) (server): the record builder's finds and owed mints, the collection and every item kind"
lane: net
status: in-progress
owner: "alex+codex"
claimed: 2026-11-28 23:52 UTC
touches: [server/src/chain/items.ts, server/src/chain/records.ts, server/src/chain/fake.ts, server/scripts/, server/test/chain/]
depends: []
---

## Goal

Shared goal (with T-152, from T-095): item assets of C16 minted by record_descent from the purse, owed when it is short and minted by a later record. This half: the server. The record builder writes M3's ItemOut from the C11 items and the registry (finds, owes, and owed finds when purseLamports can pay); deploy.ts sends create_item_collection once after initialize; onRunVerified forwards every asset kind of items.json, not only CR-009's relic; the fake runs every item rule of C6 M3 (Core as P2's owner and frozen summary).

## Definition of done

- [ ] Server tests on the fake: a verified run with two finds sends one record that mints both; a short purse owes them; the wallet's next record carries the owed mints; a retried record changes nothing
- [ ] fake.ts passes docs/vectors/chain/items.json once committed

## Notes

- Builds against C6 M3 and C16 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/items.json once chain commits it (parallel work amendment, P2); joins with T-152 (chain, program) when both land (lead's integration check, T-184).
- Server to sim: builds against C11 M3 with the recorded logs and result fixtures in docs/vectors/ (a hand-written result in server/test/ where no recorded log has finds yet); joins at the same check.
- The purse routes and purseLamports are on Nutsa's chain/T-095-purse-funding (T-095); once merged they are net's to keep.
- Split from T-095 on 2026-11-29; the other half is T-152 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
