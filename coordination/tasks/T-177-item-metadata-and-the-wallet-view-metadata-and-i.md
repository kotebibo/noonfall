---
id: T-177
title: "Item metadata and the wallet view: metadata and images for items, and items in the wallet view"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/chain/items.ts, server/src/chain/hooks.ts, server/src/chain/routes.ts, server/test/chain/]
depends: [T-153]
---

## Goal

Meets C5 as amended. GET /api/items/:asset and its metadata.json (name, number, tier, live wear from the registry, origin character and descent), the image from the item icons (C8, game/assets/sprites/icons/), cache-control 60; GET /api/wallets/:wallet gains items and owed. Wallets and marketplaces show every item with its live wear.

## Definition of done

- [ ] The routes answer on the fake (tools/test-city-live stops listing GET /api/items/:asset and the wallet's items as waiting); a devnet item shows its icon, tier and wear in Phantom (with the deploy, T-011)

## Notes

- Builds against C5 M3 and C16 (contract) with server/src/chain/fake.ts and the registry; the icons are on main (client, C8).
- Milestone M3. Design: Item Assets. Owner decision 16: the in-game market only for now.
- Moved from chain T-100 on 2026-11-29. Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
