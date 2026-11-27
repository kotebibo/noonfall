---
id: T-008
title: "The Rimehollow: rooms, braziers, hypothermia, the Yeti and the spoils window"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 21:14 UTC
touches: [game/sim/, game/data/rifts.json]
depends: [T-028, T-026]
---

## Goal

Meets C1 (SPOILS_TICKS, clearTick) and C7 (rift 1, kind sealed). Rift 1 with its rooms, doors, braziers and hypothermia stacks on the room system of T-028 (design: Rift - The Rimehollow), the Yeti's 5% essence per kill inside the rift, and the spoils rule of canon section 11: orbs (to the killing-blow delver) and items are held until the warden falls, then appear for a 900-tick window in which no monster acts; the party is ranked on clearTick; the run ends when the window closes; a wipe or an enrage has no window. Plan - Andria S7, hours 23 to 24.

## Definition of done

- [x] A pilot party walks from the entry to the arena; hypothermia numbers match the note; a held Yeti orb appears only after the warden's death and only for its killer; is_over() turns true at clearTick + 900

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: The Rimehollow: rooms, braziers and the hypothermia field. Adds the spoils window (canon section 11, Spoils) and reuses the caves' room system.
- 2026-11-27 21:19 UTC: Done on sim/T-008-rimehollow (stacked on T-028; 946 checks; SIM_VERSION 9). Hoarfang is a stub (behaviour none) until T-009.
