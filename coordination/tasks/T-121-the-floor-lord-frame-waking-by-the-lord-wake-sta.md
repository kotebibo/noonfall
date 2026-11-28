---
id: T-121
title: "The floor-lord frame: waking by the lord_wake stamp, rests, tolls (at most 40% a fight), Reeling, the 300-tick leash, the enrage pattern book, and trophies held for the verdict"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-28 18:35 UTC
touches: [game/sim/, game/sim/warden.gd, game/data/lords.json]
depends: [T-112, T-049, T-059]
---

## Goal

Meets C7 M4 (lords.json), C13 M4 (lord_wake) and C1 M4. A lord is present in a party's copy only with its lord_wake stamp; resim refuses a waking its schedule does not allow, and a lord without one sleeps. Health = grade HP x 100 x the warden row, fixed at floor entry; the grade's plain hits; scripted targets that ignore threat and taunts and skip summons; fixed rotations with rests never under 30 ticks, thresholds checked between patterns, phases that add and never multiply; tolls as fixed damage of a stated share of maximum health, at most 40% a fight, and Reeling (no action, 150% damage taken); the leash (no living delver inside for 300 ticks: full health, its clock running); the enrage that changes the pattern book; no generator draws during the fight. Rewards: +15 XP on a first kill within 240 px (xp why `lord`), one floor-lord orb (essences.json numbers from 1,000), the regalia and the lordstone as finds, marked `seized` in C11 when the stamp's writ byte is 0. A carried lordstone opens the rift its sheet entry names at any rift anchor of its floor after a 30-tick still Interact, whatever the cooldowns say, and is spent (C12 M4's keyed openings, numbered from 1, with `keyed` in the result).

## Definition of done

- [x] A test lord (data only) exercises tolls and their 40% cap, Reeling, the leash reset and the enrage book
- [x] A writless kill reports seized trophies and a writ kill minted ones; SIM_VERSION bumped

## Notes

Milestone M4. Design: Floor Lords. Builds on warden.gd's pattern engine (T-009). Risk: lord health against the timers is unmeasured (Risks row 8); T-122 measures it with five reference pilots before the numbers freeze.

2026-11-28 (andria+claude): part 1 on main (SIM_VERSION 36): lords.json (morrowgrim 1, old_hollowmaw 2: schedule, writ, enrage, leash, tolls cap, essence, regalia, lordstone), lord_wake applied on the first tick (a lord of a floor below rises on arrival) and resim refusing one off the schedule, lord.gd (rotations with rests >= 30, thresholds between patterns, the enrage book from the first hit, nearest/farthest/marked targets locked at the telegraph, light/heavy/ruin, struck_in_windup answers, tolls capped at 40%, Reeling at 150% taken, the 300-tick leash), +15 on a first kill, the floor-lord orb when its essence exists, regalia and lordstone as finds with seized, the result's lords, the lords view and the events. Left: the lordstone's keyed opening (30-tick still Interact at a rift anchor of its floor, spent, keyed in rifts[]) and the second box's writ-kill minting is covered here; T-122 brings the two lords' fights.

2026-11-28 (andria+claude): part 2 on main (SIM_VERSION 37): the lordstone's keyed opening (a carried lordstone cut to a rift of this floor, Interact held still 30 ticks within 24 px of any rift anchor; the mouth opens there at once, the channel ignores riftBells and the cooldown, the stone is spent and reported at holder -1; keyed openings count from 1 and key the claim, the rift copy's seed and the warden draws; rifts[] gain keyed; the result's opening stays the copy's own draw). Choice to confirm: a keyed opening replaces the copy's live opening, so a scheduled rift whose mouth has not yet opened is lost for that copy.
