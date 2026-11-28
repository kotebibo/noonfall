---
id: T-029
title: "Reference pilots for the caves and the rift (worked by Alex on loan)"
lane: sim
status: done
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

2026-11-28 (Konstantine+claude, on loan for Alex). Branch sim/T-029-pilots-alex-loan, merged with main at SIM_VERSION 20, PR for Andria's review.

- `Pilot.decide(sim, slot, patience, lead_ticks: int = 0)`: the look-ahead for online clients. The record is applied `lead_ticks` ticks after `sim.tick`, and every telegraph, mark and rotation clock is read that much later. The default 0 changes nothing offline (golden hash and vectors untouched). `pilot_run.gd --lead N` plays with that delay.
- Rimehollow: a new policy, the section at the end of pilot.gd. It predicts every hit from the views and the warden's rotation, scores each step, and strikes only when it can still leave. Holder, striker and archer hold a formation by the home fire, fires are relit on the same wall, Icefall is kept off the fires, the warden's Charge is kept off the pillars, and howls are sheltered. Alex's `_warden_evade`, `_sidestep` and `_sealed_route` are gone.
- Caves: after the lessons the party fights whatever is attacking one of them before retiring (seed 4 lost its Vanguard to a Slinger at the retreat).
- New test `pilot_rimehollow`. `pilot_acceptance.py` gains `--lead` and a table row.
- Acceptance (`pilot_acceptance.py`, every log replayed through resim):
  - Caves: 10 of 10 seeds, all three standing at the timer with goblin, goblin_slinger and razorhound each.
  - Rimehollow, patience 0: 10 of 10 seeds clear, no deaths; warden death ticks 9,631 to 12,243, the fight about 8,800 ticks on average, 144 to 2,735 ticks before the enrage.
  - Never-dodges: 10 of 10 seeds fail (wipe at ticks 818 to 4,262, mostly to the hall and den Yetis).
  - Patience 6 and 12: patience 6 clears 9 of 10 and patience 12 clears 7 of 10, but the three are 300 ticks apart on only 1 seed (seed 2: 10,463 / 11,276 / 11,742). A fight changes path chaotically with any timing change (about ±500 ticks), and a steady per-strike delay pushed most runs into the enrage. Solo Baselines (seed 1) do not clear yet: Vanguard and Striker reach the enrage at 990 and 249 HP, the Ranger dies.
- Definition of done: the caves part and the never-dodges part are met, and so is the Rimehollow clear at patience 0. The patience spacing (300 ticks apart on every seed) is not met, so the box stays unchecked; options are in the PR.
- 2026-11-28 03:36 UTC: PR for Andria: Rimehollow clears 10/10 at patience 0, caves 10/10, never-dodges fails 10/10; patience 6/12 spacing met on 1/10 seeds (box unchecked)
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #46). Met: caves 10/10 with all three first kills, Rimehollow cleared 10/10 at patience 0, never-dodges fails 10/10, every log replayed. Not met: patience 0, 6 and 12 300 ticks apart on every seed (1/10); cut into T-142 (sim).
