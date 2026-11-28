"""Milestone-4 essences and skills (tools/art/fam_icons_m4.py).

Warden forms are the base orb of icons/ossuary_knight and icons/ramhorn (same shape, ramp and emblem) inside a
rainbow rim: the orb's own edge, just inside the Ink outline, runs red, orange, pale gold, green, blue and violet
round the clock, with a white sparkle like the rainbow orbs' (Warden and Floor-Lord Essences). Floor-lord orbs are
black with a white core: Dread's core is a gaunt wolf skull, Abyss's a ring of teeth round a pit.
snowveil_skill is the snowveil skill icon drawn again under its own id.
"""

from __future__ import annotations

import math

import numpy as np

from . import skills  # noqa: F401  (registers snowveil)
from .essences import ESSENCES, base_mask, orb
from .kit import (DEEP, EMBER, FAIR, FLAME, ICE, INK, MAKERS, RAMPS, RIME, SLATE, SOUL_LIGHT, STEEL, VENOM, WHITE,
                  Icon, add, disc, poly, reg)

G = "m4_essences"

RAMPS.update({
    "M4_BLACK": (INK, DEEP, SLATE),
    "M4_GHOST": (SOUL_LIGHT, RIME, WHITE),
})
L = ("s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA k=SHADE "
     "h=BRASS z=IRONR p=CLOTH e=@ink x=WHITER y=@white q=SKIN t=SLAB n=STONE u=M4_GHOST j=M4_BLACK")

RAINBOW = [EMBER, FLAME, FAIR, VENOM, ICE, SOUL_LIGHT]  # clockwise from the top; no reserved colour
SPARKLE = [(14, 1), (13, 2), (14, 2), (15, 2), (14, 3)]


def _orb_mask(spec) -> np.ndarray:
    _ramp, _ec, extras, _emblem, opt = spec
    m = base_mask(opt.get("base", "disc"))
    for pts in extras:
        if len(pts) >= 3:
            m = m | poly(pts)
    return m


def rainbow_rim(img: np.ndarray, mask: np.ndarray, cx: float = 8.0, cy: float = 9.0) -> np.ndarray:
    """Recolour the mask's edge pixels (those touching the outside) by their angle round (cx, cy)."""
    out = img.copy()
    inner = mask.copy()
    inner[1:, :] &= mask[:-1, :]
    inner[:-1, :] &= mask[1:, :]
    inner[:, 1:] &= mask[:, :-1]
    inner[:, :-1] &= mask[:, 1:]
    edge = mask & ~inner
    ys, xs = np.nonzero(edge)
    for y, x in zip(ys, xs):
        a = math.degrees(math.atan2(x + 0.5 - cx, -(y + 0.5 - cy))) % 360  # 0 at the top, clockwise
        out[y, x] = RAINBOW[int(a // 60) % 6]
    return out


def warden(base: str):
    spec = ESSENCES[base]

    def make() -> np.ndarray:
        ramp, ec, extras, emblem, opt = spec
        img = orb(ramp, ec, extras, emblem, **{k: v for k, v in opt.items() if k != "sparkle"})
        img = rainbow_rim(img, _orb_mask(spec))
        for x, y in SPARKLE:
            img[y, x] = WHITE
        return img
    return make


add(G, "ossuary_knight_warden", warden("ossuary_knight"))
add(G, "ramhorn_warden", warden("ramhorn"))


# ---------------------------------------------------------------- floor-lord orbs: black, a white core
def lord_orb(extras, core: list[str], x0: int, y0: int) -> np.ndarray:
    m = disc(8, 9, 5)
    for pts in extras:
        m = m | poly(pts)
    ic = Icon().paint(m, (INK, DEEP, SLATE))
    for y, r in enumerate(core):
        for x, ch in enumerate(r):
            c = {"y": WHITE, "i": RIME, "e": INK, "s": STEEL, "v": SOUL_LIGHT}.get(ch)
            if c is not None:
                ic.img[y0 + y, x0 + x] = c
    ic.img[6, 4] = STEEL
    ic.img[5, 5] = STEEL
    ic.after(SPARKLE, WHITE)
    return ic.done()


add(G, "dread", lambda: lord_orb(
    [[(4.6, 6.5), (3.2, 0.8), (7, 5)], [(11.4, 6.5), (12.8, 0.8), (9, 5)]],   # gaunt ears
    ["iyyyyyi",
     "yeyyyey",
     "yvyyyvy",
     ".iyyyi.",
     "..yyy..",
     "..iyi..",
     "...e..."], 5, 6))
add(G, "abyss", lambda: lord_orb(
    [],
    [".iyyyi.",
     "iyeyeyi",
     "yeeeeey",
     "yeeeeey",
     "iyeyeyi",
     ".iyyyi."], 5, 6))

add(G, "snowveil_skill", MAKERS["snowveil"])

# ---------------------------------------------------------------- lord and Vampire skills
reg(G, "dread_howl", [           # Morrowgrim's head howling inside a ring of dread
    "....vvvv....",
    "..vv....vv..",
    ".v.k....k.v.",
    ".v.kk..kk.v.",
    "v..kkkkkk..v",
    "v..kkkkkk..v",
    "v...kkkk...v",
    "v...kbbk...v",
    ".v...bb...v.",
    ".v...bb...v.",
    "..vv....vv..",
    "....vvvv....",
], L + " k=DARKM x=@rime", post=["x..x", "....", "....", ".ee."], pox=6, poy=7)
reg(G, "inhale", [               # streaks pulled down into a black pit
    "x....x....x.",
    ".x...x...x..",
    "..x..x..x...",
    "x..x.x.x..x.",
    ".x.......x..",
    "..x.....x...",
    "............",
    "..tttttttt..",
    ".tjjjjjjjjt.",
    ".tjjjjjjjjt.",
    "..tttttttt..",
], L + " t=STONE", oy=3)
reg(G, "lantern_heart", [        # a small lantern whose glass is a heart of pale light
    ".....dd.....",
    "....d..d....",
    "....dddd....",
    ".uuu.dd.uuu.",
    "uuuuudduuuuu",
    "uyyuudduuuuu",
    "uyuuudduuuuu",
    ".uuuudduuuu.",
    "..uuudduuu..",
    "...uudduu...",
    "....uddu....",
    ".....dd.....",
], L, oy=2)
reg(G, "bottomless", [           # a boot still striding on an empty stamina bar
    "...www......",
    "...www......",
    "...www......",
    "...wwww.....",
    "...wwwwwww..",
    "..wwwwwwwww.",
    "..hhhhhhhhh.",
    "............",
    "gggggggggggg",
    "geeeeeeeeeeg",
    "gggggggggggg",
], L, post=["i", ".", "i", ".", "i"], oy=3, pox=2, poy=5)
reg(G, "undying_heart", [        # a cracked heart held shut by iron staples
    "..rrr..rrr..",
    ".rrrrrrerrr.",
    "rrrrrrerrrrr",
    "rrrrzzezrrrr",
    "rrrrrerrrrrr",
    ".rrrrerrrrr.",
    "..rrzzezrr..",
    "...rrrerr...",
    "....rerr....",
    ".....rr.....",
], L, oy=3)
