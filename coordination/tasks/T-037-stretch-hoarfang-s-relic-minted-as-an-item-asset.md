---
id: T-037
title: "Stretch: Hoarfang's relic minted as an item asset"
lane: chain
status: done
owner: "nutsa"
claimed: 2026-11-28 19:42 UTC
touches: [programs/, server/src/chain/]
depends: [T-036, T-009]
---

## Goal

Meets C10 (item assets) and C11 (items). record_descent mints a Core item asset to the holder's wallet when the verified result lists Hoarfang's relic carried out of the spoils; a relic left in remains never mints. Started only if T-036 is on devnet by hour 31 (rung 1). Plan - Nutsa, after P8.

## Definition of done

- [x] A verified Rimehollow clear whose spoils hold the relic puts a tradeable relic asset in the holder's wallet; a wipe mints nothing; ItemsNotEnabled holds when the feature is off (in LiteSVM; on devnet once the server sends the new accounts and T-036 is deployed)

## Notes
- 2026-11-28 02:00 UTC (Konstantine+claude, loan for Nutsa; branch chain/m1-program-finish, commit 8351be1). Program side done behind `core-asset`; CR-009 has the contract text (C6, C10, C11).
  - `record_descent` with `core-asset` takes five more accounts after `membership`: `owner` (address = the character's owner), `purse` (writable, `["purse", owner]`, system-owned), `items` (writable, the collection `["items"]`), the Core program and the system program; then one writable remaining account per item, in record order, at `["item", character asset, descents u16 LE, place u8]`. `descents` is the count after this record (the descent's number from 1), so a retried record (refused `NotInDescent` anyway) can never mint twice.
  - Checks at C6's items step: without the feature any item is `ItemsNotEnabled` (as before). With it: at most 8, none if the record has a death (a fallen delver carries nothing out; a wipe lists none, C11), each `asset` None (carried-in assets stay `ItemsNotEnabled` until `begin_descent` freezes them), each a mintable number (`MINTABLE_ITEMS`: 9311 Rimeseal Ring, tier 4); else `InvalidItem` (6056). A wrong or missing item account is `InvalidItem`; another wallet's purse fails Anchor's seeds check.
  - The mint (src/core_asset.rs `mint_item_asset`): Core `create_v2` signed by the item PDA, the purse (payer) and Config (collection authority); owner the holder's wallet; in the collection, so `UpdateAuthority::Collection(["items"])`, whose authority is Config; name from `MINTABLE_ITEMS`; uri `ITEM_METADATA_BASE` + item + `/metadata.json` (`NOONFALL_ITEM_METADATA_BASE` at build time, default `http://localhost:8787/api/items/`); plugins all held by Config: Permanent Freeze `{frozen: false}`, Permanent Burn, Permanent Transfer, Royalties 500 bp to `Config.treasury` (rule set None), Attributes `number`, `tier`, `wear` (0), `character`, `descent`. `ItemMinted` per item.
  - The purse pays: it must hold rent(`ITEM_ASSET_MAX_BYTES` = 640) + Core's 1,500,000 fee + its own 890,880 (7,736,160 lamports); else `ItemOwed` and nothing is minted, the record written all the same. *Choice:* C10 says no instruction but `record_descent` mints, so minting an owed item later is left to M3's item-asset contract (C16); the server keeps the owed list from `ItemOwed`. There is no purse withdrawal yet either.
  - `create_item_collection()` (core-asset only, authority signs and pays, once): Core `create_collection_v2` at `["items"]`, update authority Config, name `Noonfall items`, uri `ITEM_METADATA_BASE` + `collection.json`. The deploy script must send it once after `initialize`.
  - Measured: the relic asset is 577 bytes (4,906,800 rent + 1,500,000 fee = 6,406,800 lamports from the purse); `record_descent` with one mint 82,092 CU.
  - Tests (tests/items.rs): `items_match_game_data` (both builds: `MINTABLE_ITEMS` against items.json `asset` 1); with Core: `hoarfangs_relic_is_minted_to_the_holder_from_the_purse` (address, owner, collection, name, uri, every plugin and its authority, royalty to the treasury, attributes, purse paid all, wallet and authority nothing, the owner transfers it to a buyer, a retry mints nothing), `a_wipe_mints_nothing_and_a_fallen_holder_carries_nothing_out`, `a_purse_that_cannot_pay_owes_the_item` (empty purse, a lamport short, then exactly enough), `items_are_checked` (numbers 0, 1, 9310, 65535, nine items, a carried-in asset, a wrong and a missing item account, another wallet's purse, two relics at places 0 and 1), `only_the_authority_creates_the_collection_once`. `descents.rs::bells_floors_and_items` keeps `ItemsNotEnabled` without the feature and for a carried-in asset in both.
  - Tests: 60 without the feature, 69 with it.
- 2026-11-28 03:00 UTC: Konstantine+claude (integration for Nutsa): program on main with PR #26 (9d81ad0, via PR #32) and the server builders with PR #27; core-asset tests 69 pass on main. Stays in review: CR-009 is accepted and folded into C16 by T-079, but the request is not closed yet (the lead asked Nutsa to close it), server records still send no items so nothing is minted outside LiteSVM, and the devnet check waits for T-036's deploy.
- 2026-11-28 03:53 UTC: CR-009 was accepted into C16 (482291f) and its M1 programme landed through PRs #32/#26. The request is closed per the lead handoff. Verified C11 item forwarding, purse funding, metadata and live acceptance remain open.
- 2026-11-28 19:21 UTC: Review sweep (lead): program on main (PR #26 via #32), its LiteSVM box checked; CR-009 closed by PR #48. What is left is not this stretch task's: forwarding verified C11 items from onRunVerified and funding the purse went to T-095 (noted there), item metadata is T-100's, the devnet check moved to T-011.
- 2026-11-28 19:42 UTC: nutsa added CR-009 forwarding for a verified, cleared Rimehollow and only the living holder on a Core build. The server transaction test covers rejected or wiped runs, remains, existing assets, and standard builds. A real local Core validator minted the ring from a verified-result fixture after a direct local purse transfer, debited 6,406,800 local lamports, and did not debit on retry. A full live verifier-driven mint, metadata route and live acceptance remain open.
- 2026-11-29 UTC: Review sweep (lead): PR #90 merged (17c3bdf) after review: a ranked Rimehollow clear forwards the ring to its living holder on the Core build. T-037 stays done; the metadata route is T-100's and the live mint is in T-011.
