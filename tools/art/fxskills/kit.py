"""Shape generators for essence-skill effects. Every generator returns a Part; all pixels are palette colours.

A palette key is (d, m, l, c, a): dark, mid, light, core, accent. Facing is right; the game rotates.
"""

from __future__ import annotations

import math
import zlib

import numpy as np

import pixel
from pixel import canvas, ellipse_mask, outline
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON,
                   PINE, RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)
import fx as F
from fx import put, line

PAL = {
    "fire": (BRICK, EMBER, FLAME, WHITE, MAROON),
    "cold": (STEEL, ICE, RIME, WHITE, FROST),
    "lightning": (SOUL_DARK, SOUL_LIGHT, RIME, WHITE, ICE),
    "earth": (BARK, LEATHER, TAN, FAIR, STEEL),
    "poison": (PINE, GOBLIN, VENOM, RIME, BARK),
    "holy": (ICE, FAIR, WHITE, LANTERN, RIME),
    "dark": (INK, SOUL_DARK, SOUL_LIGHT, RIME, DEEP),
    "steel": (SLATE, IRON, RIME, WHITE, STEEL),
    "soul": (SOUL_DARK, SOUL_LIGHT, RIME, WHITE, ICE),
    "bone": (LEATHER, TAN, FAIR, WHITE, BARK),
    "water": (STEEL, ICE, RIME, WHITE, SLATE),
    "blood": (MAROON, BRICK, EMBER, FAIR, INK),
    "brass": (BARK, LEATHER, TAN, FAIR, IRON),
    "shade": (SLATE, STEEL, ICE, RIME, DEEP),
    "slate": (SLATE, STEEL, IRON, RIME, INK),
    "wood": (BARK, LEATHER, TAN, FAIR, GOBLIN),
    "key": (SLATE, STEEL, IRON, RIME, WHITE),  # neutral grey key, recoloured by the game
    "heal": (GOBLIN, VENOM, WHITE, LANTERN, PINE),
    "light": (BARK, LEATHER, LANTERN, WHITE, FAIR),
}


class Part:
    def __init__(self, frames, pivot, fps=14, loop=False, **meta):
        self.frames, self.pivot, self.fps, self.loop, self.meta = frames, pivot, fps, loop, meta


def seed_of(s: str) -> int:
    return zlib.crc32(s.encode()) & 0x7FFFFFFF


def rg(seed):
    return np.random.default_rng(seed)


def cv(w, h):
    return canvas(w, h)


def rc(a, x0, y0, x1, y1, c):
    """Inclusive rectangle."""
    pixel.rect(a, int(x0), int(y0), int(x1) + 1, int(y1) + 1, c)


def noise(w, h, cell, seed):
    W, H = -(-w // cell) * cell, -(-h // cell) * cell
    return pixel.value_noise(W, H, cell, seed)[:h, :w]


def edge(a, col=INK):
    return outline(a, col)


def pad(frames, m):
    return [np.pad(f, ((m, m), (m, m), (0, 0))) for f in frames]


def blob(a, cx, cy, r, pal, hi=True):
    d, m, l, c, _ = pal
    F.disc(a, cx, cy, r, d)
    if r >= 2:
        F.disc(a, cx - r * 0.12, cy - r * 0.12, r * 0.8, m)
        F.disc(a, cx - r * 0.3, cy - r * 0.3, r * 0.5, l)
    if hi and r >= 3:
        put(a, cx - r * 0.35, cy - r * 0.35, c)
    elif hi:
        put(a, cx - 0.3, cy - 0.3, c)


def arc(a, cx, cy, r, a0, a1, c, th=1):
    n = max(8, int(abs(a1 - a0) * (r + th) * 1.3))
    for i in range(n + 1):
        t = a0 + (a1 - a0) * i / n
        for k in range(th):
            put(a, cx + math.cos(t) * (r + k), cy + math.sin(t) * (r + k), c)


def sector(w, h, ox, oy, r0, r1, a0, a1):
    yy, xx = np.mgrid[0:h, 0:w]
    dx, dy = xx + 0.5 - ox, yy + 0.5 - oy
    d = np.hypot(dx, dy)
    an = np.arctan2(dy, dx)
    return (d >= r0) & (d <= r1) & (an >= a0) & (an <= a1), d, an


def dim(a, pal, level):
    """Fade a frame down the palette ramp (core to light to mid to dark): no dither."""
    d, m, l, c, ac = pal
    steps = 1 if level >= 0.7 else 2
    out = a.copy()
    mp = {tuple(c): l, tuple(l): m, tuple(m): d}
    for _ in range(steps):
        nxt = out.copy()
        ys, xs = np.nonzero(out[..., 3])
        for y, x in zip(ys, xs):
            k = tuple(int(v) for v in out[y, x])
            if k in mp:
                nxt[y, x] = mp[k]
        out = nxt
    return out


def finish(frames, with_edge, m=1):
    if not with_edge:
        return frames
    return [edge(f) for f in pad(frames, m)]


# ---------------------------------------------------------------- glyphs
GLYPHS = {
    "eye": ["..mmmmm..", ".mlllllm.", "mlcdddclm", ".mlllllm.", "..mmmmm.."],
    "skull": [".lllll.", "lllllll", "ldllldl", "lllllll", ".lllll.", ".l.l.l.", "..lll.."],
    "down": ["l.....l", "ll...ll", ".ll.ll.", "..lll..", "...c..."],
    "up": ["...c...", "..lll..", ".ll.ll.", "ll...ll", "l.....l"],
    "drop": ["..l..", ".lll.", "llcll", "lllll", "lllll", ".lll."],
    "plus": ["..l..", "..l..", "lllll", "..l..", "..l.."],
    "antiheal": ["a.l...a", ".a.l.a.", "..alal.", "lllall.", "..alal.", ".a.l.a.", "a.l...a"],
    "mask": [".lllllll.", "llllllll.", "ldddlddd.", "lllllllll", ".lllcll..", "..lllll.."],
    "cat": ["l.....l", "ll...ll", "lllllll", "lcllllc", "lllllll", ".lllll."],
    "star": ["..c..", "..l..", "cllllc", ".lll.", "l...l"],
    "hourglass": ["lllll", ".lcl.", "..l..", ".lcl.", "lllll"],
    "shield": ["lllllll", "lmmmmml", "lmmcmml", "lmmmmml", ".lmmml.", "..lml..", "...l..."],
    "scales": ["....l....", "lllllllll", "l...l...l", "l...l...l", "lll.l.lll", "....l....", "..lllll.."],
    "box": [".lllllll.", "lmmmmmmml", "lllllllll", "lmmcccmml", "lmmmmmmml"],
    "note": ["..lll", "..l.l", "..l..", "ll.l.", "lcl.."],
}
PROC = {"coin", "crosshair", "chain", "dice", "clock", "strings", "unravel"}


def glyph_size(g):
    if g in PROC:
        return 11, 11
    r = GLYPHS[g]
    return len(r[0]), len(r)


def glyph_proc(a, g, cx, cy, pal):
    d, m, l, c, ac = pal
    if g == "coin":
        F.disc(a, cx, cy, 3.5, d)
        F.disc(a, cx, cy, 2.8, l)
        F.ring(a, cx, cy, 1.4, 2.4, m)
        put(a, cx - 1, cy - 2, c)
    elif g == "crosshair":
        F.ring(a, cx, cy, 3.4, 4.6, l)
        for k in (-1, 1):
            for t in range(5, 8):
                put(a, cx + k * t, cy, m)
                put(a, cx, cy + k * t, m)
        put(a, cx, cy, c)
    elif g == "chain":
        for ox in (-2, 2):
            F.ring(a, cx + ox, cy, 1.8, 3.2, l if ox < 0 else m)
        put(a, cx, cy, c)
    elif g == "dice":
        rc(a, cx - 3, cy - 3, cx + 3, cy + 3, l)
        rc(a, cx - 3, cy + 3, cx + 3, cy + 3, m)
        rc(a, cx + 3, cy - 3, cx + 3, cy + 3, m)
        for (x, y) in [(-1, -1), (1, 1), (1, -1), (-1, 1), (0, 0)]:
            put(a, cx + x * 1.5, cy + y * 1.5, d)
    elif g == "clock":
        F.ring(a, cx, cy, 3.5, 4.8, l)
        line(a, cx, cy, cx, cy - 3, c)
        line(a, cx, cy, cx + 2, cy + 1, c)
    elif g == "strings":
        rc(a, cx - 4, cy - 5, cx + 4, cy - 4, l)
        for x in (-3, 0, 3):
            line(a, cx + x, cy - 3, cx + x, cy + 4, c)
            put(a, cx + x, cy + 5, m)
    elif g == "unravel":
        arc(a, cx, cy, 4, 0.5, 5.4, l, 2)
        line(a, cx + 3, cy - 2, cx + 6, cy - 5, c)
        line(a, cx + 6, cy - 5, cx + 8, cy - 4, c)
        put(a, cx + 9, cy - 2, m)
    else:
        cm = {"d": d, "m": m, "l": l, "c": c, "a": ac}
        rows = GLYPHS[g]
        h, w = len(rows), len(rows[0])
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch in cm:
                    put(a, cx - w // 2 + i, cy - h // 2 + j, cm[ch])


# ---------------------------------------------------------------- generators
def flash(pal, r=10, kind="star", n=4, seed=1):
    """Cast flash at the hand. kind: star, glyph, swirl, puff, implode."""
    d, m, l, c, ac = pal
    S = 2 * r + 4
    cx = cy = S // 2
    fr = []
    for f in range(n):
        a = cv(S, S)
        t = f / max(1, n - 1)
        if kind == "star":
            if f == 0:
                F.disc(a, cx, cy, max(2, r * 0.3), c)
            elif f < n - 1:
                L = r * (0.5 + 0.5 * f / max(1, n - 2))
                F.rays(a, cx, cy, 8, 1, L, [c, l, m], rot=0.39, lens=[L, L * 0.6])
                F.disc(a, cx, cy, max(1.5, r * 0.28), c)
                if f >= 2:
                    F.ring(a, cx, cy, r * 0.45, r * 0.45 + 1, l, fade=0.7)
            else:
                for k in range(6):
                    ang = k * 1.047 + 0.3
                    put(a, cx + math.cos(ang) * r, cy + math.sin(ang) * r, m)
                put(a, cx, cy, l)
        elif kind == "glyph":
            rr = r * (0.55 + 0.45 * math.sin(min(1, (f + 1) / (n - 1)) * 1.6))
            F.ring(a, cx, cy, rr - 1, rr, l, fade=0.85 if f < n - 1 else 0.5)
            for k in range(4):
                ang = k * math.pi / 2 + f * 0.5
                put(a, cx + math.cos(ang) * (rr * 0.6), cy + math.sin(ang) * (rr * 0.6), c)
                put(a, cx + math.cos(ang) * (rr * 0.45), cy + math.sin(ang) * (rr * 0.45), m)
            if f < n - 1:
                put(a, cx, cy, c)
        elif kind == "swirl":
            for arm in range(3):
                for s in range(int(r * 1.6)):
                    u = s / (r * 1.6)
                    ang = arm * 2.094 + u * 3.5 + f * 0.9
                    rad = (1 - u) * r * (1 - 0.15 * f)
                    put(a, cx + math.cos(ang) * rad, cy + math.sin(ang) * rad * 0.9, [c, l, m][min(2, int(u * 3))])
        elif kind == "puff":
            for k in range(5):
                ang = 6.28 * k / 5 + seed
                rad = r * 0.7 * (0.3 + t)
                F.disc(a, cx + math.cos(ang) * rad, cy + math.sin(ang) * rad * 0.7, max(1.2, r * 0.3 * (1 - t * 0.4)), l if k % 2 else m)
            if f < 2:
                F.disc(a, cx, cy, r * 0.3, c)
            if f == n - 1:
                a = dim(a, pal, 0.6)
        elif kind == "implode":
            rr = r * (1 - t * 0.85)
            F.rays(a, cx, cy, 8, rr, r, [m, l, c], rot=0.2, lens=[r, r * 0.8])
            F.ring(a, cx, cy, rr, rr + 1, c, fade=0.8)
            F.disc(a, cx, cy, 1 + t * 2, c)
        fr.append(a)
    if d != INK:
        fr = [pixel.drop_shadow(f, 1, 1, d) for f in fr]
    return Part(fr, (S // 2, S // 2), fps=18, kind=kind)


def bolt(pal, shape="orb", L=20, r=4, n=4, seed=1, loop=True):
    """A travelling projectile pointing right; pivot at its centre."""
    d, m, l, c, ac = pal
    H = max(2 * r + 6, 12)
    H += H % 2
    fr = []
    for f in range(n):
        a = cv(L, H)
        cy = H // 2
        hx = L - r - 2
        if shape in ("orb", "wisp"):
            for k in range(1, 9):
                x = hx - k * (L - r * 2 - 2) / 8
                rad = r * (1 - k / 10)
                yo = math.sin((k + f * 2) * 0.9) * (1.2 if shape == "wisp" else 0.4) * k / 4
                F.disc(a, x, cy + yo, max(0.8, rad * 0.8), [m, d][k > 4])
            blob(a, hx, cy, r, pal)
            if f % 2:
                put(a, hx + r, cy - 1, c)
        elif shape in ("dart", "spike"):
            ln = L - 4
            hw = max(1, r // 2) if shape == "dart" else 1
            for x in range(2, ln):
                w2 = hw if x > ln * 0.55 else max(0, hw - 1)
                for y in range(-w2, w2 + 1):
                    col = l if y < 0 else (m if y == 0 else d)
                    if y == 0 and x > ln * 0.6:
                        col = c
                    put(a, x, cy + y, col)
            for k in range(hw + 1):
                put(a, ln + k, cy, c)
            if shape == "dart":
                for k in range(3):
                    put(a, 2 + k, cy - 2 - (f % 2), ac)
                    put(a, 2 + k, cy + 2 + (f % 2), ac)
        elif shape == "shard":
            pts = [(L - 2, cy), (L // 2, cy - r), (3, cy), (L // 2, cy + r)]
            a[pixel.polygon_mask(L, H, pts)] = m
            a[pixel.polygon_mask(L, H, [(L - 2, cy), (L // 2, cy - r), (3, cy)])] = l
            line(a, 4, cy, L - 3, cy, c)
            if f % 2:
                put(a, L // 2, cy, WHITE)
        elif shape == "boulder":
            F.disc(a, L / 2, cy, r, d)
            F.disc(a, L / 2 - 1, cy - 1, r - 1.2, m)
            F.disc(a, L / 2 - 2, cy - 2, r - 3, l)
            for k in range(4):
                put(a, L / 2 + (k + f) % 5 - 2, cy + (k * 3 + f) % 5 - 2, d)
            put(a, L / 2 - 2, cy - 2, c)
        elif shape == "rivet":
            rc(a, 2, cy - 1, L - 6, cy + 1, ac)
            rc(a, 2, cy - 1, L - 6, cy - 1, l)
            F.disc(a, L - 4, cy, 2.2, m)
            put(a, L - 5, cy - 1, c)
            put(a, L - 2, cy, c)
        elif shape == "bone":
            line(a, 3, cy, L - 4, cy, l, 2)
            for x in (2, L - 4):
                F.disc(a, x, cy - 1, 1.6, c)
                F.disc(a, x, cy + 1, 1.6, l)
        elif shape == "feather":
            for x in range(2, L - 3):
                y = cy + math.sin(x * 0.5 + f) * 1.2
                put(a, x, y, l)
                put(a, x, y - 1, m)
                if x % 2:
                    put(a, x, y + 1, d)
            put(a, L - 3, cy, c)
        fr.append(a)
    fr = finish(fr, True)
    return Part(fr, (L // 2 + 1, H // 2 + 1), fps=14, loop=loop, faces="right", shape=shape)


def beam(pal, L, w=7, n=5, zig=0, seed=1, charge=True, kind="solid"):
    """Origin at left-centre. kind: solid, lightning."""
    d, m, l, c, ac = pal
    H = w + 8 + zig * 2
    H += H % 2
    cy = H // 2
    g = rg(seed)
    fr = []
    for f in range(n):
        a = cv(L, H)
        if charge and f == 0:
            for x in range(0, L, 3):
                put(a, x, cy, m)
            F.disc(a, 3, cy, w * 0.4, l)
            F.disc(a, 3, cy, w * 0.2, c)
        else:
            k = f - (1 if charge else 0)
            nn = n - (1 if charge else 0)
            fade = k / max(1, nn - 1)
            hw = (w / 2) * (1 - 0.65 * fade)
            if kind == "lightning":
                for br in range(3 if k < nn - 1 else 1):
                    y = float(cy)
                    pts = [(0, y)]
                    for x in range(0, L, 6):
                        y = cy + float(g.integers(-zig, zig + 1)) * (1 if br == 0 else 0.7)
                        pts.append((min(L - 1, x + 6), y))
                    col = [c, l, m][br]
                    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                        line(a, x0, y0, x1, y1, col, 2 if br == 0 else 1)
                F.disc(a, 2, cy, 2.5 - fade, c)
            else:
                for x in range(L):
                    taper = 1.0 if x > 6 else 0.6 + 0.4 * x / 6
                    wob = 0.5 * math.sin(x * 0.45 + f * 2.0)
                    h2 = max(0.6, hw * taper + wob * (1 - fade))
                    for y in range(int(-h2 - 1), int(h2 + 2)):
                        u = abs(y) / max(0.5, h2)
                        if u > 1.0:
                            continue
                        col = c if u < 0.3 else l if u < 0.6 else m if u < 0.88 else d
                        put(a, x, cy + y, col)
                F.disc(a, 2, cy, hw * 1.2, l)
                F.disc(a, 2, cy, hw * 0.6, c)
                F.disc(a, L - 3, cy, hw * 0.9, l)
                if k < nn - 1:
                    for s in range(4):
                        put(a, int(g.integers(8, L - 4)), cy + int(g.integers(-int(hw) - 3, int(hw) + 4)), c)
            if fade > 0.6:
                a = dim(a, pal, 0.75)
        fr.append(a)
    fr = finish(fr, True)
    return Part(fr, (1, H // 2 + 1), fps=16, faces="right", length_px=L)


def cone(pal, R, deg=60, n=5, kind="plain", seed=1):
    """A fan from the origin (left-centre), reach R px. kind: plain, fire, wind, rings."""
    d, m, l, c, ac = pal
    half = math.radians(deg) / 2
    H = int(2 * R * math.sin(min(half, 1.5707))) + 8
    W = R + 4
    cy = H // 2
    g = rg(seed)
    fr = []
    for f in range(n):
        a = cv(W, H)
        t = (f + 1) / n
        rf = max(8, R * min(1.0, 0.3 + 0.9 * t))
        band = max(5, R * 0.28)
        mk, dist, an = sector(W, H, 2, cy, 0, rf, -half, half)
        if kind == "rings":
            for k in range(3):
                rr = rf - k * R * 0.22
                if rr > 6:
                    arc(a, 2, cy, rr, -half, half, [c, l, m][k], 2 if k == 0 else 1)
        else:
            band_m = mk & (dist >= rf - band)
            u = np.clip((dist - (rf - band)) / band, 0, 1)
            a[band_m & (u > 0.8)] = c
            a[band_m & (u <= 0.8) & (u > 0.5)] = l
            a[band_m & (u <= 0.5) & (u > 0.2)] = m
            a[band_m & (u <= 0.2)] = d
            for k in range(7):
                ang = -half + 2 * half * (k + 0.5) / 7
                ln = rf - band - int(g.integers(0, 5))
                for s in range(6, int(max(7, ln))):
                    if (s + k + f) % 4 < 2:
                        put(a, 2 + math.cos(ang) * s, cy + math.sin(ang) * s, m if s % 3 else d)
            if kind == "fire":
                for k in range(9):
                    ang = -half + 2 * half * (k + 0.5) / 9
                    rr = rf - band * 0.6 + (k * 7 + f * 5) % 4
                    x, y = 2 + math.cos(ang) * rr, cy + math.sin(ang) * rr
                    F.disc(a, x, y, 2.3, l)
                    F.disc(a, x, y, 1.2, c)
            if kind == "wind":
                for k in range(5):
                    ang = -half + 2 * half * (k + 0.5) / 5
                    s0 = 8 + (k * 13 + f * 9) % 10
                    for s in range(s0, int(s0 + 12)):
                        put(a, 2 + math.cos(ang) * s, cy + math.sin(ang) * s, c)
        for sgn in (-1, 1):
            for s in range(5, int(rf)):
                if s % 3:
                    put(a, 2 + math.cos(sgn * half) * s, cy + math.sin(sgn * half) * s, l if f < n - 2 else m)
        if f >= n - 2:
            a = dim(a, pal, 0.8 if f == n - 2 else 0.5)
        fr.append(a)
    return Part(fr, (2, cy), fps=16, faces="right", radius_px=R, cone_deg=deg)


def slash(pal, R, deg=120, n=4, thick=0.34):
    """A swinging crescent around the caster, facing right; pivot centre."""
    d, m, l, c, ac = pal
    half = math.radians(deg) / 2
    S = 2 * R + 6
    o = S / 2
    fr = []
    for f in range(n):
        a = cv(S, S)
        prog = min(1.0, (f + 1) / (n - 1)) if n > 2 else 1.0
        lead = -half + 2 * half * prog
        span = 2 * half * 0.75
        r0 = R * (1 - thick)
        mk, dist, an = sector(S, S, o, o, r0 - 1, R, -half - 0.01, min(lead, half))
        u = np.clip((lead - an) / span, 0, 1)
        keep = mk & (dist >= r0 + u * (R - r0) * 0.75)
        a[keep & (u < 0.05)] = c
        a[keep & (u >= 0.05) & (u < 0.4)] = l
        a[keep & (u >= 0.4) & (u < 0.75)] = m
        a[keep & (u >= 0.75)] = d
        if f < n - 1:
            for k in range(3):
                put(a, o + math.cos(lead) * (R + 1 + k * 1.5), o + math.sin(lead) * (R + 1 + k * 1.5), c)
        if f == n - 1:
            a = dim(a, pal, 0.8)
        fr.append(a)
    fr = [edge(x) for x in pad(fr, 1)]
    return Part(fr, (S // 2 + 1, S // 2 + 1), fps=18, radius_px=R, arc_deg=deg)


def burst(pal, R, kind="ring", n=6, seed=1):
    """Impact or area pop, centred. kind: ring, shock, spikes, splash, implode, crack."""
    d, m, l, c, ac = pal
    S = 2 * R + 6
    o = S / 2
    g = rg(seed)
    fr = []
    nr = 9 if R > 20 else 7
    angs = [(k + g.random() * 0.4) * 2 * math.pi / nr for k in range(nr)]
    lens = [R * (0.55 + 0.4 * g.random()) for _ in range(nr)]
    for f in range(n):
        a = cv(S, S)
        t = f / max(1, n - 1)
        if kind in ("ring", "shock"):
            if f == 0:
                F.disc(a, o, o, max(2, min(4, R * 0.25)), c)
            else:
                rr = R * min(1.0, 0.35 + 0.8 * t)
                if f == 1:
                    F.disc(a, o, o, min(6, R * 0.3), l)
                    F.disc(a, o, o, min(3.5, R * 0.18), c)
                th = min(3.5, 1.5 + R / 40)
                if pal[2] in (RIME, WHITE):
                    F.ring(a, o, o, rr - th - 1, rr + 1, m, fade=1.0 if f < n - 2 else 0.8)
                F.ring(a, o, o, rr - th, rr, l if f < n - 2 else m, fade=1.0 if f < n - 2 else 0.8)
                if rr > 6:
                    F.ring(a, o, o, rr - th - 2, rr - th - 1, m, fade=0.6)
                if f < n - 2:
                    for k in range(nr):
                        line(a, o + math.cos(angs[k]) * rr * 0.5, o + math.sin(angs[k]) * rr * 0.5,
                             o + math.cos(angs[k]) * min(R, rr + 2), o + math.sin(angs[k]) * min(R, rr + 2), c if f == 1 else l)
                if kind == "shock" and 1 < f < n - 1:
                    for k in range(7):
                        ang = angs[k] + 0.2
                        F.disc(a, o + math.cos(ang) * rr, o + math.sin(ang) * rr, 1.8 - t, d)
        elif kind == "spikes":
            grow = min(1.0, 0.25 + t * 1.1)
            for k in range(nr):
                ln = lens[k] * grow
                ang = angs[k]
                for s in range(2, int(ln)):
                    w2 = max(0, int((1 - s / ln) * 2.9))
                    for y in range(-w2, w2 + 1):
                        put(a, o + math.cos(ang) * s - math.sin(ang) * y, o + math.sin(ang) * s + math.cos(ang) * y,
                            l if y < 0 else (m if y == 0 else d))
                put(a, o + math.cos(ang) * ln, o + math.sin(ang) * ln, c)
            if f == 0:
                F.disc(a, o, o, min(4, R * 0.25), c)
            if f >= n - 2:
                a = dim(a, pal, 0.7 if f == n - 2 else 0.45)
        elif kind == "splash":
            for k in range(nr * 2):
                ang = k * 2.4 + seed
                sp = (0.35 + 0.65 * ((k * 7) % 5) / 5) * R
                rr = sp * min(1.0, 0.2 + t * 1.3)
                yo = -math.sin(min(1, t * 1.4) * math.pi) * R * 0.18
                x, y = o + math.cos(ang) * rr, o + math.sin(ang) * rr + yo
                sz = (2.5 if k % 3 else 3.4) * (1 - 0.35 * t)
                F.disc(a, x, y, sz, [l, m, d][k % 3] if f < n - 1 else d)
                if sz > 2:
                    put(a, x - 0.5, y - 0.5, c)
            if f < 2:
                F.disc(a, o, o, min(5, R * 0.3) * (1 - t) + 1, l)
            else:
                F.disc(a, o, o, max(2, min(6, R * 0.14)), d)
        elif kind == "implode":
            rr = R * (1 - 0.8 * t)
            F.ring(a, o, o, rr - 1.5, rr, l, fade=0.9)
            F.ring(a, o, o, rr * 0.6, rr * 0.6 + 1, m, fade=0.6)
            for k in range(nr):
                s0 = rr + (R - rr) * 0.4
                line(a, o + math.cos(angs[k]) * rr, o + math.sin(angs[k]) * rr,
                     o + math.cos(angs[k]) * min(R, s0 + 4), o + math.sin(angs[k]) * min(R, s0 + 4), c if k % 2 else m)
            F.disc(a, o, o, 1 + t * 3, c)
        elif kind == "crack":
            for k in range(nr):
                ang = angs[k]
                ln = lens[k] * min(1.0, 0.4 + t * 1.2)
                x, y = o, o
                for s in range(int(ln)):
                    ang += (g.random() - 0.5) * 0.5
                    x += math.cos(ang)
                    y += math.sin(ang)
                    put(a, x, y, c if s < 3 else (l if s % 3 else m))
            F.disc(a, o, o, R * 0.25 * (1 - t) + 1, l)
            if f >= n - 2:
                a = dim(a, pal, 0.6)
        fr.append(a)
    return Part(fr, (S // 2, S // 2), fps=15, radius_px=R, kind=kind)


def zone(pal, rx, ry=None, kind="pool", n=4, seed=1):
    """A lingering area, looping, centred. kind: pool, aura, press, dome, rune, cloud, field, glow."""
    d, m, l, c, ac = pal
    ry = ry or rx
    W, H = 2 * rx + 6, 2 * ry + 6
    ox, oy = W / 2, H / 2
    g = rg(seed)
    cell = max(4, int(min(rx, ry) / 5))
    nz = noise(W, H, cell, seed)
    nz2 = noise(W, H, max(3, cell // 2), seed + 9)
    inside = ellipse_mask(W, H, ox, oy, rx, ry)
    fr = []
    for f in range(n):
        a = cv(W, H)
        if kind == "pool":
            body = inside & (nz > 0.42)
            a[body] = m if d == INK else d
            hi = body & ~pixel.erode(body)
            a[hi & (nz2 > 0.45)] = m
            rim = inside & ~ellipse_mask(W, H, ox, oy, rx - 2, ry - 2)
            a[rim & (np.roll(nz2, f * 3, axis=1) > 0.35)] = l
            for k in range(5 + int(min(rx, ry) / 12)):
                px = ox + (g.random() * 2 - 1) * (rx - 4) * 0.8
                py = oy + (g.random() * 2 - 1) * (ry - 4) * 0.8
                if inside[int(py), int(px)] and (k + f) % 3 == 0:
                    put(a, px, py, c)
                    put(a, px + 1, py, l)
        elif kind in ("aura", "press"):
            ang0 = f * (0.35 if kind == "aura" else -0.35)
            for k in range(24):
                ang = ang0 + k * 2 * math.pi / 24
                if k % 3 == 0:
                    continue
                if l in (RIME, WHITE):
                    put(a, ox + math.cos(ang) * (rx + 1), oy + math.sin(ang) * (ry + 1), m)
                for q in range(3 if rx > 40 else 2):
                    ang2 = ang + q * 0.02
                    put(a, ox + math.cos(ang2) * (rx - q), oy + math.sin(ang2) * (ry - q), l if q == 0 else m)
                if rx > 40:
                    put(a, ox + math.cos(ang) * (rx - 3), oy + math.sin(ang) * (ry - 3), d)
            if rx > 24:
                F.ring(a, ox, oy, rx * 0.6, rx * 0.6 + 1, d, fade=0.4)
            for k in range(6 + int(rx / 12)):
                ang = k * 2.39 + seed
                rr = ((k * 0.37 + f / n) % 1.0)
                if kind == "press":
                    rr = 1 - rr
                x, y = ox + math.cos(ang) * rx * 0.9 * rr, oy + math.sin(ang) * ry * 0.9 * rr
                lift = rr * 3 if kind == "aura" else 0
                put(a, x, y - lift, c if k % 2 else l)
                put(a, x, y + 1 - lift, m)
        elif kind == "dome":
            F.ring(a, ox, oy, rx - 3, rx + 1, m)
            F.ring(a, ox, oy, rx - 2, rx, l, fade=0.85)
            arc(a, ox, oy, rx - 3, 3.5 + f * 0.15, 4.5 + f * 0.15, c, 1)
            arc(a, ox, oy, rx - 5, 3.7 + f * 0.15, 4.3 + f * 0.15, l, 1)
            for k in range(6):
                ang = k * 1.047 + f * 0.5
                put(a, ox + math.cos(ang) * (rx - 4), oy + math.sin(ang) * (ry - 4), c)
            F.ring(a, ox, oy, rx - 6, rx - 5, d, fade=0.3)
        elif kind == "rune":
            th = 2 if rx > 40 else 1
            F.ring(a, ox, oy, rx - 2 - th, rx - 1, l)
            F.ring(a, ox, oy, rx * 0.62, rx * 0.62 + th, m)
            for k in range(12):
                ang = f * 0.13 + k * math.pi / 6
                r0 = rx * 0.62
                line(a, ox + math.cos(ang) * (r0 + 2), oy + math.sin(ang) * (r0 + 2),
                     ox + math.cos(ang) * (r0 + 5), oy + math.sin(ang) * (r0 + 5), l if k % 2 else c, th)
            for k in range(3):
                ang = f * 0.13 + k * 2.094 - 1.57
                line(a, ox + math.cos(ang) * rx * 0.62, oy + math.sin(ang) * rx * 0.62,
                     ox + math.cos(ang + 2.094) * rx * 0.62, oy + math.sin(ang + 2.094) * rx * 0.62, m, th)
            put(a, ox, oy, c)
        elif kind == "cloud":
            for k in range(14):
                ang = k * 2.4 + seed
                rr = ((k * 0.31) % 1.0) * 0.8 * rx
                x = ox + math.cos(ang + f * 0.18) * rr
                y = oy + math.sin(ang + f * 0.18) * rr * (ry / rx) - (f % 2)
                sz = rx * (0.16 + 0.1 * ((k * 5) % 3) / 3)
                F.disc(a, x, y, sz, d)
                F.disc(a, x - 1, y - 1, sz * 0.8, m)
                F.disc(a, x - 2, y - 2, sz * 0.45, l)
            a[~inside] = 0
        elif kind == "field":
            F.ring(a, ox, oy, rx - 1.5, rx, d)
            for k in range(16):
                ang = k * math.pi / 8 + f * 0.2
                if (k + f) % 2 == 0:
                    put(a, ox + math.cos(ang) * rx, oy + math.sin(ang) * ry, c)
                    put(a, ox + math.cos(ang) * (rx - 1), oy + math.sin(ang) * (ry - 1), l)
            for k in range(4 + int(rx / 10)):
                x, y = ox + (g.random() * 2 - 1) * rx * 0.8, oy + (g.random() * 2 - 1) * ry * 0.8
                if inside[int(y), int(x)]:
                    line(a, x, y, x + g.integers(-3, 4), y + g.integers(-3, 4), l if (k + f) % 2 else c)
        elif kind == "glow":
            pulse = rx - (2 if f % 2 else 0)
            F.ring(a, ox, oy, pulse - 2, pulse, l, fade=0.9)
            F.ring(a, ox, oy, pulse - 3, pulse - 2, m, fade=0.5)
            for k in range(10):
                ang = k * 0.628 + seed
                rr = pulse * (0.35 + ((k * 0.23 + f / n) % 1.0) * 0.55)
                put(a, ox + math.cos(ang) * rr, oy + math.sin(ang) * rr, c if k % 2 else l)
        fr.append(a)
    return Part(fr, (W // 2, H // 2), fps=8, loop=True, radius_px=rx, kind=kind)


def wall(pal, tiles=3, n=5):
    """A wall segment (tiles x 16 px). Returns (rise, idle) parts."""
    d, m, l, c, ac = pal
    W, H = tiles * 16 + 2, 26

    def draw(h, dust):
        a = cv(W, H)
        for ti in range(tiles):
            x0 = 1 + ti * 16
            hh = h - ((ti % 3) * 2 if dust else 0)
            if hh < 2:
                continue
            y0 = H - 2 - hh
            rc(a, x0, y0, x0 + 15, H - 3, m)
            rc(a, x0, y0, x0 + 15, y0 + 2, l)
            if hh > 6:
                rc(a, x0, y0 + 3, x0 + 15, y0 + 3, c)
            rc(a, x0, H - 6, x0 + 15, H - 3, d)
            rc(a, x0 + 15, y0, x0 + 15, H - 3, d)
            for y in range(y0 + 6, H - 6, 6):
                rc(a, x0, y, x0 + 15, y, d)
                for x in range(x0 + 4 + (y // 6 % 2) * 4, x0 + 15, 8):
                    rc(a, x, max(y - 5, y0 + 4), x, y, d)
        return a

    rise = []
    for f in range(n):
        a = draw(int((H - 4) * (f + 1) / (n + 1)), True)
        for k in range(6):
            put(a, 3 + (k * 11 + f * 5) % (W - 6), H - 2 - (k + f) % 3, ac if k % 2 else l)
        rise.append(a)
    full = draw(H - 4, False)
    idle = []
    for f in range(2):
        a = full.copy()
        gx = 4 + f * (W // 2)
        for k in range(5):
            put(a, gx + k, H - 8 - k, WHITE if f else RIME)
        idle.append(a)
    rise = [edge(x) for x in pad(rise + [full], 1)]
    idle = [edge(x) for x in pad(idle, 1)]
    return (Part(rise, (W // 2 + 1, H - 1), fps=14, length_px=tiles * 16),
            Part(idle, (W // 2 + 1, H - 1), fps=3, loop=True, length_px=tiles * 16))


def trail(pal, L=48, n=4, seed=1, kind="streak"):
    """A dash trail. Head at the right edge; pivot at the head."""
    d, m, l, c, ac = pal
    W, H = L + 4, 24
    cy = H // 2
    g = rg(seed)
    cols = [d, m, l, c]
    fr = []
    for f in range(n):
        a = cv(W, H)
        ln0 = L * [1.0, 0.9, 0.7, 0.45][min(f, 3)]
        for k, (dy, frac) in enumerate([(0, 1.0), (-3, 0.75), (3, 0.75), (-6, 0.45), (6, 0.45), (-8, 0.28), (8, 0.28)]):
            ll = int(ln0 * frac)
            for x in range(W - 3 - ll, W - 3):
                tt = (x - (W - 3 - ll)) / max(ll, 1)
                col = cols[min(3, int(tt * 4))]
                if k >= 3 and (x % 3 == 0 or tt < 0.25):
                    continue
                put(a, x, cy + dy, col)
                if k == 0:
                    put(a, x, cy + dy - 1, col)
                    put(a, x, cy + dy + 1, col)
                    if kind == "wide" and tt > 0.3:
                        put(a, x, cy + dy - 2, cols[min(2, int(tt * 3))])
                        put(a, x, cy + dy + 2, cols[min(2, int(tt * 3))])
        if kind == "sparks":
            for k in range(6):
                put(a, int(g.integers(4, W - 4)), cy + int(g.integers(-8, 9)), c)
        if f >= 2:
            a = dim(a, pal, 0.9 if f == 2 else 0.6)
        fr.append(a)
    return Part(fr, (W - 3, cy), fps=15, faces="right", length_px=L)


def marker(pal, glyph, ring=True, n=4):
    """A looping sigil above a target (debuffs, marks)."""
    gw, gh = glyph_size(glyph)
    S = max(gw, gh) + 8
    S += S % 2
    fr = []
    for f in range(n):
        a = cv(S, S + 2)
        cx, cy = S // 2, S // 2 + 1 + (1 if f in (1, 2) else 0)
        if ring:
            rr = S / 2 - 1
            F.ring(a, S / 2, S / 2 + 1, rr - 1, rr, pal[1], fade=0.55 + 0.1 * (f % 2))
        glyph_proc(a, glyph, cx, cy, pal)
        fr.append(a)
    fr = [edge(x) for x in pad(fr, 1)]
    return Part(fr, ((S + 2) // 2, (S + 2) // 2 + 1), fps=6, loop=True, glyph=glyph)


def motes(a, cx, cy, rw, rh, mote, pal, t, count, seed, down=False):
    d, m, l, c, ac = pal
    for k in range(count):
        ang = k * 2.39 + seed
        x = cx + math.cos(ang) * rw * (0.4 + 0.6 * ((k * 0.37) % 1))
        u = (k * 0.29 + t) % 1.0
        y = cy + rh * ((0.5 - u) if not down else (u - 0.5)) * 2
        if mote == "plus":
            for dx, dy in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]:
                put(a, x + dx, y + dy, l if (dx or dy) else c)
        elif mote == "drop":
            put(a, x, y, c)
            put(a, x, y + 1, l)
            put(a, x, y + 2, m)
        elif mote == "spark":
            put(a, x, y, c)
            put(a, x + 1, y, l)
            put(a, x - 1, y, l)
            put(a, x, y - 1, l)
            put(a, x, y + 1, m)
        elif mote == "flake":
            F.flake(a, x, y, l, c, 1)
        elif mote == "arrow":
            pts = [(0, 0), (-1, 1), (1, 1), (0, 2)] if down else [(0, 0), (-1, -1), (1, -1), (0, -2)]
            for dx, dy in pts:
                put(a, x + dx, y + dy, l)
            put(a, x, y, c)
        else:
            put(a, x, y, c)
            put(a, x + 1, y, l)
            put(a, x, y + 1, l)
            put(a, x + 1, y + 1, m)


def overlay(pal, kind="aura", mote="spark", r=11, n=4, count=7, down=False, seed=1):
    """A looping body overlay. kind: aura, hex, dash, guard, stone, crackle."""
    d, m, l, c, ac = pal
    W, H = 2 * r + 10, 2 * r + 16
    cx, cy = W / 2, H / 2 + 2
    g = rg(seed)
    fr = []
    for f in range(n):
        a = cv(W, H)
        t = f / n
        if kind in ("aura", "hex", "dash"):
            if kind == "dash":  # a ring of dashes turning on the ground
                for k in range(20):
                    ang = k * math.pi / 10 + f * 0.31 * (-1 if down else 1)
                    if k % 3 != 2:
                        x, y = cx + math.cos(ang) * (r + 2), cy + 6 + math.sin(ang) * (r + 2) * 0.5
                        put(a, x, y, l)
                        put(a, x, y + 1, m)
            else:
                rr = r + (1 if f % 2 else 0)
                ex = ellipse_mask(W, H, cx, cy + 4, rr, rr * 0.95)
                a[ex & ~ellipse_mask(W, H, cx, cy + 4, rr - 1.5, rr * 0.95 - 1.5)] = m
                a[ex & ~ellipse_mask(W, H, cx, cy + 4, rr - 1, rr * 0.95 - 1)
                  & (np.roll(noise(W, H, 4, seed), f * 5, axis=1) > 0.5)] = l
                if kind == "hex":
                    for k in range(6):
                        ang = k * 1.047 + 0.5
                        line(a, cx + math.cos(ang) * rr * 0.4, cy + 4 + math.sin(ang) * rr * 0.4,
                             cx + math.cos(ang) * rr, cy + 4 + math.sin(ang) * rr * 0.95, d)
                    arc(a, cx, cy + 4, rr - 1, 3.4 + t, 4.4 + t, c, 2)
                    for k in range(4):
                        ang = f * 0.7 + k * 1.57
                        put(a, cx + math.cos(ang) * rr, cy + 4 + math.sin(ang) * rr * 0.95, c)
                else:
                    arc(a, cx, cy + 4, rr, 3.2 + f * 0.6, 4.3 + f * 0.6, c, 1)
            motes(a, cx, cy, r * 0.85, r * 0.95, mote, pal, t, count + 3, seed, down)
        elif kind == "guard":
            half = 1.25
            for th in range(4):
                arc(a, cx, cy, r + 3 - th, -half, half, [c, l, l, m][th], 1)
            for k in range(5):
                ang = -half + 2 * half * (k + 0.5) / 5
                line(a, cx + math.cos(ang) * (r - 1), cy + math.sin(ang) * (r - 1),
                     cx + math.cos(ang) * (r + 3), cy + math.sin(ang) * (r + 3), d)
            put(a, cx + r + 3, cy - 3 + (f % 2) * 6, c)
        elif kind == "stone":
            ex = ellipse_mask(W, H, cx, cy + 8, r + 3, 5)
            a[ex & ~ellipse_mask(W, H, cx, cy + 8, r + 1, 3)] = d
            for k in range(7):
                ang = k * 0.9 + f * 0.05
                x, y = cx + math.cos(ang) * (r + 2), cy + 8 + math.sin(ang) * 4
                F.disc(a, x, y - 1, 1.8, l)
                F.disc(a, x, y, 1.2, m)
            for k in range(5):
                ang = k * 1.256 + 0.3
                s_ = 3 + (f + k) % 3
                line(a, cx + math.cos(ang) * (r - 2), cy + 8 + math.sin(ang) * 2,
                     cx + math.cos(ang) * (r - 2 - s_), cy + 8 + math.sin(ang) * 2, c)
            motes(a, cx, cy + 2, r * 0.8, r * 0.7, "dot", pal, t, 6, seed)
        elif kind == "crackle":
            for k in range(7):
                ang = g.random() * 6.28
                x, y = cx + math.cos(ang) * r * 0.6, cy + 2 + math.sin(ang) * r * 0.9
                for s_ in range(4):
                    nx, ny = x + g.integers(-4, 5), y + g.integers(-4, 5)
                    line(a, x, y, nx, ny, c if s_ < 2 else l, 2 if s_ < 2 else 1)
                    x, y = nx, ny
        fr.append(a)
    fr = [edge(x) for x in pad(fr, 1)]
    return Part(fr, (W // 2 + 1, H // 2 + 7), fps=9, loop=True, kind=kind)


def summon(pal, r=12, n=6, mote="spark", seed=1):
    """A rune on the ground and a rising column of light: something is called up."""
    d, m, l, c, ac = pal
    W, H = 2 * r + 8, 2 * r + 20
    cx, cy = W / 2, H - r * 0.7 - 4
    fr = []
    for f in range(n):
        a = cv(W, H)
        t = f / (n - 1)
        e1 = ellipse_mask(W, H, cx, cy, r + 2, (r + 2) * 0.5)
        e2 = ellipse_mask(W, H, cx, cy, r, r * 0.5 - 1)
        a[e1 & ~e2] = l if f < n - 1 else d
        for k in range(8):
            ang = k * 0.785 + f * 0.3
            put(a, cx + math.cos(ang) * (r * 0.6), cy + math.sin(ang) * r * 0.3, m)
        hh = int((H - 6) * math.sin(min(1, t * 1.3) * 1.2))
        if f < n - 1:
            for y in range(int(cy - hh), int(cy)):
                w2 = 1 + (cy - y) / max(1, hh) * (r * 0.45)
                rc(a, cx - w2, y, cx + w2 - 1, y, l if (y + f) % 5 else m)
                rc(a, cx - w2 * 0.4, y, cx + w2 * 0.4 - 1, y, c)
        motes(a, cx, cy - 6, r * 0.7, r * 0.9, mote, pal, t, 6, seed)
        if f >= n - 2:
            a = dim(a, pal, 0.8)
        fr.append(a)
    return Part(fr, (W // 2, int(cy)), fps=12)


def blink(pal, r=11, mode="out", n=5):
    d, m, l, c, ac = pal
    S = 2 * r + 6
    o = S / 2
    fr = []
    for f in range(n):
        a = cv(S, S)
        t = f / (n - 1)
        rr = r * (1 - t) if mode == "out" else r * t
        F.ring(a, o, o, max(0, rr - 1.5), rr + 0.2, l)
        if 0.15 < t < 0.9:
            F.rays(a, o, o, 8, max(1, rr * 0.4), max(2, rr), [c, l, m], rot=0.39)
        if (mode == "out" and f >= n - 2) or (mode == "in" and f <= 1):
            F.disc(a, o, o, 2, c)
        for k in range(6):
            ang = k * 1.047 + t * 2
            put(a, o + math.cos(ang) * (rr + 2), o + math.sin(ang) * (rr + 2), m)
        fr.append(a)
    return Part(fr, (S // 2, S // 2), fps=18)


def obj(pal, kind, n=4):
    """A standing object. kind: banner, sentry, altar."""
    d, m, l, c, ac = pal
    W, H = 26, 34
    fr = []
    for f in range(n):
        a = cv(W, H)
        if kind == "banner":
            rc(a, 6, 4, 7, H - 3, BARK)
            rc(a, 6, 4, 6, H - 3, LEATHER)
            F.disc(a, 6.5, 3, 1.8, c)
            for x in range(8, 22):
                wv = int(math.sin(x * 0.5 + f * 1.6) * 1.3)
                for y in range(6, 18):
                    put(a, x, y + wv, m if y < 12 else d)
                put(a, x, 6 + wv, l)
            for k in range(3):
                put(a, 12 + k * 3, 11 + int(math.sin((12 + k * 3) * 0.5 + f * 1.6) * 1.3), c)
            F.disc(a, 7, H - 3, 3, d)
        elif kind == "sentry":
            F.disc(a, 13, H - 5, 5, d)
            F.disc(a, 13, H - 6, 4, m)
            rc(a, 11, H - 14, 15, H - 7, m)
            rc(a, 11, H - 14, 11, H - 7, l)
            fy = 8 + (1 if f in (1, 2) else 0)
            a[pixel.polygon_mask(W, H, [(13, fy - 6), (19, fy), (13, fy + 6), (7, fy)])] = l
            a[pixel.polygon_mask(W, H, [(13, fy - 6), (7, fy), (13, fy)])] = c
            put(a, 13, fy, ac)
            for k in range(3):
                ang = f * 0.5 + k * 2.1
                put(a, 13 + math.cos(ang) * 8, fy + math.sin(ang) * 3, c)
        elif kind == "altar":
            rc(a, 4, H - 10, 21, H - 3, m)
            rc(a, 4, H - 10, 21, H - 9, l)
            rc(a, 4, H - 4, 21, H - 3, d)
            rc(a, 6, H - 15, 19, H - 11, m)
            rc(a, 6, H - 15, 19, H - 15, l)
            for k in range(3):
                F.disc(a, 8 + k * 5, H - 7, 1.1, d)
            fl = [3, 4, 5, 4][f % 4]
            F.disc(a, 13, H - 18 - fl * 0.5, fl * 0.6 + 1, l)
            F.disc(a, 13, H - 17 - fl * 0.5, fl * 0.35 + 0.6, c)
        fr.append(a)
    fr = [edge(x) for x in pad(fr, 1)]
    return Part(fr, (14, H), fps=8, loop=True, kind=kind)


def pop(pal, r=8, kind="star", n=4, seed=1):
    """Small impact marks. kind: star, stun, jaw, heal, absorb, brand."""
    d, m, l, c, ac = pal
    S = 2 * r + 6
    o = S / 2
    if kind == "star":
        return flash(pal, r, "star", n, seed)
    fr = []
    for f in range(n):
        a = cv(S, S)
        t = f / (n - 1)
        if kind == "stun":
            for k in range(3):
                ang = k * 2.094 + f * 0.9
                F.flake(a, o + math.cos(ang) * r * 0.7, o - r * 0.3 + math.sin(ang) * 2, l, c, 1)
        elif kind == "jaw":
            gap = int(r * (1 - t) * 0.9)
            for i in range(-r, r + 1, 2):
                h = max(1, int((r - abs(i)) * 0.45))
                for y in range(h):
                    put(a, o + i, o - gap - y, c if y == h - 1 else l)
                    put(a, o + i, o + gap + y, c if y == h - 1 else l)
            if t > 0.6:
                F.rays(a, o, o, 6, 2, r, [c, l], rot=0.2)
        elif kind == "heal":
            for k in range(4):
                u = (t + k * 0.25) % 1.0
                x, y = o + (k - 1.5) * 3, o + r - u * r * 1.6
                for dx, dy in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]:
                    put(a, x + dx, y + dy, l if (dx or dy) else c)
        elif kind == "absorb":
            rr = r * (1 - t)
            for k in range(8):
                ang = k * 0.785
                put(a, o + math.cos(ang) * rr, o + math.sin(ang) * rr, l)
                put(a, o + math.cos(ang) * (rr + 1.5), o + math.sin(ang) * (rr + 1.5), m)
            F.disc(a, o, o, 1 + 2 * t, c)
        elif kind == "brand":
            L = r * (0.4 + t)
            line(a, o - L, o, o + L, o, l, 1)
            line(a, o, o - L, o, o + L, l, 1)
            F.disc(a, o, o, 2 - t, c)
            F.ring(a, o, o, r * 0.7 - 1, r * 0.7, m, fade=0.6)
        fr.append(a)
    if d != INK:
        fr = [pixel.drop_shadow(f, 1, 1, d) for f in fr]
    return Part(fr, (S // 2, S // 2), fps=14)
