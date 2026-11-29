---
id: T-177
title: "Item metadata and the wallet view: metadata and images for items, and items in the wallet view"
lane: net
status: review
owner: "andria+claude (net loan)"
claimed: 2026-11-29 03:01 UTC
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

- 2026-11-29 (andria+claude on the net loan): server/src/chain/items-view.ts gives GET /api/items/:asset (C5 M3's view: the registry's live wear, repairs, fade, state, heirloom and appraised; the owner from the Core asset, else the registry's wallet; a phial's essence and colour, a riftkey's rift), /metadata.json (the attributes of C5, the description with the wear and repairs), /image.png (the C8 icon: a weapon by family, other equipment by pattern with its shield, armour or charm name, a relic by number or relic_unknown while secret, the phial, the riftkey, the lordstone) and /api/items/collection.json, all with cache-control 60. GET /api/wallets/:wallet gains items, owed (the registry's owed finds with the 7,736,160 they need) and purse {address, lamports, mints}, through the new city seam walletItems. Tests: test/city/items_view.test.ts. test-city-live now reports three client hand-offs (the item view check's 404, the wallet's items, the Noon Wall); the client has been told. Left: Phantom on devnet (T-011).
