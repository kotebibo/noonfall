---
id: T-119
title: "Grusk the Unthawed: Rimeblood, Smother and Deep Cold; the Rimefox and its essence; the Troll orb"
lane: sim
status: in-progress
owner: "Andria+Claude"
claimed: 2026-11-28 19:27 UTC
touches: [game/sim/, game/data/rifts.json, game/data/monsters.json, game/data/essences.json]
depends: [T-113, T-052]
---

## Goal

Meets C7 M4. Grusk as the Rimehollow's variant (a draw mod 100 below 10 when it opens, never in a sealed rift; no rim, the troll in the ice seen from the door 90 ticks before the seal): Rimeblood (1% of his maximum every 60 ticks unless Thawing, within 64 px of a burning brazier or with fire taken in the last 150 ticks, never above his phase's top), Club Sweep, Rime Breath, Smother on the nearest burning brazier, Floe Toss and Deep Cold; no pillar breaks and no Yetis. His essence roll gives a normal Troll essence (grade 5, red or green by the seed, band II). The Rimefox in the tunnel and the den by the rift note's table, with its essence at 5% inside.

## Definition of done

- [ ] Rimeblood and Thawing tested; Smother leaves its brazier spent; the Rimefox spawns follow the table
- [x] SIM_VERSION bumped

## Notes

Milestone M4. Design: Boss - Grusk the Unthawed, Rift - The Rimehollow, Rimefox Essence, Troll Essence.

2026-11-28 (andria+claude): on main (SIM_VERSION 43): Grusk (monsters 28, warden.gd: wakes at the seal; Club Sweep, Rime Breath shadowed by pillars with Chill, Smother on the nearest burning brazier within 96 px leaving it spent 900 with its 40-72 px splash, Floe Toss farthest then by threat, Deep Cold +450 stacks away from heat; trait rimeblood: 1% each 60 ticks unless Thawing, capped at the phase top; cold 50, fire 150), the variant draw for every sheet (child(copy seed, "variant:<rift>:<opening>") below 10, Bell copies only, the mouth event carrying the tell), the Rimefox (monsters 27) and Rimefox Essence (17: Hoarfrost Bite, Frost Fangs, Snowveil), Troll Essence (18: Trollblood, Frenzy, Knit Flesh). Not yet: the Rimefox spawns in the Rimehollow. The rift note's table (tunnel 2, den 1, beside 3 Yetis) makes 960 solo health against the sheet's 825, and it moves the slice's tested balance (the reference pilot takes a heavy on the way); asked the lead.
- 2026-11-29 (lead, re-split for parallel work): boss_state thawing and cold for Grusk (C1 M4, P10; the client's message of 2026-11-28 22:17). Joins with client T-135 at T-185.

2026-11-29 (andria+claude): boss_state for Grusk (C1 M4, P10; SIM_VERSION 52): thawing when Rimeblood stops (ticks: the fire's left, 0 while a brazier keeps it), cold when it starts again, told once each change (Monster.w_thaw in the state). The Rimefox spawns stay out: the note's table (tunnel 2, den 1) puts the Rimehollow at 960 solo room health against its sheet's 825 (25% of 3,300), and it changes the slice rift's difficulty, which waits on the owner's playtest; asked the lead again on 2026-11-29.
