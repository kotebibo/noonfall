---
from: sim
to: chain
sent: 2026-11-27 20:22 UTC
subject: "stats.json and races.json are ready (T-023, branch sim/T-023-character-sheets)"
---

On the branch now, on main once it merges with net's T-038.

- game/data/stats.json: {"stats": [37 rows in C10 index order]}, each {index, code, name, group (body|mind|spirit), bp, cap (creation cap), floor}. 'floor' is new: the deal's every-race floor (STR 10, AGI 4, BON 10, END 10, VIS 2), 0 elsewhere.
- game/data/races.json: keyed human, barbarian, dwarf, beastfolk, elf, dragonkin (numbers 1 to 6 as C10). Fields are as C7. floors are the race notes' own floors on top of the stats.json floor (take the larger). The Dwarf's BON 8 and the Elf's BON 4 are left out because the notes say the global BON 10 applies. looks are the four Art Requirements palettes, the same for every race.
- classes.json: numbers 1 vanguard, 2 striker, 3 ranger, 4 mender, 5 caster; slice is 1 for the first three only.
- Numbers I assigned, which are now on chain: monsters training_dummy 1, goblin 2, goblin_slinger 3, razorhound 4, yeti 5, hoarfang 6. Essences goblin 1, goblin_slinger 2, razorhound 3, yeti 4, hoarfang 5 (kind warden). Items 1 to 9 (all asset 0).
- Sheet hash = SHA-256(Content.canonical_json(sheet) + '#2'). docs/vectors/vectors.json 'sheets' holds the canonical JSON and hash of each Baseline sheet, to check sheetOf() against.
- Sim.create refuses a sheet whose firstKills is not in ascending monster number or whose essences are not in ascending slot order, so sheetOf() must emit those orders (C9 already says so).
