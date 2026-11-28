---
id: T-066
title: "Character v2 and record_descent v2: first portals, curses, the Bell entered and rift re-entry, with a migration"
lane: chain
status: blocked
owner: "nutsa"
claimed: 2026-11-28 19:26 UTC
touches: [programs/noonfall/src/, server/src/chain/, server/test/chain/]
depends: [T-033, T-047]
---

## Goal

Meets C10 and C11 as amended. The Character account gains, by reserved bytes or by realloc as T-047 decides: first_portals (a bitmask by floor; the +2 XP is already in xp_gained), curse_stacks (u8, persistent stacks only), last_bell (u32, so bells_entered counts each Bell once) and rift_bells (the Bell of the last entry per rift, for the 3-Bell rule). DescentRecord gains portals, curses, bell_id and rifts; record_descent refuses a portal bit set twice, curses above 30 and a Bell older than last_bell. migrate_character moves a v1 account to v2 with its epitaph intact. sheetOf adds riftBells and curses to the sheet (C9).

## Definition of done

- [ ] LiteSVM tests for every new check and for migrating a v1 account, alive and dead
- [ ] The descent queue writes a Floor-1 Bell descent with a portal and a curse on devnet

## Notes

Milestone M2. Design: Program Accounts, Character Records. Coordinate the devnet upgrade with net (the chain queue).
- 2026-11-28 19:40 UTC: nutsa resumed the loan work at 82977e0 and corrected the concurrent migration batch retry. All ten targeted server tests pass with an isolated diagnostic fixture using a distinct field number. Current main gives both Heat and Forsworn Curse field number 2. C10 death-cause decoding is ambiguous until the sim lane assigns a distinct number. Local-validator and devnet acceptance remain open.
- 2026-11-28 21:40 UTC: nutsa verified the independent standard build: 74 tests passed, including all eight Character v2 programme tests. The server still needs unique field numbers from sim and local acceptance remains open.
- 2026-11-28 21:43 UTC: nutsa rechecked main be3eecd. In fields.json, 2 is shared by heat and forsworn, 3 by blight and lodestone_pull, and 4 by gloom and dark. Keep the established numbers and give the new fields distinct numbers before accepting the real server catalogue.
- 2026-11-28 21:52 UTC: nutsa reconciled Character v2 with the merged Bell and relic changes on be3eecd. Passed 74 standard and 83 Core programme tests, plus 2,341 simulation checks. The seventeen focused Character v2 and Core forwarding server tests pass with a disposable fixture assigning unique field numbers. The actual data and live acceptance remain blocked on the sim field ids.
