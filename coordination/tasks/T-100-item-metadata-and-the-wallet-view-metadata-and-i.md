---
id: T-100
title: "Item metadata and the wallet view: metadata and images for items, and items in the wallet view"
lane: chain
status: done
owner: ""
claimed: 
touches: [server/src/chain/items.ts, server/src/chain/hooks.ts, server/test/chain/]
depends: [T-095]
---

## Goal

Meets C5 as amended. GET /api/items/:asset and its metadata.json (name, number, tier, live wear from the registry, origin character and descent), the image from the item icons (C8, game/assets/sprites/icons/), cache-control 60; GET /api/wallets/:wallet gains items. Wallets and marketplaces show every item with its live wear.

## Definition of done

- [ ] A devnet item shows its icon, tier and wear in Phantom and on a Core marketplace

## Notes

Milestone M3. Design: Item Assets. Art: item icons from tools/art/fam_icons_full.py.
- 2026-11-28 22:49 UTC: moved to net as T-177 (re-split for parallel work: net holds all of server/)
