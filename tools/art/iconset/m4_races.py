"""Milestone-4 race mechanics (tools/art/fam_icons_m4.py): Barbarian ancestor-marks, branches and the Last Gift;
the Beastfolk clans, clan senses and pacts; the Dragonkin heart sets, the four Words and Dread Presence.

Ancestor-marks are one raised forearm in Barbarian skin with Brick war paint that grows from one stripe (stage 1)
to the full pattern (stage 6). The Words are draconic runes cut in a dark tablet, each with its hint.
"""

from __future__ import annotations

from .kit import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RAMPS, RIME,
                  SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, WHITE, reg)

GB = "m4_barbarians"
GF = "m4_beastfolk"
GD = "m4_dragonkin"

RAMPS.update({
    "M4_BLACK": (INK, DEEP, SLATE),
    "M4_ARM": (LEATHER, TAN, FAIR),
    "M4_BARB": (BARK, LEATHER, TAN),
    "M4_TAR": (INK, DEEP, STEEL),
    "M4_LYNX": (BRICK, EMBER, FLAME),
    "M4_HARE": (ICE, RIME, WHITE),
    "M4_WOLF": (DEEP, SLATE, IRON),
    "M4_GHOST": (SOUL_LIGHT, RIME, WHITE),
    "M4_IRONF": (IRON, RIME, WHITE),
    "M4_SHADOW": (INK, DEEP, SOUL_DARK),
})
L = ("s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA k=SHADE "
     "h=BRASS z=IRONR p=CLOTH e=@ink x=WHITER y=@white q=M4_ARM t=SLAB n=STONE j=M4_BLACK m=@brick u=@slate")

# ---------------------------------------------------------------- Barbarians: six mark stages
ARM = [
    "..qqqqqqq...",
    ".qqlqlqlqq..",
    ".qqqqqqqqq..",
    ".lqqqqqqqq..",
    "..qqqqqqq...",
    "...qqqqq....",
    "...qqqqq....",
    "...qqqqq....",
    "...qqqqq....",
    "...qqqqq....",
    "...qqqqq....",
    "...qqqqq....",
]
# paint added at each stage, as (x, y) in the 12x12 rows above; each stage keeps the ones before
_BAND = lambda y: [(x, y) for x in range(3, 8)]  # noqa: E731
PAINT = {
    1: _BAND(8),
    2: _BAND(10),
    3: _BAND(6),
    4: [(5, 7), (4, 9), (6, 9)],
    5: [(3, 11), (5, 11), (7, 11), (4, 5), (6, 5)],
    6: [(2, 2), (3, 2), (5, 2), (7, 2), (8, 2), (4, 0), (6, 0), (3, 4), (5, 4), (7, 4)],
}
for _s in range(1, 7):
    _rows = [list(r) for r in ARM]
    for _st in range(1, _s + 1):
        for _x, _y in PAINT[_st]:
            _rows[_y][_x] = "m"
    reg(GB, f"mark_stage_{_s}", ["".join(r) for r in _rows], L + " l=@leather")

reg(GB, "branch_ember", [        # the ember branch: a flame over a war-paint stroke
    ".....f......",
    "....ff......",
    "...fff..f...",
    "...ffff.ff..",
    "..fffffff...",
    "..ffyyfff...",
    "..fyyyyff...",
    "...fyyff....",
    "....fff.....",
    "............",
    ".mmmmmmmmmm.",
], L + " y=@flame", oy=2)
reg(GB, "branch_iron", [         # the iron branch: an iron-gauntleted fist over a war-paint stroke
    "...zzzzzzz..",
    "..zzzzzzzzz.",
    "..zzzzzzzzz.",
    "..zzzzzzzzz.",
    "...zzzzzzz..",
    "....zzzzz...",
    "....zzzzz...",
    "............",
    ".mmmmmmmmmm.",
], L, post=[".u.u.u.", ".......", "u......"], oy=4, pox=5, poy=5)
reg(GB, "branch_feral", [        # the feral branch: three claw slashes over a war-paint stroke
    "..s...s...s.",
    "..s...s...s.",
    ".s...s...s..",
    ".s...s...s..",
    "s...s...s...",
    "s...s...s...",
    "............",
    ".mmmmmmmmmm.",
], L, oy=4)
reg(GB, "kindled", [             # a fist wreathed in flame
    "...f..f.....",
    "..ff.ff..f..",
    "..fffff.ff..",
    ".fqqqqqfff..",
    ".qqlqlqqf...",
    ".qqqqqqqq...",
    ".qqqqqqqq...",
    "..qqqqqq....",
    "...qqqq.....",
    "...qqqq.....",
    "...qqqq.....",
], L + " l=@leather", oy=3)
reg(GB, "set_jaw", [             # a Barbarian's square jaw, set hard, teeth gritted
    "...hhhhhh...",
    "..hhhhhhhh..",
    ".hhqqqqqqhh.",
    ".hqqqqqqqqh.",
    ".qqqqqqqqqq.",
    ".qqqqqqqqqq.",
    ".qqqqqqqqqq.",
    ".qqxxxxxxqq.",
    ".qqqqqqqqqq.",
    ".qqqqqqqqqq.",
    "..qqqqqqqq..",
], L + " q=M4_BARB h=WOOD x=@white l=@bark", post=["eee..eee", "........", "...ll...", "........", "e......e", "..llll.."], oy=2, pox=4, poy=5)
reg(GB, "blooded", [             # a running foot and a drop of blood
    "........rr..",
    ".......rrrr.",
    ".......rrrr.",
    "........rr..",
    ".qqq........",
    ".qqqq.......",
    "..qqqq......",
    "...qqqqq....",
    "....qqqqqqq.",
    "....qqqqqqqq",
    "......qqqqq.",
], L, post=["ii.", "...", "ii."], oy=3, pox=1, poy=10)
reg(GB, "last_gift", [           # an open hand passing on a glowing orb
    ".....vvv....",
    "....vvvvv...",
    "....vyvvv...",
    "....vvvvv...",
    ".....vvv....",
    "............",
    "q...........",
    "qq.......qq.",
    "qqqqqqqqqqq.",
    ".qqqqqqqqqq.",
    "..qqqqqqqqqq",
    "......qqqqqq",
], L + " u=@soul_light", post=["u.....u", ".......", "u.....u"], oy=2, pox=5, poy=2)

# ---------------------------------------------------------------- Beastfolk: clans
reg(GF, "clan_ember_lynx", [     # tufted ears, cheek ruff
    "e..........e",
    "ff........ff",
    "fff......fff",
    "ffffffffffff",
    "ffxffffffxff",
    "fyyeffffeyyf",
    "fffffffffff.",
    "ffffxeexffff",
    ".ffxxxxxxff.",
    "..ffxxxxff..",
], L + " f=M4_LYNX y=@venom", oy=3)
reg(GF, "clan_tar_bear", [       # round ears, a broad tar-black head, a tan muzzle
    ".jj......jj.",
    "jjjj....jjjj",
    "jjjjjjjjjjjj",
    "jjyjjjjjjjjj",
    "jjejjjjjjejj",
    "jjjjjjjjjjjj",
    ".jjjbbbbjjj.",
    ".jjbbeebbjj.",
    "..jjbbbbjj..",
    "...jjjjjj...",
], L + " j=DARKM b=SKIN y=@ice", oy=3)
reg(GF, "clan_snow_hare", [      # tall ears, a white head
    "..ii..ii....",
    ".iqi..iqi...",
    ".iqi..iqi...",
    ".iqi..iqi...",
    ".iii..iii...",
    ".iiiiiiii...",
    "iiiiiiiiii..",
    "iieiiiieii..",
    "iiiiiiiiii..",
    ".iiiieiiii..",
    "..iiiiiii...",
], L + " q=@fair", ox=3, oy=2)
reg(GF, "clan_slate_wolf", [     # pointed ears, a slate head, a pale muzzle
    ".j........j.",
    ".jj......jj.",
    ".jxj....jxj.",
    ".jjjjjjjjjj.",
    "jjjjjjjjjjjj",
    "jjyejjjjeyjj",
    ".jjjjjjjjjj.",
    "..jjjiijjj..",
    "...jiiiij...",
    "....ieei....",
    ".....ii.....",
], L + " j=SLAB x=@slate y=@fair i=WHITER", oy=2)

# ---------------------------------------------------------------- Beastfolk: clan senses
reg(GF, "night_eyes", [          # glowing eyes in the dark
    "..jjjjjjjj..",
    ".jjjjjjjjjj.",
    "jjjjjjjjjjjj",
    "jffjjjjjjffj",
    "jfyfjjjjfyfj",
    "jjffjjjjffjj",
    "jjjjjjjjjjjj",
    ".jjjjjjjjjj.",
    "..jjjjjjjj..",
], L + " f=@flame y=@fair", oy=4)
reg(GF, "deep_nose", [           # a snout with scent lines
    "..........w.",
    ".........ww.",
    "......wwwwww",
    "....wwwwwwww",
    "...wwwwwxwww",
    ".eewwwwwwwww",
    ".eewwwwwwwww",
    "...wwwwwwww.",
    ".....wwwwww.",
], L + " w=SLAB x=@ink", post=[".a.a.", "a.a..", ".....", ".a.a.", "a.a.."], oy=5, pox=1, poy=2)
reg(GF, "long_ears", [           # tall ears and the rings of a sound
    "...ii..ii...",
    "..iqi..iqi..",
    "..iqi..iqi..",
    "..iqi..iqi..",
    "..iqi..iqi..",
    "..iii..iii..",
    "..iiiiiiii..",
    ".iiiiiiiiii.",
    ".iieiiiieii.",
    "..iiiiiiii..",
], L + " q=@fair", post=[".a..........a.", "a............a", "a............a", ".a..........a."], oy=3, pox=0, poy=4)
reg(GF, "trail", [               # paw prints and an arrow
    "........aa..",
    ".......aaaa.",
    "......aaaaaa",
    "........aa..",
    "..w.w...aa..",
    ".wwwww......",
    ".wwwww..w.w.",
    "..www..wwwww",
    "w.w....wwwww",
    "wwwww...www.",
    "wwwww.......",
    ".www........",
], L + " w=BONE a=WHITER", oy=2)

# ---------------------------------------------------------------- Beastfolk: pact types
reg(GF, "pact_summon", [         # a beast stepping out of a ring
    "...j......j.",
    "...jj....jj.",
    "...jjjjjjjj.",
    "...jxjjjjxj.",
    "....jjjjjj..",
    ".....jeej...",
    "..vvvvvvvvv.",
    ".vv.......vv",
    "vv.........v",
    ".vv.......vv",
    "..vvvvvvvvv.",
], L + " j=SLAB x=@venom", oy=3)
reg(GF, "pact_empower", [        # a beast merging into a figure
    ".j......j...",
    ".jj....jj...",
    ".jjjjjjjj...",
    ".jxjjjjxj...",
    "..jjqqjj....",
    "...qqqq.....",
    "..pppppp....",
    ".pppppppp...",
    ".p.pppp.p...",
    "...pppp.....",
    "...p..p.....",
    "..pp..pp....",
], L + " j=SLAB x=@venom", oy=2)
reg(GF, "pact_sense", [          # a beast's slit-pupilled eye
    "....gggg....",
    "..gggggggg..",
    ".ggvvveevvg.",
    "gggvveeevvgg",
    "gggvveeevvgg",
    ".ggvvveevvg.",
    "..gggggggg..",
    "....gggg....",
], L + " g=M4_WOLF v=@venom", oy=4)

# ---------------------------------------------------------------- Dragonkin: heart sets
HEART = [
    "..vvv..vvv..",
    ".vvvvvvvvvv.",
    "vvvvvvvvvvvv",
    "vvvvvvvvvvvv",
    "vvvvvvvvvvvv",
    ".vvvvvvvvvv.",
    "..vvvvvvvv..",
    "...vvvvvv...",
    "....vvvv....",
    ".....vv.....",
]


def _heart(emblem: list[str], x0: int, y0: int) -> list[str]:
    rows = [list(r) for r in HEART]
    for y, r in enumerate(emblem):
        for x, ch in enumerate(r):
            if ch != ".":
                rows[y0 + y][x0 + x] = ch
    return ["".join(r) for r in rows]


reg(GD, "heart_body", _heart([".qqqqq.", "qqlqlqq", "qqqqqqq", "lqqqqqq", ".qqqqq.", "..qqq.."], 3, 1), L + " q=BONE l=@tan", oy=3)
reg(GD, "heart_mind", _heart([".yyyy.", "yyeeyy", "yyeeyy", ".yyyy."], 3, 2), L + " y=@rime", oy=3)
reg(GD, "heart_spirit", _heart(["...y", "..yy", ".yyy", "yyxy", ".yy."], 4, 1), L + " y=@rime x=@white", oy=3)

# ---------------------------------------------------------------- Dragonkin: the four Words
TABLET = [
    "..nnnnnnnn..",
    ".nnnnnnnnnn.",
    "nnnnnnnnnnnn",
    "nnnnnnnnnnnn",
    "nnnnnnnnnnnn",
    "nnnnnnnnnnnn",
    "nnnnnnnnnnnn",
    "nnnnnnnnnnnn",
    "nnnnnnnnnnnn",
    "nnnnnnnnnnnn",
    ".nnnnnnnnnn.",
    "..nnnnnnnn..",
]
WORDS = {
    "word_stay": ["....y.....",   # a rune bound by a chain
                  "...yyy....",
                  "....y.....",
                  "zz.zyz.zz.",
                  "z.zzyzz.z.",
                  "zz.zyz.zz.",
                  "....y.....",
                  "...y.y....",
                  "..y...y..."],
    "word_fall": ["..y...y...",   # a rune striking down
                  "...y.y....",
                  "....y.....",
                  "....y.....",
                  "....y.....",
                  "..yyyyy...",
                  "...yyy....",
                  "....y.....",
                  "..yyyyy..."],
    "word_burn": ["....f.....",   # a rune in flame
                  "...ff.f...",
                  "...fff....",
                  "..fyffy...",
                  "...yyy....",
                  "....y.....",
                  "..y.y.y...",
                  "...yyy....",
                  "....y....."],
    "word_mend": ["..y...y...",   # a rune stitched across its split
                  "..y...y...",
                  "..yy.yy...",
                  ".ixy.yxi..",
                  "...ixi....",
                  ".ixy.yxi..",
                  "..yy.yy...",
                  "..y...y...",
                  "..y...y..."],
}
for _k, _rune in WORDS.items():
    _rows = [list(r) for r in TABLET]
    for _y, _r in enumerate(_rune):
        for _x, _ch in enumerate(_r):
            if _ch != ".":
                _rows[1 + _y + 1][1 + _x] = _ch
    reg(GD, _k, ["".join(r) for r in _rows], L + " n=M4_BLACK y=@soul_light z=@iron f=FIRE x=@rime i=@tan")

reg(GD, "dread_presence", [      # a looming dragon's horned head, dread rippling off it
    "k..........k",
    "kk........kk",
    ".kk......kk.",
    "..kkkkkkkk..",
    ".kkkkkkkkkk.",
    ".kkkkkkkkkk.",
    "..kkkkkkkk..",
    "...kkkkkk...",
    "...kkkkkk...",
    "....kkkk....",
], L + " k=SOULR x=@white",
    post=["v..............v", ".v............v.", "................", "................", "................",
          "......x..x......", "................", "................", "................", "........ee......",
          "................", ".v............v.", "v..............v"], oy=3, pox=0, poy=1)
