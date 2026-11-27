---
id: T-018
title: "Pools on devnet from the server: create_pool, entries with character accounts, post_clear, pay_out, close_pool, settlement"
lane: chain
status: open
owner: ""
claimed: 
touches: [server/src/chain/, server/test/chain/]
depends: [T-004, T-034, T-035]
---

## Goal

Meets C5 (pool routes) and C6. The server signs with the authority keypair and drives a pool through its whole life on devnet: create_pool (class 1), entry transactions carrying each member's Character, post_clear with the clear tick and the descent id, pay_out per member, close_pool, and a settlement timer with safe retry and the refund path. Takes over the lifecycle half of the old T-021. Plan - Nutsa P6 (hours 24 to 26) and P7 (hours 28 to 29).

## Definition of done

- [ ] A script runs a pool from creation to an exact-sum close on devnet and prints the transactions; running settlement twice pays nobody twice

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: chain.ts: send create_pool, post_clear, pay_out and close_pool on devnet. Entries now carry characters; the pool lifecycle moved here from T-021.
