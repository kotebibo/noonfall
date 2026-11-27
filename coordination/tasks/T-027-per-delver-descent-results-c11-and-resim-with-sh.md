---
id: T-027
title: "Per-delver descent results (C11) and resim with sheets"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/sim.gd, game/sim/resim.gd, game/sim/tests/, docs/vectors/]
depends: [T-023]
---

## Goal

Meets C1 (result with clearTick, delvers, items), C5 (resim.gd --sheets and result.json) and C11. Per delver: xpGained, xp, level, firstKills, essences absorbed, alive, death {tick, cause}; items (at most the stretch relic). resim.gd refuses a sheet whose hash differs from the header. Delivered as a skeleton in hour 1, so the net lane can run the verifier with sheets, and filled in as T-025, T-026 and T-009 land. Plan - Andria S1.

## Definition of done

- [ ] resim.gd --in run.nfl --sheets run.sheets.json writes result.json with one C11 entry per delver; a wrong sheet is refused with exit 1; the vectors include a result

## Notes

