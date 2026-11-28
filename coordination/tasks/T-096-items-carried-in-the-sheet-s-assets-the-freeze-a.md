---
id: T-096
title: "Items carried in: the sheet's assets, the freeze at begin_descent, and thaw, burn or transfer in record_descent"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/sheet.ts, server/src/chain/hooks.ts, server/test/chain/]
depends: [T-095]
---

## Goal

Meets C9, C10 and C16. sheetOf lists the item assets a character carries (its loadout from the registry) with their addresses; begin_descent checks that each is the member's and, for a pool attempt, within the band's tier and relic allowance, then freezes it. record_descent settles each by the C11 result: carried out by its owner, thawed; left in remains, burnt (rent to the purse); carried out by another delver, transferred to that delver's wallet and thawed. abandon_descent thaws everything unchanged.

## Definition of done

- [ ] LiteSVM tests for each settlement path and for the void path
- [ ] A devnet party run in which one delver dies and another carries its relic out moves the asset to the carrier

## Notes

Milestone M3. Design: Ghosts and Remains (rule 21), Item Assets.
- Review sweep (lead), acceptance left from client T-103: the next descent's sheet shows the city loadout's items and buttons (sheetOf reads loadoutOf).
- 2026-11-28 22:49 UTC: split into T-154 (chain, program) and T-155 (net, server)
