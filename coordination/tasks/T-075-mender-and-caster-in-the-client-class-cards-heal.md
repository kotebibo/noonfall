---
id: T-075
title: "Mender and Caster in the client: class cards, heal targeting, Spark and Mend, and 30 portraits"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 03:25 UTC
touches: [game/scenes/, game/assets/sprites/]
depends: [T-054, T-043]
---

## Goal

The class step offers five classes; the HUD shows Mend's target (the nearest wounded ally within 64 px, or the aimed ally), soul power and both cooldowns; Spark and Mend effects and sounds come from Sim.events; party frames show healing. The 30 race and class portraits and delver sheets come from the art pipeline (C8).

## Definition of done

- [ ] A five-class party plays with readable heals and bolts; every pair has its portrait and its delver sheet

## Notes

Milestone M2. Design: Classes, Party Roles.
- 2026-11-28 03:28 UTC: Five class cards, Mend target ring, Mend and Spark effects and sounds, heals on party frames, 30 portraits and sheets checked; on chain the class gate is chain's (T-065)
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #44); 30 portraits and delver sheets checked by the world checks; class cards, Mend and Spark in place. The readable-heals playtest line moved to T-141; the chain's class gate is T-065 (merged in this sweep).
