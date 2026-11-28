---
id: T-106
title: "The market and the items in the wallet"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 04:38 UTC
touches: [game/scenes/city/]
depends: [T-094, T-100]
---

## Goal

The listing board (search, buy, my listings, the fee preview, the trade gate's state), the wallet's item assets with live wear and a link to the chain explorer; signing through the Wallet autoload (C10) where the owner must sign a listing.

## Definition of done

- [ ] A listing is created, bought and delisted from the client on devnet

## Notes

Milestone M3. Design: Market and Fees.

## Client status (2026-11-28, Konstantine+claude)

Built on the stand-in, ready for review: `market_panel.gd` (the board, cheapest first, filtered by kind, with tier, days left, price and buying, an asset sale shown settling; selling a good stack of up to 20 or an asset with the price, the fee preview (5%, 10% for a Dragonkin seller, burnt) and what is banked, `list_item` signed through CityService and Characters (the Wallet autoload); my listings with withdrawal and sales; the trade gate's state; the shards rail on and the USDC rail shut) and `wallet_panel.gd` (each item asset with its live wear, fade, repairs, state, origin and a link to Explorer and to its metadata; owed finds; the purse). The riftkey icon C5 serves is already drawn (`icons/riftkey.png`). `city_checks.gd` checks the fee's worked example, the stack limit, goods listed at once, an asset listed through `list_item` and frozen, and a withdrawal.

Waits on: net T-094 (the board, listing, buying, withdrawal, the gate, the held leg); chain T-097 (`list_item`, `settle_sale`, `delist`) and T-100 (the item view, metadata and the wallet view's `items`, `owed` and `purse`). The DoD's devnet listing, purchase and delisting needs those three.
- 2026-11-28 04:41 UTC: On the stand-in: listing board, selling with the fee preview and list_item, my listings, wallet items; waits on net T-094, chain T-097/T-100
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #53). The devnet listing, purchase and delisting need chain T-097 and T-100 and the deploy: moved to T-011.
