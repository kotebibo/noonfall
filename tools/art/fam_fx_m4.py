"""Milestone-4 effects: the Forsworn Curse, rift devices, floor lords, race mechanics and new essences.

    python tools/art/build_all.py fam_fx_m4
    python tools/art/fam_fx_m4.py [group ...]      # draw and show only some groups (the map is always whole)

Writes game/assets/sprites/fx/m4_<name>.png (manifest fragment tools/art/manifests/fam_fx_m4.json), the effect
map game/assets/sprites/fx/map_m4.json (the client's FxBook reads it beside map_combat, map_skills and
map_bosses) and one contact sheet per group in tools/art/sheets/fx_m4_<group>.png.

Groups: bastion (the curse, the fonts, Halrec's broken oath), monsters, barrow (the lodestones, Ferrun's states,
the rites, the drop-hammer), shaft (lamps, Blackdamp, Firedamp), lords (the Stele, lordstones, floor lords, the
war camp's drums), races (Barbarians, Dragonkin, Beastfolk, the warden orb), essences.

Conventions follow the models: fam_fx_skills (the shape kit in fxskills/kit.py), fam_fx_combat (status overlays
are 32 x 40 with the body in the lower 32 rows and the pivot at the feet, (16, 39)) and fam_fx_bosses (boss-scale
shapes shaded from the outside in and wrapped in a 1 px Ink outline). A strip whose pivot sits in its lowest
quarter is placed at the feet of the body it follows; any other is lifted to the body's middle (FxLayer).
Reserved colours: SIGNAL never; FROST only on cold things (Grusk, the Rimeseal); LANTERN only on a lit lamp.
"""

from __future__ import annotations

import json
import math
import sys
import zlib

import numpy as np

import pixel
import style
from fx import disc, line, put, rays, ring
from fxskills import kit as K
from pixel import disc_mask, ellipse_mask, erode, outline, polygon_mask, shift
from sheet import BG_SNOW, Sheet
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON,
                   PINE, RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, SPRITES)

OUT = SPRITES / "fx"
STRIPS: dict[str, dict] = {}
GROUPS: dict[str, list[str]] = {}
MAP: dict[str, dict] = {}
_GROUP = ["misc"]

GROUP_TITLES = {
    "bastion": "The Forsworn Curse and Sanguine Bastion",
    "monsters": "Monster events: Hollow Mail, Grusk, the Rimeseal",
    "barrow": "The Iron Barrow: lodestones, Ferrun's states, rites, the drop-hammer",
    "shaft": "The Verdigris Shaft: lamps, Blackdamp, Firedamp",
    "lords": "The Stele, lordstones, floor lords and the war camp",
    "races": "Race mechanics: Barbarians, Dragonkin, Beastfolk, the warden orb",
    "essences": "New essences ahead of the sim",
}

# ------------------------------------------------------------------ palettes
# kit palettes (dark, mid, light, core, accent)
KP = {
    "curse": (MAROON, BRICK, EMBER, FAIR, INK),
    "iron": (SLATE, IRON, RIME, WHITE, STEEL),
    "white": (STEEL, ICE, RIME, WHITE, IRON),
    "pale": (ICE, RIME, WHITE, WHITE, STEEL),
    "dust": (BARK, LEATHER, TAN, FAIR, STEEL),
    "smoke": (SLATE, STEEL, IRON, RIME, DEEP),
    "fire": (BRICK, EMBER, FLAME, WHITE, MAROON),
    "dark": (DEEP, SOUL_DARK, SOUL_LIGHT, RIME, INK),
    "bronze": (BARK, LEATHER, TAN, FAIR, BRICK),
    "stone": (DEEP, SLATE, STEEL, ICE, INK),
    "word_iron": (SLATE, SOUL_DARK, SOUL_LIGHT, WHITE, IRON),
}
# boss-style palettes (rim light, edge, mid, dark core), as fam_fx_bosses
BP = {
    "metal": (WHITE, RIME, IRON, SLATE),
    "dark_iron": (IRON, STEEL, SLATE, DEEP),
    "white": (WHITE, WHITE, RIME, ICE),
    "cold": (WHITE, RIME, ICE, STEEL),
    "frost": (WHITE, FROST, ICE, STEEL),
    "fire": (FLAME, FLAME, EMBER, BRICK),
    "hot": (WHITE, FLAME, EMBER, BRICK),
    "dust": (FAIR, TAN, LEATHER, BARK),
    "smoke": (IRON, STEEL, SLATE, DEEP),
    "gas": (STEEL, SLATE, PINE, DEEP),
    "gas_lit": (GOBLIN, GOBLIN, PINE, DEEP),
    "soul": (SOUL_LIGHT, SOUL_LIGHT, SOUL_DARK, DEEP),
    "shadow": (STEEL, SLATE, DEEP, INK),
    "bronze": (FAIR, TAN, LEATHER, BARK),
    "brick": (EMBER, EMBER, BRICK, MAROON),
    "steam": (WHITE, WHITE, RIME, ICE),
    "wood": (TAN, LEATHER, BARK, BARK),
}


def seed_of(s: str) -> int:
    return zlib.crc32(s.encode()) & 0x7FFFFFFF


def rng(s: str | int):
    return np.random.default_rng(seed_of(s) if isinstance(s, str) else s)


# ------------------------------------------------------------------ drawing kit (Z = 1 versions of the boss kit)
def cv(w, h=None):
    return pixel.canvas(int(w), int(h if h is not None else w))


def erosion_depth(mask):
    d = np.full(mask.shape, 99, dtype=int)
    cur = mask.copy()
    k = 0
    while cur.any() and k < 16:
        er = erode(cur)
        d[cur & ~er] = k
        cur = er
        k += 1
    return d


def paint(a, mask, pal, mid_w=1):
    """Shade a mask from the outside in: lit rim on the top-left, an edge band, a mid band, a dark core."""
    if not mask.any():
        return
    hi, edge, mid, core = pal
    d = erosion_depth(mask)
    a[mask & (d >= 1 + mid_w)] = core
    a[mask & (d >= 1) & (d < 1 + mid_w)] = mid
    rim = mask & (d == 0)
    a[rim] = edge
    lit = rim & (~shift(mask, 1, 0) | ~shift(mask, 0, 1))
    a[lit] = hi


def ink(a):
    return outline(a, INK)


def thin(a, level, b=3, salt=0):
    """Chunky dissolve: erase b x b blocks (level 1 keeps all, 0 none), never a pixel dither."""
    h, w = a.shape[:2]
    gy, gx = np.mgrid[0:h, 0:w]
    hsh = (((gx // b) * 73856093) ^ ((gy // b) * 19349663) ^ (salt * 83492791)) % 100 / 100.0
    out = a.copy()
    out[hsh >= level] = 0
    return out


def thin_mask(shape, level, b=3, salt=0):
    """The blocks thin() keeps, as a mask."""
    h, w = shape[:2]
    gy, gx = np.mgrid[0:h, 0:w]
    hsh = (((gx // b) * 73856093) ^ ((gy // b) * 19349663) ^ (salt * 83492791)) % 100 / 100.0
    return hsh < level


def blob(a, cx, cy, r, pal, mid_w=1):
    paint(a, disc_mask(a.shape[1], a.shape[0], cx, cy, r), pal, mid_w)


def eblob(a, cx, cy, rx, ry, pal, mid_w=1):
    paint(a, ellipse_mask(a.shape[1], a.shape[0], cx, cy, rx, ry), pal, mid_w)


def poly(a, pts, pal, mid_w=1):
    paint(a, polygon_mask(a.shape[1], a.shape[0], pts), pal, mid_w)


def shard_pts(cx, cy, size, ang, kind=0):
    """A small angular shard (a sliver or a chip) turned by ang."""
    shapes = [[(1.6, 0), (-0.6, -0.8), (-1.0, 0.5)], [(1.2, -0.3), (0.2, -1.0), (-1.1, -0.2), (-0.3, 0.9)],
              [(1.8, 0.1), (-0.2, -0.6), (-1.4, 0.2), (-0.1, 0.7)]]
    out = []
    for (x, y) in shapes[kind % 3]:
        x, y = x * size, y * size
        out.append((cx + x * math.cos(ang) - y * math.sin(ang), cy + x * math.sin(ang) + y * math.cos(ang)))
    return out


def glint(a, x, y, r, col, core=WHITE):
    """A four-point star glint."""
    for d in range(-r, r + 1):
        put(a, x + d, y, col)
        put(a, x, y + d, col)
    put(a, x, y, core)


def flake(a, x, y, col, core=WHITE):
    for d in (-1, 1):
        put(a, x + d, y, col)
        put(a, x, y + d, col)
    put(a, x, y, core)


def arcpts(a, cx, cy, rx, ry, a0, a1, col, step=None):
    """An elliptical arc from a0 to a1 (radians, screen space)."""
    n = max(6, int(abs(a1 - a0) * max(rx, ry) * 1.4))
    for i in range(n + 1):
        t = a0 + (a1 - a0) * i / n
        put(a, cx + math.cos(t) * rx, cy + math.sin(t) * ry, col)


def from_rows(rows, cmap):
    h, w = len(rows), len(rows[0])
    a = cv(w, h)
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch in cmap and cmap[ch] is not None:
                a[j, i] = cmap[ch]
    return a


def stamp(dst, src, x, y):
    """src's opaque pixels onto dst with src's top-left at (x, y)."""
    style.stamp(dst, src, int(round(x)), int(round(y)))


def stamp_c(dst, src, cx, cy):
    stamp(dst, src, cx - src.shape[1] // 2, cy - src.shape[0] // 2)


def up2(a):
    return pixel.scale(a, 2)


# ------------------------------------------------------------------ registry
def group(name):
    _GROUP[0] = name


def add(name, frames, fps=12, loop=False, pivot=None, host=None, **meta):
    """Register strip fx/m4_<name>. host: what the contact sheet stands it on (see HOSTS)."""
    key = f"m4_{name}"
    fw, fh = frames[0].shape[1], frames[0].shape[0]
    for f in frames:
        assert f.shape == frames[0].shape, f"{key}: frames differ in size"
    pivot = pivot or (fw // 2, fh // 2)
    meta = {k: (int(round(v)) if isinstance(v, float) else v) for k, v in meta.items()}
    STRIPS[key] = dict(frames=frames, fps=fps, loop=loop, pivot=(int(pivot[0]), int(pivot[1])), meta=meta, host=host)
    GROUPS.setdefault(_GROUP[0], []).append(key)
    return f"fx/{key}"


def add_part(name, part, host=None, **meta):
    m = {k: v for k, v in part.meta.items() if isinstance(v, (int, float, str, bool)) and k != "kind"}
    m.update(meta)
    return add(name, part.frames, part.fps, part.loop, part.pivot, host, **m)


def key(k, **e):
    MAP[k] = e


# ================================================================== BASTION: the Forsworn Curse
# The broken-oath sigil: a ring broken at the upper right, a reversed sword inside, a chip flying off the break.
SIGIL = [
    "..rr..c",
    ".r..s..",
    "r..gsg.",
    "r...b.r",
    "r...b.r",
    ".r..b.r",
    "..rrr..",
]
SIGIL_COLS = {
    1: {"r": BRICK, "s": IRON, "g": IRON, "b": STEEL, "c": BRICK},
    2: {"r": BRICK, "s": RIME, "g": IRON, "b": IRON, "c": EMBER},
    3: {"r": EMBER, "s": RIME, "g": RIME, "b": IRON, "c": FLAME},
}


def sigil(stage=1, big=False, hot=None):
    """The sigil with its Ink outline. hot: override every colour (a flare frame)."""
    cols = dict(SIGIL_COLS[stage])
    if hot:
        cols = {k: hot.get(k, v) for k, v in cols.items()}
    s = from_rows(SIGIL, cols)
    if big:
        s = up2(s)
    return ink(np.pad(s, ((1, 1), (1, 1), (0, 0))))


# chain links, drawn level (the orbit is a flat ellipse): a face-on link with its hole and an edge-on link
LINK_FACE = [".rii.", "r...s", "i...s", ".sss."]
LINK_EDGE = ["rii", "sss"]


def link(kind, glow=False):
    rows = LINK_FACE if kind == "face" else LINK_EDGE
    a = from_rows(rows, {"r": RIME, "i": IRON, "s": SLATE})
    a = np.pad(a, ((1, 1), (1, 1), (0, 0)))
    o = ink(a)
    if kind == "face" and glow:  # the hole glows a dull ember
        o[2, 2:5] = BRICK
        o[3, 2:5] = EMBER
        o[3, 4] = BRICK
    return o


def chain_orbit(a, cx, cy, rx, ry, theta, links, hide=None, glow=False, step=4.2):
    """A short chain of `links` links circling (cx, cy); link 0 leads at angle theta. A link whose centre is
    behind the body (the far half, inside hide=(x0, x1)) is not drawn."""
    r_avg = (rx + ry * 2) / 3
    placed = []
    for i in range(links):
        t = theta - i * step / max(4.0, rx) * 1.0
        x, y = cx + math.cos(t) * rx, cy + math.sin(t) * ry
        if hide and math.sin(t) < 0.15 and hide[0] - 1 <= x <= hide[1] + 1:
            continue
        placed.append((y, i, x))
    for y, i, x in sorted(placed):
        kind = "face" if i % 2 == 0 else "edge"
        if kind == "edge":
            continue
        stamp_c(a, link(kind, glow), x, y)
    for y, i, x in sorted(placed):  # the edge links pass through the faces' holes
        if i % 2 == 1:
            stamp_c(a, link("edge"), x, y)


SW, SH = 32, 40  # status frames, as fam_fx_combat: head top y 14, chest y 29, legs x 11 to 20, feet y 39
LEGS_X = (11, 20)


def st_forsworn(stage, f, n=8):
    a = cv(SW, SH)
    theta = 2 * math.pi * f / n + 0.4
    chain_orbit(a, 16, 35.5, 11, 2.5, theta, stage, hide=LEGS_X, glow=(stage == 3))
    s = sigil(stage)
    bob = [0, 0, 1, 1, 1, 1, 0, 0][f % 8]
    stamp(a, s, 16 - s.shape[1] // 2, 2 + bob)
    if stage == 3 and f % 4 in (1, 2):  # the dull ember glow: a spark off the break
        put(a, 16 + 4 + (f // 4), 1 + bob, EMBER if f % 4 == 1 else BRICK)
    return a


def bastion():
    group("bastion")
    stages = {1: "marked", 2: "bound", 3: "forsworn"}
    for st, nm in stages.items():
        p = add(f"forsworn_{nm}", [st_forsworn(st, f) for f in range(8)], fps=6, loop=True, pivot=(16, 39),
                host="delver")
        key(f"status:forsworn_{nm}", cast=p, anchor="target", loop=True, tint=None, rotate=False,
            note=f"Forsworn Curse, stage {st} ({nm}): the broken-oath sigil above the head, a chain of {st} link(s) circling the feet")
    key("status:forsworn", stages={nm: f"status:forsworn_{nm}" for nm in stages.values()}, thresholds=[5, 10, 15],
        note="curse stacks: 5 to 9 marked, 10 to 14 bound, 15 forsworn; under 5 shows nothing")

    # curse_stage: a one-shot flare of the sigil over the head
    W, H = 40, 48
    fr = []
    for f in range(8):
        a = cv(W, H)
        cx, cy = 20, 13
        if f == 0:
            rays(a, cx, cy, 8, 1, 4, [WHITE, EMBER, BRICK], rot=0.39)
            disc(a, cx, cy, 1.5, FAIR)
        elif f in (1, 2):
            s = sigil(3, big=True, hot={"r": EMBER, "c": FLAME, "s": WHITE, "g": FAIR, "b": RIME} if f == 1 else None)
            rays(a, cx, cy + 1, 12, 9, 12 + f, [EMBER, BRICK], rot=0.26 * f)
            stamp_c(a, s, cx, cy + 1)
        else:
            rr = 8 + (f - 3) * 2.5
            ring(a, cx, cy, rr - 1.2, rr, BRICK if f < 6 else MAROON, fade=0.9 - 0.15 * (f - 3))
            s = sigil(2 if f < 6 else 1)
            stamp_c(a, s, cx, cy)
            if f >= 6:
                a = thin(a, 0.75 if f == 6 else 0.4, b=2, salt=f)
        fr.append(a)
    p = add("curse_stage", fr, fps=14, pivot=(20, 47), host="delver")
    key("event:curse_stage", cast=p, anchor="caster", rotate=False, tint=None,
        note="the delver (slot) passed a curse stage; plays once over the head, then the stage overlay loops")

    # lasting_mark: the sigil drops onto the chest, brands it white-hot, and fades
    fr = []
    for f in range(9):
        a = cv(W, H)
        cx, chest = 20, 37
        if f <= 1:
            s = sigil(3, big=True)
            stamp_c(a, s, cx, [16, 26][f])
            rays(a, cx, [16, 26][f], 8, 8, 10, [BRICK], rot=0.2 + f * 0.3)
        elif f == 2:
            rays(a, cx, chest, 10, 3, 11, [WHITE, FAIR, EMBER, BRICK], rot=0.15)
            s = sigil(3, hot={"r": WHITE, "c": WHITE, "s": WHITE, "g": FAIR, "b": FAIR})
            stamp_c(a, s, cx, chest)
        else:
            k = f - 3
            if k < 3:
                ring(a, cx, chest, 6 + k * 3, 7 + k * 3, [EMBER, BRICK, MAROON][k], fade=0.85 - k * 0.2)
            s = sigil(3 if k < 2 else 2 if k < 4 else 1)
            stamp_c(a, s, cx, chest)
            for j in range(2):  # smoke off the brand
                put(a, cx - 3 + j * 6, chest - 6 - k * 2 - j, STEEL if k < 3 else SLATE)
            if k >= 4:
                a = thin(a, 0.5, b=2, salt=f)
        fr.append(a)
    p = add("lasting_mark", fr, fps=12, pivot=(20, 47), host="delver")
    key("event:lasting_mark", cast=p, anchor="caster", rotate=False, tint=None,
        note="the Forsworn Mark brands the delver on leaving with 15 stacks")

    # break: Ser Halrec's Oath of Ruin broken; a white brand bursts on his back and iron shards fly
    S = 112
    c = S / 2
    g = rng("break")
    sh = [(g.random() * 2 * math.pi, 18 + g.random() * 22, 1.6 + g.random() * 1.6, g.random() * 6, int(g.integers(0, 3)))
          for _ in range(11)]
    brand = from_rows(["..w..", "..w..", "wwwww", "..w..", "..w..", "..w..", "..w..", "..w.."], {"w": WHITE})
    fr = []
    for f in range(9):
        a = cv(S, S)
        if f == 0:
            blob(a, c, c, 9, BP["white"])
            stamp_c(a, ink(up2(brand)), c, c)
        else:
            rad = [0, 13, 22, 30, 37, 42, 46, 48, 49][f]
            band = max(2, 6 - f // 2)
            rm = disc_mask(S, S, c, c, rad) & ~disc_mask(S, S, c, c, rad - band)
            if f >= 6:
                yy, xx = np.mgrid[0:S, 0:S]
                sec = (np.floor((np.arctan2(yy + 0.5 - c, xx + 0.5 - c) + math.pi) / (2 * math.pi) * 18)).astype(int)
                rm &= ((sec % 3) != 0) if f == 6 else ((sec % 3) == 2)
            paint(a, rm, BP["white"], 1)
            if f <= 2:
                blob(a, c, c, [0, 12, 7][f], BP["white"])
                rays(a, c, c, 12, 8, 14 + f * 6, [WHITE, RIME, ICE], rot=0.13)
            if f <= 3:  # the brand splits in two halves pushed apart
                gap = f * 2
                half = up2(brand)
                stamp(a, ink(half[:, :5]), c - 5 - gap, c - 8 - gap // 2)
                stamp(a, ink(half[:, 5:]), c - gap // 2 + gap, c - 8 + gap // 2)
            for (ang, sp, sz, rot, kd) in sh:
                d = 6 + sp * (1 - (1 - min(1, f / 7)) ** 2) * 1.6
                x, y = c + math.cos(ang) * d, c + math.sin(ang) * d + max(0, f - 4) * 1.5
                m = polygon_mask(S, S, shard_pts(x, y, sz * 1.6, rot + f * 0.7, kd))
                if f < 8:
                    paint(a, m, BP["metal"], 1)
                if f < 5:
                    put(a, x - math.cos(ang) * 4, y - math.sin(ang) * 4, WHITE)
            a = ink(a)
            if f >= 7:
                a = thin(a, 0.55 if f == 7 else 0.3, salt=f)
        if f == 0:
            a = ink(a)
        fr.append(a)
    p = add("break", fr, fps=14, host="boss:halrec")
    key("event:break", impact=p, anchor="caster", rotate=False, tint=None,
        note="Ser Halrec's Oath of Ruin broken: the brand on his back bursts (boss scale, centred on his body)")

    # device:font: a holy font drunk; a ripple at the feet and soft white motes rising off the drinker
    W, H = 44, 52
    fr = []
    for f in range(10):
        a = cv(W, H)
        cx, fy = 22, 47
        for k in range(2):
            u = (f - k * 3) / 6
            if 0 <= u <= 1:
                rx, ry = 6 + u * 14, 2 + u * 4.2
                col = [WHITE, RIME, ICE, STEEL][min(3, int(u * 4))]
                m = ellipse_mask(W, H, cx, fy, rx, ry) & ~ellipse_mask(W, H, cx, fy, rx - 1.3, ry - 1)
                if u > 0.6:
                    yy, xx = np.mgrid[0:H, 0:W]
                    m &= ((xx // 2) % 3) != 0
                a[m] = col
        gg = rng("font")
        for k in range(9):
            x0 = cx + (gg.random() - 0.5) * 22
            t0 = gg.random() * 3
            u = (f - t0) / 7
            if 0 <= u <= 1:
                y = fy - 6 - u * 36
                x = x0 + math.sin(u * 6 + k) * 1.5
                col = WHITE if u < 0.5 else RIME if u < 0.8 else ICE
                put(a, x, y, col)
                if k % 3 == 0 and u < 0.6:
                    put(a, x, y - 1, RIME)
                    put(a, x - 1, y, RIME)
                    put(a, x + 1, y, RIME)
                    put(a, x, y + 1, RIME)
        if f in (1, 2, 3):
            glint(a, cx + 5, 22, 2 if f == 2 else 1, RIME)
        a = pixel.drop_shadow(a, 1, 1, STEEL) if f < 9 else a
        fr.append(a)
    p = add("font", fr, fps=10, pivot=(22, 47), host="delver")
    key("event:device:font", cast=p, anchor="caster", rotate=False, tint=None,
        note="a holy font drunk (slot): a ripple at the feet and white motes rising; also removes 5 curse stacks")


# ================================================================== MONSTERS
def monsters():
    group("monsters")
    # health_rewind: the Hollow Mail winds back; a pale ribbon spirals counter-clockwise up round it
    W, H = 44, 50
    cx, fy = 22, 46
    fr = []
    gg = rng("rewind")
    glints = [(cx + (gg.random() - 0.5) * 26, gg.random() * 3) for _ in range(5)]
    for f in range(9):
        a = cv(W, H)
        head = min(1.0, 0.25 + f * 0.13)
        tail = max(0.0, head - 0.5)
        cols = [WHITE, RIME, ICE, STEEL]
        steps = 70
        for i in range(steps + 1):
            s = tail + (head - tail) * i / steps
            th = 0.6 - s * 3.4 * math.pi  # decreasing: counter-clockwise on screen
            x = cx + math.cos(th) * 14
            y = fy - 4 - s * 30 + math.sin(th) * 4.5
            if math.sin(th) < -0.2 and abs(x - cx) < 9:
                continue  # behind the body
            u = i / steps
            col = cols[min(3, int((1 - u) * 4))]
            put(a, x, y, col)
            put(a, x, y + 1, col if u > 0.5 else STEEL)
        if f < 7:  # the arrow head on the ribbon's lead
            th = 0.6 - head * 3.4 * math.pi
            x, y = cx + math.cos(th) * 14, fy - 4 - head * 30 + math.sin(th) * 4.5
            tx, ty = math.sin(th), -math.cos(th)  # direction of travel (counter-clockwise)
            for k in (1, 2):
                put(a, x - tx * k + ty * k, y - ty * k - tx * k, WHITE)
                put(a, x - tx * k - ty * k, y - ty * k + tx * k, WHITE)
        for (gx, t0) in glints:
            u = (f - t0) / 5
            if 0 <= u <= 1:
                gy = fy - 6 - u * 30
                glint(a, gx, gy, 1 if u > 0.3 else 2, RIME if u > 0.5 else WHITE)
        a = ink(a)
        if f >= 7:
            a = thin(a, 0.6 if f == 7 else 0.3, b=2, salt=f)
        fr.append(a)
    p = add("health_rewind", fr, fps=12, pivot=(cx, fy), host="monster")
    key("event:health_rewind", cast=p, anchor="caster", rotate=False, tint=None,
        note="the Hollow Mail rewinds its health: a pale counter-clockwise spiral and rising glints")

    # rimeblood: frost motes drawn into Grusk and knitting his wounds (boss scale)
    S = 124
    c = S / 2
    gg = rng("rimeblood")
    motes = [(gg.random() * 2 * math.pi, 44 + gg.random() * 14, gg.random() * 3.2) for _ in range(18)]
    stitches = [(-12, -10), (10, -4), (-6, 8), (14, 12)]
    fr = []
    for f in range(10):
        a = cv(S, S)
        for k, (ang, r0, d0) in enumerate(motes):
            u = min(1.0, max(0.0, (f - d0) / 4.5))
            if u <= 0 or u >= 1:
                if u <= 0 and f < 3:
                    put(a, c + math.cos(ang) * r0, c + math.sin(ang) * r0, ICE)
                continue
            r = r0 * (1 - u) + 6
            t = ang + u * 1.1
            x, y = c + math.cos(t) * r, c + math.sin(t) * r
            for q in (1, 2, 3):  # its trail, back along the spiral
                uu = max(0.0, u - q * 0.07)
                rr = r0 * (1 - uu) + 6
                tt = ang + uu * 1.1
                put(a, c + math.cos(tt) * rr, c + math.sin(tt) * rr, ICE if q < 3 else STEEL)
            flake(a, x, y, FROST if k % 3 else RIME, WHITE)
        if f >= 4:  # the knitting: frost stitches close across his wounds
            for j, (sx, sy) in enumerate(stitches):
                if f - 4 >= j * 0.7:
                    line(a, c + sx - 3, c + sy - 2, c + sx + 3, c + sy + 2, RIME)
                    line(a, c + sx - 3, c + sy + 2, c + sx + 3, c + sy - 2, FROST if f < 8 else ICE)
                    put(a, c + sx, c + sy, WHITE)
        if f in (6, 7):
            glint(a, c + 4, c - 18, 3 if f == 6 else 2, RIME)
        a = ink(a)
        if f >= 8:
            a = thin(a, 0.6 if f == 8 else 0.3, salt=f)
        fr.append(a)
    p = add("rimeblood", fr, fps=12, host="boss:grusk")
    key("event:rimeblood", cast=p, anchor="caster", rotate=False, tint=None,
        note="Grusk's Rimeblood heals him (every 60 ticks while cold): frost motes drawn in, stitches knit")

    # smother: Grusk puts a brazier out; a hiss of steam and slush
    W, H = 44, 52
    bx, base = 22, 51
    bowl = base - 16
    gg = rng("smother")
    slush = [(gg.random() * 2 - 1, 0.6 + gg.random() * 0.8) for _ in range(7)]
    fr = []
    for f in range(9):
        a = cv(W, H)
        if f == 0:
            blob(a, bx, bowl, 6, BP["steam"])
            rays(a, bx, bowl, 8, 6, 9, [WHITE, RIME], rot=0.2)
        for k in range(5):  # steam puffs rising and swelling
            u = (f - k * 0.8) / 6
            if 0 < u <= 1:
                x = bx + (k - 2) * 3 + math.sin(u * 4 + k) * 2
                y = bowl - 3 - u * 26
                r = 2.5 + u * 4
                m = disc_mask(W, H, x, y, r)
                if u > 0.7:
                    m = m & (thin_mask(m.shape, 0.6, 2, k))
                paint(a, m, BP["steam"], 1)
        for k, (vx, lift) in enumerate(slush):  # slush flung out, falling to the floor
            t = f / 8
            x = bx + vx * 16 * min(1, t * 1.6)
            y = bowl + (-lift * 10 * t + 30 * t * t)
            if y >= base - 1:
                eblob(a, x, base - 1, 2.5, 1, BP["cold"])
            elif f >= 1:
                blob(a, x, y, 1.6, BP["cold"])
                if k % 2:
                    put(a, x, y, FROST)
        a = ink(a)
        if f >= 7:
            a = thin(a, 0.6 if f == 7 else 0.35, salt=f)
        fr.append(a)
    p = add("smother", fr, fps=12, pivot=(bx, base), host="brazier")
    key("event:smother", cast=p, anchor="ground", rotate=False, tint=None,
        note="Grusk smothers a brazier: steam and slush at the brazier (the event's brazier); pivot at its base")

    # monster_sealed: the Rimeseal Ring clamps a normal monster in ice (cast), then holds (overlay)
    W, H = 52, 52
    cx, fy = 26, 44
    clamps = [0.75, 2.39, 3.9, 5.5]

    def seal_ring(a, rx, ry, rise, glint_at=None):
        m = ellipse_mask(W, H, cx, fy, rx + 1.5, ry + 1.2) & ~ellipse_mask(W, H, cx, fy, rx - 1.2, ry - 1.0)
        paint(a, m, BP["frost"], 1)
        for ang in clamps:
            x, y = cx + math.cos(ang) * rx, fy + math.sin(ang) * ry
            if rise <= 0:
                continue
            lean = -0.35 * math.copysign(1, math.cos(ang))
            tip = (x + lean * rise * 0.6 * 2, y - rise)
            poly(a, [(x - 2.5, y + 1), (x + 2.5, y + 1), tip], BP["cold"], 1)
        if glint_at is not None:
            gx, gy = cx + math.cos(glint_at) * rx, fy + math.sin(glint_at) * ry
            glint(a, gx, gy - 1, 2, WHITE)

    fr = []
    for f in range(8):
        a = cv(W, H)
        p_ = min(1.0, f / 4)
        rx = 22 - 9 * p_
        ry = 7 - 2.5 * p_
        rise = [0, 2, 5, 8, 11, 10, 10, 10][f]
        seal_ring(a, rx, ry, rise, glint_at=4.2 if f in (4, 5) else None)
        if f == 4:  # the clamp snaps shut
            for k in range(6):
                ang = k * 1.047 + 0.3
                put(a, cx + math.cos(ang) * 16, fy - 6 + math.sin(ang) * 8, WHITE)
                put(a, cx + math.cos(ang) * 18, fy - 6 + math.sin(ang) * 9, FROST)
        if f < 3:
            for k in range(8):
                ang = k * 0.785 + f * 0.2
                put(a, cx + math.cos(ang) * (rx + 4), fy + math.sin(ang) * (ry + 2), FROST if k % 2 else RIME)
        fr.append(ink(a))
    p1 = add("monster_sealed", fr, fps=14, pivot=(cx, fy), host="monster")
    fr = []
    for f in range(4):
        a = cv(W, H)
        seal_ring(a, 13, 4.5, 10, glint_at=[3.6, 4.6, 5.6, None][f])
        for k in range(3):
            u = ((f / 4) + k / 3) % 1.0
            put(a, cx - 8 + k * 8, fy - 4 - u * 14, RIME if u < 0.6 else ICE)
        fr.append(ink(a))
    p2 = add("monster_sealed_hold", fr, fps=6, loop=True, pivot=(cx, fy), host="monster")
    key("event:monster_sealed", cast=p1, overlay=p2, anchor="caster", anchors={"cast": "caster", "overlay": "caster"},
        rotate=False, tint=None,
        note="the Rimeseal Ring seals a normal monster: the clamp plays once, the hold loops for the event's ticks "
             "(seconds = ticks / 30)")


# ================================================================== THE IRON BARROW
def barrow():
    group("barrow")
    # hum: the lodestone hums; dark iron rings pulse out of the stone and iron filings creep in
    S = 60
    c = S / 2
    gg = rng("hum")
    filings = [(gg.random() * 2 * math.pi, gg.random()) for _ in range(12)]
    yy, xx = np.mgrid[0:S, 0:S]
    sec16 = (np.floor((np.arctan2(yy + 0.5 - c, xx + 0.5 - c) + math.pi) / (2 * math.pi) * 16)).astype(int)
    fr = []
    for f in range(8):
        a = cv(S, S)
        for j in range(3):
            u = ((f + j * 8 / 3) % 8) / 8
            r = 5 + u * 21
            band = disc_mask(S, S, c, c, r + 1) & ~disc_mask(S, S, c, c, r - 0.6)
            if u > 0.7:
                band &= (sec16 % 2) == 0
            a[band] = IRON if u < 0.35 else STEEL if u < 0.7 else SLATE
            if u < 0.35:
                a[band & (yy < c)] = RIME
        for (ang, ph) in filings:
            u = (ph + f / 8) % 1.0
            r = 26 - u * 20
            x, y = c + math.cos(ang) * r, c + math.sin(ang) * r
            put(a, x, y, IRON)
            put(a, x + math.cos(ang), y + math.sin(ang), SLATE)
        blob(a, c, c, 3 + (f % 2), BP["dark_iron"])
        fr.append(ink(a))
    p = add("hum", fr, fps=8, host="lodestone", radius_px=26)
    key("event:hum", cast=p, anchor="ground", rotate=False, tint=None,
        note="the lodestone hums for 30 ticks before the drag: at the event's (x, y), 8 frames at 8 fps = 1 s")

    # hum:slide: dust dragged up behind a delver pulled towards the stone; faces right, pivot at the feet
    W, H = 62, 16
    px, gy = 57, 12
    fr = []
    for f in range(7):
        a = cv(W, H)
        L = [18, 34, 48, 52, 52, 50, 48][f]
        for side in (-2, 2):  # two scrape lines from the heels
            for x in range(px - L, px - 2):
                if (x + side) % 5 == 0:
                    continue
                put(a, x, gy + side * 0.5, LEATHER if x > px - L * 0.6 else BARK)
        for k in range(7):  # dust puffs kicked along the streak
            t = k / 6
            x = px - 4 - t * (L - 6)
            sz = (3.2 - t * 1.8) * (1 if f < 4 else 1 - (f - 3) * 0.18)
            y = gy - 1 - sz * 0.6 - (f * 0.4 if k % 2 else 0)
            if sz > 0.8:
                blob(a, x, y, sz, BP["dust"])
        a = ink(a)
        if f >= 4:
            a = thin(a, [0.8, 0.55, 0.3][f - 4], b=2, salt=f)
        fr.append(a)
    p = add("hum_slide", fr, fps=15, pivot=(px, gy + 1), host="delver", faces="right")
    key("event:hum:slide", cast=p, anchor="caster", rotate=True, tint=None,
        note="the drag (6 ticks): rides with the delver; aim = the slide's direction, towards the lodestone")

    # Ferrun's states: overlays round his body (about 80 px wide), the pivot at his feet
    W, H = 108, 128
    px, fy = 54, 122

    def plate(a, x, y, w, h, lift):
        m = ellipse_mask(W, H, x, y - lift, w, h)
        paint(a, m, BP["metal"], 1)
        for dx in range(-int(w) + 2, int(w) - 1):  # the hot seam under a lifted plate
            put(a, x + dx, y - lift + h + 1, FLAME if dx % 3 else EMBER)

    rivets = [(-30, -92), (30, -92), (-36, -78), (36, -78), (-14, -66), (14, -66), (0, -58), (-22, -40), (22, -40),
              (-18, -18), (18, -18), (0, -100)]
    fr = []
    for f in range(6):
        a = cv(W, H)
        lift = [1, 2, 3, 3, 2, 1][f]
        plate(a, px - 38, fy - 96, 8, 5, lift)
        plate(a, px + 38, fy - 96, 8, 5, lift + (1 if f % 2 else 0))
        plate(a, px - 30, fy - 30, 6, 4, lift - 1)
        plate(a, px + 30, fy - 30, 6, 4, lift)
        for k, (rx_, ry_) in enumerate(rivets):
            x, y = px + rx_, fy + ry_
            disc(a, x, y, 1.6, EMBER)
            put(a, x, y, FLAME if (k + f) % 3 else WHITE)
            put(a, x - 1, y - 1, FLAME)
        g2 = rng(400 + f)
        for k in range(7):  # sparks spitting off the rivets
            rx_, ry_ = rivets[int(g2.integers(0, len(rivets)))]
            ang = -math.pi / 2 + (g2.random() - 0.5) * 2.2
            d = 3 + g2.random() * 7
            x, y = px + rx_ + math.cos(ang) * d, fy + ry_ + math.sin(ang) * d
            put(a, x, y, FLAME if k % 2 else WHITE)
            put(a, x - math.cos(ang), y - math.sin(ang), EMBER)
        fr.append(ink(a))
    p = add("ferrun_exposed", fr, fps=10, loop=True, pivot=(px, fy), host="boss:ferrun")
    key("event:boss_state:exposed", overlay=p, anchor="caster", anchors={"overlay": "caster"}, loop=True,
        rotate=False, tint=None,
        note="Ferrun Exposed (150% from every type): rivets glow, plates lift, sparks; loop for the event's ticks")

    gg = rng("hallowed")
    hal_motes = [((gg.random() - 0.5) * 70, gg.random()) for _ in range(10)]
    fr = []
    for f in range(6):
        a = cv(W, H)
        cx_, cy_ = px, fy - 56
        for k in range(28):  # a turning dotted sheen round him
            if k % 4 == 3:
                continue
            t = 2 * math.pi * k / 28 + f * (2 * math.pi / 28) * 4 / 6
            x, y = cx_ + math.cos(t) * 46, cy_ + math.sin(t) * 58
            put(a, x, y, WHITE if k % 4 == 0 else RIME)
            if k % 4 == 0:
                put(a, x, y + 1, ICE)
        hm = ellipse_mask(W, H, cx_, fy - 112, 13, 3.5) & ~ellipse_mask(W, H, cx_, fy - 112, 10.5, 1.6)
        a[hm] = RIME
        a[hm & (np.mgrid[0:H, 0:W][0] < fy - 112)] = WHITE
        for k, (dx, ph) in enumerate(hal_motes):  # motes rising inside the sheen
            u = (ph + f / 6) % 1.0
            x, y = cx_ + dx, fy - 8 - u * 100
            put(a, x, y, WHITE if u < 0.6 else RIME)
            if k % 3 == 0:
                put(a, x, y + 1, RIME)
        fr.append(ink(a))
    p = add("ferrun_hallowed", fr, fps=8, loop=True, pivot=(px, fy), host="boss:ferrun")
    key("event:boss_state:hallowed", overlay=p, anchor="caster", anchors={"overlay": "caster"}, loop=True,
        rotate=False, tint=None, note="Ferrun Hallowed (50% from every type): a holy white sheen; loop for the ticks")

    # rite: the Quicksilver Draught; mercury beads rise over the delver, then a small rune
    W, H = 40, 60
    cx, fy = 20, 59
    gg = rng("quicksilver")
    beads = [(cx + (gg.random() - 0.5) * 20, gg.random() * 4, 1 + gg.random() * 1.2) for _ in range(11)]
    RUNE = ["c...c", "cc.cc", "c.c.c", "c...c", "c...c"]
    fr = []
    for f in range(12):
        a = cv(W, H)
        for k, (x0, t0, sz) in enumerate(beads):
            u = (f - t0) / 6
            if 0 <= u <= 1:
                x = x0 + math.sin(u * 7 + k) * 1.5
                y = fy - 2 - u * 40
                blob(a, x, y, sz + 0.4, BP["metal"])
                put(a, x - 0.5, y - 0.5, WHITE)
        if f < 6:  # a silver sheen pooling at the feet
            m = ellipse_mask(W, H, cx, fy - 1, 9 + f, 2.5) & ~ellipse_mask(W, H, cx, fy - 1, 7 + f, 1.4)
            a[m] = IRON
            a[m & (np.mgrid[0:H, 0:W][1] < cx)] = RIME
        if 6 <= f <= 10:
            r = from_rows(RUNE, {"c": WHITE if f in (6, 7) else RIME if f < 10 else IRON})
            stamp_c(a, r, cx, 12)
            if f in (6, 7):
                ring(a, cx, 12, 5 + (f - 6) * 2, 6 + (f - 6) * 2, RIME, fade=0.8)
        a = ink(a)
        if f >= 10:
            a = thin(a, 0.6 if f == 10 else 0.3, b=2, salt=f)
        fr.append(a)
    p = add("quicksilver_draught", fr, fps=12, pivot=(cx, fy), host="delver")
    key("event:rite:quicksilver_draught", cast=p, anchor="caster", rotate=False, tint=None,
        note="the Quicksilver Draught taken (+3 Mana resistance): mercury rises, a rune sets above the head")

    # rite: the Anvil Rite; the delver stood under the hammer: an anvil-ring burst and sparks
    S = 60
    c = S / 2
    gg = rng("anvil_rite")
    sp = [(gg.random() * 2 * math.pi, 10 + gg.random() * 16) for _ in range(12)]
    yy, xx = np.mgrid[0:S, 0:S]
    sec12 = (np.floor((np.arctan2(yy + 0.5 - c, xx + 0.5 - c) + math.pi) / (2 * math.pi) * 12)).astype(int)
    fr = []
    for f in range(8):
        a = cv(S, S)
        if f == 0:
            blob(a, c, c, 6, BP["white"])
            rays(a, c, c, 8, 6, 11, [WHITE, RIME, IRON], rot=0.39)
        else:
            r = [0, 8, 13, 17, 20, 22, 24, 25][f]
            m = disc_mask(S, S, c, c, r) & ~disc_mask(S, S, c, c, r - (3 if f < 4 else 2))
            if f >= 5:
                m &= (sec12 % 3) != (f % 3)
            paint(a, m, BP["metal"], 1)
            if f < 4:  # the ring's echo
                arcpts(a, c, c, r + 3, r + 3, -2.6, -0.6, RIME)
            for (ang, d) in sp:
                u = min(1.0, f / 5)
                dd = 4 + d * u
                x, y = c + math.cos(ang) * dd, c + math.sin(ang) * dd + u * u * 4
                if f < 7:
                    put(a, x, y, WHITE if f < 3 else FLAME)
                    put(a, x - math.cos(ang), y - math.sin(ang), FLAME if f < 3 else EMBER)
        a = ink(a)
        if f >= 7:
            a = thin(a, 0.5, salt=f)
        fr.append(a)
    p = add("anvil_rite", fr, fps=14, host="delver")
    key("event:rite:anvil_rite", cast=p, anchor="caster", rotate=False, tint=None,
        note="the Anvil Rite taken (+3 Physical resistance): an anvil-ring burst and sparks on the delver")

    # rite_refused: a small grey puff
    S = 26
    fr = []
    for f in range(5):
        a = cv(S, S)
        u = f / 4
        for k in range(4):
            ang = k * 1.57 + 0.5
            d = 2 + u * 6
            blob(a, S / 2 + math.cos(ang) * d, S / 2 + math.sin(ang) * d * 0.7 - u * 3, 3 - u * 1.4, BP["smoke"])
        a = ink(a)
        if f >= 3:
            a = thin(a, 0.6 if f == 3 else 0.3, b=2, salt=f)
        fr.append(a)
    p = add("rite_refused", fr, fps=12, host="delver")
    key("event:rite_refused", cast=p, anchor="caster", rotate=False, tint=None,
        note="a rite refused (taken before, sealed rift, one per visit): a small grey puff")

    # anvil: the drop-hammer lands on the anvil; a dust ring of 32 px and sparks
    S = 82
    c = S / 2
    gg = rng("anvil")
    sp = [(-math.pi / 2 + (gg.random() - 0.5) * 2.6, 1.2 + gg.random() * 1.6) for _ in range(14)]
    dust = [(2 * math.pi * k / 16 + gg.random() * 0.3, 0.8 + gg.random() * 0.5) for k in range(16)]
    fr = []
    for f in range(9):
        a = cv(S, S)
        p_ = (f + 1) / 9
        if f < 8:
            for (ang, sc) in dust:
                d = 8 + 24 * (1 - (1 - p_) ** 2)
                rr = max(1.2, 4.2 - 3.0 * p_) * sc
                blob(a, c + math.cos(ang) * d, c + math.sin(ang) * d * 0.9, rr, BP["dust"])
        if f <= 1:
            blob(a, c, c, [7, 4][f], BP["white"])
            rays(a, c, c, 10, 6, [12, 16][f], [WHITE, RIME, FLAME], rot=0.31)
        for (ang, v) in sp:
            x = c + math.cos(ang) * v * f * 2.6
            y = c + math.sin(ang) * v * f * 2.6 + 0.9 * f * f
            if 1 <= f < 8 and y < S - 2:
                put(a, x, y, WHITE if f < 3 else FLAME if f < 6 else EMBER)
                if f < 5:
                    put(a, x - math.cos(ang), y - math.sin(ang) - 1, FLAME)
        a = ink(a)
        if f >= 7:
            a = thin(a, 0.5 if f == 7 else 0.25, salt=f)
        fr.append(a)
    p = add("anvil", fr, fps=14, host="anvil", radius_px=32)
    key("event:anvil", impact=p, anchor="ground", rotate=False, tint=None, radius_px=32,
        note="the drop-hammer lands on the anvil (every 300 ticks): sparks and a 32 px dust ring at the anvil")


# ================================================================== THE VERDIGRIS SHAFT
LAMP = (BRICK, EMBER, FLAME, WHITE, MAROON)          # the lamp's own flame (the Shaft's lamps burn Flame)
OIL = (INK, DEEP, SLATE, IRON, STEEL)
GAS = (DEEP, PINE, SLATE, STEEL, INK)                # Blackdamp: murky slate and olive, plainly gas


def shaft():
    group("shaft")
    p = add_part("lamp_lit", K.flash(LAMP, r=6, kind="star", seed=seed_of("lamp_lit")), host="delver")
    key("event:lamp:lit", cast=p, anchor="caster", rotate=False, tint=None, note="the lamp's flame catches, at the hand")
    p = add_part("lamp_out", K.flash(KP["smoke"], r=6, kind="puff", seed=seed_of("lamp_out")), host="delver")
    key("event:lamp:out", cast=p, anchor="caster", rotate=False, tint=None, note="the lamp gutters out: a smoke wisp")
    p = add_part("lamp_shutter", K.pop(KP["iron"], r=5, kind="star", seed=seed_of("lamp_shutter")), host="delver")
    key("event:lamp:shut", cast=p, anchor="caster", rotate=False, tint=None, note="the tin shutter closes: a glint")
    key("event:lamp:open", cast=p, anchor="caster", rotate=False, tint=None, note="the tin shutter opens: a glint")
    p = add_part("lamp_filled", K.pop(OIL, r=6, kind="absorb", seed=seed_of("lamp_filled")), host="delver")
    key("event:lamp:filled", cast=p, anchor="caster", rotate=False, tint=None, note="oil drawn from a keg into the lamp")
    z = add_part("cloud", K.zone(GAS, 32, kind="cloud", seed=seed_of("cloud")), radius_px=32)
    land = add_part("cloud_land", K.burst(GAS, 20, kind="splash", seed=seed_of("cloud_land")))
    key("event:cloud", impact=land, zone=z, anchor="ground", rotate=False, tint=None, radius_px=32, loop=True,
        note="Blackdamp: the landing puff, then the cloud loops for its ticks (the event's 'ticks'); lamps inside go out")
    key("event:cloud:land", impact=land, anchor="ground", rotate=False, tint=None, radius_px=20)
    big = add_part("firedamp", K.burst(KP["fire"], 44, kind="splash", seed=seed_of("firedamp")), radius_px=44)
    ring_ = add_part("firedamp_ring", K.burst(KP["fire"], 44, kind="shock", seed=seed_of("firedamp_ring")), radius_px=44)
    key("event:firedamp", cast=ring_, impact=big, impact_large=big, anchor="ground", rotate=False, tint=None,
        radius_px=44, note="the gas ignites: play on every cloud's point (Sim's clouds); the hall lights for 60 ticks")


# ================================================================== THE STELE, LORDSTONES, LORDS, THE WAR CAMP
BRONZE = (BARK, LEATHER, TAN, FAIR, BRICK)
LORDSTONE = (INK, SLATE, RIME, WHITE, DEEP)
WOOD = (BARK, LEATHER, TAN, FAIR, MAROON)


def reeling_overlay():
    """Bronze stars and motes circling above a lord's head (128 px class): the strip's pivot is at the feet so
    it sits on the lord; the ring rides about 100 px up."""
    W, H = 84, 124
    cx, cy = W // 2, 16
    fr = []
    for f in range(8):
        a = cv(W, H)
        for k in range(5):
            th = 2 * math.pi * (k / 5 + f / 8)
            x, y = cx + math.cos(th) * 30, cy + math.sin(th) * 7
            if k % 2 == 0:
                glint(a, x, y, 3, TAN, WHITE)
            else:
                glint(a, x, y, 2, FAIR, WHITE)
        arcpts(a, cx, cy, 34, 9, math.pi * (0.1 + f / 8), math.pi * (0.7 + f / 8), LEATHER)
        arcpts(a, cx, cy, 34, 9, math.pi * (1.1 + f / 8), math.pi * (1.5 + f / 8), TAN)
        fr.append(ink(a))
    return fr


def shroud_column(frames):
    """The summon's rising column played backwards: a lord sinking away."""
    return list(reversed(frames))


def lords():
    group("lords")
    p = add_part("stele", K.summon(K.PAL["soul"], r=14, seed=seed_of("stele")), host="stele")
    key("event:stele", impact=p, anchor="ground", rotate=False, tint=None,
        note="an offering laid: the shard dissolves upward into the Stele's rune ring")
    p = add_part("stele_refused", K.flash(KP["smoke"], r=8, kind="puff", seed=seed_of("stele_refused")), host="stele")
    key("event:stele_refused", cast=p, anchor="caster", rotate=False, tint=None, note="refused: a dull grey puff")
    c = add_part("keyed_cast", K.flash(LORDSTONE, r=10, kind="implode", seed=seed_of("keyed_cast")))
    i = add_part("keyed", K.burst(LORDSTONE, 28, kind="spikes", seed=seed_of("keyed")), radius_px=28)
    key("event:keyed", cast=c, impact=i, anchor="ground", rotate=False, tint=None, radius_px=28,
        note="a lordstone spent at a rift anchor: dark shards and a white core light opening")
    p = add_part("lord_rise", K.burst(KP["dark"], 56, kind="implode", seed=seed_of("lord_rise")), host="lord",
                 radius_px=56)
    key("event:lord_rise", impact=p, anchor="caster", rotate=False, tint=None, radius_px=56,
        note="a lord rises: dark motes converge into a ring (a lord with boss:<id>:rise plays that instead)")
    col = K.summon((INK, DEEP, SLATE, STEEL, INK), r=26, seed=seed_of("lord_leave"))
    col.frames = shroud_column(col.frames)
    p = add_part("lord_leave", col, host="lord")
    key("event:lord_leave", impact=p, anchor="caster", rotate=False, tint=None,
        note="a lord sinks away: a smoke column falling back into the ground")
    crack = add_part("toll_crack", K.burst(BRONZE, 30, kind="crack", seed=seed_of("toll_crack")), host="lord")
    ring_ = add_part("toll", K.burst(BRONZE, 60, kind="shock", seed=seed_of("toll")), host="lord", radius_px=60)
    key("event:toll", cast=crack, impact=ring_, anchor="caster", rotate=False, tint=None, radius_px=60,
        note="a toll paid: fixed damage on the lord; a bronze shock ring with crack lines")
    p = add("reeling", reeling_overlay(), fps=10, loop=True, pivot=(42, 123), host="lord")
    key("status:reeling", cast=p, anchor="target", loop=True, rotate=False, tint=None,
        note="a lord Reeling (no action, 150% damage taken) for the event's ticks: loops above its head")
    p = add_part("drum", K.burst(BRONZE, 24, kind="shock", seed=seed_of("drum")), host="drum", radius_px=24)
    key("event:drum", impact=p, anchor="ground", rotate=False, tint=None, radius_px=24, note="a war-drum's beat")
    p = add_part("drum_broken", K.burst(WOOD, 18, kind="spikes", seed=seed_of("drum_broken")), host="drum")
    key("event:drum:broken", impact=p, anchor="ground", rotate=False, tint=None, note="a drum falls: splinters and hide")


# ================================================================== RACE MECHANICS
EMBERP = (MAROON, BRICK, EMBER, FLAME, BARK)
WORD = (SLATE, SOUL_DARK, SOUL_LIGHT, WHITE, IRON)
SENSE = (DEEP, SLATE, RIME, WHITE, STEEL)
BEAST = (BARK, LEATHER, TAN, FAIR, SLATE)
RAINBOW = [EMBER, FLAME, VENOM, ICE, SOUL_LIGHT, FAIR]


def rainbow(frames, cx, cy):
    """Recolour the light pixels of a soul-coloured burst by their angle round the centre: the warden orb's
    rainbow."""
    out = []
    for f in frames:
        a = f.copy()
        h, w = a.shape[:2]
        yy, xx = np.mgrid[0:h, 0:w]
        ang = (np.arctan2(yy - cy, xx - cx) + math.pi) / (2 * math.pi)
        idx = (ang * len(RAINBOW)).astype(int) % len(RAINBOW)
        lit = (a[..., 3] > 0) & ~(np.all(a[..., :3] == INK[:3], axis=-1)) & ~(np.all(a[..., :3] == WHITE[:3], axis=-1))
        for k, col in enumerate(RAINBOW):
            a[lit & (idx == k)] = col
        out.append(a)
    return out


def races():
    group("races")
    p = add_part("raw_mark", K.pop(EMBERP, r=8, kind="brand", seed=seed_of("raw_mark")), host="delver")
    key("event:raw_mark", cast=p, anchor="caster", rotate=False, tint=None,
        note="a Barbarian's raw mark flares; with left 0 it has set")
    p = add_part("raw_mark_glow", K.overlay(EMBERP, kind="aura", mote="spark", r=10, count=4,
                                            seed=seed_of("raw_mark_glow")), host="delver")
    key("status:raw_mark", cast=p, anchor="target", loop=True, rotate=False, tint=None,
        note="Raw Mark while its ticks are served: a faint ember glow")
    b = K.burst(K.PAL["soul"], 22, kind="ring", seed=seed_of("upgrade"))
    b.frames = rainbow(b.frames, b.pivot[0], b.pivot[1])
    p = add_part("upgrade", b, host="delver", radius_px=22)
    key("event:upgrade", impact=p, anchor="caster", rotate=False, tint=None,
        note="a rainbow orb upgrades the essence it matches: the warden orb's rainbow ring")
    # the Old Tongue
    z = add_part("word_stay", K.zone(WORD, 12, kind="rune", seed=seed_of("word_stay")), host="delver", radius_px=12)
    mk = add_part("word_stay_chain", K.marker(WORD, "chain"), host="delver")
    key("skill:word_stay", zone=z, marker=mk, anchor="target", anchors={"zone": "target", "marker": "target"},
        rotate=False, tint=None, note="Stay: a binding glyph under one monster within 96 px for 90 ticks")
    p = add_part("word_fall", K.burst(WORD, 48, kind="shock", seed=seed_of("word_fall")), radius_px=48)
    key("skill:word_fall", impact=p, anchor="caster", anchors={"impact": "caster"}, rotate=False, tint=None,
        radius_px=48, note="Fall: monsters within 48 px knocked down and pushed 16 px")
    c = add_part("word_burn_cast", K.flash(KP["fire"], r=8, kind="glyph", seed=seed_of("word_burn_cast")))
    t = add_part("word_burn", K.beam(KP["fire"], 96, w=9, seed=seed_of("word_burn")), length_px=96)
    key("skill:word_burn", cast=c, travel=t, anchor="line", anchors={"cast": "caster", "travel": "line"},
        rotate=True, tint=None, length_px=96, note="Burn: a 96 px line of fire")
    p = add_part("word_mend", K.pop(K.PAL["holy"], r=8, kind="heal", seed=seed_of("word_mend")), host="delver")
    key("skill:word_mend", impact=p, anchor="target", anchors={"impact": "target"}, rotate=False, tint=None,
        note="Mend: one ally within 96 px loses a status and heals 10% (healing is safety: lantern light)")
    p = add_part("dread_presence", K.zone(KP["dark"], 64, kind="aura", seed=seed_of("dread_presence")), radius_px=64)
    key("skill:dread_presence", overlay=p, anchor="caster", anchors={"overlay": "caster"}, loop=True, rotate=False,
        tint=None, radius_px=64, note="Dread Presence: always on, 64 px; draw faintly, local delver only")
    # the clan senses
    p = add_part("night_eyes", K.marker(SENSE, "eye"), host="delver")
    c = add_part("night_eyes_cast", K.flash(SENSE, r=10, kind="star", seed=seed_of("night_eyes")))
    key("skill:night_eyes", cast=c, marker=p, anchor="caster", anchors={"cast": "caster", "marker": "caster"},
        rotate=False, tint=None, note="Night Eyes: light and view +32 px for 150 ticks")
    p = add_part("deep_nose", K.flash(BEAST, r=10, kind="implode", seed=seed_of("deep_nose")), host="delver")
    key("skill:deep_nose", cast=p, anchor="caster", rotate=False, tint=None,
        note="Deep Nose: scent drawn in; rations, torches and noonshards within 240 px marked")
    p = add_part("long_ears", K.burst(KP["smoke"], 40, kind="ring", seed=seed_of("long_ears")), radius_px=40)
    key("skill:long_ears", cast=p, anchor="caster", rotate=False, tint=None, radius_px=40,
        note="Long Ears: sound rings; monsters within 160 px show through walls")
    p = add_part("trail", K.marker(BEAST, "up"), host="delver")
    key("skill:trail", marker=p, anchor="caster", anchors={"marker": "caster"}, rotate=True, tint=None,
        note="Trail: an arrow towards the nearest portal within 640 px (rotate to it)")
    # the pact beast
    p = add_part("beast_call", K.summon(BEAST, r=12, seed=seed_of("beast_call")), host="delver")
    key("event:beast:call", impact=p, anchor="caster", rotate=False, tint=None, note="the pact beast is called")
    p = add_part("beast_death", K.flash(KP["dust"], r=8, kind="puff", seed=seed_of("beast_death")), host="delver")
    key("event:beast:death", cast=p, anchor="caster", rotate=False, tint=None, note="the pact beast falls")
    p = add_part("beast_empower", K.burst(BEAST, 18, kind="implode", seed=seed_of("beast_empower")), host="delver")
    key("event:beast:empower", impact=p, anchor="caster", rotate=False, tint=None,
        note="the beast merges into its owner (300 ticks of speed and quicker recovery)")
    p = add_part("beast_sense", K.flash(SENSE, r=8, kind="star", seed=seed_of("beast_sense")), host="delver")
    key("event:beast:sense", cast=p, anchor="caster", rotate=False, tint=None, note="the beast's sharpened sense")


# ================================================================== NEW ESSENCES AHEAD OF THE SIM
def essences():
    group("essences")
    c = add_part("dread_howl_cast", K.flash(KP["dark"], r=12, kind="swirl", seed=seed_of("dread_howl_cast")))
    i = add_part("dread_howl", K.burst(KP["dark"], 64, kind="shock", seed=seed_of("dread_howl")), radius_px=64)
    key("skill:dread_howl", cast=c, impact=i, anchor="caster", anchors={"cast": "caster", "impact": "caster"},
        rotate=False, tint=None, radius_px=64, note="Dread Howl: normal monsters within 128 px Feared (scale to 128)")
    i = add_part("inhale", K.burst(KP["smoke"], 60, kind="implode", seed=seed_of("inhale")), radius_px=60)
    key("skill:inhale", cast=i, anchor="caster", rotate=False, tint=None, radius_px=60,
        note="Inhale: normal monsters within 128 px drawn 120 px in over 60 ticks")
    z = add_part("lantern_heart", K.zone(KP["pale"], 24, kind="glow", seed=seed_of("lantern_heart")), host="delver",
                 radius_px=24)
    key("skill:lantern_heart", overlay=z, anchor="caster", anchors={"overlay": "caster"}, loop=True, rotate=False,
        tint=None, radius_px=24, note="Lantern Heart: a 48 px pale light that never burns out")
    c = add_part("undying_heart_cast", K.flash(K.PAL["blood"], r=12, kind="star", seed=seed_of("undying_heart_cast")),
                 host="delver")
    i = add_part("undying_heart", K.burst(K.PAL["blood"], 16, kind="ring", seed=seed_of("undying_heart")),
                 host="delver")
    key("skill:undying_heart", cast=c, impact=i, anchor="caster", anchors={"cast": "caster", "impact": "caster"},
        rotate=False, tint=None, note="Undying Heart: the reprieve, 1 HP for 30 ticks")
    MAP["skill:snowveil_skill"] = {"reuse": "skill:snowveil", "note": "the sim's id for the Rimefox's Snowveil"}


# ================================================================== contact sheets
HOSTS = {  # candidate sprite keys (other helpers may be renaming bosses), placement
    "delver": (["delver/human_vanguard_idle"], "follow"),
    "monster": (["monster/hollow_mail_idle"], "follow"),
    "boss:halrec": (["boss/ser_halrec_idle", "boss/halrec_idle"], "follow"),
    "boss:grusk": (["boss/grusk_idle"], "follow"),
    "boss:ferrun": (["boss/ferrun_idle"], "follow"),
    "lord": (["boss/morrowgrim_idle"], "follow"),
    "brazier": (["tiles/rimehollow_brazier"], "ground"),
    "lodestone": (["tiles/iron_barrow_lodestone"], "ground"),
    "anvil": (["tiles/iron_barrow_anvil_rite"], "ground"),
    "drum": (["tiles/shale_waste_war_drum"], "ground"),
    "font": (["tiles/sanguine_bastion_chapel_font"], "ground"),
    "stele": (["tiles/device_stele"], "ground"),
}
_REF: dict[str, tuple] = {}


def _sheets_known():
    man = json.loads((SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"]
    for frag in sorted(style.MANIFESTS.glob("*.json")):  # the merged manifest may be mid-rebuild
        man.update(json.loads(frag.read_text(encoding="utf-8")))
    return man


def ref(keys):
    keys = [keys] if isinstance(keys, str) else keys
    for k in keys:
        if k in _REF:
            return _REF[k]
    man = _sheets_known()
    for k in keys:
        if k in man and (SPRITES / f"{k}.png").exists():
            e = man[k]
            fw, fh = e["frame"]
            img = pixel.load(SPRITES / f"{k}.png")[0:fh, 0:fw].copy()
            al = img[..., 3]
            img[..., 3] = np.where((al == style.HAIR_ALPHA) | (al == style.CLOTH_ALPHA), 255, al)
            _REF[k] = (img, tuple(e["pivot"]))
            return _REF[k]
    raise KeyError(f"no sprite among {keys}")


def on_host(name):
    """The strip's frames drawn over its host as FxLayer would place them (feet pivot at the feet, any other
    lifted by 0.42 of the host's pivot height). Ground effects sit on the device's pivot."""
    s = STRIPS[name]
    hk, mode = HOSTS[s["host"]]
    himg, (hpx, hpy) = ref(hk)
    fw, fh = s["frames"][0].shape[1], s["frames"][0].shape[0]
    px, py = s["pivot"]
    lift = 0
    if mode == "follow" and py < 0.75 * fh:
        lift = int(round(hpy * 0.42))
    ex, ey = hpx - px, hpy - lift - py  # effect's top-left relative to the host's top-left
    x0, y0 = min(0, ex), min(0, ey)
    x1, y1 = max(himg.shape[1], ex + fw), max(himg.shape[0], ey + fh)
    out = []
    for f in s["frames"]:
        a = cv(x1 - x0, y1 - y0)
        stamp(a, himg, -x0, -y0)
        stamp(a, f, ex - x0, ey - y0)
        out.append(a)
    return out


def grid_img(frames, k, maxw, gap=2):
    """Frames scaled by k, wrapped onto as many lines as maxw needs."""
    fw, fh = frames[0].shape[1] * k, frames[0].shape[0] * k
    per = max(1, (maxw + gap) // (fw + gap))
    rows_n = -(-len(frames) // per)
    cols_n = min(per, len(frames))
    out = cv(cols_n * (fw + gap) - gap, rows_n * (fh + gap) - gap)
    for i, f in enumerate(frames):
        r, cidx = divmod(i, per)
        stamp(out, pixel.scale(f, k) if k > 1 else f, cidx * (fw + gap), r * (fh + gap))
    return out


def make_sheet(gname):
    names = GROUPS.get(gname, [])
    sh = Sheet(f"fx_m4_{gname}", width=1500)
    sh.title(GROUP_TITLES.get(gname, gname))
    dimg, _ = ref("delver/human_vanguard_idle")
    for n in names:
        s = STRIPS[n]
        fr = s["frames"]
        sh.newline()
        big = grid_img(fr, 2, 1440)
        if big.shape[1] > 700:
            sh.add(big, f"{n}  {len(fr)}f {s['fps']}fps{' loop' if s['loop'] else ''}", k=1, bg=style.DEEP)
            sh.newline()
            sh.add(big, None, k=1, bg=BG_SNOW)
        else:
            sh.add(big, f"{n}  {len(fr)}f {s['fps']}fps{' loop' if s['loop'] else ''}", k=1, bg=style.DEEP, gap=6)
            sh.add(big, None, k=1, bg=BG_SNOW)
        sh.newline()
        sh.add(dimg, "delver", k=1, bg=style.DEEP, gap=4)
        if s["host"]:
            ctx = on_host(n)
            g1 = grid_img(ctx, 1, 1300)
            sh.add(g1, f"1x on {s['host']}", k=1, bg=style.DEEP, gap=6)
            sh.add(g1, None, k=1, bg=BG_SNOW, gap=6)
        else:
            g1 = grid_img(fr, 1, 1300)
            sh.add(g1, "1x", k=1, bg=style.DEEP, gap=6)
            sh.add(g1, None, k=1, bg=BG_SNOW, gap=6)
    return sh.save()


# ================================================================== build
BUILDERS = {"bastion": bastion, "monsters": monsters, "barrow": barrow, "shaft": shaft, "lords": lords,
            "races": races, "essences": essences}


DOC = {
    "keys": "event:<type>[:<sub>] keys follow the sim's events (Sim.events). The client plays "
            "event:<type>:<sub> when the map has it, else event:<type>. <sub> is the event's own detail: "
            "device kind (event:device:font), lamp \"what\" (event:lamp:lit, :out, :shut, :open, :filled), "
            "rite (event:rite:quicksilver_draught, event:rite:anvil_rite), boss state "
            "(event:boss_state:exposed, :hallowed), the cloud's landing (event:cloud:land), the hum's slide "
            "(event:hum:slide), a drum broken (event:drum:broken) and the pact beast (event:beast:call, "
            ":death, :empower, :sense).",
    "anchors": "caster = the entity the event names (its slot, monster or lord); target = a second entity when "
               "there is one; ground = the event's point (x, y), or the device, lodestone, cloud or Stele it "
               "names. status:* and skill:* keys keep the status and skill conventions of map_combat and "
               "map_skills.",
    "stages": "status:forsworn works as status:hypothermia: \"stages\" names the overlay of each curse stage, "
              "\"thresholds\" the stacks at which marked, bound and forsworn begin.",
    "frames": "Status overlays are 32x40 with the pivot at the feet (16, 39); a strip whose pivot lies in its "
              "lowest quarter sits at the feet of what it follows, any other is lifted to the body's middle.",
    "reserved": "No SIGNAL red anywhere. FROST only on cold (Grusk's Rimeblood, the Rimeseal). LANTERN only on a "
                "lit lamp.",
}


def check_map():
    bad = []
    for k, e in MAP.items():
        for part in ("cast", "travel", "travel_body", "impact", "impact_large", "zone", "overlay", "marker", "reuse"):
            v = e.get(part)
            if isinstance(v, str) and v.startswith("fx/"):
                nm = v[3:]
                if nm not in STRIPS and not (OUT / f"{nm}.png").exists():
                    bad.append((k, part, v))
            elif part == "reuse" and isinstance(v, str) and not v.startswith("fx/"):
                pass
        for sv in (e.get("stages") or {}).values():
            if sv not in MAP:
                bad.append((k, "stages", sv))
    if bad:
        raise ValueError(f"map_m4: missing strips {bad}")


def build(only: list[str] | None = None) -> None:
    STRIPS.clear()
    GROUPS.clear()
    MAP.clear()
    for gname, fn in BUILDERS.items():
        fn()
    fam = style.Family("fam_fx_m4")
    total = 0
    for name, s in sorted(STRIPS.items()):
        fw, fh = s["frames"][0].shape[1], s["frames"][0].shape[0]
        fam.sheet(style.strip(s["frames"]), "fx", name, (fw, fh), len(s["frames"]), fps=s["fps"], loop=s["loop"],
                  pivot=s["pivot"], extra=s["meta"] or None)
        total += len(s["frames"])
    fam.write()
    check_map()
    doc = {"_doc": DOC}
    doc.update(MAP)
    (OUT / "map_m4.json").write_text(json.dumps(doc, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    print(f"fam_fx_m4: {len(STRIPS)} strips, {total} frames, {len(MAP)} map keys")
    for gname in GROUPS:
        if only and gname not in only:
            continue
        print(make_sheet(gname))


if __name__ == "__main__":
    build(sys.argv[1:] or None)
