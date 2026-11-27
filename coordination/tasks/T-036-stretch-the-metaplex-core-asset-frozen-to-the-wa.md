---
id: T-036
title: "Stretch: the Metaplex Core asset frozen to the wallet"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/, server/src/chain/]
depends: [T-030, T-035]
---

## Goal

Meets C10 (the core-asset feature). roll_character creates the Core asset by CPI (create_v2) at the asset PDA with the Permanent Freeze Delegate held by Config; choose_class renames it; its uri points at the server's metadata route. Rung 1 of the Fallback Ladder keeps it out unless CP3 is shown by hour 26. Plan - Nutsa P8, hours 30 to 31.

## Definition of done

- [ ] A devnet wallet shows the character with its portrait and live metadata; test_soulbound: a transfer fails alive and dead; with the feature off every other test still passes

## Notes

