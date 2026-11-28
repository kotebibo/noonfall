---
id: T-162
title: "Bloodline accounts (C20) (program): open_bloodline, set_heart, write_bloodline and raw_served"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: [T-066, T-150]
---

## Goal

Shared goal (with T-163, from T-130): meets C20 and C6 M4. This half: the program: the 128-byte Bloodline at ['bloodline', asset]; open_bloodline (the owner pays; the deal version from DEAL_V2_SLOT, a Beastfolk's clan and talent from the bloodline stream, the Body set for a v2 Dragonkin), set_heart (the owner, alive and not in a descent), write_bloodline's ops mark, pact, feed and word (the authority, after the ledger's debit) with every check of C20, and record_descent's raw_served.

## Definition of done

- [ ] LiteSVM tests for every op and every refusal, with the error numbers P3 fixes
- [ ] docs/vectors/chain/bloodline.json written from the tests

## Notes

- Builds against C6 M4 and C20 (contract) with LiteSVM alone, and writes docs/vectors/chain/bloodline.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-163 (net, server) when both land (lead's integration check, T-185).
- Milestone M4. Owner decision 9: a Bloodline's rent is paid by the owner's wallet.
- Split from T-130 on 2026-11-29; the other half is T-163 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment). The Wallet autoload's open_bloodline and set_heart moved to client T-137.
