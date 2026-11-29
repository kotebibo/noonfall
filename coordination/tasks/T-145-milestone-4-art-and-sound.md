---
id: T-145
title: "Milestone 4 art and sound"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 21:42 UTC
touches: [tools/art/, tools/audio/, game/assets/, game/scenes/world/]
depends: []
---

## Goal

Milestone 4 never waits on assets: a gap list of every M4 thing a player sees or hears checked against the manifest, the fx maps, the icons and cues.json; every missing sheet, effect, icon and sound made with the existing pipeline at the bosses' and essence effects' bar; effects and cue rows for every M4 sim event on main (and rows ahead of the sim for the rest of C1 M4); the boss and knight art under the sim's ids.

## Definition of done

- [ ] Contact sheets beside a delver for every new sheet; world checks and test-sim pass; an --autostart smoke run clears

## Notes
- 2026-11-28 22:17 UTC: Merged with the PR below: sim-id boss and knight art, 60 M4 sounds and every cue row, map_m4.json (64 strips, 58 keys), devices and set pieces with devices.json, 79 icons and the race halls, the Orc Overlord and four pact beasts; world checks 7,516 and sim 2,341 passed, smoke cleared.
