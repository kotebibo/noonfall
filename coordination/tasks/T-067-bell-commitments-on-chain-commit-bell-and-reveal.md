---
id: T-067
title: "Bell commitments on chain: commit_bell and reveal_bell"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/bells.ts, server/src/chain/hooks.ts, server/test/chain/]
depends: [T-047]
---

## Goal

Meets C6 and C12. A Bell account (PDA ["bell", bell_id u32]) holds the commitment SHA-256(bell seed), posted by the authority before the Bell starts (commit_bell refuses once bell_id x 1800 has passed on the clock), and the seed itself after the Bell's last rebuilt floor closes (reveal_bell checks the hash and the time). Anyone can then check every Bell descent's seed against the chain, not only against the server. hooks.ts gains commitBell(bellId, hash) and revealBell(bellId, seed) for the net lane's scheduler (T-058).

## Definition of done

- [ ] LiteSVM: a wrong reveal, a late commit and an early reveal all fail
- [ ] On devnet the next Bell's commitment is on chain before its gate opens

## Notes

Milestone M2. Design: Seeded Generation, On-chain and Off-chain. Owner: keep Bell accounts or reap them each season (about 0.0016 SOL a Bell, 48 Bells a day).
