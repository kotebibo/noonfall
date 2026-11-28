---
id: T-072
title: "The Bell on screen: the next Bell, the gate, the floor clock with amber, red and the toll"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 02:41 UTC
touches: [game/scenes/hud/, game/scenes/lobby/, game/scenes/main/]
depends: [T-057, T-017]
---

## Goal

From Bells and Timers. The lobby shows the next Bell and the gate's countdown (GET /api/bells/next). In the Hollow the HUD clock shows the time left on the current floor from the sim's close tick and bell offset, amber at 3,600 ticks left, red at 1,800, a toll each second for the last 300, and the next floor's close underneath. Noonfall's moment plays from Sim.events.

## Definition of done

- [ ] A Bell descent shows the minutes counted from the Bell, not from arrival; the toll keeps time with the sim's ticks

## Notes

Milestone M2. Audio: the toll and the Noonfall cue from the full audio set.
- 2026-11-28 02:58 UTC: Floor clock, toll, Noonfall, lobby Bell panel done. The room's own Bell waits on net keeping the lobby message's bell and gate (messaged; T-062); GET /api/bells/next is read when T-057 lands, the C12 schedule by the local clock until then
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #44); world checks hold the Bell clock's worked example (through the gate at 4:00, the HUD starts at 8:00) and exactly ten tolls in the last 300 ticks; net's lobby bell and gate are on main (T-057).
