---
id: T-063
title: "First shard credits: a per-character balance credited only from verified descents"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 03:25 UTC
touches: [server/src/city/ledger.ts, server/src/city/migrations/, server/src/index.ts, server/test/city/]
depends: [T-060, T-055]
---

## Goal

Meets C14 (its first part) and C5. Each verified or rejected descent that is not practice credits each living delver's carried shards (C11) to its character with source drop and the run id as the idempotency key; a void run credits nothing. GET /api/characters/:asset/shards returns the balance and its entries. Guard G4 test_ledger_sources: every credit carries a source from the fixed list (drop, first kill, player sale, quest, inheritance, first lesson) and none is a purchase.

## Definition of done

- [x] A retried verdict credits once; a void run credits nothing (server/test/city/ledger.test.ts)
- [x] test_ledger_sources is in the server suite and fails on an unknown source

## Notes

Milestone M2. Design: Sinks and Faucets, Never Sold, Noonshards.

Done on net/M2-bell-alex-loan (loan for Alex): server/src/city/ledger.ts with its tables in server/src/city/migrations/0001_ledger.sql, already in C14's shape (entries with id, asset, delta, class, name, key, ref, bell, earned, ts; balances with earned and marked) so T-088 carries the drop entries over. The verifier credits each living delver's C11 `shards` of a verified or rejected run that is not practice as `drop`, key drop:<runId>:<asset>, before it stores the verdict; a void or practice run credits nothing. GET /api/characters/:asset/shards is answered by index.ts before the chain's /api/characters/*: {asset, balance, earned, marked, entries: [{id, runId, source, name, class, amount, ref, bell, ts}]} newest first, ?before=&limit=. G4 test_ledger_sources checks the names against C14's table, refuses any other, and there is no purchase. Waits on T-055 for real shards: until the sim writes `shards` nothing is credited.
- 2026-11-28 03:38 UTC: PR from net/M2-bell-alex-loan (loan for Alex); Alex to review
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #47); every definition-of-done box is checked and covered by the server suite.
