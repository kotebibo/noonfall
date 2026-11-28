"""Shared machinery for the full-game tile families (fam_floors, fam_rifts, fam_city).

A theme (a dict, see `theme()`) describes one atlas: ramps, floor and wall styles, the four prop cells,
the detail cells and the prop strips. `build_cells(th)` makes the 40 cells in the same 8 x 5 layout and with
the same cell names as tiles.py, so the game's tilemap code is identical for every atlas. The four prop cells
(crystal_3, crystal_5, spike, pebbles) keep their names; the JSON says what each one is in that atlas.

Rules held here: palette only, light from the top-left, 1 px Ink outline on props, hue-shifted ramps.
SIGNAL, FROST and LANTERN are never used on decoration; LANTERN appears only on real light sources.
"""

from __future__ import annotations

import json

import numpy as np

import pixel
import style
import tiles
from pixel import (blend, canvas, clean_orphans, ellipse_mask, fbm, outline, palette_map, polygon_mask, poisson_torus,
                   rng, shift)
from sheet import Sheet
from style import (BARK, BRICK, DEEP, EMBER, FLAME, ICE, INK, IRON, LANTERN, LEATHER, MAROON, PINE, RIME, SHADOW,
                   SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, GOBLIN, FAIR, SPRITES)

T = 16
OUT = SPRITES / "tiles"
CELLS = tiles.CELLS
ROLES = tiles.ROLES
to_levels = tiles.to_levels
aniso = tiles.aniso
worley = tiles.worley
crack_path = tiles.crack_path
piece = tiles.piece
rock = tiles.rock
flame_rgba = tiles.flame_rgba

PROP_CELLS = ["crystal_3", "crystal_5", "spike", "pebbles"]


def theme(**kw) -> dict:
    th = dict(fstyle="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0], fw=[.05, .45, .35, .15, 0.0], fwd=None,
              spark=None, fkinds=["plain", "pebbles", "crack", "patchy"], tstyle="cobble", wstyle="masonry",
              gate=("bars", (IRON, SLATE, DEEP)), frame=None, portal=(SOUL_DARK, SOUL_LIGHT), room="cave")
    th.update(kw)
    if th["spark"] is None:
        th["spark"] = th["floor"][-1]
    if th["frame"] is None:
        th["frame"] = (th["lip"], th["face"][2], th["face"][1])
    return th


# ================================================================ floors
def base_floor(th, seed, dark=False) -> np.ndarray:
    st = th["fstyle"]
    g = rng(seed + 7)
    yy, xx = np.mgrid[0:T, 0:T]
    if st in ("noise", "grass"):
        f = fbm(T, T, th["fcells"], th["fwt"], seed)
        idx = to_levels(f, th["fw"])
        idx = clean_orphans(idx, True, 2)
        if st == "grass":
            lv = th.get("tuft_lv", 2)
            for (x, y) in poisson_torus(T, T, th.get("tuft", 6.5), seed + 5)[:th.get("tufts", 4)]:
                x, y = int(x), int(y)
                idx[y % T, x % T] = lv
                idx[y % T, (x + 1) % T] = lv
    elif st == "flag":
        pts = poisson_torus(T, T, th.get("fcell", 6.5), seed)
        f1, f2, pid = worley(T, T, pts)
        border = (f2 - f1) < th.get("seam", 0.8)
        body = np.where(pid % 5 == 0, 3, 2)
        idx = np.where(border, 1, body)
        if th.get("flag_lit", False):
            lit = ~border & shift(border, 1, 1, True)
            idx = np.where(lit, np.minimum(idx + 1, 4), idx)
        spk = g.random((T, T))
        idx = np.where((spk > 0.965) & ~border, np.maximum(idx - 1, 0), idx)
        idx = clean_orphans(idx, True, 2)
    elif st in ("sand", "bog"):
        a, b = th.get("ripple", (1, 2))
        f = fbm(T, T, [8, 4], [1.0, 0.6], seed)
        ph = (xx * a + yy * b) / T * 2 * np.pi + (f - 0.5) * th.get("warp", 3.0)
        v = np.sin(ph) + (fbm(T, T, [4, 2], [1.0, 0.5], seed + 3) - 0.5) * 0.9
        cuts = th.get("ripple_cuts", (-0.55, 0.15, 0.75, 1.05))
        idx = np.zeros((T, T), int)
        for c in cuts:
            idx += (v > c)
        idx = clean_orphans(idx, True, 2)
    elif st == "plank":
        idx = np.zeros((T, T), int)
        for r in range(4):
            lv = int(g.choice([2, 2, 3, 1]))
            off = int(g.integers(0, 16))
            for y in range(r * 4, r * 4 + 3):
                idx[y, :] = lv
            idx[r * 4, :] = np.minimum(lv + 1, 4)
            idx[r * 4 + 3, :] = 0
            idx[r * 4:r * 4 + 3, off % T] = 0
            idx[r * 4:r * 4 + 3, (off + 8) % T] = 0
            for x in g.integers(0, T, 3):
                idx[r * 4 + 1, x] = max(lv - 1, 0)
    elif st == "tile":
        p = th.get("panel", 8)
        idx = np.full((T, T), 2)
        f = fbm(T, T, [8, 4], [1.0, 0.6], seed)
        idx = np.where(f < 0.22, 1, idx)
        idx = np.where((xx % p == 1) | (yy % p == 1), 3, idx)
        idx = np.where((xx % p == 0) | (yy % p == 0), 0 if th.get("deep_seam", False) else 1, idx)
        if th.get("rivets", False):
            idx = np.where((xx % p == 3) & (yy % p == 3), 4, idx)
    else:
        raise ValueError(st)
    idx = np.asarray(idx)
    if dark:
        idx = np.maximum(idx - 1, 0)
        idx = clean_orphans(idx, True, 2)
    return idx


def floor_idx(th, seed, kind="plain", dark=False) -> np.ndarray:
    idx = base_floor(th, seed, dark)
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
        idx = np.where(p < 0.22, np.maximum(idx - 1, 0), idx)
        idx = clean_orphans(idx, True, 2)
    elif kind == "speck":
        for (x, y) in poisson_torus(T, T, 5.5, seed + 4)[:4]:
            idx[int(y) % T, int(x) % T] = 5
    return idx


def floor_rgba(th, seed, kind="plain", dark=False) -> np.ndarray:
    return palette_map(floor_idx(th, seed, kind, dark), list(th["floor"]) + [th["spark"]])


def floor_rubble(th, seed, variant):
    base = floor_rgba(th, seed)
    layer = canvas(T, T)
    spots = [(4.5, 5.5, 2.5, 2.0), (10.5, 9.5, 3.0, 2.5), (6.5, 11.5, 1.8, 1.5)] if variant == 0 else \
            [(10.5, 4.5, 2.2, 1.8), (5.5, 9.5, 3.0, 2.5), (12.0, 12.0, 1.5, 1.4), (3.0, 3.5, 1.4, 1.3)]
    for (cx, cy, rx, ry) in spots:
        rock(layer, cx, cy, rx, ry, th["rock"])
    return tiles.with_props(base, layer)


def stamp_layer(base, layer, ink=True):
    return style.stamp(base.copy(), outline(layer, INK) if ink else layer)


# ================================================================ wall tops and faces
def top_idx(th, seed) -> np.ndarray:
    st = th["tstyle"]
    g = rng(seed + 31)
    yy, xx = np.mgrid[0:T, 0:T]
    if st == "cobble":
        return tiles.wall_top_idx(th, seed)
    if st == "brick":
        idx = np.zeros((T, T), int)
        for y in range(T):
            r = y // 4
            for x in range(T):
                xs = (x + (r % 2) * 4) % T
                bid = xs // 8
                lv = [1, 2, 2, 3][int(rng(seed + r * 7 + bid * 3 + (x + (r % 2) * 4) // T).integers(0, 4))]
                if y % 4 == 3 or xs % 8 == 7:
                    idx[y, x] = 0
                else:
                    idx[y, x] = min(lv + (1 if y % 4 == 0 and lv < 3 else 0), 3)
        return idx
    if st == "strata":
        f = aniso(T, T, 2, 6, seed)
        idx = to_levels(f, [.2, .4, .3, .1])
        for i in range(3):
            crack_path(idx, g, int(g.integers(0, T)), int(g.integers(0, T)), 7, 0)
        return clean_orphans(idx, True, 2)
    if st == "hedge":
        f = fbm(T, T, [4, 2], [1.0, 0.6], seed)
        idx = to_levels(f, [.22, .38, .28, .12])
        for (x, y) in poisson_torus(T, T, 4.5, seed + 2)[:10]:
            x, y = int(x), int(y)
            idx[y % T, x % T] = 3
            idx[y % T, (x + 1) % T] = 3
            idx[(y + 1) % T, (x + 1) % T] = 0
        return clean_orphans(idx, True, 1)
    if st == "slab":
        idx = np.full((T, T), 2)
        f = fbm(T, T, [8, 4], [1.0, 0.6], seed)
        idx = np.where(f < 0.3, 1, idx)
        idx = np.where(((xx % 8 == 1) | (yy % 8 == 1)), 3, idx)
        idx = np.where(((xx % 8 == 0) | (yy % 8 == 0)), 0, idx)
        for i in range(2):
            crack_path(idx, g, int(g.integers(0, T)), int(g.integers(0, T)), 5, 0)
        return idx
    if st == "metal":
        idx = np.full((T, T), 2)
        idx = np.where(xx % 8 == 0, 0, idx)
        idx = np.where(yy % 8 == 0, 0, idx)
        idx = np.where(((xx % 8 == 1) | (yy % 8 == 1)) & (idx != 0), 3, idx)
        idx = np.where(((xx % 8 == 4) & (yy % 8 == 4)), 0, idx)
        idx = np.where(((xx % 8 == 5) & (yy % 8 == 4)), 3, idx)
        f = fbm(T, T, [8, 4], [1.0, 0.6], seed)
        idx = np.where((f < 0.2) & (idx == 2), 1, idx)
        return idx
    if st == "plank":
        idx = np.zeros((T, T), int)
        for r in range(4):
            lv = int(g.choice([1, 2, 2, 3]))
            off = int(g.integers(0, 16))
            idx[r * 4:r * 4 + 3, :] = lv
            idx[r * 4, :] = min(lv + 1, 3)
            idx[r * 4 + 3, :] = 0
            idx[r * 4:r * 4 + 3, off % T] = 0
        return idx
    raise ValueError(st)


def wall_top(th, seed, deep=False, extra=None):
    idx = top_idx(th, seed)
    ramp = list(th["top"])
    if deep:
        idx = np.maximum(idx - 1, 0)
    img = palette_map(idx, ramp)
    return img


def face_raw(th, seed, crack=False):
    st = th["wstyle"]
    if st == "masonry":
        return tiles.wall_face(th, seed, crack)
    g = rng(seed)
    ramp = list(th["face"])
    yy, xx = np.mgrid[0:T, 0:T]
    idx = np.ones((T, T), int)
    if st == "brick":
        for y in range(3, T):
            r = (y - 3) // 4
            for x in range(T):
                xs = (x + (r % 2) * 4) % T
                bid = xs // 8
                lv = [1, 1, 2, 2][int(rng(seed + r * 5 + bid * 11).integers(0, 4))]
                if (y - 3) % 4 == 3 or xs % 8 == 7:
                    idx[y, x] = 0
                else:
                    idx[y, x] = lv + (1 if (y - 3) % 4 == 0 else 0)
    elif st == "plank":
        for x in range(T):
            lv = [1, 2, 1, 2][int(rng(seed + x // 4 * 13).integers(0, 4))]
            idx[:, x] = lv + (1 if x % 4 == 0 else 0)
            if x % 4 == 3:
                idx[:, x] = 0
        for x in (1, 5, 9, 13):
            idx[6, x] = 3
            idx[12, x] = 3
    elif st == "strata":
        f = aniso(T, T, 2, 5, seed)
        idx = to_levels(f, [.25, .4, .25, .1])
        for i in range(2):
            crack_path(idx, g, int(g.integers(2, 14)), 3, 9, 0, wrap=False)
    elif st == "hedge":
        f = fbm(T, T, [4, 2], [1.0, 0.6], seed)
        idx = to_levels(f, [.3, .38, .22, .10])
        for (x, y) in poisson_torus(T, T, 4.0, seed + 2)[:12]:
            x, y = int(x), int(y)
            idx[y % T, x % T] = 3
            idx[(y + 1) % T, (x + 1) % T] = 0
    elif st == "metal":
        idx = np.full((T, T), 2)
        idx = np.where(xx % 8 == 0, 0, idx)
        idx = np.where(yy == 9, 0, idx)
        idx = np.where((xx % 8 == 1) & (yy > 3), 3, idx)
        for (x, y) in [(2, 5), (6, 5), (10, 5), (14, 5), (2, 12), (6, 12), (10, 12), (14, 12)]:
            idx[y, x] = 3
            idx[y + 1, x] = 0
    elif st == "slab":
        idx = np.full((T, T), 2)
        idx = np.where(((yy - 3) % 6 == 5), 0, idx)
        idx = np.where(((yy - 3) % 6 == 0), 3, idx)
        idx = np.where(((xx + (((yy - 3) // 6) % 2) * 4) % 8 == 7), 0, idx)
    elif st == "shelf":
        return shelf_face(th, seed, crack)
    else:
        raise ValueError(st)
    idx[13:15, :] -= 1
    idx = np.clip(idx, 0, 3)
    idx = clean_orphans(idx, True, 2)
    if crack:
        x = int(g.integers(5, 9))
        for y in range(4, 14):
            idx[y, x] = 0
            if g.random() < 0.4:
                x += int(g.choice([-1, 1]))
                idx[y, x] = 0
    img = palette_map(idx, ramp)
    img[0, :] = INK
    img[1, :] = ramp[1]
    img[2, :] = th["lip"]
    img[3, :] = np.where((idx[3, :] == 0)[:, None], np.array(ramp[1]), img[3, :])
    return img


def shelf_face(th, seed, crack=False):
    """A bookshelf wall face: two shelves of upright books, spines in the theme's `books` colours."""
    g = rng(seed)
    ramp = list(th["face"])
    img = np.zeros((T, T, 4), np.uint8)
    img[:] = ramp[1]
    img[0, :] = INK
    img[1, :] = ramp[1]
    img[2, :] = th["lip"]
    books = th["books"]
    for (y0, y1) in [(3, 6), (8, 12)]:
        img[y0:y1 + 1, :] = INK
        x = 0
        while x < T:
            w = int(g.choice([2, 2, 3]))
            w = min(w, T - x)
            ht = int(g.integers(y1 - y0 - 1, y1 - y0 + 1))
            c = books[int(g.integers(0, len(books)))]
            if crack and x > 5 and x < 10:
                x += w
                continue
            img[y1 - ht + 1:y1 + 1, x:x + w] = c[1]
            img[y1 - ht + 1:y1 + 1, x] = c[2]
            if w > 2:
                img[y1 - ht + 1:y1 + 1, x + w - 1] = c[0]
            img[y1 - ht + 2:y1 - ht + 3, x + 1:x + w] = c[2] if ht > 3 else c[1]
            x += w
        img[y1 + 1, :] = ramp[2]
    img[7, :] = ramp[2]
    img[13, :] = np.where(img[13, :, 3:4] > 0, img[13, :], 0)
    img[14, :] = ramp[2]
    img[15, :] = ramp[0]
    return img


# ================================================================ doorway and portal
def doorway(th, seed, closed):
    img = face_raw(th, seed)
    ramp = th["face"]
    hi, mid, lo = th["frame"]
    yy, xx = np.mgrid[0:T, 0:T]
    op = (xx >= 3) & (xx <= 12) & (yy >= 4)
    op &= ~(((xx == 3) | (xx == 12)) & (yy == 4))
    fr = (xx >= 1) & (xx <= 14) & (yy >= 2) & ~op
    fr &= ~(((xx == 1) | (xx == 14)) & (yy == 2))
    img[fr] = mid
    img[fr & ((xx <= 2) | (yy <= 3))] = hi
    img[fr & (yy == 2)] = th["lip"]
    img[fr & (xx >= 13)] = lo
    img[op] = INK
    gs, (gl, gb, gd) = th["gate"]
    if not closed:
        img[op & (yy >= 6) & (yy <= 11) & (xx >= 4) & (xx <= 11)] = DEEP
        img[op & (yy >= 8) & (yy <= 11) & (xx >= 5) & (xx <= 10)] = th["floor"][1]
        img[op & (yy >= 13)] = th["floor"][2]
        img[op & (yy == 12)] = DEEP
        img[op & (yy == 13) & (xx >= 4) & (xx <= 11)] = th["floor"][3]
    elif gs == "bars":
        img[op] = INK
        for x in (4, 7, 10):
            img[op & (xx == x)] = gb
            img[op & (xx == x + 1)] = gd
        img[op & (xx == 4)] = gl
        for y in (6, 12):
            img[op & (yy == y)] = gl
            img[op & (yy == y + 1)] = gd
    elif gs == "planks":
        img[op] = gb
        for x in (5, 7, 9, 11):
            img[op & (xx == x)] = gd
        for x in (4, 6, 8, 10):
            img[op & (xx == x)] = gl
        for y in (6, 12):
            img[op & (yy == y)] = IRON
            img[op & (yy == y + 1)] = SLATE
        for (x, y) in [(4, 6), (11, 6), (4, 12), (11, 12)]:
            img[y, x] = RIME
    else:  # slab
        img[op] = gb
        img[op & (xx <= 5)] = gl
        img[op & (xx >= 10)] = gd
        img[op & (yy == 9)] = gd
        img[op & (yy == 8) & (xx <= 9)] = gl
        for (x, y) in [(7, 6), (8, 6)]:
            img[y, x] = gl
    img[0, :] = INK
    img[15, :] = INK
    return img


def portal(th, seed, frame):
    img = floor_rgba(th, seed)
    dk, lt = th["portal"]
    yy, xx = np.mgrid[0:T, 0:T]
    d = np.hypot(xx - 7.5, yy - 7.5)
    ringm = (d >= 5.2) & (d < 7.4)
    img[d < 5.2] = dk
    img[ringm] = dk
    img[(d < 4.2)] = th["floor"][0]
    img[(d < 4.2) & (d >= 2.6)] = dk
    img[(d < 2.6)] = lt if frame == 1 else dk
    img[7:9, 7:9] = WHITE if frame == 1 else lt
    ticks = [(7, 1), (8, 1), (14, 7), (14, 8), (7, 14), (8, 14), (1, 7), (1, 8), (3, 3), (12, 3), (3, 12), (12, 12)]
    for i, (x, y) in enumerate(ticks):
        img[y, x] = lt if (i // 2 + frame) % 2 == 0 else dk
    img[ringm & shift(ringm, 1, 1) & ~shift(ringm, 2, 2)] = lt if frame == 1 else dk
    return img


# ================================================================ prop toolbox
def vol(img, mask, ramp):
    """Fill a mask as a volume lit from the top-left: ramp is (dark, base, light)."""
    img[mask] = ramp[1]
    lit = mask & ~shift(mask, 1, 1)
    dk = mask & ~shift(mask, -1, -1)
    img[lit & ~dk] = ramp[2]
    img[dk] = ramp[0]
    return mask


def poly(img, pts, colour, ss=4):
    m = polygon_mask(img.shape[1], img.shape[0], pts, ss=ss)
    img[m] = colour
    return m


def ell(img, cx, cy, rx, ry, ramp):
    return vol(img, ellipse_mask(img.shape[1], img.shape[0], cx, cy, rx, ry), ramp)


def finish(layer, shadow=True, ink=True):
    """Outline a transparent layer in Ink and add the one ground-shadow tone under it."""
    h, w = layer.shape[:2]
    out = canvas(w, h)
    m = layer[..., 3] > 0
    if shadow and m.any():
        ys, xs = np.nonzero(m)
        yb = int(ys.max())
        xa, xb = int(xs[ys >= yb - 1].min()), int(xs[ys >= yb - 1].max())
        if yb + 1 < h:
            out[yb + 1, max(xa, 0):min(xb + 2, w)] = SHADOW
    lay = outline(layer, INK) if ink else layer
    return style.stamp(out, lay)


def sprite(w, h):
    return canvas(w, h)


def mound(ramp, rx=6.5, ry=2.6, w=T, h=T, cx=None, cy=None):
    lay = canvas(w, h)
    rock(lay, w / 2 if cx is None else cx, h - 2.6 if cy is None else cy, rx, ry, ramp)
    return lay


def prisms(ramp, cols, base_ramp=None, w=T, h=T):
    """Crystal-like prisms standing on a mound: cols is [(cx, width, height, lean)]. ramp is 4 colours dark..glint."""
    lay = canvas(w, h)
    rock(lay, w / 2, h - 2.6, 6.4, 2.4, base_ramp or ramp)
    out = finish(lay)
    for (cx, wd, ht, lean) in sorted(cols, key=lambda c: (-abs(c[0] - w / 2), c[0])):
        l2 = canvas(w, h)
        tiles.crystal(l2, cx, h - 3, wd, ht, lean, ramp)
        out = style.stamp(out, outline(l2, INK))
    return out


def stone_up(ramp, x0, x1, top, by, kind="round", w=T, h=T, mark=None):
    """A standing slab: gravestone, menhir, milestone. kind round | flat | point."""
    lay = canvas(w, h)
    body = np.zeros((h, w), bool)
    body[top:by, x0:x1] = True
    if kind == "round":
        body[top, x0] = body[top, x1 - 1] = False
    elif kind == "point":
        for i in range(3):
            body[top + i, x0:x0 + 1 + i] = False
            body[top + i, x1 - 1 - i:x1] = False
    vol(lay, body, ramp)
    lay[by - 1, x0:x1] = ramp[0]
    if mark == "cross":
        cx = (x0 + x1) // 2
        lay[top + 2:top + 6, cx] = ramp[0]
        lay[top + 3, cx - 1:cx + 2] = ramp[0]
    elif mark == "rune":
        cx = (x0 + x1) // 2
        lay[top + 2:top + 5, cx] = ramp[0]
        lay[top + 3, cx + 1] = ramp[0]
    elif mark == "line":
        lay[top + 3, x0 + 1:x1 - 1] = ramp[0]
        lay[top + 5, x0 + 1:x1 - 2] = ramp[0]
    return lay


def bones(w=T, h=T, tone=(SLATE, ICE, RIME, WHITE), seed=1, skull=True):
    lay = canvas(w, h)
    g = rng(seed)
    for (x0, y0, x1, y1) in [(2, h - 5, 9, h - 4), (4, h - 7, 11, h - 4), (7, h - 4, 13, h - 5)]:
        n = max(abs(x1 - x0), abs(y1 - y0))
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i // max(n, 1)
            y = y0 + (y1 - y0) * i // max(n, 1)
            lay[y, x] = tone[2]
        lay[y0, x0] = tone[3]
        lay[y1, x1] = tone[3]
    if skull:
        m = ellipse_mask(w, h, w - 5.5, h - 5.0, 3.0, 2.4)
        vol(lay, m, tone[1:] if len(tone) > 3 else tone)
        lay[h - 5, w - 7] = INK
        lay[h - 5, w - 5] = INK
        lay[h - 3, w - 6:w - 4] = tone[0]
    return lay


def tree_dead(w=T, h=T, ramp=(MAROON, BARK, LEATHER, TAN), lean=0):
    lay = canvas(w, h)
    cx = w // 2
    for y in range(h - 2, h - 9, -1):
        lay[y, cx - 1:cx + 2] = ramp[1]
        lay[y, cx - 1] = ramp[2]
        lay[y, cx + 1] = ramp[0]
    lay[h - 2, cx - 2:cx + 3] = ramp[1]
    lay[h - 2, cx + 2] = ramp[0]
    lay[h - 2, cx - 2] = ramp[2]
    br = [(0, -1, 5), (1, -1, 4), (-1, 0, 5)] if lean == 0 else [(0, -1, 4), (-1, -1, 5), (1, 0, 5)]
    x, y = cx, h - 9
    for (dx, dy, ln) in br:
        xx, yy = x, y
        for i in range(ln):
            xx += dx if i % 2 == 0 else 0
            yy += dy if i % 2 == 1 or dx == 0 else 0
            if 0 <= xx < w and 0 <= yy < h:
                lay[yy, xx] = ramp[1] if i < ln - 1 else ramp[2]
    return lay


def blob_bush(ramp, w=T, h=T, spots=((5, 10, 4, 3), (10, 10, 4.2, 3.2), (8, 7, 4, 3.4))):
    lay = canvas(w, h)
    for (cx, cy, rx, ry) in spots:
        ell(lay, cx, cy, rx, ry, ramp[:3])
    m = lay[..., 3] > 0
    b = pixel.bayer(w, h)
    lay[m & (b < 0.12)] = ramp[-1]
    return lay


def mushroom(cap, stem=(BARK, TAN, FAIR), w=T, h=T, cx=8, cy=9, r=4.0):
    lay = canvas(w, h)
    lay[cy:h - 2, cx - 1:cx + 1] = stem[1]
    lay[cy:h - 2, cx - 1] = stem[2]
    ell(lay, cx, cy, r, r * 0.6, cap)
    return lay


def chest(w=16, h=16, body=(MAROON, BARK, LEATHER), trim=(SLATE, IRON, RIME), open_=False, lockc=FLAME):
    lay = canvas(w, h)
    x0, x1 = 2, w - 2
    yb = h - 2
    lay[yb - 6:yb, x0:x1] = body[1]
    lay[yb - 6:yb, x0:x0 + 1] = body[2]
    lay[yb - 6:yb, x1 - 1:x1] = body[0]
    lay[yb - 1, x0:x1] = body[0]
    for bx in (x0 + 2, x1 - 4):
        lay[yb - 6:yb, bx:bx + 2] = trim[1]
        lay[yb - 6:yb, bx] = trim[2]
    if open_:
        lay[yb - 8:yb - 6, x0:x1] = INK
        lay[yb - 9:yb - 8, x0 + 1:x1 - 1] = body[2]
        lay[yb - 10:yb - 9, x0 + 2:x1 - 2] = body[1]
        lay[yb - 8:yb - 6, x0 + 3:x1 - 3] = lockc
    else:
        lay[yb - 8:yb - 6, x0:x1] = body[2]
        lay[yb - 8, x0 + 1:x1 - 1] = trim[2]
        lay[yb - 7, x1 - 1] = body[0]
        lay[yb - 5:yb - 3, w // 2 - 1:w // 2 + 1] = lockc
    return lay


def gear(cx, cy, r, ramp, teeth=8, hole=None, w=T, h=T, phase=0.0):
    lay = canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.hypot(xx + 0.5 - cx, yy + 0.5 - cy)
    ang = np.arctan2(yy + 0.5 - cy, xx + 0.5 - cx) + phase
    tooth = (np.cos(ang * teeth) > 0.1) & (d < r + 1.4) & (d > r - 0.5)
    m = (d < r) | tooth
    vol(lay, m, ramp)
    if hole is None:
        hole = r * 0.35
    lay[d < hole] = INK
    return lay


def flame_at(lay, x, ybase, wd, hgt, frame, n=4, big=True):
    f = flame_rgba(wd, hgt, frame, n, max(1.0, wd * 0.3))
    ys, xs = np.nonzero(f[..., 3])
    for y, x0 in zip(ys, xs):
        yy, xx = ybase - hgt + y, x - wd // 2 + x0
        if 0 <= yy < lay.shape[0] and 0 <= xx < lay.shape[1]:
            lay[yy, xx] = f[y, x0]
    return lay


# ================================================================ details shared by themes
def drip(layer, x, y, ln, col, tip=None):
    for i in range(ln):
        if 0 <= y + i < layer.shape[0]:
            layer[y + i, x] = col
    if tip is not None and 0 <= y + ln - 1 < layer.shape[0]:
        layer[y + ln - 1, x] = tip


def speck_overlay(img, pts, colour):
    for (x, y) in pts:
        if 0 <= x < img.shape[1] and 0 <= y < img.shape[0]:
            img[y, x] = colour
    return img


# ================================================================ cells
def build_cells(th) -> dict[str, np.ndarray]:
    seed = th["seed"]
    c: dict[str, np.ndarray] = {}
    kinds = th["fkinds"]
    for i, k in enumerate(kinds):
        c[f"floor_{i}"] = floor_rgba(th, seed + i * 17, k)
    c["floor_rubble_0"] = floor_rubble(th, seed + 1, 0)
    c["floor_rubble_1"] = floor_rubble(th, seed + 2, 1)
    c["floor_detail_0"] = th["d0"](th, seed + 3)
    c["floor_detail_1"] = th["d1"](th, seed + 4) if th.get("d1") else crack_floor(th, seed + 4)
    c["floor_dark"] = floor_rgba(th, seed + 90, "plain", dark=True)

    tops = [wall_top(th, seed + 100 + i * 7) for i in range(3)]
    c["wall_top_0"], c["wall_top_1"], c["wall_top_2"] = tops
    if th.get("top2"):
        c["wall_top_2"] = th["top2"](th, seed + 114, tops[2])
    c["wall_top_deep"] = wall_top(th, seed + 100, deep=True)
    c["wall_top_detail"] = th["tdet"](th, seed + 110, wall_top(th, seed + 112))
    hi, lo = th["top"][3], th["top"][0]
    fh, fl_ = th["face"][3], th["face"][0]
    face0 = face_raw(th, seed + 200)
    face1 = face_raw(th, seed + 201)
    facec = face_raw(th, seed + 202, crack=True)
    c["wall_face_0"] = piece(face0, ("S",), hi=fh, lo=fl_)
    c["wall_face_1"] = piece(face1, ("S",), hi=fh, lo=fl_)
    c["wall_face_crack"] = piece(facec, ("S",), hi=fh, lo=fl_)
    c["wall_face_detail"] = piece(th["fdet"](th, seed + 210, face_raw(th, seed + 211)), ("S",), hi=fh, lo=fl_)
    t0 = tops[0]
    c["edge_n"] = piece(t0, ("N",), hi=hi, lo=lo)
    c["edge_e"] = piece(t0, ("E",), hi=hi, lo=lo)
    c["edge_w"] = piece(t0, ("W",), hi=hi, lo=lo)
    c["outer_tl"] = piece(t0, ("N", "W"), rounds=("tl",), hi=hi, lo=lo)
    c["outer_tr"] = piece(t0, ("N", "E"), rounds=("tr",), hi=hi, lo=lo)
    c["outer_bl"] = piece(face0, ("S", "W"), rounds=("bl",), hi=fh, lo=fl_)
    c["outer_br"] = piece(face0, ("S", "E"), rounds=("br",), hi=fh, lo=fl_)
    for k in ("tl", "tr", "bl", "br"):
        c[f"inner_{k}"] = piece(t0, (), notches=(k,), hi=hi, lo=lo)
    c["floor_shadow_s"] = tiles.shadow_tile("s")
    c["floor_shadow_e"] = tiles.shadow_tile("e")
    c["floor_shadow_se"] = tiles.shadow_tile("se")
    c["doorway_open"] = doorway(th, seed + 300, False)
    c["doorway_closed"] = doorway(th, seed + 300, True)
    c["portal_floor_0"] = portal(th, seed + 400, 0)
    c["portal_floor_1"] = portal(th, seed + 400, 1)
    for name in PROP_CELLS:
        c[name] = th["cellprops"][name](th)
    return c


def crack_floor(th, seed):
    g = rng(seed + 12)
    idx = floor_idx(th, seed)
    for i in range(2):
        crack_path(idx, g, 0 + i * 3, 2 + i * 6, 18, 0, wrap=True)
    return palette_map(idx, list(th["floor"]) + [th["spark"]])


def atlas_image(cells) -> np.ndarray:
    img = canvas(8 * T, 5 * T)
    for i, name in enumerate(CELLS):
        x, y = (i % 8) * T, (i // 8) * T
        img[y:y + T, x:x + T] = cells[name]
    return img


# ================================================================ strips
def strip_entry(img, frame, frames, fps=6, loop=True, names=None, kind="prop", note=None, pivot=None, solid=None):
    return dict(img=img, frame=frame, frames=frames, fps=fps, loop=loop, names=names, kind=kind, note=note,
                pivot=pivot, solid=solid)


def one(img, name=None, kind="prop", note=None, solid=None):
    h, w = img.shape[:2]
    return strip_entry(img, (w, h), 1, fps=1, loop=False, names=[name] if name else None, kind=kind, note=note, solid=solid)


def anim(frames, fps=6, names=None, kind="prop", note=None, loop=True, solid=None):
    h, w = frames[0].shape[:2]
    return strip_entry(style.strip(frames), (w, h), len(frames), fps=fps, loop=loop, names=names, kind=kind, note=note, solid=solid)


def states(frames, names, kind="prop", note=None, fps=1, solid=None):
    h, w = frames[0].shape[:2]
    return strip_entry(style.strip(frames), (w, h), len(frames), fps=fps, loop=False, names=names, kind=kind, note=note, solid=solid)


def frames_of(s):
    fw, fh = s["frame"]
    return [s["img"][:, i * fw:(i + 1) * fw] for i in range(s["frames"])]


# ================================================================ writing
def write_atlas(fam, th, cells, strips, extra_notes=None) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    img = atlas_image(cells)
    name = f"{th['key']}_atlas"
    style.check(img, name)
    cellmap = {n: [i % 8, i // 8] for i, n in enumerate(CELLS)}
    fam.sheet(img, "tiles", name, (T, T), 8, rows=5, fps=1, loop=False, pivot=(0, 0),
              extra={"atlas": True, "cols": 8, "tile_rows": 5, "cells": cellmap})
    labels = th.get("labels", {})
    meta = {"atlas": f"{name}.png", "tile": [T, T], "columns": 8, "rows": 5, "view": "three-quarter top-down",
            "label": th["label"], "region": th.get("region", th["label"]), "where": th.get("where", ""),
            "cells": {}, "props": {},
            "usage": ["Same layout and cell names as lantern_caves_atlas.json: draw floor first, then wall pieces and overlays.",
                      "wall_face goes in the southmost row of a wall mass, wall_top everywhere else.",
                      "portal_floor_0 and portal_floor_1 alternate at 4 fps.",
                      "The four prop cells (crystal_3, crystal_5, spike, pebbles) are this atlas's own props: see 'is' in each."]}
    for i, n in enumerate(CELLS):
        e = {"col": i % 8, "row": i // 8, "role": ROLES[n]}
        if n in labels:
            e["is"] = labels[n]
        meta["cells"][n] = e
    for pname, s in strips.items():
        fn = f"{th['key']}_{pname}"
        style.check(s["img"], fn)
        extra = {"frame_names": s["names"] or [], "kind": s["kind"]}
        if s["note"]:
            extra["note"] = s["note"]
        if s["solid"]:
            extra["solid_footprint_px"] = list(s["solid"])
        pivot = s["pivot"] or (s["frame"][0] // 2, s["frame"][1] - 1)
        fam.sheet(s["img"], "tiles", fn, s["frame"], s["frames"], fps=s["fps"], loop=s["loop"], pivot=pivot, extra=extra)
        meta["props"][pname] = {"file": f"{fn}.png", "frame": list(s["frame"]), "frames": s["frames"], "fps": s["fps"],
                                "loop": s["loop"], "kind": s["kind"], "frame_names": s["names"] or [], "note": s["note"] or ""}
    if extra_notes:
        meta["notes"] = extra_notes
    (OUT / f"{name}.json").write_text(json.dumps(meta, indent=1) + "\n", encoding="utf-8")


# ================================================================ rooms and contact sheets
ROOMS = {
    "cave": tiles.ROOM_C,
    "hall": tiles.ROOM_R,
    "open": [
        "############",
        "############",
        "############",
        "............",
        "............",
        "..###..###..",
        "............",
        "............",
    ],
    "yard": [
        "############",
        "############",
        "############",
        "#..........#",
        "#...####...#",
        "#..........#",
        "#..........#",
        "####....####",
    ],
}


def room_extras(spec, cells, strips):
    """spec items: (name, x, y) with name a cell name or 'strip' / 'strip:frame'. Strips are anchored to the tile bottom."""
    out = []
    for (name, x, y) in spec:
        if name in cells:
            out.append((name, x, y))
            continue
        pn, _, fr = name.partition(":")
        s = strips[pn]
        f = frames_of(s)[int(fr) if fr else 0]
        out.append(((f, T - f.shape[0]), x, y))
    return out


def contact(th, cells, strips, spec, rows_key=None) -> str:
    sh = Sheet(th["key"], width=1400)
    floor0 = cells["floor_0"]
    sh.title(f"{th['label']} atlas, 3x")
    labels = th.get("labels", {})
    for r in range(5):
        sh.newline()
        for c in range(8):
            name = CELLS[r * 8 + c]
            t = cells[name]
            disp = floor0.copy()
            blend(disp, t)
            if t[..., 3].min() == 255:
                disp = t
            lab = labels.get(name, name)
            sh.add(disp, lab.upper()[:16], k=3, bg=INK, gap=6)
    sh.title("floors tiled 3x3 (seams show)")
    for i in range(len(th["fkinds"])):
        sh.add_tiled(cells[f"floor_{i}"], f"floor_{i}", n=3, k=2, bg=INK)
    sh.add_tiled(cells["floor_dark"], "floor_dark", n=3, k=2, bg=INK)
    g = rng(3)
    mix = np.concatenate([np.concatenate([cells[f"floor_{int(g.integers(0, 4))}"] for _ in range(8)], axis=1) for _ in range(4)], axis=0)
    sh.add(mix, "random mix 8x4", k=2, bg=INK)
    sh.newline()
    sh.add_tiled(cells["wall_top_0"], "top_0 3x3", n=3, k=2, bg=INK)
    sh.add_tiled(cells["wall_top_1"], "top_1 3x3", n=3, k=2, bg=INK)
    sh.add(pixel.tile(cells["wall_face_0"], 4, 1), "face_0 x4", k=2, bg=INK)
    sh.add(np.concatenate([cells["wall_face_0"], cells["wall_face_1"], cells["wall_face_crack"], cells["wall_face_detail"]], axis=1), "face mix", k=2, bg=INK)
    if strips:
        sh.title("prop strips, 3x (hazards marked)")
        for pname, s in strips.items():
            lab = f"{pname} {s['frames']}f" + (" HAZARD" if s["kind"] == "hazard" else "")
            sh.add(s["img"], lab, k=3, bg=floor0[0, 0] if False else DEEP if th["floor"][2] is not None else DEEP)
    sh.title(f"In context: {th['label']} room")
    ex = room_extras(spec, cells, strips)
    sh.add(tiles.room_image(cells, th, ROOMS[th.get("room", "cave")], ex), f"{th['key']} room 12x8", k=3, bg=INK)
    return sh.save()
