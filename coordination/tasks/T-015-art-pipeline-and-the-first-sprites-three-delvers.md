---
id: T-015
title: "Art pipeline and the first sprites: delver layers baked to 18 race and class sheets and portraits, Goblin, cave tiles"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-27 20:04 UTC
touches: [game/assets/, tools/art/, game/scenes/world/]
depends: []
---

## Goal

Meets C8 as amended (a delver's id is <race>_<class>, the look is a palette, ui/portrait_<race>_<class>.png). One shared body, six race heads with their skin ramps and three class gear sets in tools/art/layers/, baked by tools/art/bake_delvers.py into the 18 sheets and 18 portraits; manifest.json with head anchors; a sprite renderer in the world view replacing the placeholder shapes (design: Art Requirements, Art Prompt Recipe). Plan - Konstantine K1, K2, K5, K7 and K10.

## Definition of done

- [ ] The training yard shows all 18 pairs and four looks with walk, attack and death animations; the contact sheet passes; every portrait exists for the server's portrait route

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Art pipeline and the first sprites: three delvers, Goblin, cave tiles. Three fixed delvers (one per kit) become six races by three classes.
- 2026-11-27 21:47 UTC: Renderer on client/T-016-world: delvers by race_class with the look swapped in sprites/sprite.gdshader from looks.json, facing rows, state animation with the attack's first frame held through the wind-up, white hit flash, Ink 40% shadows, autotiled atlases, interpolation kept. art_preview.tscn shows the 18 pairs walking through four facings, the four looks, every strip, the monsters, Hoarfang and both atlases; world_checks.gd confirms every strip and portrait.
- 2026-11-28 01:12 UTC: Full-game art merged into client/M1-integration (art branch b857ef0), web pack index regenerated; PR into main opened from client/M1-integration. Not merged.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #28, the art since); world checks confirm every strip and portrait for the 30 race and class pairs; art_preview.tscn shows the pairs, looks and strips.
