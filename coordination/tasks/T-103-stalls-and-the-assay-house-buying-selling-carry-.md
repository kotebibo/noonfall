---
id: T-103
title: "Stalls and the Assay House: buying, selling, carry limits and the two item buttons"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 04:31 UTC
touches: [game/scenes/city/]
depends: [T-089]
---

## Goal

Stall pages with list prices and carry limits, the Assay House (selling finds, appraisal), the loadout of carried consumables and the two item buttons for the next descent, all through the C15 routes.

## Definition of done

- [ ] Buying, selling and setting the buttons work; the sheet of the next descent shows them

## Notes

Milestone M3. Design: Consumables and Tools, Currency and Prices.

## Client status (2026-11-28, Konstantine+claude)

Built on the stand-in, ready for review: `stall_panel.gd` (every good `items.json` marks `sold: stall`, at list, into the pack or the vault, with each carry limit and the draughts' shared 6; Greenward's ration stall), `assay_panel.gd` (selling goods, pieces and assets at assay, refusing what the house never buys, the asset's `burn_item` signed through CityService; its stock at list; appraisal and search) and `pack_panel.gd` (the pack against the vault, the two item buttons, the load, and the next sheet's `items` in C9 M3 order, set with PUT loadout). `city_checks.gd` checks buying, carry limits, selling, the bound kit, the buttons reaching the sheet and a torch refused on a button.

Waits on: net T-089 (`GET /api/city/prices`, `GET city`, `PUT loadout`, `buy`, `sell`, `appraise`, `search`, `GET /api/city/assay`, and `loadoutOf` into the sheet) and chain T-096 (the sheet read from `loadoutOf`) and T-095/T-100 (`sign_burn` for an asset sold). The stalls read `items.json` prices, which T-080 already ships.
- 2026-11-28 04:34 UTC: On the stand-in: stalls, the Assay House, pack and buttons; waits on net T-089 and chain T-096
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #53); buying, selling and the buttons pass on the live server (tools/test-city-live.cmd). The next descent's sheet reading loadoutOf is chain T-096's (noted there).
