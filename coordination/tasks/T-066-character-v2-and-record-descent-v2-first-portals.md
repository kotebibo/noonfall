---
id: T-066
title: "Character v2 and record_descent v2: first portals, curses, the Bell entered and rift re-entry, with a migration"
lane: chain
status: in-progress
owner: "nutsa"
claimed: 2026-11-28 22:01 UTC
touches: [programs/noonfall/src/, server/src/chain/, server/test/chain/]
depends: [T-033]
---

## Goal

Meets C10 and C11 as amended. The Character account gains, by reserved bytes or by realloc as T-047 decides: first_portals (a bitmask by floor; the +2 XP is already in xp_gained), curse_stacks (u8, persistent stacks only), last_bell (u32, so bells_entered counts each Bell once) and rift_bells (the Bell of the last entry per rift, for the 3-Bell rule). DescentRecord gains portals, curses, bell_id and rifts; record_descent refuses a portal bit set twice, curses above 30 and a Bell older than last_bell. migrate_character moves a v1 account to v2 with its epitaph intact. sheetOf adds riftBells and curses to the sheet (C9).

## Definition of done

- [ ] LiteSVM tests for every new check and for migrating a v1 account, alive and dead
- [ ] The descent queue writes a Floor-1 Bell descent with a portal and a curse on devnet

## Notes

Milestone M2. Design: Program Accounts, Character Records. Coordinate the devnet upgrade with net (the chain queue).
- 2026-11-28 22:01 UTC: nutsa reconciled the existing Character v2 loan work locally at dd1191d and fixed retries of partially raced migrations. Fresh SBPF v0 builds passed 74 standard and 83 Core tests. Seventeen focused server cases pass with a disposable unique-number fixture. Canonical fields.json uses 2 for heat and forsworn, 3 for blight and lodestone_pull, and 4 for gloom and dark. The real server catalogue and local end-to-end acceptance wait for the sim-owned data correction.
- 2026-11-29 (lead, re-split for parallel work): Stays with Nutsa as it is, server/src/chain/ included (an agreed exception); later server work follows the new split (net). No longer blocked: P6 of the parallel work amendment fixes the field numbers (hypothermia 1, heat 2, blight 3, gloom 4, forsworn 5, lodestone_pull 6, dark 7), so the catalogue builds against them now; sim's T-182 makes fields.json match, and the two join at the lead's integration check (T-183). T-047 (lead) is done.
- 2026-11-29 03:32 UTC: Integrated the P6 field catalogue and current item/temple fixtures on the existing branch. Standard SBPF v0 and 74 programme tests passed, 608 server tests passed (7 existing skips), and Godot passed 2457 checks. Core dependencies are absent on this machine. Re-run Core and the T-183 validator join before marking ready.
