---
id: T-032
title: "choose_class and train"
lane: chain
status: review
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-27 23:10 UTC
touches: [programs/]
depends: [T-031, T-023]
---

## Goal

Meets C6 and C10. choose_class(class, name, look): owner, state dealt, class 1 to 3, a name of 1 to 24 UTF-8 bytes, look 0 to 3; dealt to alive. train(spend): owner, alive and not in a descent, stat index below 37, points x BP_PER_POINT within training_unspent, each new value within RACE_CEILING (creation caps do not bind training); nothing lowers a stat. constants.rs is checked against game/data/stats.json and races.json by a cargo test. Plan - Nutsa P3, hours 8 to 10.

## Definition of done

- [x] Tests for every refusal (NotOwner, NotDealt, ClassNotAvailable, InvalidChoice, InDescent, NotAlive, InvalidStat, NotEnoughTraining, AboveCeiling); 30 bp spent on BON adds 3 points; the constants test passes against the sim lane's data

## Notes

- 2026-11-28 (Konstantine+claude, on loan for Nutsa): built on branch chain/T-030-characters.
  - `choose_class(class, name, look)`: owner (`NotOwner`), dealt (`NotDealt`, so once), class 1 to 3 (`ClassNotAvailable` for 0, 4, 5 and anything else), a name of 1 to 24 bytes of UTF-8 with every byte after the first zero also zero and no Unicode control character (C0, DEL, C1), a look of 0 to 3 (`InvalidChoice`). Dealt → alive. No asset rename: that is `core-asset` (T-036).
  - `train(spend)`: owner, alive and not in a descent (`InDescent`, `NotAlive`), then in C6's order `InvalidStat` (a stat of 37 or more, zero points, no entries, more than 37 entries), `NotEnoughTraining` (sum of points × bp per point), `AboveCeiling` (the race ceiling, applied to the sum when a stat appears twice; 255 is a byte's limit). The creation caps do not bind training. Nothing lowers a stat.
  - Tests in tests/characters.rs: every refusal of both, 30 bp on BON adds 3 points, carried-over training spent in pieces. Training states past level 1 are set up with a test fixture (`World::forge`, which rewrites the account); T-033's tests reach level 2 through a real descent.
  - `constants_match_game_data` (tests/deal.rs) checks the hand-written tables against game/data; `NOONFALL_GAME_DATA=<dir>` points it at another copy. It passes against this branch's data and against sim/T-010-deal-port's (its stats.json `deal` block and bands.json).
- 2026-11-28, follow-up asked by the lead (through the coordinator): the full game is the target and Mender and Caster are milestone 2, so `choose_class` accepts every class number of classes.json, 1 to `MAX_CLASS` (one constant in constants.rs, now 5), and refuses 0 and anything above with `ClassNotAvailable`. The trunk's classes.json already lists mender 4 and caster 5 (slice 0); `constants_match_game_data` fails if `MAX_CLASS` stops matching its numbers. Classes 4 and 5 are tested. This differs from C6's 'class 1 to 3 in this version': CR-003 proposes the new text.
- 2026-11-28 00:14 UTC: nutsa verified owner, state, name, look and training checks and matched the constants against current main data. The loan change admits classes 4 and 5 while frozen C6 and this task specify 1 to 3. Hold for CR-003 and consuming-lane agreement on class availability.
- 2026-11-28 00:33 UTC: The lead accepted CR-003 in main commit 362e8c9. The existing Rust implementation already matches the approved five-class C6 rule. Original loan attribution is retained.
