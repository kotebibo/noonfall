---
id: T-153
title: "Item assets (C16) (server): the record builder's finds and owed mints, the collection and every item kind"
lane: net
status: review
owner: "alex+codex"
claimed: 2026-11-28 23:52 UTC
touches: [server/src/chain/items.ts, server/src/chain/records.ts, server/src/chain/fake.ts, server/scripts/, server/test/chain/]
depends: []
---

## Goal

Shared goal (with T-152, from T-095): item assets of C16 minted by record_descent from the purse, owed when it is short and minted by a later record. This half: the server. The record builder writes M3's ItemOut from the C11 items and the registry (finds, owes, and owed finds when purseLamports can pay); deploy.ts sends create_item_collection once after initialize; onRunVerified forwards every asset kind of items.json, not only CR-009's relic; the fake runs every item rule of C6 M3 (Core as P2's owner and frozen summary).

## Definition of done

- [x] Server tests on the fake: a verified run with two finds sends one record that mints both; a short purse owes them; the wallet's next record carries the owed mints; a retried record changes nothing
- [ ] fake.ts passes docs/vectors/chain/items.json once committed

## Notes

- Builds against C6 M3 and C16 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/items.json once chain commits it (parallel work amendment, P2); joins with T-152 (chain, program) when both land (lead's integration check, T-184).
- Server to sim: builds against C11 M3 with the recorded logs and result fixtures in docs/vectors/ (a hand-written result in server/test/ where no recorded log has finds yet); joins at the same check.
- The purse routes and purseLamports are on Nutsa's chain/T-095-purse-funding (T-095); once merged they are net's to keep.
- Split from T-095 on 2026-11-29; the other half is T-152 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

- Step A work in progress: the fake uses 577 bytes as a provisional asset rent, the only measured size stated by C16; the true sizes of other kinds need measurement in T-101. M3 event additions are appended to the CR-009 fields pending chain vectors. Actions 3–5 refuse with CarriedMismatch until T-155. Action 2 has an empty name as specified in the ItemOut declaration.
- Step A item scenarios now cover both same-character and same-wallet cross-character owed mints, retry rollback, the per-mint purse threshold and all six item kinds. The 577-byte rent and appended event fields remain provisional pending the chain vectors and T-101 measurements.
- Step B: the builder uses the shared C16 identity and naming functions. It reserves the full 7,736,160 lamports per planned mint, a conservative bound until each asset's true rent is measured. Overflow finds get their deterministic PDA and an owed registry row after the record lands. Settlement action 2 and an owed provisional registry row hold a find back. An AlreadyMinted refusal counts as complete only if the character confirms that record has landed; otherwise it propagates. The deploy collection check is factored into a testable helper.
- Supervisor: on an M3 build the Character's reserved bytes are the heir (C10 M3), so record_descent no longer takes the pool Membership from them and sends none; a pool attempt's recorded_pool_descents (CR-007) is then not credited. The Membership must come from the run's lock instead: left to T-169 (record_descent v3), told to the lead.
- 2026-11-29 00:07 UTC: Fake mint/owe/owed-mint with every C6 M3 and C16 check; record builder and onRunVerified for every asset kind; owed finds minted when the purse pays; retry changes nothing; 507 pass, 0 fail; items.json vector waits on chain

- 2026-11-29 (review, andria+claude on the net loan): box 1 reviewed against server/test/chain (finds minted once, a short purse owes and the next record mints, retries send nothing, every C16 kind, AlreadyMinted only with a landed record); the suite passes 578, 0 fail. Box 2 waits only on chain committing docs/vectors/chain/items.json: items-vectors.test.ts runs it the moment it lands. Stays in review for that.
