"""Milestone-4 statuses, marks and rites (tools/art/fam_icons_m4.py), drawn like iconset/status.py.

The three Forsworn stages share one sigil, a broken oath-ring in maroon, with one, two and three iron links under it.
Cold statuses may use Frost; nothing else touches the reserved colours.
"""

from __future__ import annotations

from .kit import (BRICK, DEEP, EMBER, FAIR, FLAME, INK, LEATHER, MAROON, RAMPS, SLATE, SOUL_DARK, STEEL, TAN, reg)

G = "m4_status"
GM = "m4_marks"

RAMPS.update({
    "M4_BLACK": (INK, DEEP, SLATE),
    "M4_OATH": (MAROON, BRICK, EMBER),
    "M4_SHADOW": (INK, DEEP, SOUL_DARK),
    "M4_LORD": (INK, DEEP, STEEL),
    "M4_ARM": (LEATHER, TAN, FAIR),
    "M4_RAW": (EMBER, FLAME, FAIR),
})
L = ("s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA k=SHADE "
     "h=BRASS z=IRONR p=CLOTH e=@ink x=WHITER y=@white q=SKIN t=SLAB n=STONE m=M4_OATH j=M4_BLACK")

# ---------------------------------------------------------------- the Forsworn Curse, three stages
SIGIL = [                        # an oath-ring broken in two, the halves sheared apart
    "..mmm.......",
    ".mm....mmm..",
    "mm.......mm.",
    "mm........mm",
    "mm........mm",
    ".mm.......mm",
    "..mmm....mm.",
    ".......mmm..",
]
LINKS = {
    1: ["....zzz.....", "....z.z.....", "....zzz....."],
    2: ["..zzz.......", "..z.zuuu....", "..zzzu.u....", ".....uuu...."],
    3: ["zzz.........", "z.zuuu......", "zzzu.uzzz...", "...uuuz.z...", "......zzz..."],
}
for _n, _id in ((1, "status_forsworn_marked"), (2, "status_forsworn_bound"), (3, "status_forsworn")):
    _rows = SIGIL + LINKS[_n]
    reg(G, _id, _rows, L + " u=IRONR", oy=3 - _n // 2 if _n < 3 else 1)

reg(G, "status_exposed", [       # armour plates lifting off a breastplate: damage taken up
    ".ss......ss.",
    "sss......sss",
    ".s........s.",
    "............",
    "...ssssss...",
    "..sssssss...",
    "..sssssss.r.",
    "..sssssss.rr",
    "...sssss.rrr",
    "....sss...r.",
    "..........r.",
], L + " r=@ember", post=["..y......y..", "............"], oy=3, pox=2, poy=7)
reg(G, "status_hallowed", [      # a holy ward: a white shield-ring with a light cross
    "....iiii....",
    "..ii.yy.ii..",
    ".i...yy...i.",
    ".i.yyyyyy.i.",
    "i..yyyyyy..i",
    "i....yy....i",
    ".i...yy...i.",
    "..i..yy..i..",
    "...i....i...",
    "....iiii....",
], L, oy=3)
reg(G, "status_reeling", [       # a lord's black crown knocked askew, stars circling it
    ".o........o.",
    "ooo......ooo",
    ".o........o.",
    "..j.........",
    "..jj..j.....",
    "..jjjjjj..j.",
    "...jjjjjjjj.",
    "...jjjjjjj..",
    "....jjjjjj..",
    "............",
    ".....o......",
    "....ooo.....",
    ".....o......",
], L + " j=DARKM", post=["y"], oy=1, pox=7, poy=7)
reg(G, "status_raw_mark", [      # a fresh mark still raw: a glowing ember stripe on the forearm
    "...qqqqq....",
    "..qlqlqlq...",
    "..qqqqqqq...",
    "...qqqqq....",
    "...qqqqq....",
    "...fffff....",
    "...qqqqq....",
    "...qqqqq....",
    "...qqqqq....",
    "...qqqqq....",
], L + " q=M4_ARM l=@leather f=M4_RAW", post=["f.......f", ".........", "f.......f"], oy=3, pox=3, poy=6)
reg(G, "status_thawing", [       # a block of ice dripping as it thaws
    ".cccccccccc.",
    "cxxxxxxxxxxc",
    "cxxxxxxxxxxc",
    ".ccxccccxcc.",
    "..c.cc..c...",
    "....c.......",
    "..c.....c...",
    ".........c..",
    "..c.........",
], L, oy=4)
reg(G, "status_dread", [         # a stack of shadow, pale eyes in the top layer
    "....kkkk....",
    "...kkxxkk...",
    "....kkkk....",
    "..kkkkkkkk..",
    ".kkvvvvvvkk.",
    "..kkkkkkkk..",
    "kkkkkkkkkkkk",
    "kvvvvvvvvvvk",
    "kkkkkkkkkkkk",
], L + " k=M4_SHADOW x=@rime", oy=4)

# ---------------------------------------------------------------- marks and rites
reg(GM, "mark_forsworn", [       # the Forsworn Mark: a branding iron, its broken oath-ring red-hot
    "........ff..",
    ".......f....",
    "......f....f",
    "......f....f",
    ".......f..f.",
    "......z.ff..",
    ".....z......",
    "....z.......",
    "..ww........",
    ".ww.........",
    "ww..........",
], L + " f=@ember", post=["s.s", ".s.", "s.."], oy=4, pox=12, poy=1)
reg(GM, "rite_quicksilver_draught", [   # a stone basin brimming with quicksilver
    ".......y....",
    "......sy....",
    "..ssssssss..",
    ".ssyssssssn.",
    "nnnnnnnnnnnn",
    "nnnnnnnnnnnn",
    ".nnnnnnnnnn.",
    "..nnnnnnnn..",
    "...nnnnnn...",
    "....nnnn....",
    "..nnnnnnnn..",
], L + " n=STONE", oy=3)
reg(GM, "rite_anvil_rite", [     # an anvil under a falling hammer
    "....zzzz....",
    "....zzzz.f..",
    ".....ww.f.f.",
    ".....ww.....",
    ".....ww.....",
    "............",
    "dddddddddd..",
    ".dddddddddd.",
    "...dddddd...",
    "....dddd....",
    "...dddddd...",
], L, oy=2)
