---
id: T-067
title: "Bell commitments on chain: commit_bell and reveal_bell"
lane: chain
status: done
owner: "nutsa"
claimed: 2026-11-28 19:42 UTC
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
- 2026-11-28 03:31 UTC: Loan for Nutsa: Bell account (94 B, C6 M2 layout), commit_bell (authority pays 1,545,120; BellStarted from bell_id x 1800; init makes one commitment per Bell), reveal_bell (anyone; TooEarlyToReveal before ring + 1800, AlreadyRevealed, BellSeedMismatch), events BellCommitted/BellRevealed, all M2 errors 6057-6067 (6060 named BellSeedMismatch: 6015 is SeedMismatch). LiteSVM tests/bells.rs (5) with docs/vectors/bell.json. Server: bells.ts BellService, hooks commitBell(bellId, Uint8Array) / revealBell(bellId, Uint8Array) as net's BellHooks call them, idempotent (a retry returns the signature already on chain via the new adapter.signatures), refuses late, early and wrong seeds before sending; fake runs both; test/chain/bells.test.ts (6). Devnet DoD waits for a deploy and net's scheduler on main.
- 2026-11-28 03:54 UTC: nutsa recorded the lead decision at eaf2ff2. CR-011 is accepted: error 6060 is BellSeedMismatch. Review, scheduler integration and devnet acceptance are separate.
- 2026-11-28 19:32 UTC: Review sweep (lead): merged with PR #83 after review (C6 M2 layout and errors 6057 to 6067, CR-011's BellSeedMismatch at 6060). Both LiteSVM boxes hold: a wrong reveal, a late commit and an early reveal all fail. Net's BellBook calls the hooks with no net edit. Only the devnet check (the next Bell's commitment on chain before its gate) is left: moved to T-011.
- 2026-11-28 19:42 UTC: nutsa replayed the remaining retry fix after PR #83 landed. Local validator accepted a future commitment and reveal of a historical fixture. Late commit, early reveal, wrong seed and repeat reveal were refused. Standard and Core SBPF v0 suites passed. Bell retention and devnet acceptance remain open.
- 2026-11-29 UTC: Review sweep (lead): PR #89 merged (b5e548b) after review: concurrent retries with different payloads now get their own results. T-067 stays done; devnet acceptance is in T-011, and keeping or reaping Bell accounts each season is the owner's decision (lead log).
