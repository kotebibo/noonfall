---
id: T-140
title: "Bosses at 128 and 192 px"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 17:45 UTC
touches: [tools/art/, game/assets/, game/scenes/]
depends: []
---

## Goal

Redraw the 11 rift bosses at 128 px frames and the 8 lords and final bosses at 192 px, same pixel density as delvers, every animation; boss effects scaled to match; nothing hard-codes boss frame sizes; footprint table to sim.

## Definition of done

- [ ] Contact sheets beside a delver read as each boss; Godot fight screenshot; sim has the footprint table; PR merged.

## Notes
- 2026-11-28 18:57 UTC: 11 wardens at 128 px, 8 lords at 192 px (render scale K, surface textures, eyes); boss effects at the body's scale with radius_px and the reach rule; footprints to sim; PR from client/boss-scale
