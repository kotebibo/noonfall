"""The Mender and the Caster with their R actives, the six race heads in their skin ramps, and currency."""

from __future__ import annotations

from .kit import (BARK, BRICK, DEEP, FAIR, IRON, LEATHER, RAMPS, RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, reg)

G = "people"
L = ("s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA h=BRASS z=IRONR "
     "e=@ink x=WHITER y=@white m=@maroon p=@brick u=@bark t=@tan q=SKIN")

# ---- classes
reg(G, "mender", [
    "....oooo....",
    "...oxxxxo...",
    "..ohhhhhho..",
    "..ohhrrhho..",
    "..ohrrrrho..",
    "..ohhrrhho..",
    "..ohhhhhho..",
    "...oooooo...",
    "....ww......",
    "....ww......",
], L)
reg(G, "caster", [
    "........vv..",
    ".......vvvv.",
    "......vvxvv.",
    ".......vvv..",
    "......ww....",
    ".....ww.....",
    "....ww......",
    "...ww.......",
    "..ww........",
    ".ww.........",
], L)
reg(G, "mend", [
    "....gg......",
    "....gg......",
    ".gggggggg...",
    ".gggggggg...",
    "....gg......",
    "....gg......",
    "............",
    "..hhhhhhhh..",
    ".hhhhhhhhhh.",
], L)
reg(G, "spark", [
    "..........cc",
    ".........cxc",
    "........cxc.",
    "......ccxc..",
    ".....cxxc...",
    "....ccxc....",
    "...cxxc.....",
    "..cxc.......",
    ".cc.........",
], L)

# ---- races: heads, each in its own skin ramp (shadow, mid, light)
RACE_SKIN = {
    "human": (LEATHER, TAN, FAIR),
    "barbarian": (BARK, LEATHER, TAN),
    "dwarf": (BRICK, TAN, FAIR),
    "beastfolk": (SLATE, STEEL, IRON),
    "elf": (TAN, FAIR, RIME),
    "dragonkin": (DEEP, SOUL_DARK, SOUL_LIGHT),
}
HAIR = {
    "human": (BARK, LEATHER, TAN),
    "barbarian": (BARK, LEATHER, TAN),
    "dwarf": (LEATHER, TAN, FAIR),
    "beastfolk": (SLATE, STEEL, IRON),
    "elf": (TAN, FAIR, RIME),
    "dragonkin": (DEEP, SOUL_DARK, SOUL_LIGHT),
}
RAMPS["HAIRH"] = (BARK, LEATHER, TAN)
RAMPS["HAIRD"] = (LEATHER, TAN, FAIR)
RAMPS["HAIRE"] = (TAN, FAIR, RIME)
RAMPS["HAIRB"] = (BARK, LEATHER, TAN)
for _n, _r in RACE_SKIN.items():
    RAMPS[f"SK_{_n}"] = _r

HEADS = {
    "human": ([
        "...hhhhhh...",
        "..hhhhhhhh..",
        "..hhqqqqhh..",
        "..hqqqqqqh..",
        "..qqeqqeqq..",
        "..qqqqqqqq..",
        "...qqqqqq...",
        "....qqqq....",
    ], "HAIRH"),
    "barbarian": ([
        "h.hhhhhhhh.h",
        "hhhhhhhhhhhh",
        "hhhqqqqqqhhh",
        "hhqqqqqqqqhh",
        "hhqeqqqqeqhh",
        "hhqpqqqqpqhh",
        "hhhqqqqqqhhh",
        ".hhqqqqqqhh.",
        "..hh.qq.hh..",
    ], "HAIRB"),
    "dwarf": ([
        "...ssssss...",
        "..qqqqqqqq..",
        "..qqqqqqqq..",
        "..qqeqqeqq..",
        ".hhqqqqqqhh.",
        ".hhhhhhhhhh.",
        ".hhhhhhhhhh.",
        "..hhhhhhhh..",
        "...hhhhhh...",
    ], "HAIRD"),
    "beastfolk": ([
        "qq......qq..",
        "qqq....qqq..",
        "qqqqqqqqqq..",
        "qqqqqqqqqq..",
        "qqeqqqqeqq..",
        ".qqqqqqqqq..",
        "..qqmmmqq...",
        "..qqqmqqq...",
        "...qqqqq....",
    ], "HAIRB"),
    "elf": ([
        "...hhhhhh...",
        "..hhhhhhhh..",
        "q.hhqqqqhh.q",
        "qq.hqqqqh.qq",
        ".qqqeqqeqqq.",
        "..hqqqqqqh..",
        "..hhqqqqhh..",
        "..hh.qq.hh..",
        "..h......h..",
    ], "HAIRE"),
    "dragonkin": ([
        "d.........d.",
        "dd.......dd.",
        ".ddqqqqqdd..",
        "..qqqqqqqq..",
        "..qeqqqqeq..",
        "..qqqqqqqq..",
        "..qqqmmqqq..",
        "...qqqqqq...",
        "....qqqq....",
    ], "HAIRB"),
}
for _n, (_rows, _hair) in HEADS.items():
    _leg = L + f" q=SK_{_n} h={_hair if _n not in ('beastfolk','dragonkin') else 'SK_' + _n}"
    if _n == "dragonkin":
        _leg += " d=BONE"
    if _n == "dwarf":
        _leg += " s=IRONR"
    reg(G, f"race_{_n}", _rows, _leg)

# ---- currency
reg(G, "noonshard", [
    "....ww......",
    "...wxxw.....",
    "..wxxxww....",
    "..wxxwww....",
    ".wxxwwwww...",
    ".wxwwwwww...",
    "..wwwwwww...",
    "...wwwww....",
], L.replace("w=WOOD", "w=WHITER"))
reg(G, "shard", [
    "...oooooo...",
    "..oxxxxxxo..",
    ".oxxoooooxo.",
    ".oxooxxxoxo.",
    ".oxooxxxoxo.",
    ".oxxoooooxo.",
    "..oxxxxxxo..",
    "...oooooo...",
], L)
reg(G, "shard_pile", [
    "....ww......",
    "...wxxw.ww..",
    "..wxxww.wxw.",
    ".wwwwwwwwwww",
    "wxwwwwxwwwxw",
    "wwwwwwwwwwww",
], L.replace("w=WOOD", "w=WHITER"))
