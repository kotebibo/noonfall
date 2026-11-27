---
id: T-029
title: "Reference pilots for the caves and the rift (worked by Alex on loan)"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/pilot.gd, game/sim/pilot_run.gd, game/sim/tests/]
depends: [T-009, T-028]
---

## Goal

Meets C1 and C2. Pilot.decide(sim, slot, patience) returns one C2 record from the read-only views only: leave any telegraph that will hit, stand by a brazier when cold is high, hide behind a pillar for Winter Howl, otherwise approach, attack and use skills off cooldown; in the caves, walk the rooms and take each first-lesson orb. pilot_run.gd plays Baseline sheets headless and writes a .nfl. Flawless (patience 0) and never-dodges variants serve T-010. LOAN: worked by Alex on a sim/ branch (Plan - Alex R9, hours 30 to 31), reviewed by Andria at hour 35; the folder stays the sim lane's.

## Definition of done

- [ ] On 10 seeds three pilots clear the Lantern Caves (all three first kills each) and the Rimehollow; patience 0, 6 and 12 give warden death ticks at least 300 apart; the never-dodges pilot fails the rift

## Notes

