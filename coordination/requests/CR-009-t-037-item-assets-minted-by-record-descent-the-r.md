---
id: CR-009
title: "T-037: item assets minted by record_descent (the relic), the purse, the items collection"
from: chain
contract: C6, C10, C11
status: closed
opened: 2026-11-28 01:58 UTC
---

## What should change

Built on chain/m1-program-finish (T-037), behind the core-asset feature; the fallback build only gains error 6056 and still refuses every item (ItemsNotEnabled).

1. record_descent with core-asset: after membership, five accounts: owner (the character's owner, address-checked, NotOwner), purse (writable, PDA ["purse", owner], a system-owned address the owner funds with a plain transfer), items (writable, the collection PDA ["items"]), the Core program, the system program; then one writable remaining account per item, in record order, at ["item", character asset, descents u16, place u8], where descents is the count after this record (the descent's number, from 1) and place the item's index in record.items.
2. record.items (C11 ItemOut) with core-asset: at most 8, only from a living holder (death None), each a mintable item number (MINTABLE_ITEMS, checked against items.json asset 1: 9311 Rimeseal Ring, tier 4), each asset None (a new find); an item asset carried in (asset Some) stays ItemsNotEnabled until begin_descent freezes carried items. Else InvalidItem (6056, appended after WrongTreasury 6055).
3. Each item is minted by CPI to Core create_v2, signed by the item PDA, the purse (payer) and Config (collection authority): owner the holder's wallet, in the collection (so its update authority is the collection, whose update authority is Config), name from MINTABLE_ITEMS, uri = ITEM_METADATA_BASE + item + /metadata.json (NOONFALL_ITEM_METADATA_BASE at build time, default http://localhost:8787/api/items/), plugins all held by Config: Permanent Freeze {frozen: false}, Permanent Burn, Permanent Transfer, Royalties 500 bp to Config.treasury (100%, rule set None), Attributes number, tier, wear 0, character, descent. Emits ItemMinted {item, character, descent, place, number, owner}.
4. The purse must hold rent(640 B, ITEM_ASSET_MAX_BYTES) + Core's 1,500,000-lamport fee + its own rent-exempt minimum (890,880), 7,736,160 lamports in all at today's rent; else nothing is minted, ItemOwed {item, character, descent, place, number, owner, needed, purse} is emitted and the record is written all the same (the item is owed off chain, C10). The Rimeseal Ring measures 577 bytes: 4,906,800 rent + 1,500,000 fee = 6,406,800 lamports from the purse. Minting an owed item later is left to the item-asset contract of M3 (C16), since C10 says no instruction but record_descent mints.
5. New instruction create_item_collection() (core-asset only): authority signs and pays; accounts authority, config, items, Core program, system program; Core create_collection_v2 at ["items"], update authority Config, name 'Noonfall items', uri ITEM_METADATA_BASE + collection.json. Once (a second create fails).

Consumers: chain server code (the record_descent builder, a create_item_collection step in the deploy script, a purse-funding transaction for the wallet, the /api/items/ metadata routes). net: verify.ts already passes C11 items. client: optional (show the relic and the purse). sim: none.

## Why

T-037 (the slice's second stretch goal): a verified Rimeseal Ring carried out of the Rimehollow becomes a tradeable asset in the holder's wallet, as C10's item-asset design says, without changing anything for a build without the feature. C10 describes item assets as design only and gives no accounts, seeds of the collection, errors or events; this request fixes the ones the program now uses, so the server's builders (PR #27's successors) and a later C16 can rely on them. The purse keeps the rent off the server's key and off the stakes; an owed item instead of a failed record keeps a short purse from locking a character until the 7,200 s abandon.

## Acknowledged by (tick your lane when your side is ready)

The lead accepted this design into C16 in `482291f`. The M1 programme landed through PRs #32 and #26, and the matching builders through PRs #35 and #27. This closes the contract request as directed in the lead's merge handoff. T-037 remains in review for forwarding verified C11 items, purse funding, metadata routes and live acceptance.

- [x] sim
- [ ] net
- [ ] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
