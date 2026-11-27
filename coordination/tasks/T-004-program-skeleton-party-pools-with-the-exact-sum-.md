---
id: T-004
title: "Program skeleton: party pools with the exact-sum close, LiteSVM tests, payout maths"
lane: chain
status: done
owner: "nutsa+claude"
claimed: 2026-11-27 16:44 UTC
touches: [programs/, Anchor.toml, server/src/chain/, server/test/chain/]
depends: []
---

## Goal

The noonfall Anchor program with the C6 instructions and the server-side payout function.

## Definition of done

- [ ] cargo test -p noonfall passes and the payout tests pass

## Notes
- 2026-11-27 17:06 UTC: anchor build --arch v0 && cargo test -p noonfall: 22 LiteSVM tests pass (~13 s). On-chain: exact-sum close; refund derived from the program's own counters (complete parties < min or no clear), refund-only payouts and no rake; unfilled parties refunded exactly, outside the rake base and enforced at the close; authority co-signs enter/join; 1.5x floor, paid-place count, first prize to the pool's best clear, no prize above it, equal split with remainder to slot 0; clears limited to 3 per party, a 600 s window, frozen at the first payout; checked arithmetic. payout.ts follows the published rule (W = 10,000 / place, tie-break by verification sequence) and reproduces all four Payout Examples to the lamport; server tests 83/83. Leftovers in T-022.
- 2026-11-27 17:11 UTC: Lead review: program 22 and payout tests pass on 2026-11-27; leftovers in T-022
