---
id: T-187
title: "No missing glyphs anywhere, and the pool screens in the city's look"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-29 01:14 UTC
touches: [tools/art/font.py, game/assets/fonts/, game/scenes/pool/, game/scenes/lobby/]
depends: []
---

## Goal

The lobby and the pool screens drew boxes for the middle dot and the ellipsis (docs/e2e/m1-local 22 and 32). Every character a UI string uses is in both bitmap fonts (a scan of game/scenes and game/autoload), the engine font stays the fallback for names typed in other scripts, and the stake, standings and payout screens use the HUD and city's labels, panels and rows.

## Definition of done

- [ ] The glyph scan finds no character missing from either font; screenshots of the stake, standings and payout screens show no box

## Notes
- 2026-11-29 02:06 UTC: Merged as PR #119: the numero sign added to both fonts (the only character a UI string used that they lacked; the middle dot, ellipsis and other marks were already there, the m1-local boxes predate them), pool_shots.gd scans for missing glyphs and draws the pool screens and a glyph sheet; stake, standings and payout restyled in the city's look; String() of numbers fixed in standings and payout.
