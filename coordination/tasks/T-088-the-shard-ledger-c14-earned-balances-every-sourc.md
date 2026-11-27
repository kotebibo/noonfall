---
id: T-088
title: "The shard ledger (C14): earned balances, every source and sink, idempotent entries and the weekly report"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/city/ledger.ts, server/src/city/migrations/, server/test/city/]
depends: [T-063, T-079]
---

## Goal

Meets C14. Grows T-063's credits into the ledger that every city service writes through: a balance per character, entries with a source or a sink from the fixed lists of Sinks and Faucets, an idempotency key per run or request, no negative balance, and atomic transfers between two balances (market sales, loot shares). A weekly report of stock, faucets and sinks by type, the levers' trigger, at GET /api/economy/week. Marked shards wait for the owner's decision on the wallet rail.

## Definition of done

- [ ] Property test: the balances always equal the sum of entries after random service traffic; a replayed request writes once
- [ ] G4 test_ledger_sources and G7 test_tithe_sources are in the suite

## Notes

Milestone M3. Design: Sinks and Faucets, Currency and Prices, Never Sold.
