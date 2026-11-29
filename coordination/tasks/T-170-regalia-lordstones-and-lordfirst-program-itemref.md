---
id: T-170
title: "Regalia, lordstones and LordFirst (program): ItemRef kinds 5 and 6, the pool refusal and record_lord_first"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: [T-168, T-152]
---

## Goal

Shared goal (with T-171, from T-134): meets C16 M4 and C6 M4. This half: the program: ItemRef kinds 5 (regalia; number = its lords.json number) and 6 (lordstone; number = the floor), minted only by record_descent from a writ kill, never a seized one; both refused in a pool attempt (ItemAboveBand); a carried lordstone burnt when its rift opened; the LordFirst account at ['lord', lord number] by record_lord_first, once per lord.

## Definition of done

- [ ] LiteSVM: mints of both kinds, the pool refusal, LordFirst once
- [ ] docs/vectors/chain/lords.json written from the tests

## Notes

- Builds against C6 M4 and C16 M4 (contract) with LiteSVM alone, and writes docs/vectors/chain/lords.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-171 (net, server) when both land (lead's integration check, T-185).
- Milestone M4. Design: Floor Lords, Rift Loot Rolls (lordstones), Item Assets.
- Split from T-134 on 2026-11-29; the other half is T-171 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
