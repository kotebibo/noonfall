---
id: T-088
title: "The shard ledger (C14): earned balances, every source and sink, idempotent entries and the weekly report"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 04:17 UTC
touches: [server/src/city/ledger.ts, server/src/city/migrations/, server/test/city/]
depends: [T-063, T-079]
---

## Goal

Meets C14. Grows T-063's credits into the ledger that every city service writes through: a balance per character, entries with a source or a sink from the fixed lists of Sinks and Faucets, an idempotency key per run or request, no negative balance, and atomic transfers between two balances (market sales, loot shares). A weekly report of stock, faucets and sinks by type, the levers' trigger, at GET /api/economy/week. Marked shards wait for the owner's decision on the wallet rail.

## Definition of done

- [x] Property test: the balances always equal the sum of entries after random service traffic; a replayed request writes once (server/test/city/ledger_c14.test.ts, five seeds, with and without the wallet rail)
- [x] G4 test_ledger_sources (ledger.test.ts) and G7 test_tithe_sources (ledger_c14.test.ts) are in the suite

## Notes

Milestone M3. Design: Sinks and Faucets, Currency and Prices, Never Sold.

## Work log

- 2026-11-28 (Konstantine+claude, loan for Alex): server/src/city/ledger.ts grows T-063's credits into C14: earned and marked
  (a debit spends marked first, a transfer carries its mix, the Tithe takes earned only; marked stays 0 while the wallet rail
  is off), transfers with two keyed legs, reversals keyed by their debit, nested transactions (savepoints in db.ts) so a
  service's entries commit with its tables, and the weekly report at GET /api/economy/week[/:w] with stock, active, every
  faucet, sink and transfer, change4w and the lever from prices.ts. The city router (city.ts, http.ts, errors.ts) takes the
  C5 M3 paths from index.ts, the shard balance among them. tithe.ts holds titheFor for G7. Server suite 360/360.
- 2026-11-28 04:25 UTC: ledger, transfers, reversals, report, G4, G7, property test; server 360/360
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #51, #52); every definition-of-done box is checked and covered by the server suite. Its 'waits on' items are other lanes' open tasks (sim's are merged; chain T-095 to T-099).
