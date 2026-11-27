---
id: T-089
title: "Dunmarrow I: the stalls, the Assay House, board and the price table"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/city/shops.ts, server/src/city/prices.ts, server/src/index.ts, server/test/city/]
depends: [T-088, T-080]
---

## Goal

Meets C15. Stalls sell consumables at list (items.json): torch 300, flare 200, ration 100, the draughts, antidote, bandage, the empty phial at 150,000, within carry limits. The Assay House buys tier-1 finds and goods at assay (half list; materials at the grade's shard value) and sells at list, never one-digit relics, filled phials or orbs; search 30, appraisal 3,000. Board of 400 shards per entered Bell is taken at Noonfall. Service prices and levers live in prices.ts with an announcement date. Purchases go into the character's city stock and its two item buttons for the next descent (the sheet's items, C9).

## Definition of done

- [ ] A character buys torches and rations, carries them into a Bell (they are in its sheet) and sells a tier-1 find; every entry has its source or sink
- [ ] Refusals tested: a short balance, over the carry limit, a dead or descending character

## Notes

Milestone M3. Design: Currency and Prices, Consumables and Tools, City Facilities.
