---
id: T-074
title: "Every monster family from the manifest: one renderer for every sheet the art pipeline writes"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 02:44 UTC
touches: [game/scenes/world/]
depends: [T-015, T-050]
---

## Goal

Meets C8. A monster renderer that reads game/assets/sprites/manifest.json and draws any monster id with its animations (idle, walk, attack, wind-up, death, and family extras such as the undead collapse, the Slime's split, an ambusher hidden and revealed), fed only by Sim.events and read-only state. Adding a family is adding art, not code: it covers fam_beasts, fam_constructs and every later family module.

## Definition of done

- [ ] Every monster in monsters.json draws from the manifest with no per-monster code; a missing sheet falls back to a labelled placeholder and logs once

## Notes

Milestone M2. Art: tools/art/fam_*.py on client/T-015-art-pipeline (beasts and constructs generated, the rest in progress).
- 2026-11-28 02:58 UTC: Renderer from the manifest, labelled placeholder logged once, family extras by event done; the Floor 1 roster and its events wait on sim T-050 (messaged)
- 2026-11-28 03:28 UTC: Every monster in monsters.json and families.json draws from the manifest (slime_copy drawn); collapsed cores, hidden ambushers, family events as art; placeholder logged once
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #44, #78); world checks confirm every monster's strips from the manifest; the labelled placeholder logs once.
