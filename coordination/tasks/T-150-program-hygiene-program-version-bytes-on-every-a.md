---
id: T-150
title: "Program hygiene (program): version bytes on every account and a verifiable build"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/, Anchor.toml, target/idl/, docs/vectors/chain/]
depends: []
---

## Goal

Shared goal (with T-151, from T-071): before more accounts, every account type carries a version byte, the devnet upgrade authority moves to a multisig (Squads) with the signers the owner names, the build is reproducible (solana-verify) and the IDL is published with the program; the upgrade procedure is written down. This half: the program.

## Definition of done

- [ ] `version` u8 on Config, WalletRecord, RiftPool, PartyEntry and Membership as P4 of the parallel work amendment fixes it (appended last, written by the creating instruction; `set_max_class` reallocs an old Config); LiteSVM tests that accounts without the byte still read and work
- [ ] solana-verify reproduces the build from the repository and target/idl/noonfall.json is committed with it; docs/vectors/chain/hygiene.json written from the tests
- [ ] The build, verify and upgrade steps on the program's side sent to the lead for docs/

## Notes

- Builds against C6 (and P4) (contract) with LiteSVM alone, and writes docs/vectors/chain/hygiene.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-151 (net, server) when both land (lead's integration check, T-183).
- Milestone M2. Owner: the multisig's members (ROADMAP decision 4); moving the authority is a deploy step, T-151's.
- Split from T-071 on 2026-11-29; the other half is T-151 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
