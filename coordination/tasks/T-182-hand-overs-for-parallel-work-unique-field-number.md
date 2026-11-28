---
id: T-182
title: "Hand-overs for parallel work: unique field numbers, the pilot cases out of run_all.gd, and the anvil's device event"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-28 23:27 UTC
touches: [game/data/fields.json, game/sim/, game/sim/tests/run_all.gd]
depends: []
---

## Goal

Three small pieces other lanes now build against, so nobody waits on them: (1) fields.json numbers made unique as P6 of the parallel work amendment fixes them: hypothermia 1, heat 2, blight 3, gloom 4, forsworn 5, lodestone_pull 6, dark 7 (chain's T-066 needs them for C10's death causes: Nutsa's messages of 2026-11-28 19:42 and 21:43); (2) the reference pilot cases of run_all.gd (T-029's pilot_decide, pilot_run_harness, pilot_rimehollow and every case asserting a Pilot.decide outcome) moved into game/sim/tests/pilot_checks.gd, which run_all.gd calls and the client lane owns from then (P9); the golden run, the vectors and floor_cost keep Pilot.row and Pilot.record; (3) the anvil's drop-hammer as a `device` event (its warning and its strike) and the fonts' `device` with C1's id and state (P10; the client's message of 2026-11-28 22:17).

## Definition of done

- [x] fields.json numbers are unique and as P6, and a test fails on a duplicate; chain told
- [x] pilot_checks.gd holds the pilot cases and run_all.gd runs it; client told
- [x] The anvil and font device events carry C1's fields; client told; SIM_VERSION bumped where results change

## Notes

- New on 2026-11-29 for the re-split. Each piece is small; (1) unblocks chain's T-066 at the lead's integration check (T-183).
- Not here: `break` with needed and broken and a failed Oath stays in T-115, Grusk's boss_state thawing and cold in T-119, the Heart, Loom and the banner in T-116 and T-120 (notes added there).

2026-11-29 (andria+claude): done. fields.json forsworn 5, lodestone_pull 6, dark 7 (the sim never reads the numbers, so results and SIM_VERSION are unchanged; `handovers` fails on a duplicate). game/sim/tests/pilot_checks.gd (client's) holds rimehollow_walk, pilot_decide, pilot_run_harness and pilot_rimehollow; run_all.gd loads it at run time, runs its cases in its list and counts their checks, and reports them as not run if it fails to load. `device` events: the anvil's warning (state `open`, `ticks` 36, slot -1) and strike (`used`), a font's drink (`used`, with the map id; `index` and `stacks` kept) and the basin's drink (`used`); events only, no result changes.
