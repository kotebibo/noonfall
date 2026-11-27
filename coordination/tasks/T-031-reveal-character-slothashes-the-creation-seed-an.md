---
id: T-031
title: "reveal_character: SlotHashes, the creation seed and the on-chain deal, with test vectors"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/, server/src/chain/deal.ts, server/test/chain/]
depends: [T-030]
---

## Goal

Meets C6 and C10 (the reveal rule and the deal). Read SlotHashes raw and choose the smallest listed slot at or above commit_slot + 2 (RevealTooEarly, RevealExpired); creation_seed = SHA-256('noonfall-create' || asset || slot hash); streams race, deal and zone from SHA-256(creation_seed || name) as PCG-XSH-RR (game/sim/rng.gd); the Character Creation deal without the kit step; recommit_character for the authority. An independent TypeScript port (server/src/chain/deal.ts) generates docs/vectors/deal.json, which the sim lane commits on request (its folder); the Rust must reproduce it. Request 400,000 compute units and log what is used. Plan - Nutsa P1; rung 7 moves the deal off chain if it fails at hour 11.

## Definition of done

- [ ] LiteSVM with SlotHashes set through set_sysvar: too early and expired reveals are refused; 20 creation seeds give identical deals in Rust and TypeScript; every deal sums to 900 bp with BON at least 10 and an edge of 10 to 19; compute used is logged and under the limit

## Notes

