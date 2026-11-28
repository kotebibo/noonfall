---
id: T-095
title: "Item assets (C16): the items collection, mints in record_descent, the purse and owed mints"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/items.ts, server/test/chain/]
depends: [T-036, T-037, T-079]
---

## Goal

Meets C10 and C16. One Noonfall items collection with the Config PDA as update authority; record_descent mints each item carried out (at most 8) at ["item", character asset, descents u16, n u8] to the holder's wallet with Permanent Freeze (unfrozen at mint), Permanent Burn and Permanent Transfer Delegates held by Config, Royalties of 500 bp to the treasury and an Attributes plugin (number, tier, origin). Rent comes from the holder's purse, a system PDA ["purse", wallet] the owner funds; when it is short the item is owed (the registry keeps it) and a later mint_owed sends it. ItemsNotEnabled goes; a retried record cannot double-mint, because the address is the idempotency.

## Definition of done

- [ ] LiteSVM: a record with two items mints both to the holder; a short purse mints nothing and mint_owed works later; a retry fails cleanly
- [ ] On devnet a relic from the Rimehollow appears in a wallet with its royalty

## Notes

Milestone M3. Design: Item Assets, Trade Fee. Owner: who pays item rent (the notes chose the purse).
- Review sweep (lead), left from T-037 when it closed: the server still sends no items, so forward a verified run's C11 items into record_descent (onRunVerified, server/src/chain/records.ts) and fund the holder's purse; MINTABLE_ITEMS no longer matches the data (programs/noonfall/tests/items.rs items_match_game_data fails on main since PR #59 moved the Rimeseal Ring to relics.json and marked the riftkey, phial and lordstone as assets).
