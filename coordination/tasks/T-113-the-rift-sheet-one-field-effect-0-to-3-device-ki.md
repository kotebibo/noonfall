---
id: T-113
title: "The rift sheet: one field effect, 0 to 3 device kinds and one special rule per rift, as data every later rift reuses"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-28 18:53 UTC
touches: [game/sim/rooms.gd, game/sim/brazier.gd, game/data/rifts.json, game/data/devices.json]
depends: [T-112, T-052]
---

## Goal

Meets C7 M4 (the rift sheet). Generalise the Rimehollow's entry of rifts.json into the sheet every rift fills: `fields` (exactly one, fields.json), `devices` (0 to 3 kinds from the new devices.json library; the brazier moves there first), `rule` (exactly one special rule id from the sim's rule library, with its integers), `warden` and an optional `variant` (`kind`, `chance`, `tell`, `band`), `tell`, `rites`, `marks`, `offering`, `lesson`, and the timing and loot keys it already has. Add the Floor-1 rifts with their C7 M4 numbers (3 sanguine_bastion, 4 verdigris_shaft, 5 iron_barrow, 6 sanguine_bastion_veyran, the Duke's sealed form) as sheets the later tasks fill. A sheet check refuses a rift that breaks the sheet's limits (3 to 5 rooms; 2 or 3 monster types from at most 2 families, their solo health at most 25% of the warden's; one field; at most 3 device kinds; one rule).

## Definition of done

- [x] The Rimehollow plays bit for bit from the general sheet (golden hash unchanged, or SIM_VERSION bumped with the vectors regenerated)
- [x] A sheet that breaks each limit is refused in a test

## Notes

Milestone M4. Design: Rift Rules (the rift sheet), Rift - The Rimehollow. Builds on T-008's map, T-052's open rifts and T-051's fields.json frame. Every later rift (M5 to M8) is a sheet on this.

2026-11-28 (andria+claude): on main. devices.json (the brazier moved there; a sheet may override its integers), the Rimehollow as a full sheet (offering 1, devices {brazier}, rule arena_seal, monsters [yeti], warden moved out of the map, tell frost, rites, marks, lesson), game/sim/rift_sheet.gd (the library of rules, every limit named by check(); a draft has no map, never opens at weight 0 and refuses a run), drafts 3 sanguine_bastion, 4 verdigris_shaft, 5 iron_barrow, 6 sanguine_bastion_veyran (weight 0 until their tasks fill them; the contract wants 10 for 4 and 5). The Rimehollow replays bit for bit: golden hash and every vector unchanged, no SIM_VERSION bump. Its one breach, a single monster type (the Rimefoxes were cut from the slice), waits for the lead; Grusk the variant waits for its task.
