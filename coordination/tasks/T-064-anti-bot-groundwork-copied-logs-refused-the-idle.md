---
id: T-064
title: "Anti-bot groundwork: copied logs refused, the idle verdict, the contribution floor and per-account reaction history"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/net/verify.ts, server/src/net/flags.ts, server/src/db/migrations/, server/test/net/]
depends: [T-060, T-055]
---

## Goal

The parts of Anti-bot and Anti-collusion that protect the pools already live: F4 (an input hash already in a pool is refused; two logs sharing 95% of their rows are flagged), the idle rule (C11's idle flag on a staked run keeps it from ranking) and the contribution floor of 100 ÷ (4 x party size) percent per member in staked parties. Store per account the histogram of dodge offsets from the re-run's telegraph events, so F1 and F5 can be computed in M9. A flag holds a clear for review and never punishes alone.

## Definition of done

- [ ] Tests: a copied log is refused, an idle member keeps a party from ranking, a flag never changes a character
- [ ] Flags are listed at an admin route behind the authority key

## Notes

Milestone M2. Design: Anti-bot and Anti-collusion. The thresholds are guesses until real logs exist.
