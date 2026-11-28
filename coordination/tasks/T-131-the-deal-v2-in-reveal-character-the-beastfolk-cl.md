---
id: T-131
title: "The deal v2 in reveal_character: the Beastfolk clan and talent draws and the Dragonkin heart reserve, with new deal vectors"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/noonfall/src/deal.rs, programs/noonfall/src/instructions/reveal_character.rs, server/src/chain/deal.ts, server/scripts/deal-vectors.ts]
depends: [T-112]
---

## Goal

Meets C10 M4 (the deal v2). The bloodline stream (d = SHA-256(creation seed || 'bloodline')): a Beastfolk's clan (rand(100) / 25 + 1) and talent (rand(100) below 40 is Called), its clan packet added on top of the floors from the same chips (2 chips), a Called roll's 4 chips set aside; a Dragonkin's 9 chips held in the heart. Every other race deals exactly as v1. DEAL_V2_SLOT is set at build time: a character whose hash_slot is below it was dealt by v1. CharacterDealt gains clan and called. Rust and the TS port write deal.json v2 with Beastfolk cases for each clan, Called and Uncalled, and Dragonkin cases; the cases of the other four races keep their bytes. Sim commits the file to docs/vectors/ (sim's path) as at T-010.

## Definition of done

- [ ] cargo test and the TS port reproduce the v2 vectors
- [ ] reveal_character stays within its 400,000 compute units

## Notes

Milestone M4. Design: Character Creation (deal v2), Beastfolk, Dragonkin, C10 M4.
- 2026-11-28 22:49 UTC: split into T-164 (chain, program) and T-165 (net, server)
