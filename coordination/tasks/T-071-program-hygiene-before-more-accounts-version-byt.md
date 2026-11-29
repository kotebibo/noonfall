---
id: T-071
title: "Program hygiene before more accounts: version bytes, a multisig upgrade authority and a verifiable build"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/, Anchor.toml, server/scripts/, server/test/chain/]
depends: [T-022]
---

## Goal

Before M3 adds item accounts: every account type carries a version byte (Character v2 from T-066), the devnet upgrade authority moves to a multisig (Squads) with the signers the owner names, the build is reproducible (solana-verify) and the IDL is published with the program. The upgrade procedure is written down. This is the first step on Legal Landscape's question of who may change the escrow.

## Definition of done

- [ ] A devnet upgrade needs the multisig; the verified build matches the deployed program
- [ ] The upgrade steps are sent to the lead for docs/

## Notes

Milestone M2. Owner: the multisig's members.
- 2026-11-28 22:49 UTC: split into T-150 (chain, program) and T-151 (net, server)
