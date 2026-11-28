"""Equipment by pattern and tier (Equipment Tiers): 22 patterns x 5 tiers = 110 icons, id eq_<pattern>_t<tier>.

The metal says the tier, as the forge does: 1 iron, 2 steel, 3 shardsteel (soul violet), 4 blacksteel (dark),
5 skysteel (white, with a glint). A row of pips along the bottom edge counts the tier, one to five, so it still reads
in greyscale. Leather, cloth and wood keep their own colours; their studs, buckles and trims carry the tier metal.
"""

from __future__ import annotations

from .kit import (DEEP, ICE, IRON, RAMPS, RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, WHITE, Icon, add, art, masks_of)

G = "equipment"
TIER_RAMPS = {
    1: (SLATE, IRON, RIME),
    2: (STEEL, ICE, WHITE),
    3: (SOUL_DARK, SOUL_LIGHT, RIME),
    4: (DEEP, SLATE, STEEL),
    5: (ICE, RIME, WHITE),
}
PIP = {1: IRON, 2: ICE, 3: SOUL_LIGHT, 4: STEEL, 5: WHITE}
BASE = "w=WOOD l=SKIN c=CLOTH b=BRASS d=DARKM e=@ink x=WHITER r=BLOOD"

PATTERNS: dict[str, tuple[list[str], str]] = {}


def pat(name: str, rows: list[str], extra: str = "") -> None:
    PATTERNS[name] = (rows, extra)


# ---- weapons
pat("axe", [
    "..mmm.......",
    ".mmmmm......",
    "mmmmmmw.....",
    "mmmmmmw.....",
    ".mmmmmw.....",
    "..mmm.w.....",
    "......w.....",
    "......w.....",
    "......w.....",
    ".....bbb....",
])
pat("twin_blades", [
    "mm........mm",
    ".mm......mm.",
    "..mm....mm..",
    "...mm..mm...",
    "....mmmm....",
    ".....bb.....",
    "....wbbw....",
    "...ww..ww...",
    "..ww....ww..",
    ".bb......bb.",
])
pat("bow", [
    "..www.......",
    ".w..wx......",
    "w....x......",
    "w....xmmmmmm",
    "w....x......",
    ".w..wx......",
    "..www.......",
])
pat("spear", [
    "..........mm",
    "........mmmm",
    "......wmmm..",
    ".....w.mm...",
    "....w.......",
    "...w........",
    "..w.........",
    ".bb.........",
])
pat("hammer", [
    ".mmmmmm.....",
    "mmmmmmmmw...",
    "mmmmmmmmw...",
    ".mmmmmm.w...",
    ".......w....",
    ".......w....",
    "......w.....",
    "......b.....",
])
pat("staff", [
    "....xx......",
    "...xmmx.....",
    "...xmmx.....",
    "....xx......",
    "....ww......",
    "....ww......",
    "....ww......",
    "....ww......",
    "....ww......",
    "....bb......",
])
pat("focus", [
    "...mmmm.....",
    "..mm..mm....",
    "..m.xx.m....",
    "..m.xx.m....",
    "..mm..mm....",
    "...mmmm.....",
    "....bb......",
    "....ww......",
    "....bb......",
])

# ---- off-hand
pat("round_shield", [
    "..mmmmmm..",
    ".mmmmmmmm.",
    "mmmbbbbmmm",
    "mmbbxxbbmm",
    "mmbbxxbbmm",
    "mmmbbbbmmm",
    ".mmmmmmmm.",
    "..mmmmmm..",
], "")
pat("tower_shield", [
    "mmmmmmmm",
    "mmmbbmmm",
    "mmmbbmmm",
    "mbbbbbbm",
    "mmmbbmmm",
    "mmmbbmmm",
    ".mmbbmm.",
    ".mmmmmm.",
    "..mmmm..",
    "...mm...",
])
pat("grip", [
    "...ll.......",
    "..llll......",
    "..lbbl......",
    "..llll......",
    "..lbbl......",
    "..llll......",
    "..lbbl......",
    "..llll......",
    "...mm.......",
])

# ---- body
pat("plate", [
    "mm.mmmmmm.mm",
    "mmmmmmmmmmmm",
    "mmmmmddmmmmm",
    ".mmmmddmmmm.",
    ".mmmmmmmmmm.",
    ".mmmbbbbmmm.",
    ".mmmmmmmmmm.",
    "..mmmmmmmm..",
])
pat("mail", [
    "ll.mmmmmm.ll",
    "mmmmmmmmmmmm",
    "mdmdmdmdmdmd",
    ".dmdmdmdmdm.",
    ".mdmdmdmdmd.",
    ".dmdmdmdmdm.",
    ".mdmdmdmdmd.",
    "..mmmmmmmm..",
])
pat("leather_armour", [
    "ll.llllll.ll",
    "lllllbbllll.",
    "llllllbllll.",
    ".lmlllllmll.",
    ".llllbblll..",
    ".lmlllllmll.",
    ".llllllllll.",
    "..llllllll..",
])
pat("robe", [
    "..cccccc....",
    ".cccxxccc...",
    ".ccmccmcc...",
    ".cccccccc...",
    ".cccmmccc...",
    "ccccccccccc.",
    "cccccccccccc",
    "mmmmmmmmmmmm",
], "c=RED")

# ---- head
pat("helm", [
    "...mmmmmm...",
    "..mmmmmmmm..",
    ".mmmmmmmmmm.",
    ".mmmddddmmm.",
    ".mmmmddmmmm.",
    ".mmm.dd.mmm.",
    ".mm..dd..mm.",
])
pat("hood", [
    "...cccccc...",
    "..cccccccc..",
    ".cccddddccc.",
    ".ccddddddcc.",
    ".cccddddccc.",
    ".cmcccccccc.",
    "..cmccccmc..",
    "...cccccc...",
], "c=GREEN")

# ---- hands
pat("gauntlets", [
    ".mm.mm.mm...",
    ".mm.mm.mm...",
    "mmmmmmmmmm..",
    "mmmmmmmmmm..",
    ".mmmmmmmm...",
    "..mbbbbm....",
    "..mbbbbm....",
    "..mmmmmm....",
])
pat("gloves", [
    ".ll.ll.ll...",
    ".ll.ll.ll...",
    "llllllllll..",
    "llllllllll..",
    ".llllllll...",
    "..lmmmml....",
    "..lmmmml....",
])

# ---- feet
pat("sabatons", [
    "..mmmmm.....",
    "..mmmmm.....",
    "..mmdmm.....",
    "..mmmmm.....",
    ".mmmmmmmm...",
    "mmmmmmmmmm..",
    "mmmmmmmmmmm.",
    "dddddddddd..",
])
pat("boots", [
    "..lllll.....",
    "..lmmml.....",
    "..lllll.....",
    "..lllll.....",
    ".llllllll...",
    "lllllllllll.",
    "lllllllllll.",
    "wwwwwwwwwww.",
])

# ---- trinkets
pat("charm", [
    "...mmmm.....",
    "..m....m....",
    "..m....m....",
    "...m..m.....",
    "..mmmmmm....",
    ".mmxxxxmm...",
    ".mmxbbxmm...",
    ".mmxxxxmm...",
    "..mmmmmm....",
])
pat("lens", [
    "..mmmmmmm...",
    ".mxxxxxxxm..",
    "mxxxxxxxxxm.",
    "mxxxxxxxxxm.",
    ".mxxxxxxxm..",
    "..mmmmmmmm..",
    "........mm..",
    ".........mm.",
])


def make(patname: str, tier: int):
    rows, extra = PATTERNS[patname]
    w = max(len(r) for r in rows)
    h = len(rows)
    ox = (16 - w) // 2
    oy = max(0, (15 - h) // 2)

    def f():
        RAMPS["TIER"] = TIER_RAMPS[tier]
        img = art(rows, BASE + " m=TIER " + extra, ox=ox, oy=oy)
        for i in range(tier):
            img[15, 1 + 2 * i] = PIP[tier]
        if tier == 5:
            for x, y in [(13, 1), (14, 2), (12, 2), (13, 3), (13, 2)]:
                if img[y, x, 3] == 0:
                    img[y, x] = WHITE
        return img
    return f


for _p in PATTERNS:
    for _t in range(1, 6):
        add(G, f"eq_{_p}_t{_t}", make(_p, _t))
