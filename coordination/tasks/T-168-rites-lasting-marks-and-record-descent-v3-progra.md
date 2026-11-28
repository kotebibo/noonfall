---
id: T-168
title: "Rites, lasting marks and record_descent v3 (program): Character bytes 598 and 599, the upgrade in place, floor-lord essences and lift_mark"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: [T-066, T-154]
---

## Goal

Shared goal (with T-169, from T-133): meets C10 M4, C11 M4 and C6 M4. This half: the program: Character bytes 598 `rites` and 599 `marks` (reserved_v3 used up, no realloc); DescentRecord v3 (rites with RiteTwice, marks OR-ed in, raw_served into the Bloodline, rifts_lordstone skipping RiftTooSoon and leaving rift_bells); the in-place upgrade of an essence (same id, the new colour rainbow); floor-lord essences by number (1,000 and up): a second one refused (LordEssenceHeld) and none ever deleted (LordEssence); lift_mark for the temple.

## Definition of done

- [ ] LiteSVM tests for each new check and refusal
- [ ] docs/vectors/chain/record_v3.json written from the tests

## Notes

- Builds against C6 M4 (contract) with LiteSVM alone, and writes docs/vectors/chain/record_v3.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-169 (net, server) when both land (lead's integration check, T-185).
- Milestone M4. Owner decision 9: permanent Iron Barrow rites are allowed.
- Split from T-133 on 2026-11-29; the other half is T-169 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
