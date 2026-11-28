"""16x16 icons: essences, skills, actions, classes, torch and ration.

Each icon is drawn as a few filled masks. A mask is shaded with a three-colour ramp (dark, mid, light)
by one rule: pixels on its top-left edge take the light colour, pixels on its bottom-right edge the dark
one, everything else the mid colour. That puts the light on the top-left of every icon, and a 1 px INK
outline goes round the lot. Content stays inside the 14 px square the outline fits in (1 px margin).

    python tools/art/build_all.py icons
"""

from __future__ import annotations

import numpy as np

import pixel
from pixel import canvas, disc_mask, polygon_mask, shift
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON,
                   PINE, RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, Family)

S = 16

# ramps: dark, mid, light
BLADE = (STEEL, ICE, RIME)
DARK_METAL = (DEEP, SLATE, STEEL)
WOOD = (BARK, LEATHER, TAN)
BRASS = (LEATHER, TAN, FAIR)
GREEN = (PINE, GOBLIN, VENOM)
FROSTY = (STEEL, FROST, RIME)
SOUL = (DEEP, SOUL_DARK, SOUL_LIGHT)
STONE = (DEEP, SLATE, STEEL)
FLAMER = (BRICK, EMBER, FLAME)


# ---------------------------------------------------------------- masks
def A(rows: list[str], ox: int = 2, oy: int = 2) -> dict[str, np.ndarray]:
    """ASCII shapes: every distinct character except '.' becomes its own mask."""
    out: dict[str, np.ndarray] = {}
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                out.setdefault(ch, np.zeros((S, S), bool))[oy + y, ox + x] = True
    return out


def disc(cx: float, cy: float, r: float) -> np.ndarray:
    return disc_mask(S, S, cx, cy, r)


def poly(pts) -> np.ndarray:
    return polygon_mask(S, S, pts, ss=4)


def rect(x0: int, y0: int, x1: int, y1: int) -> np.ndarray:
    m = np.zeros((S, S), bool)
    m[y0:y1, x0:x1] = True
    return m


def ring(cx, cy, ro, ri) -> np.ndarray:
    return disc(cx, cy, ro) & ~disc(cx, cy, ri)


# ---------------------------------------------------------------- painting
class Icon:
    def __init__(self) -> None:
        self.img = canvas(S, S)
        self.union = np.zeros((S, S), bool)
        self.post: list[tuple[int, int, tuple]] = []

    def paint(self, mask: np.ndarray, ramp) -> "Icon":
        """Shade a mask: light on its top-left edge, dark on its bottom-right edge."""
        left_or_up_open = mask & (~shift(mask, 1, 0) | ~shift(mask, 0, 1))
        right_or_down_open = mask & (~shift(mask, -1, 0) | ~shift(mask, 0, -1))
        dark, mid, light = ramp
        self.img[mask] = mid
        self.img[right_or_down_open & ~left_or_up_open] = dark
        self.img[left_or_up_open & ~right_or_down_open] = light
        self.union |= mask
        return self

    def solid(self, mask: np.ndarray, colour) -> "Icon":
        self.img[mask] = colour
        self.union |= mask
        return self

    def dots(self, pts, colour) -> "Icon":
        for x, y in pts:
            self.img[y, x] = colour
            self.union[y, x] = True
        return self

    def after(self, pts, colour) -> "Icon":
        """Pixels drawn after the outline (no outline of their own), for sparkles and motion ticks."""
        self.post += [(x, y, colour) for x, y in pts]
        return self

    def done(self) -> np.ndarray:
        out = pixel.outline(self.img, INK)
        for x, y, c in self.post:
            out[y, x] = c
        return out


def _emblem(icon: Icon, rows: list[str], colour, x0: int, y0: int) -> None:
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch == "#":
                icon.img[y0 + y, x0 + x] = colour


# ---------------------------------------------------------------- essences
EMBLEMS = {
    "goblin": ["#...#", ".....", "#.#.#"],
    "goblin_slinger": ["#...#", ".#.#.", "..#..", "..#..", "..#.."],
    "razorhound": ["#####", ".###.", "..#.."],
    "yeti": ["..#..", "#.#.#", ".###.", "#.#.#", "..#.."],
    "hoarfang": ["#...#", "#...#", ".#.#.", "..#.."],
}
ORBS = {
    "goblin": ((GOBLIN, VENOM, RIME), PINE),
    "goblin_slinger": ((PINE, GOBLIN, VENOM), FAIR),
    "razorhound": ((DEEP, SLATE, STEEL), RIME),
    "yeti": ((STEEL, ICE, WHITE), STEEL),
    "hoarfang": ((DEEP, SOUL_DARK, SOUL_LIGHT), RIME),
}
# each essence has its own silhouette: ears, a hood, tall ears, fur tufts, a crown
EXTRAS = {
    "goblin": [[(4.5, 6), (1.2, 4), (4, 9.5)], [(11.5, 6), (14.8, 4), (12, 9.5)]],
    "goblin_slinger": [[(5, 5.5), (8, 1.2), (11, 5.5)]],
    "razorhound": [[(4.5, 7), (5, 1.5), (8.5, 5)], [(11.5, 7), (11, 1.5), (7.5, 5)]],
    "yeti": [[(4, 7.5), (1.2, 8.5), (4, 11)], [(12, 7.5), (14.8, 8.5), (12, 11)], [(6, 4.5), (8, 2), (10, 4.5)]],
    "hoarfang": [[(4.8, 6), (5.2, 1.8), (7.2, 5)], [(6.6, 5), (8, 1.2), (9.4, 5)], [(8.8, 5), (10.8, 1.8), (11.2, 6)]],
}


def essence(name: str) -> np.ndarray:
    ramp, ec = ORBS[name]
    m = disc(8, 9, 5)
    for pts in EXTRAS[name]:
        m = m | poly(pts)
    ic = Icon().paint(m, ramp)
    rows = EMBLEMS[name]
    y0 = 9 - len(rows) // 2 - (len(rows) % 2 == 0) * 0
    _emblem(ic, rows, ec, 6, y0)
    ic.img[7, 5] = WHITE
    ic.img[7, 6] = WHITE
    ic.img[8, 5] = WHITE
    return ic.done()


# ---------------------------------------------------------------- skills
def snare_trap() -> np.ndarray:
    ic = Icon().paint(ring(8, 8, 6, 3.7), DARK_METAL)
    ic.paint(disc(8, 8, 2), WOOD)
    for x, y in [(8, 4), (8, 11), (4, 8), (11, 8), (5, 5), (10, 5), (5, 10), (10, 10)]:
        pass
    # teeth: light points on the inner edge of the jaws
    ic.dots([(8, 5), (8, 10), (5, 8), (10, 8), (6, 6), (9, 6), (6, 9), (9, 9)], RIME)
    return ic.done()


def soft_step() -> np.ndarray:
    ic = Icon()
    foot = [".sss.", "sssss", "sssss", "sssss", ".sss.", "..ss.", ".sss.", ".sss."]
    ic.paint(A(foot, ox=7, oy=1)["s"], (STEEL, ICE, RIME))
    ic.paint(A(foot, ox=1, oy=5)["s"], (SLATE, STEEL, ICE))
    return ic.done()


def lunge() -> np.ndarray:
    ic = Icon()
    ic.paint(rect(2, 7, 9, 9), WOOD)
    ic.paint(poly([(8, 4.5), (13.5, 8), (8, 11.5)]), BLADE)
    ic.paint(rect(3, 5, 4, 6), (ICE, ICE, ICE)) if False else None
    ic.after([(1, 4), (2, 4), (3, 4), (1, 11), (2, 11), (4, 2), (5, 2)], ICE)
    return ic.done()


def frost_slam() -> np.ndarray:
    ic = Icon()
    ic.paint(rect(2, 11, 14, 13), STONE)
    ic.paint(poly([(8, 1.5), (10.5, 11), (5.5, 11)]), FROSTY)
    ic.paint(poly([(3.5, 5.5), (6, 11), (2, 11)]), FROSTY)
    ic.paint(poly([(12.5, 6), (14, 11), (10, 11)]), FROSTY)
    ic.after([(13, 3), (14, 4), (1, 2)], RIME)
    return ic.done()


def winter_howl() -> np.ndarray:
    ic = Icon()
    wolf = A([
        ".........###",
        "........####",
        ".......####.",
        "..#...####..",
        ".###.####...",
        ".#########..",
        "..#########.",
        "...########.",
        "...#######..",
        "....#####...",
        "....####....",
        "...######...",
    ], ox=2, oy=2)["#"]
    ic.paint(wolf, (SLATE, IRON, RIME))
    ic.dots([(8, 8)], INK)
    ys = np.arange(S)[:, None]
    xs = np.arange(S)[None, :]
    ic.paint(ring(4, 5, 4.6, 3.4) & (xs <= 4) & (ys <= 4), FROSTY)
    return ic.done()


def glacier_charge() -> np.ndarray:
    ic = Icon()
    ic.paint(poly([(5, 6), (7.5, 3), (13.5, 3), (11, 6)]), (ICE, RIME, WHITE))
    ic.paint(rect(5, 6, 11, 13), (STEEL, ICE, RIME))
    ic.paint(poly([(11, 6), (13.5, 3), (13.5, 10), (11, 13)]), (SLATE, STEEL, ICE))
    ic.dots([(7, 8), (8, 9), (8, 10), (9, 11)], FROST)
    ic.after([(1, 6), (2, 6), (3, 6), (1, 9), (2, 9), (1, 12), (2, 12), (3, 12)], ICE)
    return ic.done()


# ---------------------------------------------------------------- class actives
def shield_bash() -> np.ndarray:
    ic = Icon().paint(disc(6.5, 9, 5.5), (SLATE, STEEL, ICE))
    ic.paint(disc(6.5, 9, 3), BRASS)
    ic.paint(disc(6.5, 9, 1), (ICE, RIME, WHITE))
    ic.after([(12, 2), (12, 3), (12, 4), (10, 3), (11, 3), (13, 3), (14, 3), (10, 1), (14, 5), (14, 1), (10, 5)], WHITE)
    return ic.done()


def sidestep() -> np.ndarray:
    ic = Icon()
    ic.paint(poly([(1.5, 3), (5, 3), (9, 8), (5, 13), (1.5, 13), (5.5, 8)]), (SLATE, STEEL, ICE))
    ic.paint(poly([(7, 3), (10.5, 3), (14.5, 8), (10.5, 13), (7, 13), (11, 8)]), BLADE)
    return ic.done()


def seg(p0, p1, r: float = 0.6) -> np.ndarray:
    yy, xx = np.mgrid[0:S, 0:S]
    px_, py_ = xx + 0.5, yy + 0.5
    vx, vy = p1[0] - p0[0], p1[1] - p0[1]
    t = np.clip(((px_ - p0[0]) * vx + (py_ - p0[1]) * vy) / (vx * vx + vy * vy), 0, 1)
    return np.hypot(px_ - (p0[0] + t * vx), py_ - (p0[1] + t * vy)) <= r


def pinning_shot() -> np.ndarray:
    ic = Icon()
    ic.paint(rect(2, 12, 14, 14), WOOD)
    ic.paint(seg((3.5, 2.5), (10, 9), 0.75), WOOD)
    ic.paint(poly([(9.8, 7.2), (12, 12), (7.2, 9.8)]), BLADE)
    ic.paint(poly([(2, 2), (4.5, 2), (6.5, 4), (4, 4)]), (STEEL, ICE, RIME))
    ic.paint(poly([(2, 2), (2, 4.5), (4, 6.5), (4, 4)]), (STEEL, ICE, RIME))
    ic.after([(5, 11), (11, 11), (4, 10), (12, 10), (13, 9)], VENOM)
    return ic.done()


# ---------------------------------------------------------------- actions
def attack() -> np.ndarray:
    m = A([
        ".....bb.....",
        "....bbbb....",
        "....bbbb....",
        "....bbbb....",
        "....bbbb....",
        "....bbbb....",
        "....bbbb....",
        "..gggggggg..",
        ".....hh.....",
        ".....hh.....",
        ".....hh.....",
        "....pppp....",
    ])
    return Icon().paint(m["b"], BLADE).paint(m["g"], BRASS).paint(m["h"], WOOD).paint(m["p"], BRASS).done()


def heavy() -> np.ndarray:
    m = A([
        "..bbbb.hh...",
        ".bbbbbbhh...",
        "bbbbbbbhh...",
        "bbbbbbbhh...",
        ".bbbbbbhh...",
        "..bbbb.hh...",
        ".......hh...",
        ".......hh...",
        ".......hh...",
        ".......hh...",
        ".......hh...",
        "......pppp..",
    ], ox=3)
    return Icon().paint(m["b"], BLADE).paint(m["h"], WOOD).paint(m["p"], BRASS).done()


def roll() -> np.ndarray:
    ic = Icon()
    arc = ring(8, 8.5, 5.8, 3.6)
    gap = poly([(8, 8.5), (7, 0), (16, 0), (16, 6)])
    ic.paint(arc & ~gap, BLADE)
    ic.paint(poly([(9, 1.5), (14, 4.8), (9.5, 8)]), (STEEL, ICE, RIME))
    return ic.done()


# ---------------------------------------------------------------- classes
def vanguard() -> np.ndarray:
    ic = Icon()
    ic.paint(poly([(2, 2), (14, 2), (14, 8), (8, 14.5), (2, 8)]), (SLATE, STEEL, ICE))
    ic.paint(poly([(8, 4), (12, 4), (12, 8), (8, 12.5)]), (DEEP, SLATE, STEEL))
    ic.paint(rect(7, 3, 9, 12), BRASS)
    return ic.done()


def striker() -> np.ndarray:
    m = A([
        "bb........bb",
        ".bb......bb.",
        "..bb....bb..",
        "...bb..bb...",
        "....bbbb....",
        ".....gg.....",
        "....gggg....",
        "...hh..hh...",
        "..hh....hh..",
        ".hh......hh.",
        "pp........pp",
    ])
    ic = Icon().paint(m["b"], BLADE).paint(m["g"], BRASS).paint(m["h"], WOOD).paint(m["p"], BRASS)
    return ic.done()


def ranger() -> np.ndarray:
    ic = Icon()
    xs = np.arange(S)[None, :]
    bow = ring(10, 8, 6.5, 4.8) & (xs <= 9)
    ic.paint(bow, WOOD)
    ic.paint(rect(10, 2, 11, 14), (ICE, ICE, ICE))
    ic.paint(rect(4, 8, 14, 9), WOOD)
    ic.paint(poly([(12, 6.5), (14.5, 8.5), (12, 10.5)]), BLADE)
    return ic.done()


# ---------------------------------------------------------------- items
def torch() -> np.ndarray:
    m = A([
        ".....f......",
        "....ff......",
        "...fffe.....",
        "...ffllf....",
        "..ffllllf...",
        "..fllllle...",
        "..fflllfe...",
        "...ffffe....",
        "....hhhh....",
        ".....bb.....",
        ".....bb.....",
        ".....bb.....",
    ], ox=2)
    ic = Icon().paint(m["f"] | m["e"], FLAMER)
    ic.paint(m["l"], (FLAME, LANTERN, LANTERN))
    ic.paint(m["h"], (MAROON, BRICK, EMBER))
    ic.paint(m["b"], WOOD)
    return ic.done()


def ration() -> np.ndarray:
    ic = Icon()
    ic.paint(poly([(2, 5), (4, 3), (12, 3), (14, 5), (14, 11), (2, 11)]), BRASS)
    ic.dots([(5, 6), (6, 5), (8, 6), (9, 5), (11, 6), (12, 5)], LEATHER)
    ic.paint(rect(2, 9, 14, 12), (STEEL, ICE, RIME))
    ic.dots([(7, 10), (8, 10)], LEATHER)
    return ic.done()


ICONS = {
    "goblin": lambda: essence("goblin"),
    "goblin_slinger": lambda: essence("goblin_slinger"),
    "razorhound": lambda: essence("razorhound"),
    "yeti": lambda: essence("yeti"),
    "hoarfang": lambda: essence("hoarfang"),
    "snare_trap": snare_trap,
    "soft_step": soft_step,
    "lunge": lunge,
    "frost_slam": frost_slam,
    "winter_howl": winter_howl,
    "glacier_charge": glacier_charge,
    "shield_bash": shield_bash,
    "sidestep": sidestep,
    "pinning_shot": pinning_shot,
    "attack": attack,
    "heavy": heavy,
    "roll": roll,
    "vanguard": vanguard,
    "striker": striker,
    "ranger": ranger,
    "torch": torch,
    "ration": ration,
}
GROUPS = [
    ("Essences", ["goblin", "goblin_slinger", "razorhound", "yeti", "hoarfang"]),
    ("Essence skills", ["snare_trap", "soft_step", "lunge", "frost_slam", "winter_howl", "glacier_charge"]),
    ("Class actives and actions", ["shield_bash", "sidestep", "pinning_shot", "attack", "heavy", "roll"]),
    ("Classes and items", ["vanguard", "striker", "ranger", "torch", "ration"]),
]


def make_all() -> dict[str, np.ndarray]:
    return {k: f() for k, f in ICONS.items()}


def build() -> dict:
    from sheet import Sheet
    from style import SLATE as PANEL

    icons = make_all()
    fam = Family("icons")
    for k, img in icons.items():
        fam.single(img, "icons", k, pivot=(8, 8))
    fam.write()

    s = Sheet("icons", width=1200)
    for title, keys in GROUPS:
        s.title(title)
        for k in keys:
            s.add(icons[k], k, k=6)
        s.newline()
        for k in keys:
            s.add(icons[k], None, k=1, gap=4)
            s.add(icons[k], None, k=1, bg=PANEL, gap=4)
            s.add(icons[k], None, k=3, gap=8)
        s.newline()
    # the silhouette test: every icon filled black
    s.title("silhouettes at 3x")
    for k, img in icons.items():
        sil = img.copy()
        sil[sil[..., 3] > 0] = (255, 255, 255, 255)
        s.add(sil, None, k=3, gap=6)
    s.newline()
    # in a row, the way the hotbar shows them
    s.title("a hotbar")
    row = canvas(16 * 8 + 9 * 4 + 4, 24, DEEP)
    for i, k in enumerate(["attack", "heavy", "roll", "shield_bash", "sidestep", "pinning_shot", "torch", "ration"]):
        pixel.rect(row, 4 + i * 20, 2, 4 + i * 20 + 18, 22, SLATE)
        pixel.blend(row, icons[k], 5 + i * 20, 4)
    s.add(row, None, k=3)
    return {"files": [s.save()]}


if __name__ == "__main__":
    print(build())
