---
id: T-029
title: "Reference pilots for the caves and the rift (worked by Alex on loan)"
lane: sim
status: in-progress
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 00:43 UTC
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

- The caves (T-028), Hoarfang (T-009) and brazier/Winter Howl rooms are not in the
  simulation. Until those land the pilot cannot walk cave rooms, stand by braziers, or hide
  behind pillars, so the definition of done (three pilots clear the caves and the Rimehollow;
  patience 0 / 6 / 12 give warden deaths 300 ticks apart; the never-dodges pilot fails the
  rift) cannot be claimed yet. Decide is written so each new interaction drops into one of
  its branches without disturbing the record/row path.

2026-11-28 (alex+claude) — second pass on this branch.

- Merged `origin/sim/T-026-orbs` in: SIM_VERSION 5, Orb, Sim.orbs_for(slot) view.
- Pilot.decide now reads the new views and uses what the sim actually exposes:
  - Visible first-lesson orb nearer than the nearest monster → walk to it (plain move,
    no buttons). Owner-only orbs are filtered through `sim.orbs_for(d.slot)`.
  - Class R active on the right trigger:
    - Vanguard Shield Bash when a target sits in its 24 px / 32-unit cone.
    - Ranger Pinning Shot when the target is already chasing (stakes a kiter).
    - Striker Sidestep as a fallback dodge when stamina for a roll is exhausted but a
      telegraph still threatens.
  - The active press is gated by `_can_use_active` (cooldown 0, cost paid, not winded),
    mirroring `Sim._use_active` so the press is never lost.
- Pilot.record / Pilot.row are unchanged, so the golden hash, the shared vectors and every
  existing `Pilot.row` test continue to pass tick-for-tick. A new regression check inside
  `pilot_decide` drives a 300-tick solo-Striker training run and asserts
  `Pilot.decide(..., NEVER_DODGES) == Pilot.row` byte-for-byte; the Striker's active fires
  only on a telegraph threat and training_dummy drops no orb, so divergence here would mean
  decide leaked a new input into the record() path.
- New sub-checks in `pilot_decide`: Vanguard presses R and burns its cooldown when a target
  sits in the Shield Bash cone; a public orb planted north of the Vanguard pulls it off the
  monster line (aim = 192, no buttons).
- `pilot_run.gd` picks up the new mechanics for free (it calls `Pilot.decide`); its
  `pilot_run_harness` test (determinism, replay, patience variants) still passes.
- Full test suite: `tools/test-sim.cmd` → ALL SIM TESTS PASSED (919 checks).
- 2026-11-27 21:10 UTC: Pilots now handle slice monster telegraphs and projectiles, class abilities and lesson orbs. Ten-seed progression checks await Lantern Caves (T-028) and Hoarfang (T-009).
- 2026-11-27 21:51 UTC: SIM_VERSION 10 includes both Lantern Caves and Hoarfang. Fresh parties earned all three first kills and survived on eight of ten seeds, with independent replay checks. Hoarfang still needs a verified kill and the three patience margins. Seed 1: flawless party reached enrage alive at tick 12219; never-dodges wiped at 1273.
- 2026-11-27 22:07 UTC: Lantern Caves now passes all ten fixed seeds (1-10). All three fresh characters survived to tick 18000 and earned goblin, goblin_slinger and razorhound on every seed; every log replay matched. The archer regroups with the vanguard near a pack. Rimehollow seed 1 still has no warden kill for patience 0/6/12; never-dodges wipes.
