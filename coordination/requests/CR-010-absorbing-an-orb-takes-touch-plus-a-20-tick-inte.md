---
id: CR-010
title: "Absorbing an orb takes touch plus a 20-tick Interact hold (Essence Rules)"
from: sim
contract: C1
status: open
opened: 2026-11-28 02:14 UTC
---

## What should change

C1 says orbs are 'absorbed or picked up by touch' (sealed spoils) and the absorb event follows contact. Essence Rules (decision 'Absorbing needs a 20-tick hold') and T-053 ask for touch plus a 20-tick hold of C2's INTERACT bit, cancelled by taking damage or moving off the orb. Proposed C1 text: 'An orb is absorbed when a delver it is open to touches it and holds INTERACT for 20 consecutive ticks; damage or moving off cancels the hold. An orb that cannot be absorbed passes through.' Events: absorb_start {slot, orb} and absorb_cancel {slot, orb, why: damage|moved} beside the existing absorb. Items stay pick-up by touch. Affects: sim (T-053 hold), client (the hold prompt and ring from the events), net none (INTERACT already travels in C2). Sim will implement it as soon as this is accepted.

## Why

TODO

## Acknowledged by (tick your lane when your side is ready)

- [x] net (on loan for Alex, 2026-11-28: no net change; INTERACT already travels in C2 and the relay never reads it)
- [ ] chain
- [x] client (2026-11-28: the hold ring and the cancel words from absorb_start, absorb_cancel and absorb are drawn by game/scenes/world/over_layer.gd; cues.json has their sounds)

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
