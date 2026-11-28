---
id: T-076
title: "Open rifts in a Bell on screen: the quake, the mouth, the channel, the collapse and the warden's rolls"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 03:25 UTC
touches: [game/scenes/world/, game/scenes/hud/]
depends: [T-052, T-016]
---

## Goal

The quake shakes the screen (with a toggle) for 90 ticks, the mouth shows at the edge of sight within its sensing radius, the 90-tick channel has its ring, the collapse counts down and its fixed damage reads clearly; the warden's three rolls are revealed after the stamped event (orb, relic and riftkey as icons until items exist in M3).

## Definition of done

- [ ] A Bell descent into the Rimehollow and out reads cleanly; nobody can miss the collapse

## Notes

Milestone M2. Design: Rift Rules, World Events.
- 2026-11-28 03:28 UTC: Quake (shake toggle), mouth and its arrow, channel ring, collapse countdown and pulses, refused channel, warden rolls, the Rimehollow inside a descent redrawn
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #44). The 'reads cleanly, nobody misses the collapse' playtest line moved to T-143.
