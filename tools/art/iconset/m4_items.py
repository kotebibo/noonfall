"""Milestone-4 items (tools/art/fam_icons_m4.py): the four Stele offerings, the lordstone, the two floor-1 regalia,
the Guild writ and the crafting materials by grade.

An offering is one whole grade-8 noonshard laid on the Cartographer's Stele: the same shard silhouette as
icons/noonshard on the same plinth, tinted toward its rift, with the rift's small mark carved in the plinth's face.
Materials are one chunk silhouette whose look climbs with grade (9 rough and dull, 1 bright and sparkling), coloured
with the grade ramp of the Guild's grade badges (uicity/parts.py GRADE_RAMP).
"""

from __future__ import annotations

import numpy as np

from .kit import (BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RAMPS,
                  RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, Icon, add, masks_of, reg)

G = "m4_items"

RAMPS.update({
    "M4_BLACK": (INK, DEEP, SLATE),
    "M4_LORD": (INK, DEEP, STEEL),
    "M4_GHOST": (SOUL_LIGHT, RIME, WHITE),
    "M4_RIMES": (STEEL, ICE, RIME), "M4_RIMEF": (ICE, RIME, WHITE),
    "M4_BLOODS": (MAROON, BRICK, EMBER), "M4_BLOODF": (BRICK, EMBER, FAIR),
    "M4_VERDS": (PINE, GOBLIN, VENOM), "M4_VERDF": (GOBLIN, VENOM, RIME),
    "M4_IRONS": (SLATE, IRON, RIME), "M4_IRONF": (IRON, RIME, WHITE),
})

L = ("s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA k=M4_BLACK "
     "h=BRASS z=IRONR p=CLOTH e=@ink x=WHITER y=@white q=SKIN t=SLAB n=STONE u=M4_GHOST")

# ---------------------------------------------------------------- offerings on the Stele
OFFERING = [
    "......ww......",
    ".....wxxw.....",
    "....wxxxww....",
    "....wxxwww....",
    "...wxxwwwww...",
    "...wxwwwwww...",
    "....wwwwww....",
    "..tttttttttt..",
    ".nnnnnnnnnnnn.",
    ".nnnnnnnnnnnn.",
    ".nnnnnnnnnnnn.",
]
# rift: (shard body ramp, facet ramp, carved mark rows (3x3), mark colour)
OFFERINGS = {
    "offering_rimehollow": ("M4_RIMES", "M4_RIMEF", ["m.m", ".m.", "m.m"], "frost"),       # a frost star
    "offering_sanguine_bastion": ("M4_BLOODS", "M4_BLOODF", ["m.m", "mmm", "mmm"], "ember"),  # a bastion's tower
    "offering_verdigris_shaft": ("M4_VERDS", "M4_VERDF", ["mmm", ".m.", ".m."], "venom"),   # a shaft's headframe
    "offering_iron_barrow": ("M4_IRONS", "M4_IRONF", [".m.", "m.m", "m.m"], "rime"),        # a barrow's arch
}


def _offering(body: str, facet: str, mark: list[str], colour: str):
    rows = [r for r in OFFERING]
    # the carved mark goes in the middle of the plinth's face (rows 8 to 10, columns 6 to 8)
    for i, mr in enumerate(mark):
        r = list(rows[8 + i])
        for j, ch in enumerate(mr):
            if ch == "m":
                r[6 + j] = "m"
        rows[8 + i] = "".join(r)
    legend = L + f" w={body} x={facet} m=@{colour}"
    return lambda: _art(rows, legend, ox=1, oy=3)


def _art(rows, legend, ox=2, oy=2, post=None, pox=0, poy=0):
    from .kit import art
    return art(rows, legend, post, ox, oy, pox, poy)


for _k, (_b, _f, _m, _c) in OFFERINGS.items():
    add(G, _k, _offering(_b, _f, _m, _c))

# ---------------------------------------------------------------- lord trophies
reg(G, "lordstone", [            # a black carved standing stone, a white rift-eye rune at its core
    "...kkkkkk...",
    "..kkkkkkkk..",
    ".kkkkkskkkk.",
    ".kkkkssskkk.",
    ".kkkkkikkkk.",
    ".kkkkiyikkk.",
    ".kkkiyyyikk.",
    ".kkkkiyikkk.",
    ".kkkkkikkkk.",
    ".kkkksssskk.",
    "kkkkkkkkkkkk",
    "kkkkkkkkkkkk",
], L.replace("k=M4_BLACK", "k=M4_LORD") + " i=@rime s=@slate", oy=2)
reg(G, "grimlight", [            # Morrowgrim's hand lantern: dark iron, a ghost-pale light
    "....dddd....",
    "...d....d...",
    "....dddd....",
    "...dddddd...",
    "..zzzzzzzz..",
    "..zeuuuuez..",
    "..zeuyyuez..",
    "..zeuyyuez..",
    "..zeuuuuez..",
    "..zzzzzzzz..",
    "...dddddd...",
], L, post=["v.........v.", "............", "...........v"], pox=2, poy=7)
reg(G, "hollowmaw_regalia", [    # the Hollow Tooth: a great fang on a cord
    "w..........w",
    ".w........w.",
    "..w......w..",
    "...w....w...",
    "....hhhh....",
    "...bbbbbb...",
    "...bbbbbb...",
    "...bbbbbb...",
    "....bbbbb...",
    "....bbbbb...",
    ".....bbbb...",
    ".....bbb....",
    "......bb....",
    "......b.....",
], L, oy=1)
reg(G, "writ", [                 # a Guild writ: folded paper under a wax seal
    "bbbbbbbbbbbb",
    "bmbbbbbbbbmb",
    "bbmbbbbbbmbb",
    "bbbmbbbbmbbb",
    "bbbbmrrmbbbb",
    "bbbbrrrrbbbb",
    "bbbbrrrrbbbb",
    "bbbbbrrbbbbb",
    "bbbbbbbbbbbb",
], L + " m=@tan", oy=4)

# ---------------------------------------------------------------- crafting materials by grade
GRADE_RAMP = {  # as uicity/parts.py, the Guild's grade badges
    9: (DEEP, SLATE, STEEL), 8: (SLATE, STEEL, ICE), 7: (STEEL, ICE, RIME), 6: (LEATHER, TAN, FAIR),
    5: (BRICK, EMBER, FLAME), 4: (EMBER, FLAME, FAIR), 3: (SOUL_DARK, SOUL_LIGHT, RIME), 2: (STEEL, RIME, WHITE),
    1: (SOUL_LIGHT, RIME, WHITE),
}
CHUNK = [
    "....TTTTT...",
    "..TTTTTTTTT.",
    ".TTTTTTTTTTR",
    "LLTTTTTTTRRR",
    "LLLLLTTTRRRR",
    "LLLLLLLRRRRR",
    "LLLLLLLRRRR.",
    ".LLLLLLRRR..",
    "...LLLLR....",
]
# what each grade adds on top of the faces: pits (ink), glints (white), a sparkle after the outline
PITS = {9: [(4, 9), (10, 9), (6, 11), (8, 6)], 8: [(10, 9), (4, 10), (8, 6)], 7: [(10, 10), (5, 10)]}
GLINTS = {6: [(6, 5)], 5: [(6, 5), (7, 5)], 4: [(6, 5), (7, 5), (5, 6)], 3: [(6, 5), (7, 5), (5, 6), (11, 9)],
          2: [(6, 5), (7, 5), (5, 6), (11, 9), (3, 9)], 1: [(6, 5), (7, 5), (8, 5), (5, 6), (11, 9), (3, 9)]}
SPARKLE = {2: [(13, 2), (12, 3), (13, 3), (14, 3), (13, 4)],
           1: [(13, 1), (13, 2), (11, 3), (12, 3), (13, 3), (14, 3), (15, 3), (13, 4), (13, 5), (2, 13)]}


def material(n: int) -> np.ndarray:
    d, m, l = GRADE_RAMP[n]
    faces = masks_of(CHUNK, 2, 4)
    ic = Icon()
    ic.solid(faces["T"], l).solid(faces["L"], m).solid(faces["R"], d)
    # the light catches the top face's upper-left rim from grade 6 up
    if n <= 6:
        top = faces["T"]
        ys, xs = np.nonzero(top)
        for y, x in zip(ys, xs):
            if not top[y - 1, x] or not top[y, x - 1]:
                ic.img[y, x] = WHITE if n <= 3 else l
    for x, y in PITS.get(n, []):
        ic.img[y, x] = INK if n == 9 else d if d != DEEP else INK
    for x, y in GLINTS.get(n, []):
        ic.img[y, x] = WHITE
    out = ic.done()
    for x, y in SPARKLE.get(n, []):
        out[y, x] = WHITE
    return out


for _n in range(1, 10):
    add(G, f"material_{_n}", (lambda n=_n: material(n)))
