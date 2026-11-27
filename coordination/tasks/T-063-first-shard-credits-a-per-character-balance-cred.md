---
id: T-063
title: "First shard credits: a per-character balance credited only from verified descents"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/city/ledger.ts, server/src/city/migrations/, server/src/index.ts, server/test/city/]
depends: [T-060, T-055]
---

## Goal

Meets C14 (its first part) and C5. Each verified or rejected descent that is not practice credits each living delver's carried shards (C11) to its character with source drop and the run id as the idempotency key; a void run credits nothing. GET /api/characters/:asset/shards returns the balance and its entries. Guard G4 test_ledger_sources: every credit carries a source from the fixed list (drop, first kill, player sale, quest, inheritance, first lesson) and none is a purchase.

## Definition of done

- [ ] A retried verdict credits once; a void run credits nothing
- [ ] test_ledger_sources is in the server suite and fails on an unknown source

## Notes

Milestone M2. Design: Sinks and Faucets, Never Sold, Noonshards.
