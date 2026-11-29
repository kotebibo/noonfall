---
id: T-016
title: "Telegraphs, hit effects, sound and the character moments from Sim.events"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-27 21:12 UTC
touches: [game/scenes/world/, game/scenes/fx/, game/assets/audio/, game/autoload/]
depends: [T-005, T-026]
---

## Goal

Meets C1 (events). Every event type has a visible and audible response, and telegraph shapes read clearly on a projector. Added: the character moments of C1: a first-kill toast, an orb that glows only for its owner, the absorb choice, the level-up, the spoils window. Plan - Konstantine K4 (hours 8 to 10) and K9.

## Definition of done

- [ ] A hit, a dodge, a block, a death, each telegraph shape, a first kill, an orb, an absorb and a level-up are unmistakable with the sound off and with it on

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Telegraphs, hit effects and sound from Sim.events. Adds the events of the character mechanics.
- 2026-11-27 21:47 UTC: Branch client/T-016-world. Telegraphs (cone, line, circle, ring, projectile lane, snare) from the sim's geometry, filling to the hit tick, element colour, class edge, hatched fields, lethal skull and edge flash; hit flash, numbers and effects; sound from Sim.events through a voice pool and buses; first-kill toast, owner-only orb, absorb hint and toast, level-up, spoils window; WorldView.moment(kind, info) for the HUD. Checks: scenes/world/tests/world_checks.gd (783, incl. drawn vs simulated shapes), telegraph_preview.tscn, world_preview.tscn. Not heard by a person yet.
- 2026-11-28 01:12 UTC: client/M1-integration against SIM_VERSION 13: status table words and overlays (T-110), Winter Howl's 'all' (T-109), crits, heals and hit-stun (T-046, T-054); world checks 3695 pass; in the PR into main.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #28, #44); world checks: every sim event has a cue row and every sound a visual twin. The by-ear and by-eye sign-off moved to the playtest task T-143.
