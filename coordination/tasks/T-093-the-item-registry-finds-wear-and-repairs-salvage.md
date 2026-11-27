---
id: T-093
title: "The item registry: finds, wear and repairs, salvage and owed mints"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/city/items.ts, server/src/city/forge.ts, server/src/city/migrations/, server/test/city/]
depends: [T-060, T-086]
---

## Goal

Meets C16 (its off-chain half). Every mintable find in a verified C11 result gets a registry row keyed by its asset address (pattern, tier, number, wear, repairs, origin); tier-1 finds are sold to the city on return. Repair at a forge between Bells costs missing points x list ÷ (2 x maximum), rounded up, at most 3 repairs (Barbarians 125%); relics are mended at the Assay House; a final break or a salvage (one material per two units) asks the chain to burn the asset. A find whose holder's purse cannot pay the rent stays owed and mints when the purse is funded.

## Definition of done

- [ ] A Rimehollow relic goes from result.json to a registry row to a minted asset; a repair and a final break work, and the break burns
- [ ] The wear read from C11 matches the sim's counters

## Notes

Milestone M3. Design: Wear and Repair, Item Assets, Equipment Tiers.
