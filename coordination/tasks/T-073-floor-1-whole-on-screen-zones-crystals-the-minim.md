---
id: T-073
title: "Floor 1 whole on screen: zones, crystals, the minimap, traps, hazards and curses"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 02:57 UTC
touches: [game/scenes/world/, game/scenes/hud/]
depends: [T-049, T-051, T-015]
---

## Goal

Draws the generated Floor 1 from the sim's room graph with the cave tile families (each zone its own look), crystal light, the Stele chamber and the outer edge; a minimap of rooms seen this Bell; edge arrows for allies off screen; trap tells, the detection reveal and disarm progress; the field-stack meters of T-051, curse stacks and Withered on the party frames.

## Definition of done

- [ ] A whole Floor 1 run is readable at 640 x 360 integer scale on a projector (the readability rules of Controls and Feel)
- [ ] Every trap and status has its icon and tell

## Notes

Milestone M2. Design: Telegraphs and Fairness, Controls and Feel. Art: tile families from tools/art.
- 2026-11-28 02:58 UTC: Zone atlases, crystals and the tell, the Stele, the shut portal, minimap (M) and ally arrows done; traps, tells, detection, disarm, field meters and curses wait on sim T-051
- 2026-11-28 03:28 UTC: Zones, crystals, Stele, portal, minimap, ally arrows, traps with tells, detection, disarm, curses and Withered on frames, trails, Mire, the hypothermia meter; heat, blight and gloom meters come with the floors that have them
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #44, #70); every trap and status has its icon and tell (world checks). The projector readability line moved to the playtest task T-143.
