---
id: T-052
title: "Open rifts on the Bell: the quake, the mouth, the 90-tick channel, the collapse, warden rolls by stamp, and the Rimehollow inside a descent"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/rift.gd, game/sim/sim.gd, game/data/rifts.json]
depends: [T-048, T-049, T-009]
---

## Goal

Meets C7 (rifts kind open, weight, anchors), C9 (riftBells), C11 and C13. Rift Rules for open rifts: the Bell seed decides whether a floor's rift opens (floor 1: 60%), which one (weights of 10, the Sanguine Bastion 0) and when (quake tick = 10% of the floor's ticks + draw mod (20% of them + 1)); 90 ticks of shaking, then a two-tile mouth that stays until the floor closes, sensed from 160 + 2 x MSN px. The leader channels 90 ticks and every living member is taken; inside, the floor is not simulated but its clock runs, and Noonfall reaches in (no warden rolls). The enrage of an open rift is a collapse: fixed 10, 20, 30 ... every 30 ticks after min(seal tick, room budget) + 10,800. Warden loot rolls (essence below 33, relic below 33, riftkey below 66) arrive as a stamped event after the warden dies (C13) and are applied only if it is dead. The 3-Bell reopening rule reads riftBells from the sheet and reports the entry in C11. The Rimehollow plays inside a floor-1 descent; pools keep the sealed path unchanged.

## Definition of done

- [ ] A floor-1 descent on a seed that opens the Rimehollow enters, clears and returns through the mouth; Noonfall inside ends the run with no rolls
- [ ] The stamped roll is reproduced by the headless re-run; a forged stamp before the warden's death changes nothing

## Notes

Milestone M2. Design: Rift Rules, Rift Loot Rolls, Sealed Rifts, World Events. Relics and riftkeys become items in M3 (T-085); until then the rolls are listed in C11 items.
