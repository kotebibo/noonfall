---
id: T-018
title: "chain.ts: send create_pool, post_clear, pay_out and close_pool on devnet"
lane: chain
status: open
owner: ""
claimed: 
touches: [server/src/chain/]
depends: [T-004]
---

## Goal

The server signs with the authority keypair and drives a pool through its whole life on devnet.

## Definition of done

- [ ] A script runs a pool from creation to an exact-sum close on devnet and prints the transactions

## Notes

