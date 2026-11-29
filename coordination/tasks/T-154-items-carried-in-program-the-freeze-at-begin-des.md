---
id: T-154
title: "Items carried in (program): the freeze at begin_descent, and thaw, guild or burn in record_descent and abandon_descent"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: [T-152]
---

## Goal

Shared goal (with T-155, from T-096): meets C9, C10 and C16. Items a character carries in are frozen at begin_descent and settled by record_descent from the C11 result; abandon_descent thaws them unchanged. This half: the program, as C6 M3 gives it: begin_descent's carried assets (the owner's, in the collection, not frozen; for a pool attempt within the band's tier and relic allowance), the freeze and carried / carried_hash; record_descent's thaw, guild and burn entries in sheet order (CarriedMismatch), burn rent to the purse; abandon_descent's thaw; release_item and burn_item.

## Definition of done

- [ ] LiteSVM tests for each settlement path (thaw, guild, burn), the void path, the pool checks (ItemAboveBand, RelicsAboveBand), release_item and burn_item
- [ ] docs/vectors/chain/carried.json written from the tests

## Notes

- Builds against C6 M3 (contract) with LiteSVM alone, and writes docs/vectors/chain/carried.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-155 (net, server) when both land (lead's integration check, T-184).
- Milestone M3. Design: Ghosts and Remains (rule 21), Item Assets. The devnet party run in which a carrier takes a dead delver's relic out goes with the deploy (T-011).
- Split from T-096 on 2026-11-29; the other half is T-155 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
