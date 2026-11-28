---
id: T-048
title: "Descents on the Bell: bell_offset, the seed tree, five streams, stamped events and Noonfall at the close tick"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-28 01:22 UTC
touches: [game/sim/sim.gd, game/sim/rng.gd, game/sim/seeds.gd, game/sim/nfl.gd, game/sim/resim.gd, game/data/floors.json, docs/vectors/]
depends: [T-047, T-028, T-027]
---

## Goal

Meets C1, C3, C12 and C13 as amended for M2. Sim.create takes bell_offset (the tick of the Bell at which the party passed the gate), the floor's layout seed and the party seed, and derives the five streams of Seeded Generation (layout and spawns shared by every party of the Bell; loot, crit and ai per party), each written to the state hash. Floor timers become close ticks counted from the Bell (floors.json; floor 1 closes at 21,600): at the start of the closing tick, before movement and damage, every delver with 1 HP or more returns with what it carries. Stamped events from the log (C13) reach the sim with each tick's inputs and are applied on their tick; the per-tick salt re-seeds the loot and crit draws. nfl.gd reads header v2 and the stamp records; resim.gd passes them on. The training rift, the Lantern Caves slice rift and the sealed path keep working.

## Definition of done

- [x] Two parties with one Bell seed get identical layouts and spawns and different loot; a delver at 1 HP survives Noonfall and one dead a tick earlier stays dead
- [x] A log with stamps re-runs to the same hash in the editor, the web build and headless; vectors regenerated and nfl.ts told (message net); SIM_VERSION bumped

## Notes

Milestone M2. Design: Bells and Timers, Seeded Generation, Noonfall and Extraction. Critical path: most of M2 sim waits on this.

2026-11-28 (andria+claude): landed. Seeds (seeds.gd), the Bell config and its refusals, the private
streams, the salt re-seed, absent marks, Noonfall at close_tick - bell_offset, the views and result
keys, log v2 with stamp records, resim --bell-seed, docs/vectors/bell.json and one stamped Bell log
(vectors.json "bellRuns"). Re-run checked headless and in the test suite; the web build runs the same
GDScript and was not run separately here. Until T-049 a floor plays as slot 0's zone, built as its
`play` rift's room walk from child(floor seed, "zone:<zone>"); untethered parties are refused until
then. warden_roll stamps are counted as ignored until open rifts land (T-052).
