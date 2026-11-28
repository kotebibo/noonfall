---
id: T-095
title: "Item assets (C16): the items collection, mints in record_descent, the purse and owed mints"
lane: chain
status: in-progress
owner: "nutsa"
claimed: 2026-11-28 22:23 UTC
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
- Review sweep (lead), left from T-037 when it closed: PR #90 now forwards the verified ring (CR-009's one mintable item) from onRunVerified; funding the holder's purse and every other asset kind of items.json are this task's. PR #89 narrowed the program test to CR-009's relic (cr009_mintable_items_match_relic_data); widen it with the kinds.
- 2026-11-28 22:30 UTC: The C5 purse funding transaction, wallet purse balance and mint estimate, and net purseLamports hook are implemented on chain/T-095-purse-funding. The owner signs the transfer. 456 server tests and 2341 simulation checks passed. The city harness reached the funding route and flagged its old waiting assertion (1 of 581). Withdraw, other item kinds, owed minting and live acceptance remain open.
