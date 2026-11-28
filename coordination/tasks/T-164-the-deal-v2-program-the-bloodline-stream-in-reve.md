---
id: T-164
title: "The deal v2 (program): the bloodline stream in reveal_character and the v2 deal vectors"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/deal.rs, programs/noonfall/src/instructions/reveal_character.rs, programs/noonfall/tests/, docs/vectors/chain/]
depends: []
---

## Goal

Shared goal (with T-165, from T-131): meets C10 M4 (the deal v2). The bloodline stream (d = SHA-256(creation seed || 'bloodline')): a Beastfolk's clan (rand(100) / 25 + 1) and talent (rand(100) below 40 is Called), its clan packet added on top of the floors from the same chips (2 chips), a Called roll's 4 chips set aside; a Dragonkin's 9 chips held in the heart. Every other race deals exactly as v1. DEAL_V2_SLOT is set at build time. CharacterDealt gains clan and called. This half: deal.rs and reveal_character, and the v2 vectors.

## Definition of done

- [ ] cargo test reproduces every v1 case unchanged and writes docs/vectors/chain/deal_v2.json in P5's shape
- [ ] reveal_character stays within its 400,000 compute units

## Notes

- Builds against C10 M4 (contract) with LiteSVM alone, and writes docs/vectors/chain/deal_v2.json (parallel work amendment, P5); joins with T-165 (net, server) and sim's T-124 (deal.gd v2) when all land (lead's integration check, T-185).
- Milestone M4. Design: Character Creation (deal v2), Beastfolk, Dragonkin.
- Split from T-131 on 2026-11-29; the other half is T-165 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
