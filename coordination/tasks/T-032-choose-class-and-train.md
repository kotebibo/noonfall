---
id: T-032
title: "choose_class and train"
lane: chain
status: done
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-28 01:04 UTC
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
- 2026-11-28 01:12 UTC: CR-003 as decided by the lead (C6 on main 95bcf4d), branch chain/m1-program-finish (Konstantine+claude, loan for Nutsa). Config appends max_class (u8, after bump in this commit; its final offset after T-022's fields is in T-022's notes). initialize sets it to MIN_MAX_CLASS = 3. New instruction set_max_class(max_class): authority only (has_one, Unauthorized), 3 <= n <= MAX_CLASS = 5 else InvalidChoice; it may also come back down to 3, which only changes what characters still waiting for a class are offered. choose_class accepts 1 to Config.max_class (ClassNotAvailable otherwise) and so takes config as its third account in both builds (owner, character, config; with core-asset then asset, Core program, system program as before): the server's choose_class builder must add it. Tests: choose_class_once_after_the_reveal refuses 4 and 5 at the initial gate and accepts 1 to 3; the_class_gate_opens_mender_and_caster_without_an_upgrade covers the initial 3 (byte 41), stranger refused, 0/1/2/6/255 refused, dealt characters refused 4 and 5 at 3 then accepted after set_max_class(5), 0/6/255 still refused, the gate moved back to 4 and 3. cargo test -p noonfall: 55 (1 unit, 14 characters, 5 deal, 6 descents, 7 entry, 22 pools), three runs.
- 2026-11-28 02:59 UTC: Konstantine+claude (integration for Nutsa): on main with PR #26 (9d81ad0), including CR-003's class gate (Config.max_class, set_max_class) from PR #32; the hold Nutsa placed for CR-003 is resolved (lead accepted it as a config gate). Program tests 60 (69 with core-asset) pass on main.
