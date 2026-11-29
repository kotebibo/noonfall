---
id: T-133
title: "Rites and lasting marks on the character, the floor-lord essence rules, and record_descent v3"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/, server/test/chain/]
depends: [T-112, T-066, T-096]
---

## Goal

Meets C10 M4, C11 M4 and C6 M4. Character bytes 598 `rites` and 599 `marks` (reserved_v3 used up, no realloc). DescentRecord v3: rites (RiteTwice), marks OR-ed in, raw_served into the Bloodline, rifts_lordstone skipping RiftTooSoon and leaving rift_bells. Floor-lord essences by number (1,000 and up): a second one refused (LordEssenceHeld) and none ever deleted (LordEssence). lift_mark for the temple (the hook liftMark); the view and sheetOf with `rites` and `marks`; the errors of C6 M4.

## Definition of done

- [ ] LiteSVM tests for each new check and refusal
- [ ] The record builder moves to v3 with the upgrade, as at M2 and M3

## Notes

Milestone M4. Design: Rift - The Iron Barrow, Rift - Sanguine Bastion, Warden and Floor-Lord Essences, Hidden Pieces. Owner: permanent rites on chain outside the stat budget (T-112).
- 2026-11-28 22:49 UTC: split into T-168 (chain, program) and T-169 (net, server)
