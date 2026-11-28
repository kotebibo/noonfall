---
id: T-149
title: "Darker floors with light sources"
lane: client
status: in-progress
owner: "Konstantine+claude"
claimed: 2026-11-28 22:17 UTC
touches: [game/scenes/world/, game/assets/shaders/, game/scenes/hud/options_panel.gd, game/autoload/sound.gd, game/scenes/main/main.gd, tools/art/]
depends: []
---

## Goal

Floors are dark with light sources (owner's decision 2026-11-29): ambient darkness per floor as presentation, coloured and flickering light from the delver's lantern, crystals, the Stele and portal, devices, fire and frost effects, and new wall torches and braziers on Floor 1; delvers and monsters stay readable, telegraphs and the HUD are never dimmed; Floor 2 keeps its rule-driven dark; a Darkness accessibility setting; one full-screen pass.

## Definition of done

- [ ] Screenshots before and after (Floor 1 quiet room, fight with telegraph, crystals, torches; Floor 2; a rift) in tools/art/previews/lighting/; frame times with 5 delvers measured; test-sim, world checks and an --autostart smoke run pass.

## Notes

- Decisions: Floor 1's mood is 80% (floor and walls), Floor 2 82% inside its lights (its rule-driven dark unchanged), deeper floors 86%. Rifts and the training yard keep their own look; a rift whose field is the dark (the Verdigris Shaft) takes the rule's dark from the sim's lamps with the same light colour and flicker (T-135 can build on DarkLayer for the Shaft).
- The rule's dark (Ink 86% where Sim.is_lit is false) is drawn exactly as T-107 drew it. Lights the sim does not count (crystals, Stele, portal, mouth, wall lights, devices, effects) only lift the mood and never light a point the rule keeps dark. The Darkness setting lightens the mood only.
- Floor 1's corridors are unlit in the sim (Sim.is_lit counts lit rooms and lights only), so they keep the rule's dark as before; the design note says only the outer edge is dark. Not changed here: a question for sim if it matters.
- Wall torches and braziers: client-side placement from the floor's layout and seed (WallLights), on north wall faces of lit rooms only; art in tools/art/fam_lights.py; effect lights from fx/lights.json (the same script measures every fx strip).

