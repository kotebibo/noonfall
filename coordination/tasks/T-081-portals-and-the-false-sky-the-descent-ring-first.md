---
id: T-081
title: "Portals and the False Sky: the descent ring, first-portal XP, and Floor 2's crossroads, regions and glades"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-28 03:34 UTC
touches: [game/sim/floorgen.gd, game/sim/sim.gd, game/data/floors.json]
depends: [T-049, T-080]
---

## Goal

Meets C7, C11 (portals) and C12. Portals go down only: the portal opens when every living member stands in its 48 px ring for 90 ticks; the whole party descends, the sim swaps floor content (one floor at a time), counts party scaling again and takes the next close tick (28,800); the first opening of each floor pays +2 XP to members within 240 px. Floor 2 - The False Sky from Seeded Generation: cells of 44 x 28, the crossroads and four regions of 5 glades (Kennel Wilds, Barrowfields, Shale Waste, Sump), dark (96 px with a torch), bog tiles of −30% speed in the Sump, the star-pool tell for the portal, packs of 6 to 10 points, arrival in the outer glade of a seeded region.

## Definition of done

- [x] A party descends from Floor 1 to Floor 2 inside one run and earns the first-portal XP once per character; the flood-fill guard passes on 1,000 seeds
- [x] The re-run of a two-floor log matches; SIM_VERSION bumped

## Notes

Milestone M3. Design: Floor 2 - The False Sky, Noonfall and Extraction, Seeded Generation.

2026-11-28 (andria+claude): landed. Config next_seeds (C12 M3, the seventh Bell key; resim.gd derives
them), the 48 px ring held 90 ticks by every living member, the descent (the floor above is gone,
the new one built from its seed with the party's streams from child(party seed, floor:n), party
scaling counted again, close tick 28,800), first-portal XP +2 once per character (sheet portals and
this run), C11 portals. Floorgen is now one parameterised rose: Floor 2 has regions of 5 glades on 3 x 2
cells of 44 x 28 (28 to 40 by 16 to 24 tiles), a single crossroads, 5-tile passes, no outer edge, all
unlit. Choices: the arrival is the outer glade of a region other than the portal's, drawn from
child(floor seed, start:<party>); the portal stands in the outer glade of the region drawn from
zone:edge; each glade's star pool faces the portal in one of 8 directions (layout rooms[].star); a
bog covers half of each Sump glade, from child(zone seed, room:<i>); the crossroads holds no pack.
Floor 2's two rift quakes and its roster wait for T-082 (rift_chance 0 until a C12 rule for two
openings exists); Floor 2's portal stays shut (no Floor 3 yet).
