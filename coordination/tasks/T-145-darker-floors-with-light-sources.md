---
id: T-145
title: "Darker floors with light sources"
lane: client
status: in-progress
owner: "Konstantine+claude"
claimed: 2026-11-28 22:04 UTC
touches: [game/scenes/world/, game/assets/shaders/, game/scenes/hud/options_panel.gd, game/autoload/sound.gd, game/scenes/main/main.gd, tools/art/]
depends: []
---

## Goal

Floors are dark with light sources (owner's decision 2026-11-29): ambient darkness per floor as presentation, coloured and flickering light from the delver's lantern, crystals, the Stele and portal, devices, fire and frost effects, and new wall torches and braziers on Floor 1; delvers and monsters stay readable, telegraphs and the HUD are never dimmed; Floor 2 keeps its rule-driven dark; a Darkness accessibility setting; one full-screen pass.

## Definition of done

- [ ] Screenshots before and after (Floor 1 quiet room, fight with telegraph, crystals, torches; Floor 2; a rift) in tools/art/previews/lighting/; frame times with 5 delvers measured; test-sim, world checks and an --autostart smoke run pass.

## Notes

