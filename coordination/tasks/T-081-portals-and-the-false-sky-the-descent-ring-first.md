---
id: T-081
title: "Portals and the False Sky: the descent ring, first-portal XP, and Floor 2's crossroads, regions and glades"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/floorgen.gd, game/sim/sim.gd, game/data/floors.json]
depends: [T-049, T-080]
---

## Goal

Meets C7, C11 (portals) and C12. Portals go down only: the portal opens when every living member stands in its 48 px ring for 90 ticks; the whole party descends, the sim swaps floor content (one floor at a time), counts party scaling again and takes the next close tick (28,800); the first opening of each floor pays +2 XP to members within 240 px. Floor 2 - The False Sky from Seeded Generation: cells of 44 x 28, the crossroads and four regions of 5 glades (Kennel Wilds, Barrowfields, Shale Waste, Sump), dark (96 px with a torch), bog tiles of −30% speed in the Sump, the star-pool tell for the portal, packs of 6 to 10 points, arrival in the outer glade of a seeded region.

## Definition of done

- [ ] A party descends from Floor 1 to Floor 2 inside one run and earns the first-portal XP once per character; the flood-fill guard passes on 1,000 seeds
- [ ] The re-run of a two-floor log matches; SIM_VERSION bumped

## Notes

Milestone M3. Design: Floor 2 - The False Sky, Noonfall and Extraction, Seeded Generation.
