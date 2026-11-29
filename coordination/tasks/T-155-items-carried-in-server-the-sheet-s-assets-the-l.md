---
id: T-155
title: "Items carried in (server): the sheet's assets, the lock with items and each record's settlements"
lane: net
status: review
owner: "alex+codex"
claimed: 2026-11-29 00:10 UTC
touches: [server/src/chain/sheet.ts, server/src/chain/hooks.ts, server/src/chain/fake.ts, server/test/chain/]
depends: [T-153]
---

## Goal

Shared goal (with T-154, from T-096): carried items frozen at begin_descent and settled by record_descent. This half: the server. sheetOf lists the item assets a character carries (its loadout from loadoutOf) with their addresses (C9 M3); beginDescent passes them in sheet order; onRunVerified builds thaw, guild and burn entries from the C11 result (out with its owner: thaw; left in remains: burn; carried out by another delver: guild, then releaseItem to the carrier); abandon passes the carried assets; the fake runs the same rules.

## Definition of done

- [x] Server tests on the fake for each settlement path and the void path
- [ ] The next descent's sheet shows the city loadout's items (acceptance left from client T-103); fake.ts passes docs/vectors/chain/carried.json once committed

## Notes

- Builds against C6 M3 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/carried.json once chain commits it (parallel work amendment, P2); joins with T-154 (chain, program) when both land (lead's integration check, T-184).
- Server to sim: builds against C11 M3 with recorded logs and result fixtures in docs/vectors/ (a hand-written result in server/test/ for a carried-out relic); joins at the same check.
- Split from T-096 on 2026-11-29; the other half is T-154 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

- Step A ambiguity: the Core summary stores only owner and frozen state, so the fake persists item kind and tier as separate fake-account metadata for pool checks. The contract specifies a zero hash after settlement but does not state whether an empty begin hashes an empty list; this implementation leaves it zero.

- Step B: persist each run?s ordered carried addresses before submitting the lock, so a void or retry after a server restart can reconstruct the remaining accounts even when the city settlement has changed the loadout. The snapshot remains available for retries.
- Step B: C19?s current city settlement holds a recovered asset at the Guild for the finder?s later Keep/Return choice, and holds a sealed-rift death for its heir; the city?s Keep and redeem routes invoke releaseItem. A settlement decision that explicitly supplies releaseTo is also honoured after the record. New-find places include the carried entries preceding them in the record.
- 2026-11-29 00:24 UTC: Fake begin/record/abandon with carried assets, release_item, burn_item; server sheet from the city loadout, carried entries from C11 (thaw, guild, burn, final break), void thaw, the three item hooks; 541 pass, 0 fail; carried.json waits on chain

- 2026-11-29 (review, andria+claude on the net loan): box 1 reviewed (every settlement path: thaw, guild, burn, release; the void path after a restart). Box 2 has two halves. The next sheet carrying the city loadout is covered by "next sheet reads city assets and lock names and freezes them in sheet order". carried.json waits on chain (carried-vectors.test.ts runs it once committed). Stays in review for the vector.
