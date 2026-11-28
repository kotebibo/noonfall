"""Combat effects, full game: weapon trails, impacts, monster melee, status overlays and class actives.

    python tools/art/build_all.py fam_fx_combat

Writes game/assets/sprites/fx/*.png (names below), the manifest fragment fam_fx_combat.json, the effect map
game/assets/sprites/fx/map_combat.json and one contact sheet per group in tools/art/sheets/.

Groups: weapons (fx/weapon_*), impacts (fx/impact_*), melee (fx/melee_*), status (fx/status_*),
skills (fx/skill_*).

Conventions
- Directional strips have three rows (down, side, up); the side row faces right. Rows are made by drawing
  the effect facing right and turning it a quarter, so all three rows have the same shape and size.
- Player effects are bright and clean with no Ink outline (weapon trails carry their own dark edge colours so
  they read on snow). Monster effects carry a 1 px Ink outline and darker cores.
- Tier key (weapon trails, bow release, focus flash): drawn in five grey key colours that the game swaps by
  exact colour for the tier (see TIER_RAMPS and map_combat.json "tier_key").
- Status overlays are 32 x 40 frames: the 32 x 32 body sits in the lower 32 rows (y 8 to 39), pivot at the
  feet (16, 39); the top 8 rows are for marks above the head.
"""

from __future__ import annotations

import json
import math

import numpy as np

import pixel
import style
from pixel import canvas, disc_mask, ellipse_mask, erode, outline, polygon_mask, rng, shift
from sheet import BG_SNOW, Sheet
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON,
                   PINE, RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, SPRITES)
from fx import disc, line, put, ring, rays

OUT = SPRITES / "fx"
SHEETS = style.SHEETS

# name -> (strip, frames, rows, fps, loop, pivot, frame, extra)
STRIPS: dict[str, dict] = {}
GROUP: dict[str, list[str]] = {}
_cur: list[str] = []

# ---------------------------------------------------------------- tier key
# Drawn colours, slot 0 (core) to 4 (edge). The game swaps them by exact colour for the weapon's tier.
KEY = [WHITE, RIME, IRON, STEEL, SLATE]
KEY_NAMES = ["white", "rime", "iron", "steel", "slate"]
TIER_RAMPS = {  # tier -> [core, bright, mid, tail, edge]; names from the Noonfall 24
    "1": ["white", "rime", "iron", "steel", "slate"],           # iron: the key itself
    "2": ["white", "white", "rime", "ice", "steel"],            # steel: bright
    "3": ["rime", "soul_light", "soul_light", "soul_dark", "slate"],      # shardsteel: violet
    "4": ["iron", "steel", "slate", "brick", "maroon"],         # blacksteel: dark with blood-red trim
    "5": ["white", "white", "fair", "tan", "leather"],          # skysteel: white and gold
}


# ---------------------------------------------------------------- registry
def add(name, frames, fps=20, loop=False, pivot=None, rows=1, **extra):
    """frames: list of equal arrays (one row) or a list of rows, each a list of frames when rows == 3."""
    if rows == 3:
        fh, fw = frames[0][0].shape[:2]
        n = len(frames[0])
        img = style.rows([style.strip(r) for r in frames])
    else:
        fh, fw = frames[0].shape[:2]
        n = len(frames)
        img = style.strip(frames)
    STRIPS[name] = dict(img=img, n=n, rows=rows, fps=fps, loop=loop, frame=(fw, fh),
                        pivot=pivot or (fw // 2, fh // 2), extra=extra)
    _cur.append(name)


def directional(draw_frame, n, S):
    """Three rows (down, side, up) from a draw function drawing facing right."""
    side = [draw_frame(f) for f in range(n)]
    down = [np.ascontiguousarray(np.rot90(a, -1)) for a in side]
    up = [np.ascontiguousarray(np.rot90(a, 1)) for a in side]
    return [down, side, up]


def new(w, h=None):
    return canvas(w, h or w)


def stamp(dst, src):
    m = src[..., 3] > 0
    dst[m] = src[m]


def edge(a, col=SLATE):
    return outline(a, col)


# ---------------------------------------------------------------- shape helpers
def _grid(w, h):
    yy, xx = np.mgrid[0:h, 0:w]
    return xx + 0.5, yy + 0.5


_CORE = [None]


def crescent(S, cx, cy, r, w, a_head, a_tail, bow=0.0, flip=False):
    """A tapering arc around (cx, cy) from a_tail to a_head (radians, clockwise on screen). Returns (mask, age)
    where age is 0 at the head and 1 at the tail."""
    xx, yy = _grid(S, S)
    dx, dy = xx - cx, yy - cy
    rr = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    span = max(a_head - a_tail, 1e-6)
    t = (ang - a_tail) / span
    inside = (t >= 0) & (t <= 1)
    tc = np.clip(t, 0, 1)
    prof = np.sin(np.pi * tc ** 1.6)          # thickest at the leading third, sharp at both ends
    half = w / 2.0 * prof + 0.5
    rc = r + bow * (1 - tc)
    d = rr - rc
    m = inside & (np.abs(d) <= half)
    _CORE[0] = m & (d >= 0)                    # the convex (outer) edge
    return m, 1.0 - tc


def paint_key(a, mask, age, rim=True, core=None, breakup=0.0):
    """Crescent colours: 1 px WHITE leading edge (outer edge, front of the arc), RIME body, IRON then STEEL tail."""
    if breakup > 0:
        mask = mask & ~((age > 0.45) & (pixel.bayer(*mask.shape[::-1]) < breakup))
    idx = np.full(mask.shape, 3)
    idx[age < 0.8] = 2
    idx[age < 0.5] = 1
    if core is not None:
        b = mask & ~erode(mask) & core & (age < 0.65)
        idx[b] = 0
    for k in range(5):
        a[mask & (idx == k)] = KEY[k]


def deg(d):
    return math.radians(d)


def arc_seq(n, a0, a1, span, hold=1):
    """(head, tail) per frame: the head sweeps a0 to a1 in n-hold frames, then the tail catches up."""
    out = []
    mv = n - hold
    last_tail = a0
    for f in range(n):
        if f < mv:
            head = a0 + (a1 - a0) * (f + 1) / mv
            tail = max(a0, head - span)
            last_tail = tail
        else:
            k = f - mv + 1
            head = a1
            tail = last_tail + (a1 - last_tail) * k / (hold + 1)
        out.append((head, tail))
    return out


def sweep(S, c, seq_f, r, w, bow=0.0, flip=False, off=(0, 0), rim=True, breakup=0.0):
    head, tail = seq_f
    if head - tail < 0.12:
        return new(S)
    m, age = crescent(S, c + off[0], c + off[1], r, w, head, tail, bow)
    a = new(S)
    paint_key(a, m, age, rim, _CORE[0], breakup)
    return np.flipud(a).copy() if flip else a


def sparks(a, pts, cols):
    for i, (x, y) in enumerate(pts):
        put(a, x, y, cols[i % len(cols)])


# ================================================================== GROUP 1: weapon trails
# Delver timing (tools/art/layers/manifest.json): attack is 4 frames at 12 fps (windup frames 0 and 1, strike on
# frame 2, recovery frame 3); heavy is 4 frames at 10 fps (strike on frame 2). A trail starts when the delver
# reaches its strike frame: light at 167 ms, heavy at 200 ms, and lasts as long as the recovery frames.
TIMING = {
    "light": dict(delver_anim="attack", delver_fps=12, delver_frame=2, delay_ms=167),
    "heavy": dict(delver_anim="heavy", delver_fps=10, delver_frame=2, delay_ms=200),
}


def axe_frame(heavy):
    S = 56 if heavy else 48
    c = S // 2
    n = 5 if heavy else 4
    seq = arc_seq(n, deg(-85), deg(75), deg(115 if heavy else 95), hold=2 if heavy else 1)
    r, w = (21, 13) if heavy else (17, 10)

    def draw(f):
        a = sweep(S, c, seq[f], r, w, bow=2, breakup=0.5 if f >= n - 2 else 0.0)
        if heavy and f >= 3:  # the bite of the blade: a short bright chop line at the end of the arc
            e = deg(75)
            x, y = c + math.cos(e) * (r + 1), c + math.sin(e) * (r + 1)
            line(a, x, y, x + 3, y - 2, RIME) if f == 3 else None
            for (dx, dy) in [(4, -3), (5, 1), (2, 4)][: 5 - f]:
                put(a, x + dx, y + dy, WHITE)
        return a
    return draw, n, S


def twin_frame(heavy):
    S = 56 if heavy else 48
    c = S // 2
    n = 5 if heavy else 4
    if heavy:
        sa = arc_seq(n, deg(-130), deg(60), deg(150), hold=1)
        sb = arc_seq(n, deg(50), deg(240), deg(150), hold=1)

        def draw(f):
            a = sweep(S, c, sa[f], 19, 8, breakup=0.5 if f == n - 1 else 0.0)
            stamp(a, sweep(S, c, sb[f], 19, 8, breakup=0.5 if f == n - 1 else 0.0))
            return a
        return draw, n, S
    sa = arc_seq(n, deg(-75), deg(70), deg(95), hold=1)

    def draw(f):
        a = sweep(S, c, sa[f], 13, 4, breakup=0.5 if f == n - 1 else 0.0)   # two thin parallel crescents
        stamp(a, sweep(S, c, sa[f], 19, 4, breakup=0.5 if f == n - 1 else 0.0))
        return a
    return draw, n, S


def spear_frame(heavy):
    S = 56
    c = S // 2
    n = 5 if heavy else 4
    L = 26 if heavy else 22
    hw = 4.6 if heavy else 3.6
    prog = [0.35, 0.8, 1.0, 1.0, 0.9][:n] if heavy else [0.4, 1.0, 1.0, 0.8][:n]

    def draw(f):
        a = new(S)
        tip = c + 3 + L * prog[f]
        tail = c + 1 + (0 if f < 2 else (f - 1) * 5)
        fade = f >= (3 if heavy else 2)
        if tip - tail > 3:
            pts = [(tail, c - 0.5), (tip - 6, c - hw), (tip, c), (tip - 6, c + hw), (tail, c + 0.5)]
            m = polygon_mask(S, S, pts)
            xx, _ = _grid(S, S)
            age = np.clip((tip - xx) / max(tip - tail, 1), 0, 1)
            if fade:
                age = np.clip(age * 0.5 + 0.5, 0, 1)
            yy_ = _grid(S, S)[1]
            paint_key(a, m, age, True, m & (np.abs(yy_ - c) <= hw * 0.35))
        if f == 1 or (heavy and f == 2):  # the tip glint
            put(a, tip + 1, c, WHITE)
            put(a, tip + 2, c, RIME)
            put(a, tip, c - 2, WHITE)
            put(a, tip, c + 2, WHITE)
        for (dy, dl) in ([(-6, 10), (6, 10), (-9, 6), (9, 6)] if heavy else [(-5, 8), (5, 8)]):
            if f >= 1:
                x1 = c + 4 + dl * (1.4 if f == 1 else 1.0)
                line(a, c + 4 + (f - 1) * 3, c + dy, x1 - (f - 1) * 3, c + dy, KEY[3 if f < 3 else 4])
        if heavy and f in (2, 3):  # the shock at the tip
            rr = 4 + (f - 2) * 3
            m = disc_mask(S, S, tip + 1, c, rr + 1) & ~disc_mask(S, S, tip + 1, c, rr - 0.5) & (_grid(S, S)[0] > tip - 1)
            a[m] = KEY[1] if f == 2 else KEY[3]
        return a
    return draw, n, S


def hammer_frame(heavy):
    S = 56 if heavy else 48
    c = S // 2
    n = 5 if heavy else 4
    seq = arc_seq(n, deg(-105), deg(35) if heavy else deg(45), deg(125 if heavy else 95), hold=2 if heavy else 1)
    r, w = (20, 14) if heavy else (15, 11)

    def draw(f):
        a = sweep(S, c, seq[f], r, w, bow=2, breakup=0.5 if f >= n - 2 else 0.0)
        hit = deg(35) if heavy else deg(45)
        hx = c + math.cos(hit) * (r + (7 if heavy else 2))
        hy = c + math.sin(hit) * (r + (7 if heavy else 2)) - (3 if heavy else 0)
        if heavy and f >= 2:
            k = f - 2
            ring_r = [4, 8, 12][min(k, 2)]
            m = ellipse_mask(S, S, hx, hy, ring_r + 1.5, (ring_r + 1.5) * 0.8) & ~ellipse_mask(S, S, hx, hy, ring_r - 0.5, (ring_r - 0.5) * 0.7)
            a[m & (a[..., 3] == 0)] = [KEY[1], KEY[2], KEY[3]][k]
            for ang in (0.3, 1.4, 2.6, 3.9, 5.1):
                rr = ring_r + 2
                line(a, hx + math.cos(ang) * (ring_r - 1), hy + math.sin(ang) * (ring_r - 1) * 0.8,
                     hx + math.cos(ang) * rr, hy + math.sin(ang) * rr * 0.8, KEY[3])
            if f >= 3:
                for (dx, dy) in [(-3, -6), (5, -5), (7, 3), (-5, 5)]:
                    put(a, hx + dx * (f - 2), hy + dy * (f - 2) * 0.6, KEY[2])
        elif not heavy and f >= n - 2:
            for ang in (-0.9, 0.0, 0.9):
                line(a, hx, hy, hx + math.cos(ang) * (4 + (f - n + 2) * 3), hy + math.sin(ang) * (4 + (f - n + 2) * 3), KEY[2 + (f == n - 1)])
        return a
    return draw, n, S


def weapons_trails():
    for fam, fn in (("axe_shield", axe_frame), ("twin_blades", twin_frame), ("spear", spear_frame),
                    ("hammer", hammer_frame)):
        for heavy in (False, True):
            draw, n, S = fn(heavy)
            add(f"weapon_{fam}_{'heavy' if heavy else 'light'}", directional(draw, n, S), fps=25 if heavy else 24,
                rows=3, pivot=(S // 2, S // 2), tier_key=True)


def bow_release(heavy):
    S = 40 if heavy else 32
    c = S // 2
    n = 5 if heavy else 4

    def draw(f):
        a = new(S)
        reach = 8 if heavy else 6
        # the string snaps forward and rebounds: a bowed line at x = c
        bulge = [4, -3, 2, -1, 0][f] if heavy else [3, -2, 1, 0][f]
        L = 11 if heavy else 8
        pts = []
        for i in range(-L, L + 1):
            x = c + bulge * (1 - (i / L) ** 2)
            pts.append((x, c + i))
        col = [KEY[1], KEY[2], KEY[3], KEY[4], KEY[4]][f]
        for (x, y) in pts:
            put(a, x, y, col)
        if f == 0:
            disc(a, c + reach, c, 2.2 if heavy else 1.6, WHITE)
            for k in range(3):
                line(a, c + reach + 2, c, c + reach + 5 + k, c - 2 + 2 * k, KEY[1])
        elif f == 1:
            for sgn in (-1, 1):
                line(a, c + reach, c + sgn, c + reach + 5, c + sgn * 5, KEY[2])
            put(a, c + reach, c, KEY[1])
        if heavy and f >= 1:  # the shock leaving the string
            rr = 3 + f * 2.2
            m = disc_mask(S, S, c + 1, c, rr + 0.8) & ~disc_mask(S, S, c + 1, c, rr - 0.6) & (_grid(S, S)[0] > c + 1)
            a[m] = [KEY[1], KEY[1], KEY[2], KEY[3], KEY[4]][f]
        if f >= 2:
            for (dx, dy) in [(3, -5), (4, 4), (6, 0)][: 4 - f if not heavy else 5 - f]:
                put(a, c + dx + f, c + dy, KEY[3])
        return a
    return draw, n, S


def arrow_trail(heavy):
    W, H = (32, 12) if heavy else (24, 8)
    fr = []
    for f in range(3):
        a = new(W, H)
        mid = H // 2
        rows_ = [mid - 1, mid] if not heavy else [mid - 2, mid - 1, mid]
        head = W - 3
        for i, y in enumerate(rows_):
            for x in range(head - (W - 6), head + 1):
                d = (head - x) / (W - 6)
                if (x + f * 2 + i * 3) % 7 == 0 and d > 0.25:
                    continue
                if d < 0.08:
                    col = WHITE
                elif d < 0.3:
                    col = KEY[1]
                elif d < 0.6:
                    col = KEY[2]
                elif d < 0.85:
                    col = KEY[3]
                else:
                    col = KEY[4]
                put(a, x, y, col)
        if heavy:
            for x in range(head - 14, head - 3):
                if (x + f) % 3:
                    put(a, x, mid - 4 + (x + f) % 2 * 0, KEY[3])
                    put(a, x, mid + 2, KEY[3])
        put(a, head + 1, mid - 1, WHITE)
        fr.append(a)
    return fr, W, H


def focus_flash(heavy):
    S = 40 if heavy else 32
    c = S // 2
    n = 5 if heavy else 4

    def draw(f):
        a = new(S)
        R = 14 if heavy else 10
        if heavy and f == 0:  # gathering: motes drawn in
            for k in range(8):
                ang = k * math.pi / 4 + 0.2
                put(a, c + math.cos(ang) * 15, c + math.sin(ang) * 15, KEY[2])
                put(a, c + math.cos(ang) * 12, c + math.sin(ang) * 12, KEY[1])
            disc(a, c, c, 2, KEY[1])
            return a
        k = f - (1 if heavy else 0)
        if k == 0:
            disc(a, c, c, 3.2, WHITE)
            disc(a, c, c, 1.5, WHITE)
            for d in range(-5, 6):
                put(a, c + d, c, KEY[1])
                put(a, c, c + d, KEY[1])
        elif k == 1:
            disc(a, c, c, 2.5, WHITE)
            for ang in range(8):
                t = ang * math.pi / 4
                ln = R if ang % 2 == 0 else R * 0.6
                for s in range(2, int(ln)):
                    put(a, c + math.cos(t) * s, c + math.sin(t) * s, KEY[1] if s < ln * 0.6 else KEY[2])
        elif k == 2:
            ring(a, c, c, R * 0.55, R * 0.55 + 2, KEY[1])
            for ang in range(8):
                t = ang * math.pi / 4 + 0.2
                for s in range(int(R * 0.7), int(R)):
                    put(a, c + math.cos(t) * s, c + math.sin(t) * s, KEY[3])
            put(a, c, c, WHITE)
        else:
            ring(a, c, c, R * 0.8, R * 0.8 + 1.2, KEY[3], fade=0.6)
            for (dx, dy) in [(-6, -4), (5, -6), (7, 3), (-5, 6), (0, -8)]:
                put(a, c + dx, c + dy, KEY[2])
        return a
    return draw, n, S


def weapons_ranged():
    for heavy in (False, True):
        h = "heavy" if heavy else "light"
        draw, n, S = bow_release(heavy)
        add(f"weapon_bow_{h}", directional(draw, n, S), fps=24 if not heavy else 22, rows=3, pivot=(S // 2, S // 2),
            tier_key=True)
        fr, W, H = arrow_trail(heavy)
        add(f"weapon_bow_trail_{h}", fr, fps=16, loop=True, pivot=(W - 3, H // 2), tier_key=True)
        draw, n, S = focus_flash(heavy)
        add(f"weapon_focus_{h}", directional(draw, n, S), fps=20, rows=3, pivot=(S // 2, S // 2), tier_key=True)


def group_weapons():
    weapons_trails()
    weapons_ranged()


# ---------------------------------------------------------------- build
GROUPS: dict[str, callable] = {"weapons": group_weapons}


# ================================================================== GROUP 2: impacts
# small = 16 x 16 (4 frames, 20 fps), large = 32 x 32 (5 frames, 18 fps); pivot is the centre.
# Pale ones carry a SLATE edge so they read on snow.
def _imp_cut(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.42
    p = f / (n - 1)
    L = R * (0.5 + 0.7 * min(1, p * 2.2))
    if p < 0.8:
        for off, col in ((0, WHITE), (max(2, S // 8), RIME)):
            line(a, c - L * 0.6 + off, c - L * 0.6 - off * 0.3, c + L * 0.6 + off, c + L * 0.6 - off * 0.3,
                 col if p < 0.5 else ICE, 2)
        if S >= 32 and p < 0.5:
            line(a, c - L * 0.7 + 1, c - L * 0.7 + 1, c + L * 0.7 + 1, c + L * 0.7 + 1, WHITE)
    g = rng(11 + f)
    for _ in range(3 + S // 8):
        d = (0.4 + p * 0.9) * R
        ang = g.random() * 6.28
        put(a, c + math.cos(ang) * d, c + math.sin(ang) * d, WHITE if p < 0.6 else IRON)
    return edge(a)


def _imp_blunt(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.45
    p = f / (n - 1)
    if f == 0:
        disc(a, c, c, R * 0.45, WHITE)
    else:
        rr = R * (0.45 + 0.55 * p)
        ring(a, c, c, rr - (1.5 if S < 32 else 2.5), rr, [None, RIME, ICE, STEEL, STEEL][f])
        if f <= n - 2:
            for k in range(6):
                ang = k * math.pi / 3 + 0.4
                line(a, c + math.cos(ang) * rr * 0.3, c + math.sin(ang) * rr * 0.3, c + math.cos(ang) * rr * 0.8,
                     c + math.sin(ang) * rr * 0.8, IRON if f < 3 else STEEL)
        for k in range(3 + S // 8):
            ang = k * 2.1 + 0.7
            d = R * (0.6 + 0.5 * p)
            put(a, c + math.cos(ang) * d, c + math.sin(ang) * d + p * 3, [TAN, LEATHER][k % 2])
    return edge(a)


def _imp_pierce(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.46
    p = f / (n - 1)
    arm = R * (0.55 + 0.6 * min(1, p * 2)) if p < 0.8 else R * 0.4
    col = [WHITE, WHITE, RIME, ICE, STEEL][min(f, 4)]
    for ang in (0, math.pi / 2, math.pi, -math.pi / 2):
        ln = arm * (1.0 if ang in (0, math.pi) else 0.7)
        line(a, c + math.cos(ang), c + math.sin(ang), c + math.cos(ang) * ln, c + math.sin(ang) * ln, col)
    if S >= 32 and 0 < f < n - 1:
        ring(a, c, c, R * 0.25, R * 0.25 + 1.2, RIME)
    put(a, c, c, WHITE)
    return edge(a)


def _blob(a, cx, cy, r, cols):
    for i, col in enumerate(cols):
        rr = r * (1 - i * 0.28)
        if rr > 0.5:
            disc(a, cx, cy, rr, col)


def _imp_fire(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.4
    p = f / (n - 1)
    if f == 0:
        _blob(a, c, c, R * 0.7, [EMBER, FLAME, RIME])
    elif f < n - 1:
        _blob(a, c, c + R * 0.1, R * (0.8 + 0.2 * p), [BRICK, EMBER, FLAME, RIME][: 3 + (f < 2)])
        for k, dx in enumerate((-0.55, 0.0, 0.5)):
            h = R * (0.9 + 0.5 * p) * (1.0 - 0.25 * abs(dx) * 2) * (1 + 0.2 * ((f + k) % 2))
            x0 = c + dx * R
            for yy_ in range(int(h)):
                t = yy_ / max(h, 1)
                wd = (1 - t) * R * 0.38
                col = FLAME if t < 0.55 else EMBER
                for xx_ in range(int(-wd), int(wd) + 1):
                    put(a, x0 + xx_, c - R * 0.3 - yy_, col)
                if t < 0.3:
                    put(a, x0, c - R * 0.3 - yy_, RIME)
    else:
        s = S / 16
        for k, (dx, dy) in enumerate([(-4, -7), (3, -9), (6, -4), (-6, -3), (0, -11)]):
            put(a, c + dx * s * 0.8, c + dy * s * 0.8, [EMBER, BRICK, FLAME][k % 3])
            if S >= 32:
                put(a, c + dx * s * 0.8 + 1, c + dy * s * 0.8, MAROON)
    return a


def _imp_cold(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.45
    p = f / (n - 1)
    arm = int(R * (0.5 + 0.5 * min(1, p * 2)))
    if f < n - 1:
        for ang in range(6):
            t = ang * math.pi / 3 + math.pi / 6
            for s in range(1, arm + 1):
                put(a, c + math.cos(t) * s, c + math.sin(t) * s, ICE if s < arm else FROST)
        disc(a, c, c, 1.6 if S < 32 else 2.5, WHITE)
    for k in range(4 + S // 8):
        ang = k * 1.7 + 0.3
        d = R * (0.5 + 0.6 * p)
        x, y = c + math.cos(ang) * d, c + math.sin(ang) * d
        put(a, x, y, [RIME, FROST, ICE][k % 3])
        if S >= 32 and p > 0.2:
            put(a, x + 1, y, ICE)
    return edge(a)


def _bolt(a, x0, y0, x1, y1, g, col, thick=1, k=3):
    pts = [(x0, y0)]
    for i in range(1, k):
        t = i / k
        j = (g.random() - 0.5) * 6
        pts.append((x0 + (x1 - x0) * t + j * -(y1 - y0) / 10, y0 + (y1 - y0) * t + j * (x1 - x0) / 10))
    pts.append((x1, y1))
    for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
        line(a, xa, ya, xb, yb, col, thick)


def _imp_lightning(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.45
    p = f / (n - 1)
    if f == n - 1:
        g = rng(300)
        for k in range(4):
            put(a, c + (g.random() - 0.5) * R * 1.6, c + (g.random() - 0.5) * R * 1.6, SOUL_LIGHT if k % 2 else WHITE)
        return a
    for k in range(5):
        ang = k * 2 * math.pi / 5 + f * 0.5
        d = R * (0.7 + 0.3 * (1 - p))
        x1, y1 = c + math.cos(ang) * d, c + math.sin(ang) * d
        _bolt(a, c, c, x1, y1, rng(100 + f * 7 + k), SOUL_LIGHT, 2 if S >= 32 else 1)
        _bolt(a, c, c, x1, y1, rng(100 + f * 7 + k), WHITE, 1)
    disc(a, c, c, S * 0.1 + 1, WHITE)
    return a


def _imp_earth(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.45
    p = f / (n - 1)
    if f == 0:
        ring(a, c, c + 1, R * 0.3, R * 0.55, LEATHER)
        disc(a, c, c, R * 0.25, TAN)
    sz = 2 if S < 32 else 3
    cnt = 5 + S // 8
    for k in range(cnt):
        ang = k * 2 * math.pi / cnt + 0.3
        d = R * (0.2 + 0.6 * p)
        x = c + math.cos(ang) * d - sz / 2
        y = c + math.sin(ang) * d - sz / 2 - 3 * math.sin(p * math.pi) * (S / 16) + p * p * 4
        col = [TAN, LEATHER, BARK][k % 3]
        for dx in range(sz):
            for dy in range(sz):
                put(a, x + dx, y + dy, col)
    return a


def _imp_poison(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.42
    p = f / (n - 1)
    if f == 0:
        disc(a, c, c + 1, R * 0.7, GOBLIN)
        disc(a, c - 1, c, R * 0.45, VENOM)
    else:
        for k, (dx, dy) in enumerate([(-0.5, 0.2), (0.4, -0.1), (0, -0.6), (-0.2, -0.9), (0.6, -0.5)]):
            r = max(1.0, R * (0.45 - 0.05 * k) * (1 + p * 0.3))
            x, y = c + dx * R, c + dy * R * (1 + p) + 2
            if f == n - 1 and k % 2:
                put(a, x, y + 3, GOBLIN)
                continue
            m = disc_mask(S, S, x, y, r)
            a[m] = VENOM
            a[m & ~erode(m)] = PINE if S >= 32 else GOBLIN
            put(a, x - r * 0.4, y - r * 0.4, WHITE)
    return a


def _imp_holy(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.46
    p = f / (n - 1)
    if f == 0:
        disc(a, c, c, R * 0.4, WHITE)
    elif f < n - 1:
        arm = R * (0.6 + 0.4 * p)
        for d in range(-int(arm), int(arm) + 1):
            col = WHITE if abs(d) < arm * 0.5 else FAIR
            put(a, c + d, c, col)
            put(a, c, c + d, col)
            if S >= 32 and abs(d) < arm * 0.6:
                put(a, c + d, c + 1, FAIR)
                put(a, c + 1, c + d, FAIR)
        for k in range(4):
            t = k * math.pi / 2 + math.pi / 4
            for s in range(2, int(arm * 0.6)):
                put(a, c + math.cos(t) * s, c + math.sin(t) * s, LANTERN if s % 2 else FAIR)
        disc(a, c, c, 1.5, WHITE)
    else:
        s = S / 16
        for k, (dx, dy) in enumerate([(-5, -5), (5, -6), (6, 4), (-6, 5), (0, -9)]):
            put(a, c + dx * s * 0.8, c + dy * s * 0.8, [LANTERN, FAIR, WHITE][k % 3])
    return edge(a)


def _imp_dark(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.44
    p = f / (n - 1)
    if f < n - 1:
        rr = R * (1.0 - 0.45 * p)  # it contracts
        ring(a, c, c, rr - (1.5 if S < 32 else 2.5), rr, SOUL_DARK)
        for k in range(6):
            ang = k * math.pi / 3 + p * 1.4
            for s in range(1, int(rr)):
                t = s / rr
                put(a, c + math.cos(ang + t * 1.2) * s, c + math.sin(ang + t * 1.2) * s,
                    SOUL_LIGHT if t > 0.7 else SOUL_DARK)
        disc(a, c, c, max(1.5, R * 0.35 * (0.6 + p)), INK)
        put(a, c - 1, c - 1, SOUL_LIGHT)
    else:
        disc(a, c, c, R * 0.25, INK)
        for k, (dx, dy) in enumerate([(-5, -4), (5, -5), (5, 5), (-4, 6)]):
            put(a, c + dx * S / 20, c + dy * S / 20, SOUL_DARK if k % 2 else SOUL_LIGHT)
    return a


def _imp_fixed(S, f, n):
    a = new(S)
    c = S // 2
    R = S * 0.42
    p = f / (n - 1)
    xx, yy = _grid(S, S)
    dd = np.abs(xx - c) + np.abs(yy - c)

    def diamond(r, col, fill=True):
        m = dd <= r
        if not fill:
            m &= ~(dd <= r - 1.8)
        a[m] = col
    if f == 0:
        diamond(R * 0.55, WHITE)
    elif f < n - 1:
        diamond(R * (0.6 + 0.5 * p), RIME if f < 2 else ICE, fill=False)
        diamond(R * 0.3, WHITE)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            put(a, c + dx * R * (0.9 + 0.3 * p), c + dy * R * (0.9 + 0.3 * p), WHITE)
    else:
        for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            put(a, c + dx * R * 0.8, c + dy * R * 0.8, IRON)
    return edge(a)


IMPACTS = {"cut": _imp_cut, "blunt": _imp_blunt, "pierce": _imp_pierce, "fire": _imp_fire, "cold": _imp_cold,
           "lightning": _imp_lightning, "earth": _imp_earth, "poison": _imp_poison, "holy": _imp_holy,
           "dark": _imp_dark, "fixed": _imp_fixed}


def impact_weak():
    """x150%: a hot burst with two chevrons rising (more damage). Never SIGNAL red."""
    fr = []
    for f in range(5):
        a = new(24, 28)
        c, cy = 12, 17
        p = f / 4
        if f == 0:
            disc(a, c, cy, 5, WHITE)
        else:
            ln = 4 + 3 * min(1, p * 1.6)
            for k in range(8):
                ang = k * math.pi / 4 + 0.2
                for s in range(2, int(ln)):
                    put(a, c + math.cos(ang) * s, cy + math.sin(ang) * s, [WHITE, FLAME, EMBER][min(2, s * 3 // int(ln))])
            disc(a, c, cy, 3 - p * 2, WHITE)
            for i, y0 in enumerate((10 - f, 15 - f)):
                col = [WHITE, FLAME][i] if f < 4 else EMBER
                for t in range(3):
                    line(a, c - 5, y0 + 5 + t, c, y0 + t, col)
                    line(a, c + 5, y0 + 5 + t, c, y0 + t, col)
        fr.append(edge(a, MAROON))
    add("impact_weak", fr, fps=16, pivot=(12, 17))


def impact_resist():
    """x50%: a dull half shell and a chevron sinking down."""
    fr = []
    yy, xx = np.mgrid[0:24, 0:24]
    for f in range(4):
        a = new(24, 24)
        c = 12
        m = ellipse_mask(24, 24, c, 13, 8, 7) & (yy < 13) & ~ellipse_mask(24, 24, c, 13, 5.5, 4.5)
        a[m] = [IRON, STEEL, STEEL, SLATE][f]
        a[m & (xx < c - 2) & (yy < 9)] = ICE if f < 2 else STEEL
        y0 = 4 + f * 2
        for t in range(2):
            line(a, c - 4, y0 + t, c, y0 + 4 + t, STEEL if f < 3 else SLATE)
            line(a, c + 4, y0 + t, c, y0 + 4 + t, STEEL if f < 3 else SLATE)
        for dx in (-9, 9):
            put(a, c + dx + (f if dx > 0 else -f), 14 + f // 2, IRON)
        fr.append(edge(a, SLATE))
    add("impact_resist", fr, fps=14, pivot=(12, 13))


def impact_immune():
    """Immune: a clink on a ward arc, then a small 0."""
    fr = []
    yy, xx = np.mgrid[0:24, 0:24]
    for f in range(5):
        a = new(24, 24)
        c = 12
        m = ellipse_mask(24, 24, c, c, 8, 8) & ~ellipse_mask(24, 24, c, c, 6, 6) & (yy < c + 1)
        a[m] = [RIME, ICE, STEEL, STEEL, SLATE][f]
        if f <= 2:
            for ang in range(8):
                t = ang * math.pi / 4
                ln = 4 + f * 2 if ang % 2 == 0 else 2 + f
                for s in range(1, ln):
                    put(a, c - 4 + math.cos(t) * s, c - 6 + math.sin(t) * s, WHITE if s < ln - 1 else RIME)
            put(a, c - 4, c - 6, WHITE)
        if f >= 1:
            pixel.draw_text(a, c - 1, c + 1 + (f == 4), "0", WHITE if f < 4 else ICE)
        fr.append(edge(a))
    add("impact_immune", fr, fps=12, pivot=(12, 12))


def group_impacts():
    for name, fn in IMPACTS.items():
        for sz, n, fps, tag in ((16, 4, 20, "s"), (32, 5, 18, "l")):
            add(f"impact_{name}_{tag}", [fn(sz, f, n) for f in range(n)], fps=fps, pivot=(sz // 2, sz // 2))
    impact_weak()
    impact_resist()
    impact_immune()


GROUPS["impacts"] = group_impacts


# ================================================================== GROUP 3: generic monster melee
# Monster style: 1 px Ink outline, SLATE core, STEEL body, ICE rim, no white blaze. Neutral grey: the game may tint
# the body (STEEL and SLATE) by family. Drawn facing right in 48 x 48 frames centred on the attacker; 4 frames
# at 20 fps, to start on frame 2 of the attacker's attack strip (its strike frame). melee_slam is 5 frames, no rows.
def _mstroke(a, pts, wd=1.7):
    for (x, y) in pts:
        m = disc_mask(a.shape[1], a.shape[0], x, y, wd)
        a[m] = STEEL
    for (x, y) in pts:
        m = disc_mask(a.shape[1], a.shape[0], x, y, max(0.6, wd - 1.0))
        a[m] = SLATE
    for (x, y) in pts[::2]:
        put(a, x - 1, y - 1, ICE)


def _path(fn, t0, t1, k=18):
    return [fn(t0 + (t1 - t0) * i / k) for i in range(k + 1)]


def _melee_claw(f):
    S = 48
    a = new(S)
    c = S // 2
    tp = [0.4, 0.9, 1.0, 1.0][f]
    t0 = [0, 0, 0.2, 0.55][f]
    for i in range(3):
        ox, oy = -(i - 1) * 2, (i - 1) * 8
        fn = lambda t: (c - 8 + ox + 22 * t, c - 14 + oy + 28 * t - 7 * math.sin(math.pi * t))
        if tp > t0 + 0.05:
            _mstroke(a, _path(fn, t0, tp), 1.9 if f < 3 else 1.3)
    return outline(a, INK)


def _melee_bite(f):
    S = 48
    a = new(S)
    c = S // 2
    gap = [11, 6, 0, 5][f]
    yy, xx = np.mgrid[0:S, 0:S]
    for sgn in (-1, 1):
        cy = c + sgn * (gap + 5)
        # a jaw: a curved band opening to the right, teeth pointing at the other jaw
        m = ellipse_mask(S, S, c - 2, cy, 13, 4) & ~ellipse_mask(S, S, c - 2, cy + sgn * 3, 12, 4)
        m &= (xx > c - 12)
        a[m] = STEEL
        a[m & (np.abs(yy + 0.5 - cy) < 2)] = SLATE
        for tx in range(c - 6, c + 10, 4):
            for k in range(3):  # teeth: small triangles pointing at the other jaw
                for dx in range(3 - k):
                    put(a, tx + dx, cy - sgn * (3 + k), RIME if k < 2 else WHITE)
    if f == 2:  # the snap
        for k in range(5):
            ang = -1.0 + k * 0.5
            put(a, c + 8 + math.cos(ang) * 8, c + math.sin(ang) * 8, WHITE)
            put(a, c + 8 + math.cos(ang) * 10, c + math.sin(ang) * 10, ICE)
    return outline(a, INK)


def _melee_sweep(f):
    S = 48
    a = new(S)
    c = S // 2
    seq = arc_seq(4, deg(-80), deg(80), deg(120), hold=1)
    head, tail = seq[f]
    if head - tail > 0.12:
        m, age = crescent(S, c, c, 17, 10, head, tail, bow=1)
        a[m] = SLATE
        a[m & ~erode(m)] = STEEL
        a[m & _CORE[0] & ~erode(m) & (age < 0.7)] = ICE
        if f == 3:
            a[m & (pixel.bayer(S, S) < 0.5)] = 0
    return outline(a, INK)


def _melee_gore(f):
    S = 48
    a = new(S)
    c = S // 2
    reach = [0.35, 0.8, 1.0, 0.9][f]
    for sgn in (-1, 1):
        L = 18 * reach
        base = c + 2
        tipx = base + L
        y0 = c + sgn * 6
        pts = [(base, y0 - 2.2), (base + L * 0.5, y0 - 1.6 + sgn * -0.5 * 0), (tipx, c + sgn * 3), (base + L * 0.5, y0 + 1.6), (base, y0 + 2.2)]
        pts = [(base, y0 - 2.4), (base + L * 0.6, y0 - 1.6 - sgn * 1.5), (tipx, y0 - sgn * 3.5), (base + L * 0.6, y0 + 1.2 - sgn * 1.5), (base, y0 + 2.4)]
        m = polygon_mask(S, S, pts)
        a[m] = FAIR
        a[m & (_grid(S, S)[0] < base + L * 0.45)] = TAN
        a[m & ~erode(m) & (_grid(S, S)[1] < y0)] = RIME
    for k in range(3):  # speed lines behind
        if f >= 1:
            y = c - 8 + k * 8
            line(a, c - 10 + f * 2, y, c - 2 + f * 2, y, STEEL)
    if f in (2, 3):
        for k in range(5):
            ang = -0.9 + k * 0.45
            put(a, c + 21 + math.cos(ang) * (3 + f), c + math.sin(ang) * (5 + f * 2), ICE)
    return outline(a, INK)


def _melee_stab(f):
    S = 48
    a = new(S)
    c = S // 2
    L = [8, 20, 24, 14][f]
    hw = [1.5, 2.2, 2.2, 1.5][f]
    base = c + 4
    m = polygon_mask(S, S, [(base, c - hw), (base + L - 5, c - hw * 0.8), (base + L, c), (base + L - 5, c + hw * 0.8), (base, c + hw)])
    a[m] = STEEL
    a[m & (np.abs(_grid(S, S)[1] - c) < 1.0)] = SLATE
    a[m & ~erode(m) & (_grid(S, S)[1] < c)] = ICE
    if f == 2:
        r = 4
        mm = disc_mask(S, S, base + L, c, r) & ~disc_mask(S, S, base + L, c, r - 1.4) & (_grid(S, S)[0] > base + L - 1)
        a[mm] = STEEL
        put(a, base + L + 1, c, ICE)
    if f >= 1:
        for k in (-1, 1):
            line(a, c - 6 + f * 2, c + k * 5, c + 4 + f * 2, c + k * 5, STEEL)
    return outline(a, INK)


def _melee_slam(f):
    S = 48
    a = new(S)
    c = S // 2
    p = f / 4
    if f == 0:
        e = ellipse_mask(S, S, c, c, 8, 8)
        a[e] = SLATE
        a[e & ~erode(e)] = STEEL
        return outline(a, INK)
    rr = 6 + 15 * p
    m = disc_mask(S, S, c, c, rr) & ~disc_mask(S, S, c, c, rr - (4 if f < 4 else 2))
    a[m] = STEEL
    a[m & ~erode(m)] = SLATE
    a[m & (_grid(S, S)[1] < c - rr * 0.5)] = ICE if f < 3 else STEEL
    g = rng(40)
    for k in range(7):  # cracks
        ang = k * 2 * math.pi / 7 + 0.3
        ln = rr * (0.45 + 0.5 * g.random()) * (1.0 if f < 4 else 0.8)
        pts = [(c + math.cos(ang) * s * 1.0 + (g.random() - 0.5), c + math.sin(ang) * s + (g.random() - 0.5)) for s in range(2, int(ln))]
        for (x, y) in pts:
            put(a, x, y, SLATE)
    disc(a, c, c, max(1, 4 - f), SLATE) if f < 4 else None
    for k in range(6):  # debris
        ang = k * 1.05 + 0.5
        d = rr + 2 + f
        put(a, c + math.cos(ang) * d, c + math.sin(ang) * d, STEEL)
    return outline(a, INK)


def group_melee():
    for name, fn in (("claw", _melee_claw), ("bite", _melee_bite), ("sweep", _melee_sweep), ("gore", _melee_gore),
                     ("stab", _melee_stab)):
        add(f"melee_{name}", directional(fn, 4, 48), fps=20, rows=3, pivot=(24, 24), monster_style=True)
    add("melee_slam", [_melee_slam(f) for f in range(5)], fps=18, pivot=(24, 24), monster_style=True)


GROUPS["melee"] = group_melee


# ================================================================== GROUP 4: status overlays
# 32 x 40 frames, 4 frames, 8 fps, looping. The 32 x 32 body sits in y 8 to 39 (head about (16, 14), chest 22,
# feet 38); pivot at the feet (16, 39). Colour language: FROST only on cold statuses; no SIGNAL; blood is Brick.
SW, SH = 32, 40


def _st(draw, n=4):
    return [draw(k) for k in range(n)]


def _star(a, x, y, col, core=WHITE, r=2):
    for d in range(-r, r + 1):
        put(a, x + d, y, col)
        put(a, x, y + d, col)
    put(a, x, y, core)


def _bubble(a, x, y, r, fill, rim, hi=WHITE):
    m = disc_mask(SW, SH, x, y, r)
    a[m] = fill
    a[m & ~erode(m)] = rim
    put(a, x - r * 0.4, y - r * 0.4, hi)


def _drop(a, x, y, col, hi=None):
    put(a, x, y, col)
    put(a, x, y + 1, col)
    put(a, x, y - 1, col) if False else None
    if hi:
        put(a, x, y, hi)


def _heart(a, x, y, fill, rim, hi):
    rows = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch == "#":
                put(a, x - 3 + i, y + j, fill)
    m = a[..., 3] > 0
    put(a, x - 2, y, hi)
    put(a, x - 3, y + 1, hi)


def st_numb(k):
    a = new(SW, SH)
    for i, x in enumerate((9, 14, 19, 23)):
        y = 36 - ((k * 2 + i * 3) % 10)
        c_ = VENOM if (i + k) % 2 else GOBLIN
        for dx in (0, 1):
            for dy in (0, 1):
                put(a, x + dx, y + dy, c_)
        put(a, x, y, WHITE) if (i + k) % 2 else None
    return a


def st_chill(k):
    a = new(SW, SH)
    r = 2 + k % 3
    # a cold breath puff by the face, and rime specks at the feet
    for i in range(3):
        disc(a, 21 + i * 2 + k, 15 - i - (k % 2), 1.8 - i * 0.4 + 0.4, [FROST, ICE, RIME][i])
    for i, x in enumerate((10, 16, 22)):
        put(a, x, 37 + (i + k) % 2 * -1, FROST if (i + k) % 2 else RIME)
    return a


def st_root(k):
    a = new(SW, SH)
    sw = [0, 1, 0, -1][k]
    for sgn in (-1, 1):
        for i in range(5):
            x = 16 + sgn * (4 + i * 1.6)
            y = 38 - i * 1.2 + sw * (i > 2)
            put(a, x, y, BARK)
            put(a, x, y + 1, LEATHER)
            put(a, x + sgn, y - 1, BARK)
    for dx in (-8, 8):
        put(a, 16 + dx, 33 - sw, GOBLIN)
        put(a, 16 + dx + (1 if dx > 0 else -1), 32 - sw, VENOM)
    for x in (9, 23):
        put(a, x, 38, PINE)
    return outline(a, INK)


def _poison(k, n, big):
    a = new(SW, SH)
    for i in range(n):
        ph = (k * 2 + i * 4) % 12
        x = 9 + i * (14 / max(1, n - 1)) + (1 if (k + i) % 2 else -1)
        y = 30 - ph
        r = 2 if big else 1.9
        _bubble(a, x, y, r + (1 if ph < 3 and big else 0), VENOM, PINE if big else GOBLIN, WHITE)
    if big:
        for i in range(2):
            put(a, 12 + i * 8, 24 + (k * 3 + i * 4) % 10, GOBLIN)
            put(a, 12 + i * 8, 25 + (k * 3 + i * 4) % 10, PINE)
    return a


def st_light_poison(k):
    return _poison(k, 2, False)


def st_heavy_poison(k):
    return _poison(k, 4, True)


def st_bleeding(k):
    a = new(SW, SH)
    for i, x in enumerate((10, 16, 22)):
        ph = (k * 3 + i * 5) % 12
        y = 22 + ph
        for dx in (0, 1):
            put(a, x + dx, y, BRICK)
            put(a, x + dx, y + 1, EMBER if ph < 6 else BRICK)
            put(a, x + dx, y - 1, MAROON)
        put(a, x, y + 2, BRICK)
    for i, x in enumerate((13, 19)):
        put(a, x, 36 + (k + i) % 2, MAROON)
        put(a, x + 1, 37, BRICK)
    return a


def st_paralysis(k):
    a = new(SW, SH)
    for i in range(3):
        g = rng(500 + k * 3 + i)
        x0 = 6 + i * 10
        _bolt(a, x0, 12 + i * 5, x0 + (g.random() - 0.5) * 8, 26 + i * 5, g, VENOM, 1, 3)
        g = rng(500 + k * 3 + i)
        _bolt(a, x0, 12 + i * 5, x0 + (g.random() - 0.5) * 8, 26 + i * 5, g, WHITE, 1, 3) if (k + i) % 2 else None
    return a


def st_stun(k):
    a = new(SW, SH)
    for i in range(3):
        ang = k * (math.pi / 2) * 0.5 + i * 2 * math.pi / 3
        x = 16 + math.cos(ang) * 9
        y = 6 + math.sin(ang) * 2.5
        front = math.sin(ang) > 0
        _star(a, x, y, FLAME if front else EMBER, WHITE if front else FLAME, 2 if front else 1)
    return a


def st_pin(k):
    a = new(SW, SH)
    # an arrow driven through the ground at the feet, the shaft slanting, the fletching shaking
    sh = [0, 1, 0, 0][k]
    line(a, 20, 30, 15, 39, BARK)
    line(a, 21, 30, 16, 39, LEATHER)
    for d in range(3):
        put(a, 20 + d - sh, 29 - d, IRON)
        put(a, 22 + d - sh, 31 - d, STEEL)
    put(a, 14, 39, IRON)
    ring(a, 16, 38, 8, 9.2, STEEL, fade=0.55)
    return a


def st_petrification(k):
    a = new(SW, SH)
    for (x, y, w) in [(9, 22, 3), (22, 28, 3), (13, 34, 2), (20, 16, 2)]:
        for dx in range(w):
            for dy in range(w - 1):
                put(a, x + dx, y + dy, IRON if (dx + dy) % 2 else STEEL)
        put(a, x, y, ICE)
    for i in range(3):
        put(a, 10 + i * 5 + (k % 2), 28 + ((k + i) % 4) * 2, STEEL)
    return a


def st_petrified(k):
    a = new(SW, SH)
    # a stone plinth and chips, a glint sliding over the stone
    e = ellipse_mask(SW, SH, 16, 38, 11, 3) & ~ellipse_mask(SW, SH, 16, 38, 8.5, 1.5)
    a[e] = STEEL
    a[e & (np.mgrid[0:SH, 0:SW][0] < 38)] = IRON
    g = rng(77)
    for _ in range(6):
        x, y = 6 + int(g.integers(0, 20)), 12 + int(g.integers(0, 24))
        put(a, x, y, STEEL)
        put(a, x + 1, y + 1, SLATE)
    _star(a, 11 + k * 4, 16 + k * 3, WHITE, WHITE, 1)
    for x, y in ((9, 20), (22, 24)):
        line(a, x, y, x + 3, y + 5, SLATE)
    return a


def st_confusion(k):
    a = new(SW, SH)
    cx, cy = 16, 6
    for i in range(14):
        t = i / 13 * 2.3 * math.pi + k * math.pi / 2
        r = 1 + i * 0.5
        put(a, cx + math.cos(t) * r, cy + math.sin(t) * r * 0.55, SOUL_LIGHT if i > 6 else SOUL_DARK)
    for i in range(3):
        ang = k * 1.2 + i * 2.1
        put(a, 16 + math.cos(ang) * 11, 20 + math.sin(ang) * 6, SOUL_LIGHT)
    return a


def st_fear(k):
    a = new(SW, SH)
    for sgn in (-1, 1):
        for i in range(3):
            ph = (k * 2 + i * 3) % 8
            put(a, 16 + sgn * (11 + ph // 2), 14 + i * 5 - ph // 3, RIME if i % 2 == 0 else ICE)
            put(a, 16 + sgn * (11 + ph // 2), 15 + i * 5 - ph // 3, ICE)
        # shaking marks
        x = 16 + sgn * 13
        for i in range(2):
            put(a, x + sgn * (k % 2), 26 + i * 4, SOUL_LIGHT)
            put(a, x + sgn * (k % 2), 27 + i * 4, SOUL_DARK)
    for y in range(2, 7):
        put(a, 16, y, SOUL_LIGHT)
    put(a, 16, 8, SOUL_LIGHT)
    return a


def st_charm(k):
    a = new(SW, SH)
    for i in range(3):
        ph = (k * 2 + i * 3) % 8
        x = 9 + i * 7 + (1 if (k + i) % 2 else 0)
        y = 7 - ph // 2 + (2 if i == 1 else 0)
        _heart(a, x, y, SOUL_LIGHT, SOUL_DARK, WHITE)
        if i != 1 or True:
            pass
    return a


def st_lethargy(k):
    a = new(SW, SH)
    for i in range(3):
        ph = (k + i * 2) % 6
        x, y = 20 + i * 3 + ph // 2, 8 - i * 2 - ph // 3
        if y < 1:
            continue
        s = 2 + (i == 0)
        col = SOUL_LIGHT if i % 2 == 0 else ICE
        for d in range(s + 1):
            put(a, x + d, y, col)
            put(a, x + s - d, y + d, col)
            put(a, x + d, y + s, col)
    return a


def st_exhaustion(k):
    a = new(SW, SH)
    for sgn in (-1, 1):
        ph = (k * 2 + (sgn > 0)) % 6
        put(a, 16 + sgn * 8, 12 + ph * 2, ICE)
        put(a, 16 + sgn * 8, 13 + ph * 2, RIME)
    for i in range(3):
        disc(a, 20 + i * 2 + k % 2, 16 - i, 1.4 - i * 0.3 + 0.3, RIME if i < 2 else ICE)
    for x in (8, 24):  # a weight dragging the shoulders
        put(a, x, 20 + (k % 2), STEEL)
        put(a, x, 21 + (k % 2), SLATE)
    return a


def st_winded(k):
    a = new(SW, SH)
    for i in range(3):
        disc(a, 21 + i * 2 + k % 2, 15 - (k + i) % 2, 1.6 - i * 0.3, RIME if k % 2 else ICE)
    ph = k % 2
    put(a, 11, 20 + ph, ICE)
    return a


def _shiver_lines(a, k, col):
    for sgn in (-1, 1):
        for i in range(2):
            x = 16 + sgn * (12 + (k % 2))
            put(a, x, 18 + i * 6, col)
            put(a, x, 19 + i * 6, col)


def st_shivering(k):
    a = new(SW, SH)
    _shiver_lines(a, k, RIME)
    for i, x in enumerate((9, 23, 16)):
        put(a, x, 14 + (k + i) * 3 % 18, FROST if i != 2 else ICE)
    return a


def st_stiff(k):
    a = new(SW, SH)
    _shiver_lines(a, k, ICE)
    for (x, y) in [(9, 22), (23, 22), (11, 31), (21, 31)]:
        for d in range(3):
            put(a, x + d, y, ICE)
            put(a, x, y + d, ICE)
        put(a, x + 1, y + 1, RIME)
        put(a, x, y, WHITE if (k + x) % 3 == 0 else RIME)
    return a


def st_frostbitten(k):
    a = new(SW, SH)
    for (x, y, w) in [(7, 25, 4), (22, 25, 4), (10, 35, 5), (18, 35, 5), (14, 13, 4)]:
        for dx in range(w):
            for dy in range(w - 1):
                put(a, x + dx, y + dy, RIME if dy == 0 else ICE)
        put(a, x + w - 1, y + w - 1, FROST)
        put(a, x, y - 1, FROST) if (k + x) % 2 else None
    _shiver_lines(a, k, FROST)
    return a


def st_frozen(k):
    a = new(SW, SH)
    # an ice block around the body: heavy edges, no fill, a diagonal glint that slides across
    box = (3, 6, 28, 39)
    for x in range(box[0], box[2] + 1):
        for t in range(2):
            put(a, x, box[1] + t, ICE if t else RIME)
            put(a, x, box[3] - t, ICE if t else STEEL)
    for y in range(box[1], box[3] + 1):
        for t in range(2):
            put(a, box[0] + t, y, RIME if t == 0 else ICE)
            put(a, box[2] - t, y, ICE if t == 0 else STEEL)
    for i in range(4):
        put(a, box[0] + 2 + i, box[1] + 2 + i, WHITE)
        put(a, box[2] - 2 - i, box[3] - 2 - i, WHITE)
    gx = 7 + k * 5
    for i in range(7):
        put(a, gx + i, 28 - i, FROST if i % 3 == 0 else WHITE)
    for x, y in ((4, 7), (27, 7), (4, 38), (27, 38)):
        put(a, x, y, FROST)
        put(a, x + (1 if x < 10 else -1), y, WHITE)
    return a


def st_curse(k):
    a = new(SW, SH)
    glyphs = [["#.#", ".#.", "#.#"], [".#.", "###", ".#."], ["###", "#.#", "#.#"]]
    for i in range(3):
        ang = k * math.pi / 8 + i * 2 * math.pi / 3
        x = 16 + math.cos(ang) * 12
        y = 22 + math.sin(ang) * 10
        g = glyphs[i]
        for j, r in enumerate(g):
            for ii, ch in enumerate(r):
                if ch == "#":
                    put(a, x + ii - 1, y + j - 1, SOUL_LIGHT if (k + i) % 2 else SOUL_DARK)
    return outline(a, INK)


def st_withered(k):
    a = new(SW, SH)
    # grey-violet dust slumping off the shoulders and drooping flakes
    for i, x in enumerate((8, 12, 20, 24)):
        ph = (k * 2 + i * 3) % 10
        put(a, x, 20 + ph, SOUL_DARK)
        put(a, x + (i % 2 * 2 - 1), 21 + ph, SLATE)
    for i in range(3):
        put(a, 10 + i * 6, 14 + ((k + i) % 4), SOUL_DARK)
    for x in (10, 22):
        for d in range(3):
            put(a, x, 28 + d * 2 + (k % 2), SLATE)
    return a


def st_burning(k):
    a = new(SW, SH)
    for i, x in enumerate((8, 13, 18, 23)):
        h = [9, 12, 10, 8][(i + k) % 4]
        y0 = 34 - (i % 2) * 3
        for j in range(h):
            t = j / h
            wd = int((1 - t) * 2.2)
            col = FLAME if t < 0.55 else EMBER
            for dx in range(-wd, wd + 1):
                put(a, x + dx, y0 - j, col if t > 0.15 else BRICK)
            if t < 0.35:
                put(a, x, y0 - j, RIME)
    for i in range(3):
        put(a, 10 + i * 6, 8 - (k + i) % 3 * 2 + 2, EMBER if i % 2 else FLAME)
    return a


STATUS = ["numb", "chill", "root", "light_poison", "heavy_poison", "bleeding", "paralysis", "stun", "pin",
          "petrification", "petrified", "confusion", "fear", "charm", "lethargy", "exhaustion", "winded",
          "shivering", "stiff", "frostbitten", "frozen", "curse", "withered", "burning"]


def group_status():
    g = globals()
    for sid in STATUS:
        add(f"status_{sid}", _st(g[f"st_{sid}"]), fps=8, loop=True, pivot=(16, 39))


GROUPS["status"] = group_status


# ================================================================== GROUP 5: class actives
# skill:sidestep (afterimage trail), skill:mend (heal on the ally), skill:spark (cast, bolt, per element) and
# skill:guard (held shield glint). The block spark of a blocked hit is fx/block_spark.
def _silhouette(a, x, y, col, thin=0.0):
    """A small delver silhouette (head and body, side view) with a dither so it fades."""
    sil = new(a.shape[1], a.shape[0])
    disc(sil, x + 1, y - 9, 3, col)
    for dy in range(-6, 6):
        for dx in range(-3, 4):
            put(sil, x + dx, y + dy, col)
    if thin > 0:
        sil = thin_level(sil, thin)
    stamp(a, sil)


def thin_level(a, level):
    m = pixel.bayer(a.shape[1], a.shape[0]) < level
    out = a.copy()
    out[m] = 0
    return out


def sidestep_frame(f):
    S = 64
    c = S // 2
    a = new(S)
    t = [0.25, 0.5, 0.75, 1.0, 1.0][f]
    pos = c - 20 + 40 * t
    if f == 4:
        pos = c + 20
    # speed lines along the path
    for k, dy in enumerate((-7, -2, 4, 9)):
        x1 = pos - 3
        x0 = max(c - 22, pos - 14 - (k % 2) * 6)
        if f < 4:
            line(a, x0, c + dy, x1, c + dy, [ICE, STEEL][k % 2])
    # afterimages, older ones thinner
    for k in (3, 2, 1):
        gx = pos - 11 * k
        if gx >= c - 24 and f < 4 or (f == 4 and k <= 2):
            _silhouette(a, gx, c, [STEEL, ICE, RIME][3 - k], thin=0.0 if f < 4 else 0.5)
    if f <= 1:  # dust kicked up at the start
        for (dx, dy) in [(-2, 8), (-5, 6), (-8, 9), (-4, 10)]:
            put(a, c - 20 + dx, c + dy, RIME if f == 0 else ICE)
    return a


def sidestep_vertical(f, sgn):
    """Dash down (sgn +1) or up (sgn -1): upright afterimages stacked behind the delver."""
    S = 64
    c = S // 2
    a = new(S)
    t = [0.25, 0.5, 0.75, 1.0, 1.0][f]
    pos = c - sgn * 20 + sgn * 40 * t if f < 4 else c + sgn * 20
    for k, dx in enumerate((-6, -2, 3, 7)):
        y1 = pos - sgn * 8
        y0 = pos - sgn * (18 + (k % 2) * 6)
        if f < 4:
            line(a, c + dx, y0, c + dx, y1, [ICE, STEEL][k % 2])
    for k in (3, 2, 1):
        gy = pos - sgn * 12 * k
        if abs(gy - c) <= 28 and (f < 4 or k <= 2):
            _silhouette(a, c, gy, [STEEL, ICE, RIME][3 - k], thin=0.0 if f < 4 else 0.5)
    return a


def mend_frame(f):
    a = new(SW, SH)
    n = 6
    p = f / (n - 1)
    # a ground ring of warm light, rising motes, a cross flash on the chest
    rr = 5 + 8 * p
    m = ellipse_mask(SW, SH, 16, 36, rr, rr * 0.35) & ~ellipse_mask(SW, SH, 16, 36, rr - 1.6, (rr - 1.6) * 0.35)
    a[m] = LANTERN if f < 4 else FAIR
    for i in range(6):
        ang = i * math.pi / 3 + 0.4
        ph = (p * 20 + i * 3) % 22
        x = 16 + math.cos(ang) * 8 * (1 - p * 0.3)
        y = 34 - ph
        col = [WHITE, LANTERN, FAIR][i % 3]
        put(a, x, y, col)
        if i % 2 == 0 and f < 5:
            put(a, x, y - 1, LANTERN)
    if 1 <= f <= 3:
        r = [3, 5, 3][f - 1]
        for d in range(-r, r + 1):
            put(a, 16 + d, 22, WHITE if abs(d) < 2 else LANTERN)
            put(a, 16, 22 + d, WHITE if abs(d) < 2 else LANTERN)
        put(a, 16, 22, WHITE)
        put(a, 15, 21, FAIR)
        put(a, 17, 23, FAIR)
    return a


def mend_mote(f):
    a = new(8, 8)
    r = [1.6, 2.2, 1.6][f]
    disc(a, 4, 4, r, LANTERN)
    put(a, 4, 4, WHITE)
    for (dx, dy) in [(-3, 0), (3, 0), (0, -3), (0, 3)][: 2 + f % 2 * 2]:
        put(a, 4 + dx, 4 + dy, FAIR)
    return a


SPARK_PAL = {
    "fire": (FLAME, EMBER, BRICK, RIME),
    "cold": (ICE, FROST, STEEL, WHITE),
    "lightning": (SOUL_LIGHT, RIME, SOUL_DARK, WHITE),
    "earth": (TAN, LEATHER, BARK, FAIR),
    "poison": (VENOM, GOBLIN, PINE, WHITE),
    "holy": (FAIR, LANTERN, TAN, WHITE),
    "dark": (SOUL_LIGHT, SOUL_DARK, INK, RIME),
}


def spark_cast(el, f):
    a = new(16, 16)
    c = 8
    p1, p2, p3, hi = SPARK_PAL[el]
    if f == 0:
        disc(a, c, c, 2.2, p1)
        put(a, c, c, hi)
    elif f == 1:
        for d in range(-5, 6):
            put(a, c + d, c, p2 if abs(d) > 2 else p1)
            put(a, c, c + d, p2 if abs(d) > 2 else p1)
        disc(a, c, c, 2.4, p1)
        put(a, c, c, hi)
        for (dx, dy) in ((-3, -3), (3, -3), (-3, 3), (3, 3)):
            put(a, c + dx, c + dy, p3)
    else:
        ring(a, c, c, 4, 5.2, p2, fade=0.7)
        for (dx, dy) in [(-6, -3), (5, -5), (6, 4), (-4, 6)]:
            put(a, c + dx, c + dy, p1)
    return a


def spark_bolt(el, f):
    W, H = 24, 12
    a = new(W, H)
    p1, p2, p3, hi = SPARK_PAL[el]
    cy = 6
    hx = 17
    if el == "lightning":
        g = rng(900 + f)
        pts = [(2, cy)]
        for x in range(5, 21, 4):
            pts.append((x, cy + int(g.integers(-3, 4))))
        pts.append((21, cy))
        for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
            line(a, xa, ya, xb, yb, p1, 2)
        for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
            line(a, xa, ya, xb, yb, hi, 1)
        return a
    # tail
    for i in range(12):
        x = hx - 3 - i
        w = max(0, 2 - i // 4)
        col = p1 if i < 4 else p2 if i < 8 else p3
        if (i + f) % 3 == 2 and i > 5:
            continue
        for dy in range(-w, w + 1):
            put(a, x, cy + dy, col)
    if el == "cold":
        for r_, col in ((4, p1), (2.5, hi)):
            for dx in range(-int(r_), int(r_) + 1):
                for dy in range(-int(r_), int(r_) + 1):
                    if abs(dx) + abs(dy) <= r_:
                        put(a, hx + dx, cy + dy, col)
        put(a, hx + 4, cy, hi)
    elif el == "earth":
        sz = 3
        for dx in range(sz + 1):
            for dy in range(sz + 1):
                put(a, hx - 1 + dx, cy - 2 + dy + (f % 2), p1 if (dx + dy) % 3 else p2)
        put(a, hx - 1, cy - 2 + (f % 2), p4 if False else hi)
    else:
        disc(a, hx, cy, 3.6, p2)
        disc(a, hx, cy, 2.6, p1)
        disc(a, hx + 0.4, cy - 0.4, 1.2, hi)
    return a


def guard_glint(f):
    S = 24
    a = new(S)
    c = S // 2
    x0, y0 = c + 2, c  # the shield face, held in front (facing right)
    if f <= 3:
        for k in range(-5, 6):
            x = x0 - 6 + f * 4 + k * 0.5
            y = y0 + k
            put(a, x, y, WHITE if abs(k) < 2 else RIME)
            put(a, x + 1, y, RIME) if abs(k) < 3 else None
    elif f == 4:
        _star(a, x0 + 1, y0 - 2, WHITE, WHITE, 3)
        for (dx, dy) in ((-2, -4), (2, 0)):
            put(a, x0 + dx, y0 + dy, RIME)
    elif f == 5:
        _star(a, x0 + 1, y0 - 2, RIME, WHITE, 1)
    return a


def group_skills():
    add("skill_sidestep_trail", [[sidestep_vertical(f, 1) for f in range(5)], [sidestep_frame(f) for f in range(5)],
                                  [sidestep_vertical(f, -1) for f in range(5)]], fps=12, rows=3, pivot=(32, 32))
    add("skill_mend_heal", [mend_frame(f) for f in range(6)], fps=12, pivot=(16, 36))
    add("skill_mend_mote", [mend_mote(f) for f in range(3)], fps=12, loop=True, pivot=(4, 4))
    for el in SPARK_PAL:
        add(f"skill_spark_cast_{el}", [spark_cast(el, f) for f in range(3)], fps=16, pivot=(8, 8))
        add(f"skill_spark_bolt_{el}", [spark_bolt(el, f) for f in range(3)], fps=16, loop=True, pivot=(17, 6))
    add("skill_guard_glint", directional(guard_glint, 6, 24), fps=8, loop=True, rows=3, pivot=(12, 12))


GROUPS["skills"] = group_skills



# ================================================================== the effect map
# Monster attacks. A value is a generic melee name ("claw", ...) or "fx/<id>" for an effect that already exists.
# tint is a hint for the game (a palette name for the STEEL body of the generic effect), not required.
MONSTER_ATTACKS = {
    "aegis_wisp": ("fx/aegis_wisp_lance", "fx/aegis_wisp_dome"),
    "barrow_knight": ("sweep:dark", None),
    "blank_idol": ("fx/blank_idol_bolt_fire", None),   # the game picks fx/blank_idol_bolt_<element> by its face
    "boiler_crawler": ("bite", "fx/boiler_crawler_steam"),
    "brass_titan": ("slam", "fx/ruin_sentry_rivet"),
    "brinefather": ("slam:ice", "fx/grusk_breath"),
    "burrow_gnome": ("stab", None),                      # fx/burrow_gnome_dust is its burrow dust
    "cairn_golem": ("fx/pin_root", "slam"),
    "charnel_golem": ("slam:brick", None),
    "cinder_dead": ("claw:ember", None),
    "cogling": ("claw", None),
    "drake": ("fx/drake_breath", None),
    "dryad": ("fx/dryad_thornbind", None),
    "ghoul": ("bite", None),
    "ghoul_thrall": ("claw", None),
    "goblin": ("stab", None),
    "goblin_hornblower": ("fx/howl_ring", None),
    "goblin_runt": ("bite", None),
    "goblin_sapper": ("fx/goblin_keg", None),
    "goblin_slinger": ("fx/sling_stone", None),
    "gorgon": ("fx/hag_gaze_bolt", "fx/gorgon_viper_spit"),
    "grave_regent": ("fx/grave_knell", None),
    "gravefiend": ("fx/undead_raise", None),
    "hag_lantern": ("fx/hag_gaze_bolt", None),
    "hoardscale": ("fx/hoardscale_breath", None),
    "hollow_mail": ("sweep", "stab"),
    "homunculus": ("fx/homunculus_flask", None),
    "ifrit": ("fx/ifrit_cinderbolt", "fx/ifrit_forked_arc"),
    "jinx_sovereign": ("fx/blank_idol_bolt_dark", "fx/hag_gaze_bolt"),
    "manticore": ("fx/manticore_tail_spike", None),
    "marionettist": ("fx/undead_raise", None),
    "mimic": ("bite", "fx/mimic_tongue"),
    "oathbinder": ("stab", "stab:white"),
    "ogre": ("slam", "slam"),
    "omen_crow": ("claw", None),
    "orc_bonebreaker": ("slam", None),
    "orc_javelineer": ("fx/orc_javelin", None),
    "orc_raider": ("sweep", None),
    "orc_shaman": ("fx/orc_hex_bolt", None),
    "ossuary_knight": ("sweep:brick", "stab"),           # the red order and the knight's own Lunge (attack2)
    "ossuary_knight_white": ("stab", None),
    "ossuary_knight_grey": ("sweep", None),
    "blood_thrall": ("sweep:brick", None),
    "puppet": ("bite", None),
    "pyre_wisp": ("claw:ember", None),
    "ramhorn": ("gore", None),
    "razorhound": ("bite", None),
    "redbellow": ("gore", None),
    "ridge_stalker": ("fx/ridge_stalker_skewer", None),
    "rimefox": ("fx/rimefox_snowveil", None),
    "rotgull_serpent": ("fx/rotgull_serpent_feather", "fx/rotgull_serpent_bile"),
    "ruin_sentry": ("fx/ruin_sentry_rivet", None),
    "sabre_cat": ("claw", None),
    "saurian_scout": ("fx/saurian_javelin", None),
    "shale_wyrm": ("fx/shale_wyrm_ripple", None),
    "siren_queen": ("fx/howl_ring", "fx/howl_ring"),
    "slatehide": ("slam", None),
    "slime": ("slam:goblin", None),
    "slime_copy": ("bite:goblin", None),
    "sprite": ("stab", None),
    "squallmaw": ("bite", "fx/brinefather_maelstrom"),
    "stormcoil": ("fx/stormcoil_arc", None),
    "strigbear": ("slam", None),
    "tainted_shade": ("claw:dark", "fx/tainted_shade_smear"),
    "tide_broker": ("claw:ice", "claw:ice"),
    "trench_colossus": ("slam", None),
    "troll": ("slam", "sweep"),
    "werewolf": ("claw", None),
    "wailwing": ("claw", "fx/wailwing_wail"),
    "wraith": ("claw:dark", None),
    "yeti": ("claw:ice", None),
}
MELEE_TINT = {"dark": "soul_dark", "ember": "ember", "brick": "brick", "ice": "ice", "goblin": "goblin",
              "white": "rime"}
ELEMENTS = ["fire", "cold", "lightning", "earth", "poison", "holy", "dark"]


def _monster_entry(spec):
    if spec.startswith("fx/"):
        return {"reuse": spec}
    name, _, tint = spec.partition(":")
    e = {"cast": f"fx/melee_{name}", "anchor": "caster", "rotate": False, "directional": name != "slam",
         "tint": None, "timing": {"attacker_anim_frame": 2, "note": "start on the attacker's strike frame"}}
    if tint:
        e["tint_hint"] = MELEE_TINT[tint]
    return e


def make_map(strips) -> dict:
    m: dict = {"_doc": {
        "directional": "3 rows (down, side, up); the side row faces right; mirror for left. rotate=true means the "
                       "game rotates a single-row strip to the aim angle.",
        "tier_key": "Weapon strips marked tint_by_tier are drawn in five key colours; swap them by exact colour "
                    "(slot 0 core, 1 bright, 2 mid, 3 tail, 4 edge) for the weapon tier. Key: " + ", ".join(KEY_NAMES),
        "tier_ramps": TIER_RAMPS,
        "tier_names": {"1": "iron", "2": "steel", "3": "shardsteel", "4": "blacksteel", "5": "skysteel"},
        "status_frame": "32x40, body in the lower 32 rows, pivot at the feet (16, 39)",
    }}
    ramp = {"tint_by_tier": True, "tier_key": KEY_NAMES, "tier_ramps": TIER_RAMPS}
    for fam in ("axe_shield", "twin_blades", "spear", "hammer"):
        for w in ("light", "heavy"):
            m[f"weapon:{fam}:{w}"] = {"cast": f"fx/weapon_{fam}_{w}", "anchor": "caster", "rotate": False,
                                      "directional": True, "timing": TIMING[w], **ramp}
    for w in ("light", "heavy"):
        m[f"weapon:bow:{w}"] = {"cast": f"fx/weapon_bow_{w}", "travel": f"fx/weapon_bow_trail_{w}",
                                "travel_body": "fx/arrow", "anchor": "caster", "rotate": True, "directional": True,
                                "timing": TIMING[w], **ramp}
        m[f"weapon:focus:{w}"] = {"cast": f"fx/weapon_focus_{w}", "anchor": "caster", "rotate": False,
                                  "directional": True, "timing": TIMING[w], **ramp}
    for t in IMPACTS:
        m[f"impact:{t}"] = {"impact": f"fx/impact_{t}_s", "impact_large": f"fx/impact_{t}_l", "anchor": "target",
                            "tint": None, "rotate": False,
                            "use_large": "heavy hits, hits that deal 15 or more of the target's max HP, boss targets"}
    for t in ("weak", "resist", "immune"):
        m[f"impact:{t}"] = {"impact": f"fx/impact_{t}", "anchor": "target", "tint": None, "rotate": False,
                            "note": {"weak": "x150%", "resist": "x50%", "immune": "0 damage, the clink"}[t]}
    for sid in STATUS:
        m[f"status:{sid}"] = {"cast": f"fx/status_{sid}", "anchor": "target", "loop": True, "tint": None,
                              "rotate": False}
    m["status:hypothermia"] = {"stages": {"shivering": "status:shivering", "stiff": "status:stiff",
                                          "frostbitten": "status:frostbitten", "frozen": "status:frozen"},
                               "thresholds": [300, 600, 900, 1200]}
    m["status:poison"] = {"reuse": "status:light_poison"}
    m["status:curse_stacks"] = {"under_15": "status:curse", "at_15_or_more": "status:withered"}
    m["status:petrify_stacks"] = {"stacks_1_to_3": "status:petrification", "petrified": "status:petrified"}
    m["status:blocked"] = {"reuse": "fx/block_spark"}
    m["skill:sidestep"] = {"cast": "fx/skill_sidestep_trail", "anchor": "caster", "directional": True,
                           "rotate": False, "tint": None,
                           "note": "pivot is the dash midpoint; the trail runs 20 px each way along the facing"}
    m["skill:mend"] = {"travel": "fx/skill_mend_mote", "impact": "fx/skill_mend_heal", "anchor": "target",
                       "tint": None, "rotate": True, "note": "lantern light: healing is safety"}
    m["skill:spark"] = {"anchor": "caster", "rotate": True, "tint": None,
                        "by_element": {el: {"cast": f"fx/skill_spark_cast_{el}", "travel": f"fx/skill_spark_bolt_{el}",
                                            "impact": f"fx/impact_{el}_s"} for el in ELEMENTS}}
    m["skill:guard"] = {"cast": "fx/skill_guard_glint", "impact": "fx/block_spark", "anchor": "caster",
                        "directional": True, "loop": True, "rotate": False, "tint": None,
                        "note": "glint loops while the block is held; block_spark on each blocked hit"}
    m["skill:shield_bash"] = {"reuse": "fx/shield_bash"}
    m["skill:pinning_shot"] = {"travel": "fx/arrow", "impact": "fx/pin_root"}
    # An attack id of its own: the Ossuary Knight's white order swaps its Lunge for the Marrow Thrust
    # (monsters.json orders.white), a lance's thrust (FxBook.monster_attack_key looks up boss:<kind>:<id> first).
    m["boss:ossuary_knight:marrow_thrust"] = {"reuse": "monster:ossuary_knight_white:attack"}
    for mid, (a1, a2) in MONSTER_ATTACKS.items():
        m[f"monster:{mid}:attack"] = _monster_entry(a1)
        if a2:
            m[f"monster:{mid}:attack2"] = _monster_entry(a2)
    # every monster attack strip must be mapped
    want = [f"monster:{p.stem[:-7]}:attack" for p in (SPRITES / "monster").glob("*_attack.png")]
    want += [f"monster:{p.stem[:-8]}:attack2" for p in (SPRITES / "monster").glob("*_attack2.png")]
    for key in sorted(want):
        if key not in m:
            print("  UNMAPPED:", key)
    for v in m.values():
        for k in ("cast", "travel", "impact", "impact_large", "reuse", "travel_body"):
            ref = v.get(k) if isinstance(v, dict) else None
            if isinstance(ref, str) and ref.startswith("fx/") and not (OUT / f"{ref[3:]}.png").exists() \
                    and ref[3:] not in strips:
                print("  MISSING FILE:", ref)
    return m


def write_map() -> None:
    doc = make_map(STRIPS)
    (OUT / "map_combat.json").write_text(json.dumps(doc, indent=1) + "\n", encoding="utf-8")






def _dummy_body(n):
    b = new(SW, SH)
    yy, xx = np.mgrid[0:SH, 0:SW]
    m = ellipse_mask(SW, SH, 16, 14, 5, 5) | (np.abs(xx + 0.5 - 16) < 6) & (yy > 19) & (yy < 31) | (np.abs(xx + 0.5 - 16) < 5) & (yy >= 31) & (yy < 38)
    b[m] = TAN
    b[m & (yy > 19)] = LEATHER
    b = outline(b, INK)
    return np.concatenate([b] * n, axis=1)


def _with_body(img, n):
    out = _dummy_body(n)
    return np.where(img[..., 3:4] > 0, img, out)


def _sheet_group(gname, names):
    sh = Sheet(f"fam_fx_combat_{gname}", width=1500)
    sh.title(f"{gname} on the cave floor, 3x (rows: down, side, up)")
    for n in names:
        s = STRIPS[n]
        k = 3 if s["img"].shape[1] <= 300 else 2
        sh.add(_with_body(s["img"], s["n"]) if gname == "status" else s["img"], n, k=k, bg=style.DEEP)
    sh.title(f"{gname} on snow, 3x")
    for n in names:
        s = STRIPS[n]
        k = 3 if s["img"].shape[1] <= 300 else 2
        sh.add(_with_body(s["img"], s["n"]) if gname == "status" else s["img"], n, k=k, bg=BG_SNOW)
    sh.title(f"{gname} at 1x")
    for n in names:
        sh.add(STRIPS[n]["img"], None, k=1, bg=style.DEEP, gap=6)
    sh.newline()
    for n in names:
        sh.add(STRIPS[n]["img"], None, k=1, bg=BG_SNOW, gap=6)
    return sh.save()


def build(only: list[str] | None = None) -> None:
    STRIPS.clear()
    GROUP.clear()
    for gname, fn in GROUPS.items():
        if only and gname not in only:
            continue
        _cur.clear()
        fn()
        GROUP[gname] = list(_cur)
    fam = style.Family("fam_fx_combat")
    for name, s in STRIPS.items():
        fam.sheet(s["img"], "fx", name, s["frame"], s["n"], rows=s["rows"], fps=s["fps"], loop=s["loop"],
                  pivot=s["pivot"], extra=s["extra"] or None)
    fam.write()
    total = 0
    for gname, names in GROUP.items():
        path = _sheet_group(gname, names)
        n = sum(STRIPS[x]["n"] * STRIPS[x]["rows"] for x in names)
        total += n
        print(f"fam_fx_combat {gname}: {len(names)} strips, {n} frames, sheet {path}")
    write_map()
    print(f"fam_fx_combat: {len(STRIPS)} strips, {total} frames")


if __name__ == "__main__":
    build()
