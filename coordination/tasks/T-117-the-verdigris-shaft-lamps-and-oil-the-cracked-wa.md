---
id: T-117
title: "The Verdigris Shaft: lamps and oil, the cracked wall and the seam chest, and the Foreman's Stonecloak, Blackdamp and Firedamp"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/, game/data/rifts.json, game/data/monsters.json, game/data/essences.json, game/data/devices.json]
depends: [T-113, T-080, T-085]
---

## Goal

Meets C7 M4. verdigris_shaft (rift 4): the dark field (96 px round a lit lamp, 32 without, light shared), the lamp rack and two oil kegs as devices (5,400 ticks of oil, a 30-tick refill, a 10-tick shutter in the lift hall), Burrow Gnomes blended outside lamp light (T-050's ambusher), the cracked wall (west, north or east by the seed; noticed from 24 + 2 x SIX px and then by the whole party; it breaks after 60 damage, blunt counting double), the drift and the seam chamber's chest on T-085 (a Mimic when a draw mod 4 is 0, else 600 shards by the shard row). The Foreman on warden.gd: Stonecloak (not drawn while his centre is outside every light, warnings at least 24 ticks with a glint), Pick Swing, Cave-in, Blackdamp clouds that put lamps out and cost 600 ticks of oil, Shift Change and Firedamp. His roll gives the warden Burrow Gnome (90 bp, rated 7, band I), the first warden form of a normal essence: essences.json `warden` holds its line, and a rainbow orb of an essence a delver already holds upgrades that slot in place (the one exception to No Duplicates; the `upgrade` event and C11's upgrade entry). The rift keeps its note's roster: the Goblin Hornblower and Sapper are not placed here (the sheet's two-family limit, settled in T-112).

## Definition of done

- [ ] Oil, the shutter and Blackdamp's arithmetic tested; Firedamp consumes its cycle's clouds
- [ ] The side tunnel saves its ticks in a pilot run; SIM_VERSION bumped

## Notes

Milestone M4. Design: Rift - The Verdigris Shaft, Boss - The Foreman, Burrow Gnome Essence (warden form), Light and Hunger. Builds on T-080's light sets and the dark telegraph rule.
