"""Tiles: the Lantern Caves and Rimehollow atlases, Floor 1's four zone atlases, the Rimehollow pillar and brazier.

    python tools/art/build_all.py tiles

Output (game/assets/sprites/tiles/):
    lantern_caves_atlas.png  + .json   40 tiles of 16x16, 8 columns x 5 rows
    rimehollow_atlas.png     + .json
    lantern_caves_<zone>_atlas.png + .json   north, east, south, west: the cave's layout, each zone's stone
    rimehollow_pillar.png              3 frames of 16x32: whole, cracked, broken
    rimehollow_brazier.png             3 frames of 16x24: lit_0, lit_1 (flicker), unlit

View: three-quarter top-down. A wall mass is drawn as rows of wall_top with, in its southmost
row (the row whose south neighbour is floor), a wall_face. Overlay tiles (corners, notches,
shadows) have transparent pixels: draw floor first, then the piece.

Atlas cells (col, row), same layout in both atlases:
    row 0  floor_0 floor_1 floor_2 floor_3 floor_rubble_0 floor_rubble_1 floor_detail_0 floor_detail_1
    row 1  wall_top_0 wall_top_1 wall_top_2 wall_face_0 wall_face_1 wall_face_crack wall_face_detail wall_top_detail
    row 2  outer_tl outer_tr outer_bl outer_br inner_tl inner_tr inner_bl inner_br
    row 3  edge_n edge_e wall_top_deep edge_w floor_shadow_s floor_shadow_e floor_shadow_se floor_dark
    row 4  doorway_open doorway_closed portal_floor_0 portal_floor_1 crystal_3 crystal_5 spike pebbles (snow_drift)
"""

from __future__ import annotations

import json

import numpy as np

import pixel
from pixel import (blend, canvas, clean_orphans, disc_mask, ellipse_mask, fbm, outline, palette_map,
                   poisson_torus, polygon_mask, rect, rng, scale, shift, tile)
from sheet import Sheet
import style
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON, PINE,
                   RIME, SHADOW, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, SPRITES)

T = 16
OUT = SPRITES / "tiles"

CELLS = [
    "floor_0", "floor_1", "floor_2", "floor_3", "floor_rubble_0", "floor_rubble_1", "floor_detail_0", "floor_detail_1",
    "wall_top_0", "wall_top_1", "wall_top_2", "wall_face_0", "wall_face_1", "wall_face_crack", "wall_face_detail", "wall_top_detail",
    "outer_tl", "outer_tr", "outer_bl", "outer_br", "inner_tl", "inner_tr", "inner_bl", "inner_br",
    "edge_n", "edge_e", "wall_top_deep", "edge_w", "floor_shadow_s", "floor_shadow_e", "floor_shadow_se", "floor_dark",
    "doorway_open", "doorway_closed", "portal_floor_0", "portal_floor_1", "crystal_3", "crystal_5", "spike", "pebbles",
]

ROLES = {
    "floor_0": "floor variant; all floor tiles are seamless with each other and with themselves",
    "floor_1": "floor variant with pebbles", "floor_2": "floor variant with a crack", "floor_3": "floor variant, patchy",
    "floor_rubble_0": "floor with fallen rock", "floor_rubble_1": "floor with fallen rock",
    "floor_detail_0": "floor with a light pool (cave) or frozen puddle (rimehollow)", "floor_detail_1": "floor with a long crack",
    "wall_top_0": "wall top, interior; seamless", "wall_top_1": "wall top, interior; seamless", "wall_top_2": "wall top, interior; seamless",
    "wall_face_0": "south-facing wall face, 16 px tall, tiles along x", "wall_face_1": "wall face variant",
    "wall_face_crack": "wall face with a crack", "wall_face_detail": "wall face with crystals (cave) or icicles (rimehollow)",
    "wall_top_detail": "wall top with crystal growth (cave) or snow cap (rimehollow)",
    "outer_tl": "wall top, floor to the north and west (rounded corner)", "outer_tr": "wall top, floor to the north and east",
    "outer_bl": "wall face, floor to the west (end of a face run)", "outer_br": "wall face, floor to the east",
    "inner_tl": "wall top whose only floor neighbour is diagonal north-west", "inner_tr": "diagonal north-east",
    "inner_bl": "diagonal south-west", "inner_br": "diagonal south-east",
    "edge_n": "wall top, floor to the north", "edge_e": "wall top, floor to the east", "edge_w": "wall top, floor to the west",
    "wall_top_deep": "wall top, shaded, for the interior of thick walls",
    "floor_shadow_s": "overlay for floor just south of a wall face (top band)", "floor_shadow_e": "overlay for floor just east of a wall (left band)",
    "floor_shadow_se": "overlay for both", "floor_dark": "dark floor for unlit regions",
    "doorway_open": "doorway in a wall face; passable", "doorway_closed": "doorway, closed (grate or ice gate)",
    "portal_floor_0": "portal ring, frame 0 of 2", "portal_floor_1": "portal ring, frame 1 of 2",
    "crystal_3": "prop on transparent: three-point cluster", "crystal_5": "prop on transparent: five-point cluster",
    "spike": "prop on transparent: stalagmite or ice spike", "pebbles": "prop on transparent: pebbles or a snow drift",
}


# ---------------------------------------------------------------- themes
CAVE = dict(
    key="lantern_caves", label="Lantern Caves",
    floor=[INK, DEEP, SLATE, STEEL, ICE], fw=[.0, .70, .25, .05, 0.0], fwd=[.15, .70, .15, 0.0, 0.0], fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0],
    floor_dark=[INK, DEEP, SLATE, STEEL, ICE],
    top=[MAROON, BARK, LEATHER, TAN], face=[INK, MAROON, BARK, LEATHER], lip=TAN,
    glow=[BARK, LEATHER, TAN], spark=EMBER,
    crystal=(EMBER, FLAME, LANTERN, WHITE), rock=(MAROON, BARK, LEATHER, TAN),
)
RIME_T = dict(
    key="rimehollow", label="Rimehollow",
    floor=[SLATE, STEEL, ICE, RIME, WHITE], fw=[.0, .0, .12, .58, .30], fwd=[.0, .06, .32, .50, .12], fcells=[8, 4], fwt=[1.0, 0.7],
    floor_dark=[SLATE, STEEL, ICE, RIME, WHITE],
    top=[DEEP, SLATE, STEEL, ICE], face=[INK, DEEP, SLATE, STEEL], lip=ICE,
    glow=[STEEL, ICE, RIME], spark=WHITE,
    crystal=(STEEL, ICE, RIME, WHITE), rock=(SLATE, STEEL, ICE, RIME),
)



def _zone(key: str, label: str, **over) -> dict:
    """A zone of Floor 1 (the compass rose's four, T-049): the cave's floor with its own stone and crystal."""
    t = dict(CAVE)
    t.update(key=key, label=label, base="lantern_caves", **over)
    return t


# Floor 1's zones, each its own look (Floor 1 - The Lantern Caves: the goblins' north, the beasts'
# east, the fey south, the undead west). The floor ramp stays the cave's, so telegraphs read the same
# everywhere; walls, lips, rock and crystals change. The centre and the outer edge use the cave itself.
CAVE_ZONES = [
    _zone("lantern_caves_north", "Lantern Caves, north: the goblins' warrens",
          top=[MAROON, BRICK, LEATHER, TAN], face=[INK, MAROON, BRICK, LEATHER], lip=FAIR,
          glow=[BRICK, LEATHER, TAN], spark=FLAME, rock=(MAROON, BRICK, LEATHER, TAN)),
    _zone("lantern_caves_east", "Lantern Caves, east: the beasts' dens",
          top=[PINE, BARK, GOBLIN, TAN], face=[INK, PINE, BARK, GOBLIN], lip=VENOM,
          glow=[PINE, GOBLIN, VENOM], spark=VENOM, crystal=(PINE, GOBLIN, VENOM, WHITE), rock=(PINE, BARK, GOBLIN, TAN)),
    _zone("lantern_caves_south", "Lantern Caves, south: the fey hollows",
          top=[DEEP, SOUL_DARK, STEEL, SOUL_LIGHT], face=[INK, DEEP, SOUL_DARK, STEEL], lip=SOUL_LIGHT,
          glow=[SOUL_DARK, SOUL_LIGHT, RIME], spark=SOUL_LIGHT, crystal=(SOUL_DARK, SOUL_LIGHT, RIME, WHITE),
          rock=(DEEP, SOUL_DARK, STEEL, SOUL_LIGHT)),
    _zone("lantern_caves_west", "Lantern Caves, west: the undead barrows",
          top=[DEEP, SLATE, IRON, RIME], face=[INK, DEEP, SLATE, IRON], lip=RIME,
          glow=[SLATE, IRON, RIME], spark=ICE, crystal=(DEEP, STEEL, ICE, WHITE), rock=(DEEP, SLATE, IRON, RIME)),
]


def _cave(th) -> bool:
    return th.get("base", th["key"]) == "lantern_caves"


def _rime(th) -> bool:
    return th["key"] == "rimehollow"


# ---------------------------------------------------------------- noise helpers
def rank01(f: np.ndarray) -> np.ndarray:
    flat = f.ravel()
    r = flat.argsort(kind="stable").argsort(kind="stable") / (flat.size - 1)
    return r.reshape(f.shape)


def to_levels(f: np.ndarray, weights) -> np.ndarray:
    cum = np.cumsum(weights) / sum(weights)
    return np.searchsorted(cum[:-1], rank01(f), side="right")


def aniso(w, h, gx, gy, seed) -> np.ndarray:
    """Tileable value noise with gx x gy lattice cells."""
    g = rng(seed)
    lat = g.random((gy, gx))
    ys = np.arange(h) * gy / h
    xs = np.arange(w) * gx / w
    y0, x0 = np.floor(ys).astype(int), np.floor(xs).astype(int)
    fy, fx = ys - y0, xs - x0
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a = lat[np.ix_(y0 % gy, x0 % gx)]
    b = lat[np.ix_(y0 % gy, (x0 + 1) % gx)]
    c = lat[np.ix_((y0 + 1) % gy, x0 % gx)]
    d = lat[np.ix_((y0 + 1) % gy, (x0 + 1) % gx)]
    top = a + (b - a) * fx[None, :]
    bot = c + (d - c) * fx[None, :]
    return top + (bot - top) * fy[:, None]


def worley(w, h, pts):
    yy, xx = np.mgrid[0:h, 0:w] + 0.5
    ds = []
    for (qx, qy) in pts:
        dx = np.abs(xx - qx)
        dx = np.minimum(dx, w - dx)
        dy = np.abs(yy - qy)
        dy = np.minimum(dy, h - dy)
        ds.append(np.hypot(dx, dy))
    d = np.stack(ds)
    order = np.sort(d, axis=0)
    return order[0], order[1], np.argmin(d, axis=0)


def crack_path(idx, g, x, y, length, val, dx_bias=0.0, wrap=True):
    """Random-walk crack that mostly heads down-right."""
    h, w = idx.shape
    for _ in range(length):
        if wrap:
            idx[y % h, x % w] = val
        elif 0 <= x < w and 0 <= y < h:
            idx[y, x] = val
        r = g.random()
        if r < 0.45:
            x += 1
        elif r < 0.9:
            y += 1
        else:
            x += 1
            y += 1
        if dx_bias and g.random() < dx_bias:
            x += 1
    return idx


# ---------------------------------------------------------------- floors
def floor_idx(th, seed, kind="plain", dark=False) -> np.ndarray:
    f = fbm(T, T, th["fcells"], th["fwt"], seed)
    idx = to_levels(f, th["fwd"] if dark else th["fw"])
    idx = clean_orphans(idx, True, 2)
    g = rng(seed + 77)
    if kind == "pebbles":
        for (x, y) in poisson_torus(T, T, 7.5, seed + 3)[:3]:
            x, y = int(x), int(y)
            idx[y % T, x % T] = 3
            idx[y % T, (x + 1) % T] = 2
            idx[(y + 1) % T, (x + 1) % T] = 0
    elif kind == "crack":
        crack_path(idx, g, int(g.integers(0, 5)), int(g.integers(0, 5)), 11, 0)
    elif kind == "patchy":
        p = fbm(T, T, [8, 4], [1.0, 0.6], seed + 9)
        lo = p < 0.22
        idx = np.where(lo, np.maximum(idx - 1, 0), idx)
        idx = clean_orphans(idx, True, 2)
    elif kind == "speck":
        for (x, y) in poisson_torus(T, T, 5.5, seed + 4)[:4]:
            idx[int(y) % T, int(x) % T] = 5
    return idx


def floor_rgba(th, seed, kind="plain", dark=False) -> np.ndarray:
    idx = floor_idx(th, seed, kind, dark)
    ramp = th["floor"] + [th["spark"]]
    return palette_map(idx, ramp)


def rock(img, cx, cy, rx, ry, ramp):
    h, w = img.shape[:2]
    m = ellipse_mask(w, h, cx, cy, rx, ry)
    img[m] = ramp[1]
    lit = m & ~shift(m, 1, 1)
    dk = m & ~shift(m, -1, -1)
    img[lit & ~dk] = ramp[2]
    img[dk] = ramp[0]
    return img


def with_props(base, layer):
    """Stamp a transparent prop layer (with its own ink outline) over an opaque tile."""
    lay = outline(layer, INK)
    return style.stamp(base.copy(), lay)


def floor_rubble(th, seed, variant):
    base = floor_rgba(th, seed)
    layer = canvas(T, T)
    g = rng(seed + 5)
    spots = [(4.5, 5.5, 2.5, 2.0), (10.5, 9.5, 3.0, 2.5), (6.5, 11.5, 1.8, 1.5)] if variant == 0 else \
            [(10.5, 4.5, 2.2, 1.8), (5.5, 9.5, 3.0, 2.5), (12.0, 12.0, 1.5, 1.4), (3.0, 3.5, 1.4, 1.3)]
    for (cx, cy, rx, ry) in spots:
        rock(layer, cx, cy, rx, ry, th["rock"] if _cave(th) else (SLATE, STEEL, ICE, RIME))
    return with_props(base, layer)


def floor_detail(th, seed, which):
    base = floor_rgba(th, seed)
    ramp = th["floor"]
    if which == 1:
        g = rng(seed + 12)
        idx = floor_idx(th, seed)
        for i in range(2):
            crack_path(idx, g, 0 + i * 3, 2 + i * 6, 18, 0, wrap=True)
        # lit lower edge of the crack
        return palette_map(idx, ramp + [th["spark"]])
    img = base.copy()
    if _cave(th):
        yy, xx = np.mgrid[0:T, 0:T]
        d = np.hypot(xx - 7.5, yy - 7.5)
        b = pixel.bayer(T, T)
        pool = [BARK, LEATHER, TAN]
        inner = d < 2.6
        mid = (d >= 2.6) & (d < 4.4)
        outer = (d >= 4.4) & (d < 6.6) & (b < 0.5)
        img[outer] = pool[0]
        img[mid & (b < 0.85)] = pool[1]
        img[mid & (b >= 0.85)] = pool[0]
        img[inner] = pool[2]
        for (x, y) in [(7, 7), (8, 8)]:
            img[y, x] = LANTERN
        img[6, 7] = FLAME
    else:
        m = ellipse_mask(T, T, 7.8, 8.2, 5.6, 4.0)
        img[m] = STEEL
        inner = pixel.erode(m)
        img[inner] = ICE
        img[inner & ~shift(inner, 1, 1)] = RIME
        core = pixel.erode(inner)
        img[core & ~shift(core, 1, 1)] = WHITE
        img[6, 5] = WHITE
        img[10, 10] = WHITE
    return img


# ---------------------------------------------------------------- walls
def wall_top_idx(th, seed, snow=False) -> np.ndarray:
    pts = poisson_torus(T, T, 5.2, seed)
    f1, f2, pid = worley(T, T, pts)
    base = np.where(pid % 3 == 0, 2, 1)
    crack = (f2 - f1) < 0.95
    idx = np.where(crack, 0, base)
    nb = np.roll(idx == 0, 1, 0) | np.roll(idx == 0, 1, 1)
    idx = np.where(~crack & nb & (base == 1), 2, idx)
    idx = np.where(~crack & nb & (base == 2), 3, idx)
    g = rng(seed + 31)
    spk = g.random((T, T))
    idx = np.where((spk > 0.93) & ~crack, np.minimum(idx + 1, 3), idx)
    idx = clean_orphans(idx, True, 2)
    return idx


def wall_top(th, seed, snow=False, deep=False):
    idx = wall_top_idx(th, seed)
    ramp = list(th["top"])
    img = palette_map(idx, ramp)
    if deep:
        img = palette_map(np.maximum(idx - 1, 0), ramp)
    if snow:
        s = fbm(T, T, [8, 4, 2], [1.0, 0.6, 0.3], seed + 5)
        m = s > 0.66
        m = ~clean_orphans((~m).astype(int), True, 2).astype(bool)
        img[m] = RIME
        edge = m & ~shift(m, 1, 1)
        img[edge] = WHITE
        sh = m & ~shift(m, -1, -1) & ~edge
        img[sh] = ICE
    return img


def wall_face(th, seed, crack=False, extra=None):
    g = rng(seed)
    ramp = th["face"]
    while True:
        widths = [int(g.choice([3, 4, 5])) for _ in range(6)]
        c = np.cumsum(widths)
        k = int(np.searchsorted(c, T))
        if k < len(c) and c[k] == T:
            widths = widths[:k + 1]
            break
    idx = np.zeros((T, T), int)
    x = 0
    for wd in widths:
        base = int(g.choice([1, 2]))
        cols = slice(x, x + wd)
        idx[:, cols] = base
        for _ in range(2):
            ys = int(g.integers(3, 12))
            idx[ys:ys + int(g.integers(2, 5)), cols] += int(g.choice([-1, 1]))
        idx[:, x] += 1
        idx[:, x + wd - 1] -= 1
        x += wd
    idx[13:15, :] -= 1
    idx[2, :] = 3  # lit lip under the top edge
    idx[3, :] = np.minimum(idx[3, :], 1)  # overhang shadow
    idx = np.clip(idx, 0, 3)
    idx = clean_orphans(idx, True, 2)
    if crack:
        x = int(g.integers(5, 9))
        for y in range(4, 14):
            idx[y, x] = 0
            if g.random() < 0.4:
                x += int(g.choice([-1, 1]))
                idx[y, x] = 0
    img = palette_map(idx, list(ramp))
    img[0, :] = INK
    img[1, :] = ramp[1]
    img[2, :] = th["lip"] if _rime(th) else ramp[3]
    img[3, :] = np.where((idx[3, :] == 1)[:, None], np.array(ramp[1]), img[3, :])
    return img


def cut_corner(m, corner, r):
    h, w = m.shape
    yy, xx = np.mgrid[0:r, 0:r] + 0.5
    cutm = (xx - r) ** 2 + (yy - r) ** 2 > r * r  # for top-left
    c = np.zeros((h, w), bool)
    c[:r, :r] = cutm
    if corner in ("tr", "br"):
        c = c[:, ::-1]
    if corner in ("bl", "br"):
        c = c[::-1, :]
    return m & ~c


def cut_notch(m, corner, r):
    h, w = m.shape
    yy, xx = np.mgrid[0:r, 0:r] + 0.5
    c = np.zeros((h, w), bool)
    c[:r, :r] = (xx * xx + yy * yy) < r * r
    if corner in ("tr", "br"):
        c = c[:, ::-1]
    if corner in ("bl", "br"):
        c = c[::-1, :]
    return m & ~c


def piece(raw, floor=(), rounds=(), notches=(), hi=WHITE, lo=INK):
    """Cut an opaque wall tile to its outline: floor sides get an Ink edge, a lit lip (N, W) or shade (S, E)."""
    m = np.ones((T, T), bool)
    for c in rounds:
        m = cut_corner(m, c, 3)
    for c in notches:
        m = cut_notch(m, c, 4)
    P = np.pad(m, 1, constant_values=True)
    for s in floor:
        if s == "N":
            P[0, :] = False
        elif s == "S":
            P[-1, :] = False
        elif s == "W":
            P[:, 0] = False
        elif s == "E":
            P[:, -1] = False
    nb = P[0:T, 1:T + 1] & P[2:T + 2, 1:T + 1] & P[1:T + 1, 0:T] & P[1:T + 1, 2:T + 2]
    ink = m & ~nb
    out = raw.copy()
    out[~m] = 0
    out[ink] = INK
    lit = m & ~ink & (shift(ink, 0, 1) | shift(ink, 1, 0))
    dk = m & ~ink & ~lit & (shift(ink, 0, -1) | shift(ink, -1, 0))
    out[lit] = hi
    out[dk] = lo
    return out


def doorway(th, seed, closed):
    img = wall_face(th, seed)
    ramp = th["face"]
    hi = th["lip"]
    yy, xx = np.mgrid[0:T, 0:T]
    op = (xx >= 3) & (xx <= 12) & (yy >= 4)
    op &= ~(((xx == 3) | (xx == 12)) & (yy == 4))
    fr = (xx >= 1) & (xx <= 14) & (yy >= 2) & ~op
    fr &= ~(((xx == 1) | (xx == 14)) & (yy == 2))
    img[fr] = ramp[2] if _cave(th) else STEEL
    img[fr & ((xx <= 2) | (yy <= 3))] = hi
    img[fr & (yy == 2)] = WHITE if _rime(th) else TAN
    img[fr & (xx >= 13)] = ramp[1] if _cave(th) else SLATE
    img[op] = INK
    if not closed:
        img[op & (yy >= 6) & (yy <= 11) & (xx >= 4) & (xx <= 11)] = DEEP
        img[op & (yy >= 8) & (yy <= 11) & (xx >= 5) & (xx <= 10)] = SLATE if _cave(th) else STEEL
        img[op & (yy >= 13)] = STEEL if _cave(th) else RIME
        img[op & (yy == 12)] = DEEP
        img[op & (yy == 13) & (xx >= 4) & (xx <= 11)] = ICE if _cave(th) else WHITE
    elif _cave(th):
        img[op] = BARK
        for x in (5, 7, 9, 11):
            img[op & (xx == x)] = MAROON
        for x in (4, 6, 8, 10):
            img[op & (xx == x)] = LEATHER
        for y in (6, 12):
            img[op & (yy == y)] = IRON
            img[op & (yy == y + 1)] = SLATE
        for (x, y) in [(4, 6), (11, 6), (4, 12), (11, 12)]:
            img[y, x] = RIME
        img[9, 10] = TAN
        img[10, 10] = TAN
    else:
        img[op] = ICE
        for x in (5, 8, 11):
            img[op & (xx == x)] = STEEL
        img[op & (xx <= 4)] = RIME
        img[op & (yy >= 14)] = STEEL
        for y in (6, 12):
            img[op & (yy == y)] = SLATE
            img[op & (yy == y + 1)] = STEEL
        for (x, y) in [(4, 5), (4, 6), (6, 9), (7, 10), (7, 9)]:
            img[y, x] = WHITE
        for (x, y) in [(9, 8), (10, 9), (10, 10)]:
            img[y, x] = WHITE
        img[9, 10] = SLATE
    img[0, :] = INK
    img[15, :] = INK
    return img


def portal(th, seed, frame):
    img = floor_rgba(th, seed)
    yy, xx = np.mgrid[0:T, 0:T]
    d = np.hypot(xx - 7.5, yy - 7.5)
    ringm = (d >= 5.2) & (d < 7.4)
    img[d < 5.2] = SOUL_DARK if frame == 0 else SOUL_DARK
    img[ringm] = SOUL_DARK
    img[(d < 4.2)] = th["floor"][0] if _cave(th) else SLATE
    img[(d < 4.2) & (d >= 2.6)] = SOUL_DARK
    img[(d < 2.6)] = SOUL_LIGHT if frame == 1 else SOUL_DARK
    img[7:9, 7:9] = WHITE if frame == 1 else SOUL_LIGHT
    # runes on the ring: eight ticks, alternate set lights up per frame
    ticks = [(7, 1), (8, 1), (14, 7), (14, 8), (7, 14), (8, 14), (1, 7), (1, 8), (3, 3), (12, 3), (3, 12), (12, 12)]
    for i, (x, y) in enumerate(ticks):
        img[y, x] = SOUL_LIGHT if (i // 2 + frame) % 2 == 0 else SOUL_DARK
    img[ringm & shift(ringm, 1, 1) & ~shift(ringm, 2, 2)] = SOUL_LIGHT if frame == 1 else SOUL_DARK
    return img


def shadow_tile(kind):
    img = canvas(T, T)
    b = pixel.bayer(T, T, 2)
    if kind in ("s", "se"):
        img[0:4, :] = SHADOW
        img[4, :][::2] = SHADOW
        img[5, :][1::4] = SHADOW
    if kind in ("e", "se"):
        img[:, 0:3] = SHADOW
        img[:, 3][::2] = SHADOW
        img[:, 4][1::4] = SHADOW
    return img


# ---------------------------------------------------------------- props
def poly_fill(img, pts, colour, ss=4):
    m = polygon_mask(img.shape[1], img.shape[0], pts, ss=ss)
    img[m] = colour
    return m


def crystal(img, cx, by, w, h, lean, ramp):
    """Straight-sided prism with a chisel tip: left facet lit, right facet shaded, glints on the left edge and tip."""
    x0, x1 = cx - w / 2, cx + w / 2
    ty = by - h
    body = [(x0, by), (x0, ty + 1.5 + (lean > 0)), (x0 + w * 0.35, ty), (x1 - w * 0.1, ty + (0 if lean <= 0 else 1) + 0.5),
            (x1, ty + 1.5 + (lean <= 0)), (x1, by)]
    poly_fill(img, body, ramp[1])
    mid = x0 + w * 0.55
    left = [(x0, by), (x0, ty + 1.5 + (lean > 0)), (x0 + w * 0.35, ty), (mid, ty + 0.6), (mid, by)]
    poly_fill(img, left, ramp[2])
    poly_fill(img, [(x0, by - 1.0), (x1, by - 1.0), (x1, by), (x0, by)], ramp[0], ss=1)
    xi = int(round(x0 + 0.5))
    for y in range(int(ty) + 3, int(by) - 1):
        if 0 <= y < img.shape[0] and 0 <= xi < img.shape[1] and img[y, xi, 3]:
            img[y, xi] = ramp[3]
    for dx in (0, 1):
        px_, py_ = int(round(x0 + w * 0.35)) + dx, int(round(ty)) + 1
        if 0 <= px_ < img.shape[1] and 0 <= py_ < img.shape[0] and img[py_, px_, 3] and px_ < mid:
            img[py_, px_] = ramp[3]


def crystal_prop(th, five: bool) -> np.ndarray:
    r = th["crystal"]
    out = canvas(T, T)
    out[15, 2:15] = SHADOW
    mound = canvas(T, T)
    rock(mound, 8, 13.6, 6.8 if five else 6.0, 2.4, th["rock"] if _cave(th) else (SLATE, STEEL, ICE, RIME))
    out = style.stamp(out, outline(mound, INK))
    cols = ([(3, 4, 7, 0), (13, 4, 9, 1), (8, 5, 13, 0)] if not five else
            [(2, 3, 6, 0), (14, 3, 5, 1), (5, 3, 10, 0), (11, 3, 8, 1), (8, 3, 13, 0)])
    for i, (cx, w, h, lean) in enumerate(sorted(cols, key=lambda c: (-abs(c[0] - 8), c[0]))):
        lay = canvas(T, T)
        crystal(lay, cx, 13, w, h, lean, r)
        out = style.stamp(out, outline(lay, INK))
    return out


def spike_prop(th) -> np.ndarray:
    img = canvas(T, T)
    r = th["rock"]
    poly_fill(img, [(4, 14), (6, 8), (8, 2), (11, 8), (12, 14)], r[1])
    poly_fill(img, [(4, 14), (6, 8), (8, 2), (8.5, 8), (8, 14)], r[2])
    poly_fill(img, [(9.5, 8), (12, 14), (10, 14), (9, 10)], r[0], ss=4)
    img[13, 5:12] = r[0]
    img = outline(img, INK)
    sh = canvas(T, T)
    sh[15, 3:14] = SHADOW
    return style.stamp(sh, img)


def pebbles_prop(th) -> np.ndarray:
    img = canvas(T, T)
    if _cave(th):
        for (cx, cy, rx, ry) in [(5.0, 9.0, 2.6, 2.2), (10.5, 11.0, 2.2, 1.8), (9.0, 6.0, 1.6, 1.4)]:
            rock(img, cx, cy, rx, ry, th["rock"])
        img = outline(img, INK)
    else:
        m = ellipse_mask(T, T, 8, 11, 6.5, 3.4)
        m |= ellipse_mask(T, T, 5.5, 9.5, 3.4, 2.6)
        img[m] = RIME
        img[m & ~shift(m, 1, 1)] = WHITE
        img[m & ~shift(m, -1, -1)] = ICE
        img[m & ~shift(m, 0, -1)] = STEEL
        img = outline(img, INK)
    sh = canvas(T, T)
    return style.stamp(sh, img)


def wall_face_detail(th, seed):
    img = wall_face(th, seed + 1)
    if _cave(th):
        yy, xx = np.mgrid[0:T, 0:T]
        b = pixel.bayer(T, T)
        for (cx, cy) in [(5, 10), (11, 8)]:
            d = np.hypot(xx - cx, yy - cy)
            halo = (d < 5.5) & (b < 0.55) & (yy > 2) & (yy < 14)
            halo &= ~(d < 2)
            img[halo] = LEATHER
            img[(d < 3.6) & (b < 0.45) & (yy > 2) & (yy < 14)] = TAN
        lay = canvas(T, T)
        crystal(lay, 4.5, 13, 4, 7, 0, CAVE["crystal"])
        crystal(lay, 11, 13, 4, 10, 1, CAVE["crystal"])
        lay = outline(lay, INK)
        img = style.stamp(img, lay)
        img[15, :] = INK
        img[0, :] = INK
    else:
        lay = canvas(T, T)
        for (x, ln) in [(2, 5), (6, 8), (10, 6), (13, 4)]:
            for i in range(ln):
                wd = max(1, 3 - (i * 3) // ln)
                for k in range(wd):
                    lay[3 + i, x + k - (0 if wd == 1 else 0)] = ICE
                lay[3 + i, x] = RIME if wd > 1 else RIME
            lay[3 + ln - 1, x] = WHITE
        lay = outline(lay, INK)
        lay[2, :] = 0
        lay[0:3, :] = 0
        img = style.stamp(img, lay)
        for (x, y) in [(3, 5), (7, 7)]:
            img[y, x] = WHITE
    return img


def wall_top_detail(th, seed):
    if _cave(th):
        img = wall_top(th, seed + 2)
        lay = canvas(T, T)
        crystal(lay, 4.5, 13, 4, 6, 0, CAVE["crystal"])
        crystal(lay, 10, 14, 4, 10, 1, CAVE["crystal"])
        lay = outline(lay, INK)
        return style.stamp(img, lay)
    img = wall_top(th, seed + 2, snow=True)
    s = fbm(T, T, [8, 4], [1.0, 0.6], seed + 91)
    for (x, y) in [(3, 4), (11, 10)]:
        img[y, x] = WHITE
    return img


# ---------------------------------------------------------------- atlas
def build_atlas(th, seed) -> dict[str, np.ndarray]:
    c: dict[str, np.ndarray] = {}
    kinds = ["plain", "pebbles", "crack", "patchy"]
    for i, k in enumerate(kinds):
        c[f"floor_{i}"] = floor_rgba(th, seed + i * 17, k if _cave(th) or k != "plain" else k)
    if _rime(th):
        c["floor_1"] = floor_rgba(th, seed + 17, "speck")
        c["floor_3"] = floor_rgba(th, seed + 51, "pebbles")
    c["floor_rubble_0"] = floor_rubble(th, seed + 1, 0)
    c["floor_rubble_1"] = floor_rubble(th, seed + 2, 1)
    c["floor_detail_0"] = floor_detail(th, seed + 3, 0)
    c["floor_detail_1"] = floor_detail(th, seed + 4, 1)
    c["floor_dark"] = floor_rgba(th, seed + 90, "plain", dark=True)

    tops = [wall_top(th, seed + 100 + i * 7, snow=(_rime(th) and i == 2)) for i in range(3)]
    c["wall_top_0"], c["wall_top_1"], c["wall_top_2"] = tops
    c["wall_top_deep"] = wall_top(th, seed + 100, deep=True)
    c["wall_top_detail"] = wall_top_detail(th, seed + 110)
    hi, lo = th["top"][3], th["top"][0]
    fh, fl_ = th["face"][3], th["face"][0]
    face0 = wall_face(th, seed + 200)
    face1 = wall_face(th, seed + 201)
    facec = wall_face(th, seed + 202, crack=True)
    c["wall_face_0"] = piece(face0, ("S",), hi=fh, lo=fl_)
    c["wall_face_1"] = piece(face1, ("S",), hi=fh, lo=fl_)
    c["wall_face_crack"] = piece(facec, ("S",), hi=fh, lo=fl_)
    c["wall_face_detail"] = piece(wall_face_detail(th, seed + 210), ("S",), hi=fh, lo=fl_)
    t0 = tops[0]
    c["edge_n"] = piece(t0, ("N",), hi=hi, lo=lo)
    c["edge_e"] = piece(t0, ("E",), hi=hi, lo=lo)
    c["edge_w"] = piece(t0, ("W",), hi=hi, lo=lo)
    c["outer_tl"] = piece(t0, ("N", "W"), rounds=("tl",), hi=hi, lo=lo)
    c["outer_tr"] = piece(t0, ("N", "E"), rounds=("tr",), hi=hi, lo=lo)
    c["outer_bl"] = piece(face0, ("S", "W"), rounds=("bl",), hi=fh, lo=fl_)
    c["outer_br"] = piece(face0, ("S", "E"), rounds=("br",), hi=fh, lo=fl_)
    c["inner_tl"] = piece(t0, (), notches=("tl",), hi=hi, lo=lo)
    c["inner_tr"] = piece(t0, (), notches=("tr",), hi=hi, lo=lo)
    c["inner_bl"] = piece(t0, (), notches=("bl",), hi=hi, lo=lo)
    c["inner_br"] = piece(t0, (), notches=("br",), hi=hi, lo=lo)
    c["floor_shadow_s"] = shadow_tile("s")
    c["floor_shadow_e"] = shadow_tile("e")
    c["floor_shadow_se"] = shadow_tile("se")
    c["doorway_open"] = doorway(th, seed + 300, False)
    c["doorway_closed"] = doorway(th, seed + 300, True)
    c["portal_floor_0"] = portal(th, seed + 400, 0)
    c["portal_floor_1"] = portal(th, seed + 400, 1)
    c["crystal_3"] = crystal_prop(th, False)
    c["crystal_5"] = crystal_prop(th, True)
    c["spike"] = spike_prop(th)
    c["pebbles"] = pebbles_prop(th)
    return c


def atlas_image(cells: dict[str, np.ndarray]) -> np.ndarray:
    img = canvas(8 * T, 5 * T)
    for i, name in enumerate(CELLS):
        x, y = (i % 8) * T, (i // 8) * T
        img[y:y + T, x:x + T] = cells[name]
    return img


# ---------------------------------------------------------------- pillar and brazier
def flame_rgba(w, h, frame, nframes, bw, seed=0, cx=None) -> np.ndarray:
    """A flame standing on the bottom row; layers Ember, Flame, Lantern, White. Light from the top-left lifts the left side."""
    import math
    img = canvas(w, h)
    cx = (w - 1) / 2 if cx is None else cx
    ph = 2 * math.pi * frame / nframes
    layers = [(1.0, 1.0, EMBER), (0.72, 0.86, FLAME), (0.44, 0.64, LANTERN), (0.2, 0.36, WHITE)]
    for (wf, hf, col) in layers:
        H = (h - 1) * hf
        for y in range(h):
            t = (h - 1 - y) / max(H, 1)
            if t > 1.0:
                continue
            hw = bw * wf * (1 - t ** 1.6) * (1 + 0.15 * math.sin(ph * 2 + t * 5))
            sway = math.sin(ph + t * 2.6) * 1.6 * t
            x0 = int(round(cx + sway - hw))
            x1 = int(round(cx + sway + hw))
            if wf < 1.0 and t < 0.05:
                continue
            for x in range(x0, x1 + 1):
                if 0 <= x < w:
                    img[y, x] = col
    return img


def pillar_frames() -> np.ndarray:
    frames = []
    for kind in ("whole", "cracked", "broken"):
        img = canvas(16, 32)
        top = 5 if kind != "broken" else 17
        by = 28
        # shaft x 3..12
        xs = range(3, 13)
        shade = {3: ICE, 4: RIME, 5: RIME, 6: ICE, 7: ICE, 8: ICE, 9: STEEL, 10: STEEL, 11: SLATE, 12: SLATE}
        for x in xs:
            for y in range(top + 2, by):
                img[y, x] = shade[x]
        # flutes
        for y in range(top + 3, by - 1):
            img[y, 6] = WHITE if (y + 2) % 7 in (0, 1) else RIME
            img[y, 9] = SLATE if y % 5 else STEEL
        # base plinth
        for y in range(by, by + 3):
            for x in range(2, 14):
                img[y, x] = STEEL if x < 8 else SLATE
            img[y, 2] = ICE
        img[by, 2:14] = ICE
        img[by, 12:14] = STEEL
        # cap or jagged break
        if kind != "broken":
            cap = ellipse_mask(16, 32, 8, top + 2, 5.5, 2.6)
            img[cap] = RIME
            img[cap & ~shift(cap, 1, 1)] = WHITE
            img[cap & ~shift(cap, -1, -1)] = ICE
            img[top + 2, 5] = WHITE
            # icicle shards at the head
            for (x, y0, ln) in [(4, top + 5, 2), (11, top + 6, 3)]:
                for i in range(ln):
                    img[y0 + i, x] = ICE if x < 8 else STEEL
        else:
            prof = [0, 2, 1, 3, 1, 2, 0, 1, 2, 3]
            for i, x in enumerate(xs):
                ytop = top + prof[i]
                img[ytop, x] = RIME if x < 8 else ICE
                for y in range(top + prof[i] + 1, top + 4):
                    img[y, x] = ICE if x < 9 else STEEL
            for x in range(3, 8):
                img[top + prof[x - 3] + 1, x] = WHITE
        if kind == "cracked":
            path = [(8, 6), (8, 8), (7, 9), (7, 12), (8, 13), (8, 16), (7, 17), (7, 20), (6, 21)]
            for (x, y) in path:
                img[y, x] = SLATE
                img[y, x + 1] = STEEL if x + 1 < 10 else img[y, x + 1]
            img[10, 10] = SLATE
            img[11, 11] = SLATE
            for (x, y) in [(4, 14), (4, 15), (5, 16), (10, 22), (11, 23)]:
                img[y, x] = STEEL
            # a chip out of the right shoulder
            for (x, y) in [(11, 7), (12, 7), (12, 8), (12, 9), (11, 8)]:
                img[y, x] = 0
            for (x, y) in [(10, 8), (11, 9)]:
                img[y, x] = DEEP
        if kind == "broken":
            # fallen chunks on the floor
            lay = canvas(16, 32)
            rock(lay, 12.5, 26.5, 2.6, 2.0, (SLATE, STEEL, ICE, RIME))
            rock(lay, 3.5, 30.0, 1.8, 1.4, (SLATE, STEEL, ICE, RIME))
            lay = outline(lay, INK)
            img = outline(img, INK)
            img = style.stamp(img, lay)
            sh = canvas(16, 32)
            frames.append(_pillar_shadow(img, sh))
            continue
        img = outline(img, INK)
        frames.append(_pillar_shadow(img, canvas(16, 32)))
    return style.strip(frames)


def _pillar_shadow(img, sh):
    sh[30:32, 3:15] = SHADOW
    sh[31, 14:16] = SHADOW
    return style.stamp(sh, img)


def brazier_frames() -> np.ndarray:
    frames = []
    for state in ("lit0", "lit1", "unlit"):
        img = canvas(16, 24)
        # pedestal
        for y in range(15, 22):
            for x in range(4, 12):
                img[y, x] = STEEL if x < 6 else (SLATE if x < 10 else DEEP)
        for y in range(21, 23):
            for x in range(2, 14):
                img[y, x] = STEEL if x < 8 else SLATE
        img[21, 2:14] = ICE
        for y in range(16, 20):  # carved band
            img[y, 6:10] = DEEP
        # bowl
        bowl = polygon_mask(16, 24, [(1.5, 12), (14.5, 12), (12, 17), (4, 17)], ss=4)
        img[bowl] = IRON
        img[bowl & (np.mgrid[0:24, 0:16][1] >= 8)] = SLATE
        img[bowl & (np.mgrid[0:24, 0:16][1] >= 12)] = DEEP
        img[12, 2:14] = RIME
        img[16, 5:11] = DEEP
        opening = ellipse_mask(16, 24, 8, 12, 5.8, 1.9)
        if state == "unlit":
            img[opening] = DEEP
            for (x, y) in [(5, 12), (8, 12), (10, 11), (7, 13), (11, 12)]:
                img[y, x] = IRON
        else:
            img[opening] = MAROON
            for (x, y) in [(5, 12), (9, 13), (11, 12), (7, 11)]:
                img[y, x] = EMBER
        img = outline(img, INK)
        if state != "unlit":
            f = flame_rgba(16, 11, 0 if state == "lit0" else 2, 4, 3.0)
            fl = outline(f, INK)
            fl2 = canvas(16, 24)
            fl2[0:11, :] = f
            # flame sits in the bowl: bottom row at y 12
            lay = canvas(16, 24)
            lay[2:13, :] = f
            lay = outline(lay, INK)
            img = style.stamp(img, lay)
            img = _drop(img)
        frames.append(img)
    return style.strip(frames)


def _drop(img):
    return img


# ---------------------------------------------------------------- the in-context rooms
ROOM_C = [
    "############",
    "############",
    "############",
    "##..........",
    "##...#####..",
    "##..........",
    "............",
    "............",
]
ROOM_R = [
    "############",
    "############",
    "############",
    "...........#",
    "...........#",
    "####..##..##",
    "####..##...#",
    "....#.......",
]


def room_image(cells, th, rows, extras) -> np.ndarray:
    H, W = len(rows), len(rows[0])
    wall = np.array([[ch == "#" for ch in r] for r in rows])

    def is_wall(x, y):
        if x < 0 or y < 0 or x >= W or y >= H:
            return True
        return bool(wall[y, x])

    img = canvas(W * T, H * T, INK)
    g = rng(7)

    def put(name, x, y):
        blend(img, cells[name], x * T, y * T)

    for y in range(H):
        for x in range(W):
            if not wall[y, x]:
                put(f"floor_{int(g.integers(0, 4))}" if g.random() > 0.12 else "floor_rubble_0", x, y)
    for y in range(H):
        for x in range(W):
            if wall[y, x]:
                n, s_, w_, e = (not is_wall(x, y - 1)), (not is_wall(x, y + 1)), (not is_wall(x - 1, y)), (not is_wall(x + 1, y))
                if s_:
                    if w_:
                        name = "outer_bl"
                    elif e:
                        name = "outer_br"
                    else:
                        name = ["wall_face_0", "wall_face_1", "wall_face_0", "wall_face_crack", "wall_face_1", "wall_face_0"][(x * 3 + y) % 6] if (x, y) != (5, 2) else "wall_face_detail"
                else:
                    if n and w_:
                        name = "outer_tl"
                    elif n and e:
                        name = "outer_tr"
                    elif n:
                        name = "edge_n"
                    elif w_:
                        name = "edge_w"
                    elif e:
                        name = "edge_e"
                    elif not is_wall(x - 1, y - 1):
                        name = "inner_tl"
                    elif not is_wall(x + 1, y - 1):
                        name = "inner_tr"
                    elif not is_wall(x - 1, y + 1):
                        name = "inner_bl"
                    elif not is_wall(x + 1, y + 1):
                        name = "inner_br"
                    else:
                        name = ["wall_top_0", "wall_top_1", "wall_top_2", "wall_top_deep", "wall_top_1", "wall_top_detail"][(x * 5 + y * 3) % 6]
                if name.startswith("inner") or name.startswith("outer_t") or name.startswith("outer_b"):
                    # the notch shows floor: put floor under it
                    put("floor_0", x, y)
                put(name, x, y)
    for y in range(H):
        for x in range(W):
            if not wall[y, x]:
                sh_s = wall[y - 1, x] if y > 0 else False
                sh_e = wall[y, x - 1] if x > 0 else False
                if sh_s and sh_e:
                    put("floor_shadow_se", x, y)
                elif sh_s:
                    put("floor_shadow_s", x, y)
                elif sh_e:
                    put("floor_shadow_e", x, y)
    for (name, x, y) in extras:
        if isinstance(name, str):
            put(name, x, y)
        else:
            sprite, dy = name
            blend(img, sprite, x * T, y * T + dy)
    return img


# ---------------------------------------------------------------- build
def build() -> None:
    fam = style.Family("tiles")
    OUT.mkdir(parents=True, exist_ok=True)
    atlases = {}
    zones = [(th, 1100 + 100 * i) for i, th in enumerate(CAVE_ZONES)]
    for th, seed in [(CAVE, 1000), (RIME_T, 2000)] + zones:
        cells = build_atlas(th, seed)
        atlases[th["key"]] = cells
        img = atlas_image(cells)
        name = f"{th['key']}_atlas"
        names = list(CELLS)
        if _rime(th):
            names = [n.replace("crystal_3", "ice_cluster_3").replace("crystal_5", "ice_cluster_5").replace("spike", "ice_spike")
                     .replace("pebbles", "snow_drift") for n in CELLS]
        cellmap = {n: [i % 8, i // 8] for i, n in enumerate(names)}
        roles = {n: ROLES[o] for n, o in zip(names, CELLS)}
        fam.sheet(img, "tiles", name, (T, T), 8, rows=5, fps=1, loop=False, pivot=(0, 0),
                  extra={"atlas": True, "cols": 8, "tile_rows": 5, "cells": cellmap})
        meta = {"atlas": f"{name}.png", "tile": [T, T], "columns": 8, "rows": 5, "view": "three-quarter top-down",
                "cells": {n: {"col": i % 8, "row": i // 8, "role": roles[n]} for i, n in enumerate(names)},
                "usage": ["Draw floor first, then wall pieces and overlays (transparent corners, notches and shadows).",
                          "wall_face goes in the southmost row of a wall mass, wall_top everywhere else.",
                          "portal_floor_0 and portal_floor_1 alternate at 4 fps."]}
        (OUT / f"{name}.json").write_text(json.dumps(meta, indent=1) + "\n", encoding="utf-8")

    fam.sheet(pillar_frames(), "tiles", "rimehollow_pillar", (16, 32), 3, fps=1, loop=False, pivot=(8, 31),
              extra={"frame_names": ["whole", "cracked", "broken"], "solid_footprint_px": [32, 32]})
    fam.sheet(brazier_frames(), "tiles", "rimehollow_brazier", (16, 24), 3, fps=6, loop=True, pivot=(8, 23),
              extra={"frame_names": ["lit_0", "lit_1", "unlit"], "lit_frames": [0, 1], "unlit_frame": 2,
                     "note": "play frames 0-1 at fps while lit; show frame 2 while unlit or spent"})
    fam.write()
    contact_sheet(atlases)


def contact_sheet(atlases) -> None:
    sh = Sheet("tiles", width=1400)
    pil = pillar_frames()
    bra = brazier_frames()
    for th in (CAVE, RIME_T):
        cells = atlases[th["key"]]
        floor0 = cells["floor_0"]
        sh.title(f"{th['label']} atlas, 3x")
        for r in range(5):
            sh.newline()
            for c in range(8):
                name = CELLS[r * 8 + c]
                t = cells[name]
                if name in ("crystal_3", "crystal_5", "spike", "pebbles"):
                    # props sit on floor
                    pass
                disp = floor0.copy()
                blend(disp, t)
                if t[..., 3].min() == 255:
                    disp = t
                label = name.upper() if _cave(th) else name.replace("crystal_3", "ice_cluster_3").replace("crystal_5", "ice_cluster_5").replace("spike", "ice_spike").replace("pebbles", "snow_drift").upper()
                sh.add(disp, label[:16], k=3, bg=INK, gap=6)
        sh.title(f"{th['label']} floors tiled 3x3 (seams show)")
        for i in range(4):
            sh.add_tiled(cells[f"floor_{i}"], f"floor_{i}", n=3, k=2, bg=INK)
        sh.add_tiled(cells["floor_dark"], "floor_dark", n=3, k=2, bg=INK)
        g = rng(3)
        mix = np.concatenate([np.concatenate([cells[f"floor_{int(g.integers(0, 4))}"] for _ in range(8)], axis=1) for _ in range(4)], axis=0)
        sh.add(mix, "random mix 8x4", k=2, bg=INK)
        sh.newline()
        sh.add_tiled(cells["wall_top_0"], "top_0 3x3", n=3, k=2, bg=INK)
        sh.add_tiled(cells["wall_top_1"], "top_1 3x3", n=3, k=2, bg=INK)
        sh.add(tile(cells["wall_face_0"], 4, 1), "face_0 x4", k=2, bg=INK)
        sh.add(np.concatenate([cells["wall_face_0"], cells["wall_face_1"], cells["wall_face_crack"], cells["wall_face_detail"]], axis=1), "face mix", k=2, bg=INK)
    sh.title("Rimehollow pillar and brazier, 3x")
    sh.add(pil, "pillar whole cracked broken", k=3, bg=RIME)
    sh.add(bra, "brazier lit0 lit1 unlit", k=3, bg=RIME)
    sh.add(pil, "pillar on cave", k=1, bg=DEEP)
    sh.add(bra, "brazier 1x", k=1, bg=RIME)
    sh.title("In context: Lantern Caves room")
    c = atlases["lantern_caves"]
    r = atlases["rimehollow"]
    extras_c = [("doorway_open", 8, 2), ("crystal_3", 3, 3), ("crystal_5", 9, 3), ("spike", 10, 7), ("pebbles", 2, 7),
                ("portal_floor_0", 6, 7), ("floor_detail_0", 5, 6), ("crystal_3", 6, 3), ("doorway_closed", 3, 2)]
    sh.add(room_image(c, CAVE, ROOM_C, extras_c), "lantern caves room 12x8", k=3, bg=INK)
    sh.title("In context: Rimehollow room")
    extras_r = [("doorway_open", 8, 2), ((pil[:, 0:16], -16), 3, 3), ((pil[:, 16:32], -16), 7, 4), ((bra[:, 0:16], -8), 10, 4),
                ((pil[:, 32:48], -16), 5, 6), ((bra[:, 32:48], -8), 1, 6), ("floor_detail_0", 8, 6), ("ice_cluster_3" and "crystal_3", 9, 7)]
    sh.add(room_image(r, RIME_T, ROOM_R, extras_r), "rimehollow room 12x8 with pillars and braziers", k=3, bg=INK)
    sh.title("Floor 1's zones: the same room in the north, east, south and west stone")
    for th in CAVE_ZONES:
        sh.add(room_image(atlases[th["key"]], th, ROOM_C, extras_c), th["label"][15:][:40], k=2, bg=INK)
    print(sh.save())


if __name__ == "__main__":
    build()
