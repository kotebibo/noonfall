---
id: T-095
title: "Item assets (C16): the items collection, mints in record_descent, the purse and owed mints"
lane: chain
status: review
owner: "nutsa"
claimed: 2026-11-28 22:23 UTC
touches: [programs/noonfall/src/, server/src/chain/items.ts, server/test/chain/]
depends: [T-036, T-037]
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
- 2026-11-29 (lead, re-split for parallel work): Stays with Nutsa for the work under way on chain/T-095-purse-funding (the C5 purse routes, the wallet view's purse and purseLamports), server files included, as an agreed exception; this task closes when that branch merges. The rest of its goal is split into T-152 (chain, program: the collection, mints and owed finds in record_descent, withdraw_purse, G9) and T-153 (net, server: the record builder's items, the collection sent once, every item kind forwarded); later server work follows the new split. T-079 (lead) is done.
- 2026-11-29 03:22 UTC: PR #101 reconciles the authorised purse top-up with T-177's wallet view and T-153's record path. Godot 2457 checks, server 597 passed and 7 existing skips. The client-owned purse availability assertion is recorded in the client inbox; the programme withdrawal and minting are tracked in T-152.
- 2026-11-29 03:51 UTC: Validated the purse top-up against main fae15a1c after T-178 and T-163. All 2,457 simulation checks and 602 server tests passed, with seven existing vector skips.
- 2026-11-29 03:58 UTC: After net T-167, the wallet route keeps the feature-gated Last Gift alongside the purse. Server 605 passed with seven skips. On the preceding M4 client base the lobby passed 36/36 and the city passed 606/607 with its old purse wait as the one failure.
