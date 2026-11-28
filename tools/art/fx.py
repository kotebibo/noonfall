"""Combat effects, drawn as horizontal strips in game/assets/sprites/fx/.

    python tools/art/build_all.py fx

Colour language: SIGNAL red = danger (telegraph edge only), FROST cyan = cold, LANTERN yellow = warmth
(brazier flame only). Effects have no outline. Every effect is centred in its frame unless noted.
orb_float and orb_absorb are drawn in a neutral grey key (IRON body, RIME and WHITE highlights, STEEL and
SLATE shade, INK outline): the game multiplies them by the essence colour.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
from pixel import blend, canvas, disc_mask, ellipse_mask, outline, rng, shift
from sheet import Sheet, BG_SNOW
import style
from style import (BARK, BRICK, DEEP, EMBER, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON, PINE,
                   RIME, SIGNAL, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, SPRITES)
from tiles import flame_rgba

OUT = SPRITES / "fx"
STRIPS: dict[str, tuple[np.ndarray, int, int, dict]] = {}  # name -> (strip, frames, fps, meta)


# ---------------------------------------------------------------- drawing helpers
def new(w, h):
    return canvas(w, h)


def put(a, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < a.shape[1] and 0 <= y < a.shape[0]:
        a[y, x] = c


def disc(a, cx, cy, r, c):
    m = disc_mask(a.shape[1], a.shape[0], cx, cy, r)
    a[m] = c
    return m


def ring(a, cx, cy, r0, r1, c, fade=1.0):
    h, w = a.shape[:2]
    m = disc_mask(w, h, cx, cy, r1) & ~disc_mask(w, h, cx, cy, r0)
    if fade < 1.0:
        yy, xx = np.mgrid[0:h, 0:w]
        sec = (np.floor((np.arctan2(yy + 0.5 - cy, xx + 0.5 - cx) + math.pi) / (2 * math.pi) * 16).astype(int)) % 16
        m &= ((sec * 7) % 16) / 16.0 < fade
    a[m] = c
    return m


def line(a, x0, y0, x1, y1, c, thick=1):
    x0, y0, x1, y1 = (int(round(v)) for v in (x0, y0, x1, y1))
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        put(a, x0, y0, c)
        if thick > 1:
            put(a, x0 + 1, y0, c)
            if thick > 2:
                put(a, x0, y0 + 1, c)
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def rays(a, cx, cy, n, r0, r1, cols, rot=0.0, jitter=None, lens=None):
    """Straight rays; colour steps along the length (cols inner to outer)."""
    for i in range(n):
        ang = rot + 2 * math.pi * i / n
        L = r1 if lens is None else lens[i % len(lens)]
        steps = max(1, int(L - r0))
        for s in range(steps + 1):
            r = r0 + s
            col = cols[min(len(cols) - 1, s * len(cols) // (steps + 1))]
            put(a, cx + math.cos(ang) * r, cy + math.sin(ang) * r, col)


def flake(a, cx, cy, c, core=WHITE, arm=2):
    for d in range(-arm, arm + 1):
        put(a, cx + d, cy, c)
        put(a, cx, cy + d, c)
    put(a, cx, cy, core)
    put(a, cx + 1, cy + 1, c)
    put(a, cx - 1, cy - 1, c)


def thin(a, level):
    """Erase pixels with an ordered dither so an effect dissolves (level 1 keeps all, 0 none)."""
    m = pixel.bayer(a.shape[1], a.shape[0]) >= level
    out = a.copy()
    out[m] = 0
    return out


def add(name, frames, fps=12, loop=False, pivot=None, **meta):
    fw = frames[0].shape[1]
    fh = frames[0].shape[0]
    STRIPS[name] = (style.strip(frames), len(frames), fps, dict(frame=(fw, fh), loop=loop, pivot=pivot, meta=meta))


def clean(a):
    """Drop single pixels with no 8-neighbour (orphans) except on purpose-built sparks."""
    m = a[..., 3] > 0
    n = np.zeros_like(m, dtype=int)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            if dx or dy:
                n += shift(m, dx, dy).astype(int)
    return a


# ---------------------------------------------------------------- hits
def hit_light():
    fr = []
    for f in range(4):
        a = new(16, 16)
        c = 8
        if f == 0:
            disc(a, c, c, 2.3, WHITE)
        elif f == 1:
            rays(a, c, c, 8, 1, 6, [WHITE, WHITE, RIME], 0.4, lens=[6, 4])
            disc(a, c, c, 1.6, WHITE)
        elif f == 2:
            rays(a, c, c, 8, 3, 7, [RIME, ICE, STEEL], 0.4, lens=[7, 5])
            put(a, c, c, RIME)
        else:
            rays(a, c, c, 8, 5, 7, [STEEL], 0.4, lens=[7, 6])
        fr.append(pixel.drop_shadow(a, 1, 1, STEEL))
    add("hit_light", fr, fps=20, pivot=(8, 8))


def hit_heavy():
    fr = []
    for f in range(5):
        a = new(24, 24)
        c = 12
        if f == 0:
            disc(a, c, c, 4.5, WHITE)
        elif f == 1:
            disc(a, c, c, 3.5, WHITE)
            rays(a, c, c, 8, 3, 11, [WHITE, RIME, FLAME, EMBER], 0.0, lens=[11, 7, 9, 7])
        elif f == 2:
            ring(a, c, c, 6, 8, EMBER)
            rays(a, c, c, 8, 6, 11, [FLAME, EMBER], 0.0, lens=[11, 8, 10, 8])
            disc(a, c, c, 2.2, RIME)
        elif f == 3:
            ring(a, c, c, 9, 10.5, BRICK, fade=0.7)
            rays(a, c, c, 8, 9, 11, [EMBER, BRICK], 0.0, lens=[11, 10])
            disc(a, c, c, 1.4, ICE)
        else:
            rays(a, c, c, 8, 10, 11, [BRICK], 0.0, lens=[11, 10])
        fr.append(a)
    add("hit_heavy", fr, fps=20, pivot=(12, 12))


def block_spark():
    fr = []
    for f in range(4):
        a = new(16, 16)
        c = 8
        if f == 0:
            line(a, c - 6, c, c + 6, c, WHITE)
            line(a, c, c - 6, c, c + 6, WHITE)
            line(a, c - 3, c - 3, c + 3, c + 3, RIME)
            line(a, c - 3, c + 3, c + 3, c - 3, RIME)
            disc(a, c, c, 1.5, WHITE)
        elif f == 1:
            line(a, c - 4, c, c + 4, c, RIME)
            line(a, c, c - 4, c, c + 4, RIME)
            disc(a, c, c, 1.2, WHITE)
            for (x, y) in [(12, 4), (13, 3), (3, 12), (12, 12), (4, 4)]:
                put(a, x, y, WHITE)
        elif f == 2:
            for (x, y) in [(13, 3), (14, 2), (2, 13), (13, 13), (3, 3), (8, 8)]:
                put(a, x, y, ICE)
            put(a, 8, 7, RIME)
        else:
            for (x, y) in [(14, 1), (1, 14), (14, 14), (1, 1)]:
                put(a, x, y, IRON)
        fr.append(a)
    add("block_spark", fr, fps=20, pivot=(8, 8))


# ---------------------------------------------------------------- cold, poison, numb
def frost_burst():
    fr = []
    N = 80
    c = 40
    radii = [14, 25, 35, 40, 40, 40]
    for f in range(6):
        a = new(N, N)
        r = radii[f]
        if f < 5:
            fade = [1, 1, 1, 0.75, 0.5][f]
            # ice shards at the leading edge
            ring(a, c, c, r - 2, r - 1, RIME, fade)
            ring(a, c, c, r - 1, r + 1, FROST, fade)
            for i in range(14):
                ang = 2 * math.pi * i / 14 + 0.2
                L = 5 if i % 2 else 8
                x0, y0 = c + math.cos(ang) * (r - 3), c + math.sin(ang) * (r - 3)
                x1, y1 = c + math.cos(ang) * (r + L * (0.4 if f > 2 else 0.7)), c + math.sin(ang) * (r + L * (0.4 if f > 2 else 0.7))
                if f < 4:
                    line(a, x0, y0, x1, y1, RIME if i % 2 else WHITE)
            disc(a, c, c, max(2, 12 - f * 3), RIME) if f < 3 else None
        if f == 5:
            ring(a, c, c, 39, 41, FROST, 0.3)
        # snow fleck fill inside
        g = rng(100 + f)
        for _ in range([8, 14, 18, 14, 8, 3][f]):
            ang, rr = g.random() * 2 * math.pi, g.random() * (r - 4 if f < 5 else 38)
            put(a, c + math.cos(ang) * rr, c + math.sin(ang) * rr, RIME if g.random() < 0.7 else FROST)
        if f >= 3:
            for i in range(10):
                ang = 2 * math.pi * i / 10 + 0.5
                x0, y0 = c + math.cos(ang) * 10, c + math.sin(ang) * 10
                line(a, x0, y0, c + math.cos(ang) * (22 - (f - 3) * 3), c + math.sin(ang) * (22 - (f - 3) * 3), STEEL if f < 5 else ICE) if f == 3 else None
        fr.append(a)
    add("frost_burst", fr, fps=15, pivot=(40, 40), radius_px=40)


def chill():
    fr = []
    spots = [(7, 5), (17, 9), (5, 15), (18, 18)]
    for f in range(3):
        a = new(24, 24)
        for i, (x, y) in enumerate(spots):
            yy = y - f * 2 + (3 if i % 2 else 0)
            if i % 2 == 0:
                flake(a, x, yy % 22 + 1, FROST, WHITE, 2)
            else:
                put(a, x, yy % 22 + 1, RIME)
                put(a, x + 1, yy % 22 + 1, FROST)
                put(a, x, yy % 22 + 2, FROST)
        fr.append(a)
    add("chill", fr, fps=8, loop=True, pivot=(12, 12))


def poison():
    fr = []
    for f in range(3):
        a = new(16, 16)
        for i, (x, y0, r) in enumerate([(4, 14, 2.2), (10, 11, 1.8), (13, 14, 1.4), (7, 15, 1.4)]):
            y = y0 - ((f + i) % 3) * 3.5 - i % 2
            m = disc(a, x, y, r, GOBLIN)
            a[m & ~shift(m, 1, 1)] = VENOM
            a[m & ~shift(m, -1, -1)] = PINE
        put(a, 8, 3 + f, VENOM)
        put(a, 8, 4 + f, GOBLIN)
        fr.append(a)
    add("poison", fr, fps=8, loop=True, pivot=(8, 8))


def numb():
    fr = []
    for f in range(3):
        a = new(16, 16)
        for i, (x, y) in enumerate([(3, 4), (11, 3), (8, 10)]):
            o = (f + i) % 3
            pts = [(x, y), (x + 2, y + 1), (x + 1, y + 2), (x + 3, y + 4)]
            if o == 0:
                pts = [(x + 3, y), (x + 1, y + 1), (x + 2, y + 2), (x, y + 4)]
            for (p, q) in zip(pts, pts[1:]):
                line(a, p[0], p[1], q[0], q[1], VENOM if o != 1 else RIME)
            put(a, pts[0][0], pts[0][1], WHITE if o == 2 else IRON)
        fr.append(a)
    add("numb", fr, fps=10, loop=True, pivot=(8, 8))


def snare_trap():
    fr = []
    for f in range(4):
        a = new(16, 16)
        c = 8
        if f == 0:
            ring(a, c, c, 5, 6.5, DEEP)
            for k in range(8):
                ang = 2 * math.pi * k / 8
                put(a, c + math.cos(ang) * 5.6, c + math.sin(ang) * 5.6, GOBLIN)
            disc(a, c, c, 2, PINE)
        elif f in (1, 2):
            disc(a, c, c, 6.2, DEEP)
            disc(a, c, c, 3.4, PINE)
            put(a, c, c, VENOM if f == 2 else GOBLIN)
            put(a, c - 1, c - 1, VENOM)
            for k in range(8):
                ang = 2 * math.pi * k / 8 + 0.2
                x, y = c + math.cos(ang) * 6.4, c + math.sin(ang) * 6.4
                put(a, x, y, RIME if (k + f) % 4 == 0 else IRON)
                put(a, c + math.cos(ang) * 7.4, c + math.sin(ang) * 7.4, IRON if k % 2 else STEEL)
        else:
            disc(a, c, c, 6.2, DEEP)
            for x in range(2, 14):
                put(a, x, c - 1, IRON if x % 2 else RIME)
                put(a, x, c, STEEL if x % 2 else IRON)
                put(a, x, c + 1, IRON if x % 2 == 0 else RIME)
            for (x, y) in [(2, 3), (13, 3), (2, 13), (13, 13)]:
                put(a, x, y, VENOM)
            put(a, 8, 2, VENOM)
            put(a, 8, 14, VENOM)
        fr.append(a)
    add("snare_trap", fr, fps=8, pivot=(8, 8), frame_names=["arming", "armed_0", "armed_1", "snapped"])


# ---------------------------------------------------------------- projectiles
def arrow():
    fr = []
    for f in range(2):
        a = new(16, 8)
        y = 4
        for x in range(2, 12):
            put(a, x, y, LEATHER)
            put(a, x, y - 1, TAN) if x % 3 else None
        # head
        for (x, yy) in [(12, y), (13, y), (14, y), (11, y - 1), (11, y + 1), (12, y - 1), (12, y + 1), (13, y - 1), (13, y + 1)]:
            pass
        poly = [(11, y - 2), (15, y), (11, y + 2)]
        m = pixel.polygon_mask(16, 8, [(11, 2), (15.5, 4), (11, 6)], ss=4)
        a[m] = IRON
        put(a, 12, y - 1, RIME)
        put(a, 13, y, RIME if f == 0 else WHITE)
        # fletching
        for (x, yy) in [(1, y - 2), (2, y - 2), (2, y - 1), (1, y + 2), (2, y + 2), (2, y + 1)]:
            put(a, x - f if False else x, yy, RIME if yy < y else ICE)
        put(a, 3, y - 1, ICE)
        put(a, 3, y + 1, ICE)
        a = outline(a, INK)
        fr.append(a)
    add("arrow", fr, fps=12, loop=True, pivot=(8, 4), faces="right")


def sling_stone():
    fr = []
    for f in range(2):
        a = new(8, 8)
        m = disc(a, 4, 4, 2.6, IRON)
        a[m & ~shift(m, 1, 1)] = RIME
        a[m & ~shift(m, -1, -1)] = SLATE
        if f:
            a[m] = IRON
            a[m & ~shift(m, 1, -1)] = RIME
            a[m & ~shift(m, -1, 1)] = SLATE
        a = outline(a, INK)
        fr.append(a)
    add("sling_stone", fr, fps=12, loop=True, pivot=(4, 4))


def icefall_shard():
    fr = []
    for f in range(3):
        a = new(16, 32)
        top = 2 + f * 2
        pts = [(5, top + 4), (8, top), (11, top + 4), (9, top + 20 + f * 2), (8, top + 24 + f * 2), (7, top + 20 + f * 2)]
        pts = [(5.5, top + 5), (8, top), (10.5, top + 5), (9, top + 19 + f), (8, top + 23 + f), (7, top + 19 + f)]
        m = pixel.polygon_mask(16, 32, pts, ss=4)
        a[m] = ICE
        l = pixel.polygon_mask(16, 32, [(5.5, top + 5), (8, top), (8, top + 23 + f), (7, top + 19 + f)], ss=4)
        a[l] = RIME
        r = pixel.polygon_mask(16, 32, [(10.5, top + 5), (9, top + 19 + f), (8, top + 23 + f), (8.7, top + 8)], ss=4)
        a[r] = STEEL
        a[top + 3, 7] = WHITE
        a[top + 6:top + 12, 7] = WHITE
        for y in range(top + 8, top + 14):
            a[y, 9] = FROST
        a = outline(a, INK)
        # streaks above
        for x, ln in [(6, 4), (8, 6), (10, 3)]:
            for k in range(ln):
                yy = top - 2 - k - (f % 2)
                if yy >= 0:
                    a[yy, x] = FROST if (x == 8) else RIME
        fr.append(a)
    add("icefall_shard", fr, fps=12, loop=True, pivot=(8, 31))


def icefall_impact():
    fr = []
    N = 48
    c = 24
    for f in range(5):
        a = new(N, N)
        if f == 0:
            disc(a, c, c, 9, WHITE)
            disc(a, c, c, 6, RIME)
            rays(a, c, c, 8, 8, 14, [RIME, ICE], 0.2, lens=[14, 11])
        elif f == 1:
            ring(a, c, c, 12, 15, ICE)
            ring(a, c, c, 14, 15, FROST)
            for i in range(10):
                ang = 2 * math.pi * i / 10 + 0.3
                L = 7 if i % 2 else 11
                m = pixel.polygon_mask(N, N, [
                    (c + math.cos(ang - .22) * 13, c + math.sin(ang - .22) * 13),
                    (c + math.cos(ang) * (13 + L), c + math.sin(ang) * (13 + L)),
                    (c + math.cos(ang + .22) * 13, c + math.sin(ang + .22) * 13)], ss=4)
                a[m] = RIME if i % 2 else WHITE
                a[m & ~shift(m, 1, 1)] = ICE if i % 2 == 0 else a[m & ~shift(m, 1, 1)]
        elif f == 2:
            ring(a, c, c, 17, 19, ICE, 0.85)
            ring(a, c, c, 18, 19, FROST, 0.85)
            for i in range(10):
                ang = 2 * math.pi * i / 10 + 0.3
                L = 5 if i % 2 else 8
                x0, y0 = c + math.cos(ang) * 17, c + math.sin(ang) * 17
                line(a, x0, y0, c + math.cos(ang) * (17 + L), c + math.sin(ang) * (17 + L), RIME)
                put(a, c + math.cos(ang) * (17 + L), c + math.sin(ang) * (17 + L), WHITE)
        elif f == 3:
            ring(a, c, c, 20, 21.5, ICE, 0.55)
            g = rng(5)
            for i in range(16):
                ang = 2 * math.pi * i / 16
                rr = 18 + g.random() * 7
                put(a, c + math.cos(ang) * rr, c + math.sin(ang) * rr, RIME if i % 3 else FROST)
        else:
            g = rng(6)
            for i in range(12):
                ang = 2 * math.pi * i / 12 + 0.2
                rr = 6 + g.random() * 16
                put(a, c + math.cos(ang) * rr, c + math.sin(ang) * rr, ICE if i % 2 else STEEL)
        if f >= 1:
            for i in range(6):
                ang = 2 * math.pi * i / 6 + 0.9
                line(a, c + math.cos(ang) * 4, c + math.sin(ang) * 4, c + math.cos(ang) * (12 if f < 4 else 8), c + math.sin(ang) * (12 if f < 4 else 8), STEEL)
        fr.append(a)
    add("icefall_impact", fr, fps=14, pivot=(24, 24))


def brazier_flame():
    fr = []
    for f in range(4):
        a = new(16, 24)
        fl = flame_rgba(16, 20, f, 4, 4.4)
        a[2:22, :] = fl
        g = rng(40 + f)
        for k in range(2):
            put(a, 4 + g.integers(0, 8), 2 + ((f * 3 + k * 5) % 7), FLAME if k else LANTERN)
        fr.append(a)
    add("brazier_flame", fr, fps=8, loop=True, pivot=(8, 22))


# ---------------------------------------------------------------- the rest of the fight
def howl_ring():
    fr = []
    N = 96
    c = 48
    radii = [10, 22, 34, 44, 48]
    for f in range(5):
        a = new(N, N)
        r = radii[f]
        fade = [1, 1, 0.9, 0.7, 0.45][f]
        fade = [1, 1, 0.8, 0.55, 0.3][f]
        ring(a, c, c, r - 2, r - 1, RIME, fade)
        ring(a, c, c, r - 1, r + 1, FROST, fade)
        if f > 0:
            ring(a, c, c, r * 0.6 - 1, r * 0.6, STEEL, fade * 0.8)
        # wind arcs
        for k in range(6):
            ang0 = 2 * math.pi * k / 6 + f * 0.35
            for t in range(10):
                ang = ang0 + t * 0.07
                rr = r * 0.8 - (t % 3 == 0)
                if rr > 3 and t < 5 and fade > 0.5:
                    put(a, c + math.cos(ang) * rr, c + math.sin(ang) * rr, RIME if t < 6 else ICE)
        fr.append(a)
    add("howl_ring", fr, fps=12, pivot=(48, 48), radius_px=48)


def death_puff():
    fr = []
    N = 32
    c = 16
    g = rng(9)
    blobs = [(g.random() * 6.28, 1 + g.random() * 3) for _ in range(7)]
    for f in range(5):
        a = new(N, N)
        spread = [2, 5, 8, 10, 11][f]
        rad = [4.0, 5.0, 5.3, 4.6, 3.6][f]
        for i, (ang, k) in enumerate(blobs):
            x, y = c + math.cos(ang) * spread * (0.5 + 0.2 * k), c + math.sin(ang) * spread * (0.5 + 0.2 * k) - f * 0.8
            rr = rad * (0.7 + 0.1 * k)
            m = disc(a, x, y, rr, IRON)
            a[m & ~shift(m, 1, 1)] = RIME
            a[m & ~shift(m, -1, -1)] = STEEL
        m = disc(a, c, c - f * 0.5, rad + 1, IRON)
        a[m & ~shift(m, 1, 1)] = RIME
        a[m & ~shift(m, -1, -1)] = STEEL
        if f >= 3:
            a = thin(a, [0, 0, 0, 0.7, 0.4][f])
        fr.append(a)
    add("death_puff", fr, fps=12, pivot=(16, 16))


def roll_dust():
    fr = []
    for f in range(4):
        a = new(16, 16)
        for i, (x, r0) in enumerate([(4, 2.0), (8, 2.6), (12, 1.8)]):
            r = r0 + [0, 1.0, 1.4, 1.0][f]
            y = 12 - [0, 1, 3, 4][f] * (0.6 if i == 1 else 1)
            xx = x + (i - 1) * f * 0.8
            m = disc(a, xx, y, r, ICE)
            a[m & ~shift(m, 1, 1)] = RIME
            a[m & ~shift(m, -1, -1)] = IRON
        if f >= 2:
            a = thin(a, [0, 0, 0.85, 0.5][f])
        fr.append(a)
    add("roll_dust", fr, fps=14, pivot=(8, 12))


def streak(name, cols, seed, tail_cols=None):
    fr = []
    for f in range(4 if name == "lunge_trail" else 3):
        a = new(32, 16)
        n = 4 if name == "lunge_trail" else 3
        L = [30, 26, 20, 14][f]
        for k, (yy, ln) in enumerate([(8, 1.0), (6, 0.72), (10, 0.72), (4, 0.4), (12, 0.4)]):
            ll = int(L * ln)
            for x in range(31 - ll, 32):
                t = (x - (31 - ll)) / max(ll, 1)
                col = cols[min(len(cols) - 1, int(t * len(cols)))]
                if k >= 3 and (x % 3 == 0 or t < 0.3):
                    continue
                put(a, x, yy, col)
                if k == 0:
                    put(a, x, yy - 1, col)
                    put(a, x, yy + 1, col)
        if f >= 2:
            a = thin(a, 0.9 if f == 2 else 0.6)
        fr.append(a)
    return fr


def lunge_trail():
    add("lunge_trail", streak("lunge_trail", [BRICK, EMBER, FLAME, RIME], 1), fps=16, pivot=(31, 8), faces="right")


def glacier_charge():
    add("glacier_charge", streak("glacier_charge", [STEEL, ICE, FROST, WHITE], 2), fps=14, pivot=(31, 8), faces="right")


def telegraph_edge():
    fr = []
    for f in range(3):
        a = new(12, 4)
        a[0, :] = SIGNAL
        a[1, :] = SIGNAL
        for x in range(12):
            on = ((x + f * 2) % 6) < 3
            a[2, x] = SIGNAL if on else BRICK
            a[3, x] = BRICK if on else MAROON
        fr.append(a)
    add("telegraph_edge", fr, fps=10, loop=True, pivot=(6, 0), tile_along="x", note="repeat along the edge; rows 0-1 are the 2 px edge")


# ---------------------------------------------------------------- orbs, level up, skills
def orb_body(a, cx, cy, r, bright=True):
    m = disc(a, cx, cy, r, IRON)
    a[m & ~shift(m, 1, 1)] = RIME
    a[m & ~shift(m, -1, -1)] = STEEL
    a[m & ~shift(m, 0, -1) & ~shift(m, -1, 0)] = SLATE
    put(a, cx - r * 0.45, cy - r * 0.45, WHITE)
    put(a, cx - r * 0.45 + 1, cy - r * 0.45, WHITE)
    return m


def orb_float():
    fr = []
    for f in range(4):
        a = new(16, 16)
        bob = [0, -1, -2, -1][f]
        orb_body(a, 8, 8 + bob, 4.2)
        a = outline(a, INK)
        sx, sy = [(2, 3), (13, 5), (12, 12), (3, 11)][f]
        put(a, sx, sy, RIME)
        put(a, sx, sy + 1, WHITE) if f % 2 == 0 else None
        a[15, 5:11] = np.array(style.SHADOW) if f in (1, 3) else a[15, 5:11]
        fr.append(a)
    add("orb_float", fr, fps=8, loop=True, pivot=(8, 8), tint="grey key: multiply by the essence colour")


def orb_absorb():
    fr = []
    for f in range(4):
        a = new(16, 16)
        r = [4.2, 3.4, 2.5, 1.4][f]
        cx, cy = 8 - f * 0.7, 8 - f * 1.6
        # comet tail toward the lower-left (where it came from)
        for k in range(1, 5 + f):
            put(a, cx - k * 0.9, cy + k * 1.6, STEEL if k > 2 else ICE)
            put(a, cx - k * 0.9 + 1, cy + k * 1.6, IRON) if k < 3 else None
        orb_body(a, cx, cy, r)
        a = outline(a, INK)
        if f == 3:
            for (x, y) in [(3, 3), (12, 2), (13, 8), (2, 8)]:
                put(a, x, y, WHITE)
        fr.append(a)
    add("orb_absorb", fr, fps=12, pivot=(8, 8), tint="grey key: multiply by the essence colour")


def level_up():
    fr = []
    W, H = 32, 48
    for f in range(6):
        a = new(W, H)
        cx = 16
        by = 40 - f * 2
        # beam
        hw = [3, 6, 7, 6, 4, 2][f]
        m = np.zeros((H, W), bool)
        yy, xx = np.mgrid[0:H, 0:W]
        beam = (abs(xx - cx + 0.5) < hw) & (yy < 40) & (yy > 6 + f * 2)
        dith = pixel.bayer(W, H) < np.clip(1.0 - abs(xx - cx + 0.5) / max(hw, 1), 0, 1) * 1.4
        a[beam & dith] = SOUL_LIGHT
        a[beam & (abs(xx - cx + 0.5) < max(1, hw // 3))] = WHITE
        if f >= 4:
            a = thin(a, [0, 0, 0, 0, 0.6, 0.3][f])
        # rings
        for k in range(2):
            ry = by - k * 11
            rr = [6, 9, 10, 9, 8, 6][f] - k * 1
            if ry > 4:
                e1 = ellipse_mask(W, H, cx, ry, rr, rr * 0.45)
                e0 = ellipse_mask(W, H, cx, ry, rr - 1.5, rr * 0.45 - 1)
                a[e1 & ~e0] = SOUL_LIGHT if k == 0 else SOUL_DARK
                a[e1 & ~e0 & ~shift(e1, 1, 1)] = WHITE if k == 0 else SOUL_LIGHT
        # sparkles
        g = rng(60 + f)
        for _ in range(5):
            sx = 6 + int(g.integers(0, 20))
            sy = int(g.integers(4, 38)) - f
            put(a, sx, sy, WHITE)
            if g.random() < 0.5:
                put(a, sx, sy - 1, RIME)
                put(a, sx, sy + 1, RIME)
                put(a, sx - 1, sy, RIME)
                put(a, sx + 1, sy, RIME)
        fr.append(a)
    add("level_up", fr, fps=12, pivot=(16, 40))


def shield_bash():
    fr = []
    for f in range(3):
        a = new(32, 32)
        c = 16
        r = [8, 12, 15][f]
        outer = disc_mask(32, 32, c - 5 + f * 1.5, c, r + 1.5)
        inner = disc_mask(32, 32, c - 8 + f * 1.5, c, r - 1.0)
        arc = outer & ~inner
        arc &= (np.mgrid[0:32, 0:32][1] > c - 2)
        if f == 2:
            arc &= pixel.bayer(32, 32) < 0.8
        a[arc] = ICE
        a[arc & ~shift(arc, 1, 1)] = RIME
        a[arc & ~shift(arc, -1, 0)] = WHITE
        a[arc & ~shift(arc, 1, 0)] = STEEL
        a[arc & ~shift(arc, 1, 0) & ~shift(arc, 0, 1)] = ICE
        rays(a, c + 4 + f * 3, c, 6, r - 1, r + 3, [WHITE, RIME], 0.0, lens=[r + 3, r + 1]) if f < 2 else None
        for (x, y) in [(c + r - 2, c - 8), (c + r - 2, c + 8)][: 2]:
            put(a, x, y, IRON)
        fr.append(outline(a, INK))
    add("shield_bash", fr, fps=16, pivot=(10, 16), faces="right")


def pin_root():
    fr = []
    for f in range(3):
        a = new(24, 24)
        c = 12
        g = rng(77)
        for k in range(5):
            ang = 2 * math.pi * k / 5 + 0.3
            ln = [5, 9, 11][f] + (k % 2)
            x, y = c + math.cos(ang) * 3, c + 6 + math.sin(ang) * 2
            for s in range(ln):
                t = s / ln
                x += math.cos(ang) * 0.6 + (math.sin(t * 5 + k) * 0.3)
                y += -0.7 + math.sin(ang) * 0.25
                put(a, x, y, BARK)
                put(a, x + 1, y, BARK)
                put(a, x, y - 1, LEATHER) if s % 2 == 0 else None
            if f >= 1:
                put(a, x, y - 1, GOBLIN)
                put(a, x + 1, y - 2, VENOM) if f == 2 else None
        a = outline(a, INK)
        # ground ring
        e = ellipse_mask(24, 24, c, c + 7, 9, 3)
        e2 = ellipse_mask(24, 24, c, c + 7, 7.5, 2)
        ringm = e & ~e2 & (a[..., 3] == 0)
        a[ringm] = PINE if f else DEEP
        fr.append(a)
    add("pin_root", fr, fps=10, pivot=(12, 19))


# ---------------------------------------------------------------- build and sheet
ORDER = ["hit_light", "hit_heavy", "block_spark", "frost_burst", "chill", "poison", "numb", "snare_trap", "arrow",
         "sling_stone", "icefall_shard", "icefall_impact", "brazier_flame", "howl_ring", "death_puff", "roll_dust",
         "lunge_trail", "glacier_charge", "telegraph_edge", "orb_float", "orb_absorb", "level_up", "shield_bash", "pin_root"]


def build() -> None:
    STRIPS.clear()
    for fn in (hit_light, hit_heavy, block_spark, frost_burst, chill, poison, numb, snare_trap, arrow, sling_stone,
               icefall_shard, icefall_impact, brazier_flame, howl_ring, death_puff, roll_dust, lunge_trail,
               glacier_charge, telegraph_edge, orb_float, orb_absorb, level_up, shield_bash, pin_root):
        fn()
    fam = style.Family("fx")
    total = 0
    for name in ORDER:
        strip, n, fps, d = STRIPS[name]
        fam.sheet(strip, "fx", name, d["frame"], n, fps=fps, loop=d["loop"], pivot=d["pivot"], extra=d["meta"] or None)
        if name not in ("orb_float", "orb_absorb", "level_up", "shield_bash", "pin_root"):
            total += n
    fam.write()
    print(f"fx: {len(ORDER)} strips, {total} frames in the 19 combat effects, {sum(STRIPS[n][1] for n in ORDER)} in all")
    sheet()


def sheet() -> None:
    sh = Sheet("fx", width=1400)
    sh.title("Effects on the cave floor, 3x")
    cave = style.DEEP
    for name in ORDER:
        strip = STRIPS[name][0]
        k = 3 if strip.shape[1] <= 260 else 2
        sh.add(strip, name, k=k, bg=cave)
    sh.title("Effects on snow, 3x")
    for name in ORDER:
        strip = STRIPS[name][0]
        k = 3 if strip.shape[1] <= 260 else 2
        sh.add(strip, name, k=k, bg=BG_SNOW)
    sh.title("Effects at 1x on cave floor and snow")
    for name in ORDER:
        sh.add(STRIPS[name][0], None, k=1, bg=cave, gap=6)
    sh.newline()
    for name in ORDER:
        sh.add(STRIPS[name][0], None, k=1, bg=BG_SNOW, gap=6)
    print(sh.save())


if __name__ == "__main__":
    build()
