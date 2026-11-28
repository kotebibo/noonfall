---
id: T-077
title: "After Noonfall: the haul screen and the shard balance"
lane: client
status: in-progress
owner: "Konstantine+claude"
claimed: 2026-11-28 02:57 UTC
touches: [game/scenes/, game/autoload/api.gd]
depends: [T-017]
---

## Goal

When a floor closes, the haul screen lists what each living delver brought out (shards, first kills, essences, XP and the level reached) and the dead with their cause; after the verdict it shows the credited balance from GET /api/characters/:asset/shards and the character's new state. The character sheet shows the balance; there is nothing to spend until M3.

## Definition of done

- [ ] The haul screen matches the verdict for a party of three that includes a death

## Notes

Milestone M2. Design: Noonfall and Extraction.
- 2026-11-28 02:58 UTC: Haul lines (shards, curses, rifts, contribution, idle) and the credited balance read C11 and C5 when present; the DoD check waits on sim T-055 and net T-063
- 2026-11-29 (lead, re-split for parallel work): Unblocked: T-055 (sim) and T-063 (net) are done. The definition of done runs on a verified local run with a death; joins at T-183.
