---
id: T-029
title: "Reference pilots for the caves and the rift (worked by Alex on loan)"
lane: sim
status: in-progress
owner: "alex+claude"
claimed: 2026-11-27 20:27 UTC
touches: [game/sim/pilot.gd, game/sim/pilot_run.gd, game/sim/tests/]
depends: [T-009, T-028]
---

## Goal

Meets C1 and C2. Pilot.decide(sim, slot, patience) returns one C2 record from the read-only views only: leave any telegraph that will hit, stand by a brazier when cold is high, hide behind a pillar for Winter Howl, otherwise approach, attack and use skills off cooldown; in the caves, walk the rooms and take each first-lesson orb. pilot_run.gd plays Baseline sheets headless and writes a .nfl. Flawless (patience 0) and never-dodges variants serve T-010. LOAN: worked by Alex on a sim/ branch (Plan - Alex R9, hours 30 to 31), reviewed by Andria at hour 35; the folder stays the sim lane's.

## Definition of done

- [ ] On 10 seeds three pilots clear the Lantern Caves (all three first kills each) and the Rimehollow; patience 0, 6 and 12 give warden death ticks at least 300 apart; the never-dodges pilot fails the rift

## Notes

2026-11-28 (alex+claude) — first pass landed on this branch.

- `Pilot.decide(sim, slot, patience)` returns a C2 record built only from the read-only sim
  views. It wraps the existing `Pilot.record` approach-and-attack with telegraph avoidance:
  when a telegraph's arc will land on the delver and `patience` lets it react, the pilot
  dodges perpendicular away from the monster. `Pilot.NEVER_DODGES` is the never-dodges
  variant T-010 needs. `Pilot.record` / `Pilot.row` are unchanged, so the golden run hash
  is untouched.
- `pilot_run.gd` is the headless harness. It plays the Baseline sheets with Pilot.decide and
  writes `<out>.nfl` plus the `<out>.sheets.json` sidecar resim expects; summary line gives
  outcome, ticks, clearTick, deaths and a state-hash prefix. Driven by `--sheets`, `--rift`,
  `--seed`, `--patience`, `--never-dodges`, `--out`, `--max-ticks`.
- New tests `pilot_decide` and `pilot_run_harness` cover: valid C2 records, flawless dodges
  a threatening arc while NEVER_DODGES never does, written .nfl + sidecar replay bit-for-bit
  under resim, and a different patience is a different run.

Not yet landed, needs upstream work:

- The caves (T-028), Hoarfang (T-009), class actives (T-024) and first-lesson orbs (T-026)
  are not yet in the simulation. So the pilot does not walk cave rooms, take orbs, stand by
  braziers, hide behind pillars, or use skills off cooldown — the task's definition of done
  (three pilots clear the caves and the Rimehollow; patience 0 / 6 / 12 give warden deaths
  300 ticks apart; the never-dodges pilot fails the rift) can only be satisfied once those
  tasks land. Decide was built as a shell that already carries the patience dial and the
  dodge/attack path, so the follow-up is to extend `decide` as each content piece arrives.
