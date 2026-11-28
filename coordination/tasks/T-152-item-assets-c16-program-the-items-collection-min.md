---
id: T-152
title: "Item assets (C16) (program): the items collection, mints and owed finds in record_descent"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: []
---

## Goal

Shared goal (with T-153, from T-095): meets C10 and C16 as C6 M3 settles them. One Noonfall items collection with the Config PDA as update authority; record_descent mints each item carried out (at most 8) at ['item', character asset, descents u16, n u8] to the holder's wallet with Permanent Freeze (unfrozen at mint), Permanent Burn and Permanent Transfer Delegates held by Config, Royalties of 500 bp to the treasury and an Attributes plugin (number, tier, origin). Rent comes from the holder's purse ['purse', wallet]; when it is short the find is owed and a later record_descent of the same wallet mints it (ItemOut action 6; C6 M3 replaced mint_owed). A retried record cannot double-mint, because the address is the idempotency. This half: the program, with withdraw_purse and the G9 check, the CR-009 relic test widened to every asset kind of items.json.

## Definition of done

- [ ] LiteSVM: a record with two items mints both to the holder; a short purse mints nothing and announces them owed; a later record of the same wallet mints the owed finds (action 6); a retry fails cleanly; withdraw_purse keeps PURSE_MIN
- [ ] G9 holds (only record_descent creates an item; no fungible mint); docs/vectors/chain/items.json written from the tests

## Notes

- Builds against C6 M3, C10 M3 and C16 (contract) with LiteSVM alone, and writes docs/vectors/chain/items.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-153 (net, server) when both land (lead's integration check, T-184).
- Milestone M3. Owner decision 5 (2026-11-29): rent from the owner's purse. The devnet relic with its royalty in a wallet goes with the deploy (T-011).
- Split from T-095 on 2026-11-29; the other half is T-153 (net, server). Nutsa's purse funding work on chain/T-095-purse-funding finishes under T-095 itself. Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
