---
id: T-151
title: "Program hygiene (server): reading version bytes, and the multisig upgrade authority"
lane: net
status: review
owner: "andria+claude (net loan)"
claimed: 2026-11-29 02:14 UTC
touches: [server/src/chain/layout.ts, server/src/chain/fake.ts, server/scripts/, server/test/chain/]
depends: []
---

## Goal

Shared goal (with T-150, from T-071): before more accounts, every account type carries a version byte, the devnet upgrade authority moves to a multisig (Squads), the build is reproducible and the IDL published; the upgrade procedure is written down. This half: the server and the deploy.

## Definition of done

- [x] server/test/chain/vectors.test.ts runs every docs/vectors/chain/*.json family through fake.ts (P2), for every later server half to extend
- [ ] layout.ts reads `version` by data length for every account type (P4: shorter is version 0); fake.ts writes version 1 on new accounts and passes docs/vectors/chain/hygiene.json once committed
- [ ] deploy.ts can hand the upgrade authority to a Squads multisig (`--upgrade-authority`), tested on a local validator; the devnet upgrade through the multisig goes with the deploy (T-011)
- [x] The upgrade steps on the server's side sent to the lead for docs/

## Notes

- Builds against C6 (and P4) (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/hygiene.json once chain commits it (parallel work amendment, P2); joins with T-150 (chain, program) when both land (lead's integration check, T-183).
- Milestone M2. Owner: the multisig's members (ROADMAP decision 4).
- Split from T-071 on 2026-11-29; the other half is T-150 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

- 2026-11-29 (andria+claude on the net loan): server/test/chain/vectors.test.ts runs every docs/vectors/chain/*.json family through fake.ts (test/chain/vector-runner.ts shared). P4 behind a `versionBytes` build flag (off): version u8 appended to Config, RiftPool, PartyEntry and Membership (WalletRecord's under M3 or versionBytes); decodeAccount reads it by length (0 without it); the fake writes 1 on every account it creates, keeps an older account's length and version on a rewrite, and set_max_class grows an old Config by one byte and writes 1 (test in builds.test.ts). deploy.ts --upgrade-authority <vault> runs solana program set-upgrade-authority to the Squads vault (args unit-tested; the local-validator rehearsal needs the Solana CLI, absent here, and the devnet move goes with T-011). The upgrade steps went to the lead. Left: hygiene.json once chain commits it, and the validator rehearsal.
