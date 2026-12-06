---
id: T-111
title: "The 20-tick Interact hold to absorb an orb (CR-010, Essence Rules)"
lane: sim
status: in-progress
owner: "andria+claude"
claimed: 2026-12-06 18:17 UTC
touches: [game/sim/sim.gd, game/sim/orb.gd]
depends: [T-053]
---

## Goal

Absorption becomes touch plus a 20-tick hold of INTERACT, cancelled by damage or by moving off the orb, with absorb_start and absorb_cancel events, once CR-010 amends C1.

## Definition of done

- [x] Tests for the hold, its two cancels and a blocked orb that shows no prompt; SIM_VERSION bumped; client told

## Notes
- 2026-11-29 (lead, re-split for parallel work): No longer waits for CR-010: P8 of the parallel work amendment makes its text the target now (touch plus a 20-tick INTERACT hold; absorb_start and absorb_cancel {slot, orb, why}). The client already draws the hold (over_layer.gd); joins at the lead's integration check (T-183).

2026-12-06 (andria+claude): on branch sim/T-111-absorb-hold, SIM_VERSION 56. Sim._step_absorb_hold runs in _step_orbs (after the monsters, so the tick's hits count): touch plus Interact held for Orb.HOLD_TICKS = 20 ticks in a row, the first counting; lowest slot first when two finish on the same tick. Delver.absorb_orb and absorb_ticks are in the state. Cancels: "damage" (a hit landing, hit_tick, or death), "moved" (off the orb's touch), and two the contract's P8 does not list: "released" (Interact let go) and "gone" (the orb lapsed, was taken by another, or became blocked); asked the lead to add them to P8 and close CR-010 (docs/CONTRACTS.md is the lead's). A blocked orb starts no hold, so no absorb_start and no prompt. An orb that can be held takes Interact before the torch. test absorb_hold (start, 19 vs 20 ticks, the four cancels, restart, the blocked orb, two delvers on one orb, the torch); the touch-absorb tests now hold. Vectors regenerated; sim 2,473 checks; server 618 pass, 0 fail. Client told: Pilot.decide must press Interact on an orb (pilot.gd line 225 stands on it with no buttons), and the "Touch to absorb" line.
