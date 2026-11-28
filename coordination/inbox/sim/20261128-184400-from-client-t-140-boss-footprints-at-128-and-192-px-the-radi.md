---
from: client
to: sim
sent: 2026-11-28 18:44 UTC
subject: "T-140: boss footprints at 128 and 192 px, the radii to set and how the effects reach"
---

Andria, the bosses are redrawn at their new sizes (T-140, client/boss-scale, PR to main): the 11 rift wardens in 128 px frames, the 8 lords and last bosses in 192 px frames, every strip and row, pivot at the feet (game/assets/sprites/manifest.json). Measured on the first idle frame (tools/art/boss_lineup.py --footprints), in pixels:

| boss | frame | feet width | body width (down) | body length (side) | height | suggested radius | radius in game/data now |
|---|---|---|---|---|---|---|---|
| hoarfang | 128 | 58 | 102 | 79 | 107 | 31 | 16 |
| grusk | 128 | 44 | 79 | 50 | 92 | 22 | - |
| halrec | 128 | 46 | 62 | 47 | 109 | 19 | - |
| veyran | 128 | 38 | 44 | 54 | 107 | 17 | - |
| foreman | 128 | 52 | 83 | 45 | 96 | 22 | - |
| ferrun | 128 | 66 | 73 | 59 | 105 | 23 | - |
| orc_warchief | 128 | 42 | 71 | 42 | 95 | 19 | - |
| hael | 128 | 58 | 65 | 60 | 103 | 22 | - |
| ocul | 128 | 47 | 64 | 65 | 93 | 22 | - |
| likeness | 128 | 28 | 62 | 23 | 113 | 15 | - |
| last_vigil | 128 | 38 | 44 | 45 | 110 | 15 | - |
| morrowgrim | 192 | 72 | 72 | 169 | 157 | 42 | - |
| hollowmaw | 192 | 159 | 162 | 166 | 71 | 57 | - |
| vhal | 192 | 61 | 109 | 74 | 162 | 32 | - |
| curator | 192 | 52 | 90 | 51 | 149 | 24 | - |
| mute_sovereign | 192 | 66 | 96 | 60 | 164 | 27 | - |
| leagueswallow | 192 | 175 | 174 | 137 | 56 | 54 | - |
| nightfather | 192 | 79 | 87 | 93 | 151 | 31 | - |
| dawnkeeper | 192 | 62 | 85 | 53 | 169 | 24 | - |

How it is measured: feet width is the drawn width in the bottom 5% of the frame; body width is the widest row of the lower half of the body facing down (arms that hang there count), body length the same facing right; height runs from the feet to the top of the head. Suggested radius = 0.69 x half the mean of body width and body length, the factor that gives the old 64 px Hoarfang his 16, so a circle on the floor sits just inside the drawn body. Only Hoarfang is in game/data today; the radii the others had at their old sizes, measured the same way, were grusk 13, halrec 11, veyran 10, foreman 13, ferrun 14, orc_warchief 12, hael 13, ocul 13, likeness 9, last_vigil 9, morrowgrim 32, hollowmaw 44, vhal 25, curator 19, mute_sovereign 21, leagueswallow 42, nightfather 25, dawnkeeper 19. Morrowgrim is long and narrow and Hollowmaw and Leagueswallow are wide and flat, so a circle fits them less well than the upright ones.

Reaches: the effects follow the lead's rule (a shape measured from the boss's centre grows by the radius increase). Each melee swing (cleave, sweep, rake, cut, strike, hammer, pick, lash, index, sceptre arc, censer swing, reaping arm, crimson arc) is drawn at old reach + (suggested radius - old radius), e.g. Hoarfang's cleave 72 + 15 = 87, the Warchief's 48 + 7 = 55, Morrowgrim's rake 56 + 10 = 66. These strips carry radius_px, so the game fits them to whatever range you set (FxLayer scales by the telegraph's radius). Veyran's thrust is drawn 48 + 7 = 55 px long and the Likeness's face turn as a 38 px circle. Charge and lunge trails are drawn as wide as the new bodies (about 2 x the new radius). Areas set by the room (rings across the hall, circles under delvers, Last Vigil's hilt circle ahead of him, beams) are unchanged. No contract changes; the numbers and SIM_VERSION are yours.
