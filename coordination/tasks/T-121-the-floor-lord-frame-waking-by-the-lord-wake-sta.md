---
id: T-121
title: "The floor-lord frame: waking by the lord_wake stamp, rests, tolls (at most 40% a fight), Reeling, the 300-tick leash, the enrage pattern book, and trophies held for the verdict"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/, game/sim/warden.gd, game/data/lords.json]
depends: [T-112, T-049, T-059]
---

## Goal

Meets C7 M4 (lords.json), C13 M4 (lord_wake) and C1 M4. A lord is present in a party's copy only with its lord_wake stamp; resim refuses a waking its schedule does not allow, and a lord without one sleeps. Health = grade HP x 100 x the warden row, fixed at floor entry; the grade's plain hits; scripted targets that ignore threat and taunts and skip summons; fixed rotations with rests never under 30 ticks, thresholds checked between patterns, phases that add and never multiply; tolls as fixed damage of a stated share of maximum health, at most 40% a fight, and Reeling (no action, 150% damage taken); the leash (no living delver inside for 300 ticks: full health, its clock running); the enrage that changes the pattern book; no generator draws during the fight. Rewards: +15 XP on a first kill within 240 px (xp why `lord`), one floor-lord orb (essences.json numbers from 1,000), the regalia and the lordstone as finds, marked `seized` in C11 when the stamp's writ byte is 0. A carried lordstone opens the rift its sheet entry names at any rift anchor of its floor after a 30-tick still Interact, whatever the cooldowns say, and is spent (C12 M4's keyed openings, numbered from 1, with `keyed` in the result).

## Definition of done

- [ ] A test lord (data only) exercises tolls and their 40% cap, Reeling, the leash reset and the enrage book
- [ ] A writless kill reports seized trophies and a writ kill minted ones; SIM_VERSION bumped

## Notes

Milestone M4. Design: Floor Lords. Builds on warden.gd's pattern engine (T-009). Risk: lord health against the timers is unmeasured (Risks row 8); T-122 measures it with five reference pilots before the numbers freeze.
