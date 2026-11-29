---
id: T-117
title: "The Verdigris Shaft: lamps and oil, the cracked wall and the seam chest, and the Foreman's Stonecloak, Blackdamp and Firedamp"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-28 20:03 UTC
touches: [game/sim/, game/data/rifts.json, game/data/monsters.json, game/data/essences.json, game/data/devices.json]
depends: [T-113, T-080, T-085]
---

## Goal

Meets C7 M4. verdigris_shaft (rift 4): the dark field (96 px round a lit lamp, 32 without, light shared), the lamp rack and two oil kegs as devices (5,400 ticks of oil, a 30-tick refill, a 10-tick shutter in the lift hall), Burrow Gnomes blended outside lamp light (T-050's ambusher), the cracked wall (west, north or east by the seed; noticed from 24 + 2 x SIX px and then by the whole party; it breaks after 60 damage, blunt counting double), the drift and the seam chamber's chest on T-085 (a Mimic when a draw mod 4 is 0, else 600 shards by the shard row). The Foreman on warden.gd: Stonecloak (not drawn while his centre is outside every light, warnings at least 24 ticks with a glint), Pick Swing, Cave-in, Blackdamp clouds that put lamps out and cost 600 ticks of oil, Shift Change and Firedamp. His roll gives the warden Burrow Gnome (90 bp, rated 7, band I), the first warden form of a normal essence: essences.json `warden` holds its line, and a rainbow orb of an essence a delver already holds upgrades that slot in place (the one exception to No Duplicates; the `upgrade` event and C11's upgrade entry). The rift keeps its note's roster: the Goblin Hornblower and Sapper are not placed here (the sheet's two-family limit, settled in T-112).

## Definition of done

- [x] Oil, the shutter and Blackdamp's arithmetic tested; Firedamp consumes its cycle's clouds
- [ ] The side tunnel saves its ticks in a pilot run; SIM_VERSION bumped

## Notes

Milestone M4. Design: Rift - The Verdigris Shaft, Boss - The Foreman, Burrow Gnome Essence (warden form), Light and Hunger. Builds on T-080's light sets and the dark telegraph rule.

2026-11-28 (andria+claude): part 1 of 2 on main (SIM_VERSION 48): the verdigris_shaft sheet on its main path (adit, sorting floor, pump room, lift hall with its solid cage; 610 solo; gnomes that blend outside lamp light), fields.json dark (96 px round a lit lamp, 32 without; Firedamp lights the hall 60 ticks), the lamp rack (a lamp for each delver as the party comes in: 5,400 ticks), two oil kegs (30-tick refill), the arena shutter (10 ticks, no light and no oil), and the Foreman (monsters 32, radius 22, the fey row without Glimmer) on warden.gd with Pick Swing, Cave-in, Blackdamp (a mark that follows to 12 ticks, 16 poison, a 300-tick cloud: the lamp out and 600 ticks of oil, relit 30 ticks outside), Shift Change (once, in phase 2), Firedamp (every cloud and 16 px round it, consumed), Stonecloak (not a skill target outside every light). Next: the cracked wall, the side tunnel and the seam chest, the warden Burrow Gnome and the upgrade rule. The side tunnel's pilot run is the open pilot question.

2026-11-29 (andria+claude): part 2 of 2 (SIM_VERSION 49): the map widened to 50 tiles (main path 9 east) for the side tunnel; three cracked walls in rifts.json map `cracks` (west, north, east; a layout draw mod 3), each with its tunnel, seam chamber and drift to the lift hall's back door (the north tunnel is 17 tiles, since the hall above leaves no more); devices.json `cracked_wall` (noticed from 24 + 2 x SIX px by any delver, then the party: `device` state `shut`; 60 damage from melee strikes, the weapon hit with the stat step, no crit, blunt x2: `device` state `broken`, the door opens); the seal shuts `["pump_hall", "back_door"]`; the seam chest (rift `cache`: a Mimic when a second layout draw mod 4 is 0, holding nothing more, else 600 x the shard row in one grade-9 shard; Chest.cache). The warden Burrow Gnome: essences.json `warden` {line SIX 12, FLX 6, AGI 1, LCK 1, STR -3, END 2 = 90 bp, rated 7}, its rainbow orb from the Foreman, and the upgrade in place (no free slot, No Duplicates waived, `upgrade` event, C11 entry naming the filled slot in rainbow). Open: the pilot run of the side tunnel waits on the pilot question; margin.gd does not yet offer warden forms in band corners.
- 2026-11-29 (lead, re-split for parallel work): The side tunnel's pilot run (the second box's first half) moved to client T-181.
