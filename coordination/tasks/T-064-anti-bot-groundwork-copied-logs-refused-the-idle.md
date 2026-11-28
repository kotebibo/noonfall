---
id: T-064
title: "Anti-bot groundwork: copied logs refused, the idle verdict, the contribution floor and per-account reaction history"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 03:27 UTC
touches: [server/src/net/verify.ts, server/src/net/flags.ts, server/src/db/migrations/, server/test/net/]
depends: [T-060, T-055]
---

## Goal

The parts of Anti-bot and Anti-collusion that protect the pools already live: F4 (an input hash already in a pool is refused; two logs sharing 95% of their rows are flagged), the idle rule (C11's idle flag on a staked run keeps it from ranking) and the contribution floor of 100 ÷ (4 x party size) percent per member in staked parties. Store per account the histogram of dodge offsets from the re-run's telegraph events, so F1 and F5 can be computed in M9. A flag holds a clear for review and never punishes alone.

## Definition of done

- [x] Tests: a copied log is refused, an idle member keeps a party from ranking, a flag never changes a character (server/test/net/flags.test.ts)
- [x] Flags are listed at an admin route behind the authority key

## Notes

Milestone M2. Design: Anti-bot and Anti-collusion. The thresholds are guesses until real logs exist.

Done on net/M2-bell-alex-loan (loan for Alex): server/src/net/flags.ts and migration 0003. In a staked run (a pool attempt): an input hash already in the pool is rejected ("a copied log"); `idle` true is rejected ("an idle member", C5); two logs of the pool sharing 95% of their non-neutral rows tick for tick, or a member under 100 / (4 x party size) percent of the party's contribution, raise a flag, which holds the clear (VerifiedRun.ranks false, record `held`) while record_descent goes ahead unchanged. Each account's dodge-offset histogram is kept from the re-run's delver `reactions` (signed ticks between a telegraph landing and the dodge) once the sim writes them (message sent to sim). GET /api/admin/flags needs headers x-noonfall-issued and x-noonfall-signature: the authority key's ed25519 signature (hex) of "Noonfall admin\nissued: <unix s>", within 300 s; the key is the public half of the chain's authority keypair, or NOONFALL_ADMIN_PUBKEY. Left: releasing a held clear (a review route) and F1/F5 themselves (M9); the thresholds are guesses until real logs exist.
- 2026-11-28 03:38 UTC: PR from net/M2-bell-alex-loan (loan for Alex); Alex to review
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #47); every definition-of-done box is checked and covered by the server suite.
