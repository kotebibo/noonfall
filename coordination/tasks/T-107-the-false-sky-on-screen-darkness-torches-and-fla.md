---
id: T-107
title: "The False Sky on screen: darkness, torches and flares, glints, hunger, and Floor 2's glades"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 04:44 UTC
touches: [game/scenes/world/, game/scenes/hud/]
depends: [T-080, T-081, T-082]
---

## Goal

The dark mask from the sim's light sets (torch 96 px, unlit 32 px, flares, braziers, crystals), glints and directional sound for attacks from the dark, the hunger bar with Hungry and Starving, the portal ring, Floor 2's region tiles (Kennel Wilds, Barrowfields, Shale Waste, Sump), the star pools and the bog.

## Definition of done

- [ ] A Floor 2 run is readable in the dark on a projector; the mask never hides a danger the sim shows the player

## Notes

Milestone M3. Design: Light and Hunger, Telegraphs and Fairness, the never-skinnable list in Cosmetics. Art: Floor 2 tile families.

## Client status (2026-11-28, Konstantine+claude)

Built on the sim now on main (T-080 light and hunger, T-081 portals and Floor 2, T-082 part one), ready for review: `scenes/world/dark_layer.gd` with `assets/shaders/dark_mask.gdshader` (on every Bell floor outside a rift, Ink wherever `Sim.is_lit` is false: lit rooms and every light of `Sim.lights()` stay clear to their full radius, the delvers' lights following their drawn positions); above the mask every telegraph, each `glint` at its attacker for at least its warning with an arrow at the screen's edge when it is off screen and its sound placed at the attacker, torch flames, flares in flight and landed, the False Sky's star pools with the brightest star toward the portal, and the portal ring. Floor 2 draws each zone in its region's atlas (`floors.json` zones' `region`: the Kennel Wilds, the Barrowfields, the Shale Waste, the Sump) round a crossroads in the star cairns, the Sump's bogs, and the haul's noonshards on the ground. The HUD gains the hunger bar (fed, hungry, starving), the two item buttons with their counts and use bar, and the ring and descent banners; a `descend` rebuilds the world for the new floor. `cues.json` has rows for every M3 event, and the web packs carry Floor 2's monsters in the first load. The offline Bell config carries `next_seeds` (T-081) and starts on Floor 2 (`--screen run --bell 7200 --floor 2`).

Floor 2's roster (T-082 parts one and two): the Shale Wyrm's surface and dive, with its ripple where a delver would spot a trap (24 + 2 x SIX px) while it is burrowed, and the Orc Shaman's Warding Chant drawn while it is active; the ring fills with `Sim.ring_ticks`.

Waits on: sim T-083 for Floor 2's essences, and T-085 to T-087 for chests, ground items, remains and phials (their events and the `ground` and `remains` views are handled and drawn the moment the sim emits and keeps them).
- 2026-11-28 05:13 UTC: Dark mask, glints, torches, flares, hunger, item buttons, portal ring and descent, Floor 2 regions, star pools, bogs, wyrm and ward on the sim now on main; waits on sim T-083 and T-085 to T-087
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #53). The projector readability line moved to the playtest task T-143.
