---
id: T-122
title: "Morrowgrim (the Shroud of Doubt, Dread Howl and fear) and Old Hollowmaw (the pull, the pit as a ruin, the anchors, Shelf Break), with their essences and regalia"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/, game/data/lords.json, game/data/monsters.json, game/data/essences.json, game/data/statuses.json]
depends: [T-121]
---

## Goal

Meets C7 M4. Morrowgrim (every 12th Bell by lords.json): from tick 5,400 a check every 300 ticks for five living members within 240 px, the 150-tick dimming and the scatter that refuses it; the five lanterns; Rake, Lope, Dread Howl (Fear in statuses.json: no attacks or skills, no moving towards the source), the Shroud of Doubt (allies unseen, friendly fire at 200% capped at 68, a wedge per delver; a clean Shroud pays the 5% toll and 90 ticks of Reeling) and its Doubts; Dread; the 400 px leash. Old Hollowmaw (every 50th Bell) on a shelf beyond one zone's outer edge drawn from child(floor seed, 'lord:old_hollowmaw'), in the dark: the maw as a ruin, the pull as knockback cut by WGT, six anchors that shatter after their second sheltering Inhale, Tongue Lash, Rim Snap, Disgorge, Inhale (a walked Inhale pays the 4% toll) and Shelf Break. Their floor-lord essences, the Dread Essence (number 1,000) and the Abyss Essence (1,001) written in T-112, and the regalia Grimlight and Hollow Tooth.

## Definition of done

- [ ] Each fight's rotations and arithmetic tested with the notes' worked figures
- [ ] SIM_VERSION bumped (the five reference pilots' clear times against the 12,600-tick enrage moved to client T-181)

## Notes

Milestone M4. Design: Boss - Morrowgrim, Boss - Old Hollowmaw, Floor Lords, Dread Essence, Abyss Essence, Status Effects (Fear). Risks row 8: a five-player Morrowgrim needs about 34 damage per delver per second.
- 2026-11-29 (lead, re-split for parallel work): The five-pilot measure moved to client T-181 (pilot work is the client lane's); joins with it at T-185. Ids fixed by P11: morrowgrim (rake, lope, dread_howl, shroud_of_doubt, doubts, rise), old_hollowmaw (tongue_lash, rim_snap, disgorge, inhale, shelf_break), essence actives dread_howl and inhale.
