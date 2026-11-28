---
id: T-111
title: "The 20-tick Interact hold to absorb an orb (CR-010, Essence Rules)"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/sim.gd, game/sim/orb.gd]
depends: [T-053]
---

## Goal

Absorption becomes touch plus a 20-tick hold of INTERACT, cancelled by damage or by moving off the orb, with absorb_start and absorb_cancel events, once CR-010 amends C1.

## Definition of done

- [ ] Tests for the hold, its two cancels and a blocked orb that shows no prompt; SIM_VERSION bumped; client told

## Notes
- 2026-11-29 (lead, re-split for parallel work): No longer waits for CR-010: P8 of the parallel work amendment makes its text the target now (touch plus a 20-tick INTERACT hold; absorb_start and absorb_cancel {slot, orb, why}). The client already draws the hold (over_layer.gd); joins at the lead's integration check (T-183).
