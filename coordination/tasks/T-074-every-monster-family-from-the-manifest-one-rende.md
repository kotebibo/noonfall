---
id: T-074
title: "Every monster family from the manifest: one renderer for every sheet the art pipeline writes"
lane: client
status: in-progress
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
