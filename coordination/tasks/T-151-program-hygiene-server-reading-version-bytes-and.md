---
id: T-151
title: "Program hygiene (server): reading version bytes, and the multisig upgrade authority"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/chain/layout.ts, server/src/chain/fake.ts, server/scripts/, server/test/chain/]
depends: []
---

## Goal

Shared goal (with T-150, from T-071): before more accounts, every account type carries a version byte, the devnet upgrade authority moves to a multisig (Squads), the build is reproducible and the IDL published; the upgrade procedure is written down. This half: the server and the deploy.

## Definition of done

- [ ] server/test/chain/vectors.test.ts runs every docs/vectors/chain/*.json family through fake.ts (P2), for every later server half to extend
- [ ] layout.ts reads `version` by data length for every account type (P4: shorter is version 0); fake.ts writes version 1 on new accounts and passes docs/vectors/chain/hygiene.json once committed
- [ ] deploy.ts can hand the upgrade authority to a Squads multisig (`--upgrade-authority`), tested on a local validator; the devnet upgrade through the multisig goes with the deploy (T-011)
- [ ] The upgrade steps on the server's side sent to the lead for docs/

## Notes

- Builds against C6 (and P4) (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/hygiene.json once chain commits it (parallel work amendment, P2); joins with T-150 (chain, program) when both land (lead's integration check, T-183).
- Milestone M2. Owner: the multisig's members (ROADMAP decision 4).
- Split from T-071 on 2026-11-29; the other half is T-150 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
