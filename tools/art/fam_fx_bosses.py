"""Boss attack effects and world events, drawn as horizontal strips in game/assets/sprites/fx/.

    python tools/art/build_all.py fam_fx_bosses

Monster style: every shape is shaded from its outside in (a light rim, a mid band, a DARK core) and then
wrapped in a 1 px INK outline, so a boss effect can never be taken for a player effect (brighter, cleaner, no
outline) nor for a telegraph (flat fills drawn by code). Danger red (SIGNAL) is never used here.

Directional effects face right with the pivot at the caster. Rings and bursts are centred. Sizes follow the
notes: a 90 degree cone of 72 px reach is drawn 72 px long.

Effects that belong to the boss's body (a swing, a dash's trail, a landing, a cast around him) are drawn at the
boss's own scale, Z (2 for a rift warden at 128 px, 1.5 for a lord at 192 px; see body()): every size below is in
design pixels and the drawing kit samples it at Z times the resolution, so the effect keeps the one-pixel
outline while it grows with the body. A swing's reach follows the bigger body as the simulation will (the lead's
rule with T-140: a shape measured from the boss's centre grows by his radius increase, RADIUS below), its band
grows by Z, and it carries radius_px (its drawn reach) so the game fits it to the reach the simulation gives
(FxLayer._scale). Areas set by the room (a ring across the hall, a circle under a delver, a circle struck ahead of
him) stay at Z = 1.

The effect map is game/assets/sprites/fx/map_bosses.json (see the brief for its keys).
"""

from __future__ import annotations

import json
import math

from contextlib import contextmanager

import numpy as np

import pixel
import simids
import style
from pixel import outline, rng, shift
from sheet import Sheet, BG_SNOW
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON,
                   PINE, RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, SPRITES)

OUT = SPRITES / "fx"
STRIPS: dict[str, tuple[np.ndarray, int, int, dict]] = {}
MAP: dict[str, dict] = {}
GROUPS: dict[str, list[str]] = {}
_GROUP = "misc"

# ------------------------------------------------------------------ the scale of the effect being drawn
Z = 1.0
WARDEN_Z = 2.0  # the rift wardens: 64 px designs drawn into 128 px frames
LORD_Z = 1.5  # the lords: 128 px designs drawn into 192 px frames

# Each boss's radius at its old size and the one suggested at its new size (tools/art/boss_lineup.py
# --footprints, sent to sim with T-140; only Hoarfang's old radius is in game/data, the others are measured
# from the old art the same way). A shape measured from his centre grows by the difference.
RADIUS = {
    "hoarfang": (16, 31), "grusk": (13, 22), "halrec": (11, 19), "veyran": (10, 17), "foreman": (13, 22),
    "ferrun": (14, 23), "orc_warchief": (12, 19), "hael": (13, 22), "ocul": (13, 22), "likeness": (9, 15),
    "last_vigil": (9, 15), "morrowgrim": (32, 42), "hollowmaw": (44, 57), "vhal": (25, 32), "curator": (19, 24),
    "mute_sovereign": (21, 27), "leagueswallow": (42, 54), "nightfather": (25, 31), "dawnkeeper": (19, 24),
}


def reach(boss, r):
    """A reach measured from the boss's centre at his new size (output pixels)."""
    old, new = RADIUS[boss]
    return r + (new - old)


def swing(boss, z, n, r, hw_deg, thick, pal, **kw):
    """A boss's swing at his new size: the reach grown by his radius increase, the band by z (at most 60% of the
    reach). Returns frames, pivot and the design reach for add(area=...); call inside body(z)."""
    R = reach(boss, r) / z
    fr, pv = swing_frames(n, R, hw_deg, min(thick, 0.6 * R), pal, **kw)
    return fr, pv, R


@contextmanager
def body(z):
    """Draw what follows at the body scale z (see the module notes)."""
    global Z
    old = Z
    Z = float(z)
    try:
        yield
    finally:
        Z = old


def canvas(w, h, color=pixel.CLEAR):
    """A canvas of w x h design pixels: round(w * Z) x round(h * Z) pixels."""
    return pixel.canvas(int(round(w * Z)), int(round(h * Z)), color)


def dims(a):
    """A canvas's size in design pixels."""
    return a.shape[1] / Z, a.shape[0] / Z

# ------------------------------------------------------------------ palettes: (rim light, edge, mid, dark core)
PAL = {
    "steel": (WHITE, RIME, IRON, SLATE),
    "earth": (FAIR, TAN, LEATHER, BARK),
    "cold": (WHITE, RIME, ICE, STEEL),
    "fire": (FLAME, FLAME, EMBER, BRICK),
    "dark": (SOUL_LIGHT, SOUL_LIGHT, SOUL_DARK, DEEP),
    "blood": (EMBER, EMBER, BRICK, MAROON),
    "poison": (VENOM, VENOM, GOBLIN, PINE),
    "ash": (RIME, IRON, STEEL, SLATE),
    "shadow": (ICE, STEEL, SLATE, DEEP),
    "bone": (RIME, FAIR, TAN, LEATHER),
    "blue": (RIME, ICE, STEEL, SLATE),
    "glass": (WHITE, RIME, ICE, SLATE),
    "ember": (WHITE, FLAME, EMBER, MAROON),
    "soul": (WHITE, SOUL_LIGHT, SOUL_DARK, DEEP),
}


# ------------------------------------------------------------------ drawing kit
def grid(w, h, cx, cy):
    """Distance, angle and offsets from (cx, cy) at every pixel of a w x h (design) canvas, in design pixels."""
    W, H = int(round(w * Z)), int(round(h * Z))
    yy, xx = np.mgrid[0:H, 0:W]
    dx, dy = (xx + 0.5) / Z - cx, (yy + 0.5) / Z - cy
    return np.hypot(dx, dy), np.arctan2(dy, dx), dx, dy


def wrap(a):
    return (a + math.pi) % (2 * math.pi) - math.pi


def erosion_depth(mask):
    d = np.full(mask.shape, 99, dtype=int)
    cur = mask.copy()
    k = 0
    while cur.any() and k < int(16 * Z):
        er = pixel.erode(cur)
        d[cur & ~er] = k
        cur = er
        k += 1
    return d


def paint(a, mask, pal, mid_w=2):
    """Shade a mask outside in: rim (light on the top-left), mid band, dark core."""
    if not mask.any():
        return
    hi, edge, mid, core = pal
    d = erosion_depth(mask)
    mid_w = mid_w if Z == 1.0 else max(1, int(round(mid_w * Z)))
    a[mask & (d >= 1 + mid_w)] = core
    a[mask & (d >= 1) & (d < 1 + mid_w)] = mid
    rim = mask & (d == 0)
    a[rim] = edge
    lit = rim & (~shift(mask, 1, 0) | ~shift(mask, 0, 1))
    a[lit] = hi


def finish(a):
    return outline(a, INK)


def thin(a, level):
    """Chunky dissolve: erase 3x3 blocks (level 1 keeps all, 0 none), never a pixel-level dither."""
    h, w = a.shape[:2]
    gy, gx = np.mgrid[0:h, 0:w]
    b = 3 if Z == 1.0 else int(round(3 * Z * 0.8))
    hsh = ((gx // b) * 73856093 ^ (gy // b) * 19349663) % 100 / 100.0
    out = a.copy()
    out[hsh >= level] = 0
    return out


def put(a, x, y, c):
    """One design pixel: a block of round(Z) pixels at the body scale."""
    if Z == 1.0:
        x, y = int(round(x)), int(round(y))
        if 0 <= x < a.shape[1] and 0 <= y < a.shape[0]:
            a[y, x] = c
        return
    n = max(1, int(round(Z)))
    x0, y0 = int(round(x * Z)), int(round(y * Z))
    a[max(0, y0):max(0, y0 + n), max(0, x0):max(0, x0 + n)] = c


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


def blob(a, cx, cy, r, pal, mid_w=1):
    w, h = a.shape[1], a.shape[0]
    paint(a, pixel.disc_mask(w, h, cx * Z, cy * Z, r * Z), pal, mid_w)


def chunk(a, cx, cy, r, pal):
    """A small angular rock or shard: a diamond or a disc, rim lit."""
    h, w = a.shape[:2]
    m = pixel.disc_mask(w, h, cx * Z, cy * Z, r * Z)
    paint(a, m, pal, 1)


def sweep(w, h, cx, cy, r_out, hw, thick, head_p, tail_p, ribs=0, curve=0.0):
    """Crescent swing facing right: angles -hw..hw (radians). head_p, tail_p in 0..1 along the swing."""
    r, th, _, _ = grid(w, h, cx, cy)
    head = -hw + 2 * hw * head_p
    tail = -hw + 2 * hw * tail_p
    span = max(head - tail, 1e-3)
    s = (head - th) / span
    t = thick * np.clip(1 - s ** 1.6, 0, 1) ** 0.6
    ro = r_out * (1 - curve * (th / hw) ** 2)
    m = (th <= head + 1e-6) & (th >= tail - 1e-6) & (s >= 0) & (s <= 1) & (r <= ro) & (r >= ro - t) & (t >= 1.6)
    if ribs:
        pitch = thick / ribs
        m &= (((ro - r) % pitch) < pitch - 1.0)
    return m


def swing_frames(n, r, hw_deg, thick, pal, ribs=0, curve=0.06, fleck=None, margin=5, mid_w=2, fx_extra=None):
    """n frames of a crescent swing facing right. Pivot at the caster (left middle)."""
    hw = math.radians(hw_deg)
    h = int(2 * r * math.sin(min(hw, math.pi / 2))) + 2 * margin + 2
    if hw > math.pi / 2:
        h = 2 * r + 2 * margin + 2
    w = int(r + margin + 4)
    cx, cy = 3, h / 2
    if hw > math.pi / 2:  # half circle or more reaches behind the caster
        w = int(r + margin + 4 + r * (-math.cos(hw)) + 2)
        cx = w - r - margin - 2 + 0.0
        cx = r * (-math.cos(hw)) + 4
    frames = []
    g = rng(int(round(r * 7 + hw_deg)))
    for f in range(n):
        head_p = min(1.0, (f + 1) / max(1, n - 2))
        tail_p = max(0.0, (f - 1) / max(1, n - 1)) * 0.85
        a = canvas(w, h)
        m = sweep(w, h, cx, cy, r, hw, thick, head_p, tail_p, ribs, curve)
        paint(a, m, pal, mid_w)
        if fleck is not None and f < n - 1:
            ang = -hw + 2 * hw * head_p
            for k in range(3):
                rr = r + 2 + k * 2 + g.random() * 2
                aa = ang - 0.05 - k * 0.07 * (1 + g.random())
                put(a, cx + math.cos(aa) * rr, cy + math.sin(aa) * rr, fleck)
        if fx_extra:
            fx_extra(a, f, cx, cy)
        a = finish(a)
        frames.append(a)
    return frames, (int(cx), int(cy))


def wave_frames(n, r0, r1, pal, band=None, disc0=True, mid_w=2, margin=4, extra=None, fade=True, inward=False, sparks=None, shadow=True, ticks=True):
    """An expanding (or inward collapsing) ring from radius r0 to r1; frame 0 may be a filled flash."""
    size = int(2 * r1 + 2 * margin + 2)
    size += size % 2
    c = size / 2
    band = band or max(4, int((r1 - r0) * 0.28))
    frames = []
    g = rng(int(r1) * 3 + n)
    for f in range(n):
        p = (f + 1) / n
        pe = 1 - (1 - p) ** 2
        if inward:
            pe = 1 - pe
        front = r0 + (r1 - r0) * pe + (band if r0 == 0 else 0) * 0.0
        front = min(front, r1) if not inward else max(front, r0 + 2)
        a = canvas(size, size)
        r, _, _, _ = grid(size, size, c, c)
        bw = max(7, band * (1 - 0.3 * p))
        m = (r <= front) & (r >= max(r0, front - bw))
        _, th_, _, _ = grid(size, size, c, c)
        sec16 = np.floor((th_ + math.pi) / (2 * math.pi) * 16).astype(int)
        if fade and f == n - 2:
            m &= (sec16 % 4) != 0
        if fade and f == n - 1:
            m &= (sec16 % 4) < 2
        sh = (r <= front) & (r >= r0)
        if shadow and not (fade and f >= n - 2):
            a[sh] = style.SHADOW
        paint(a, m, pal, mid_w)
        lead = m & (r >= front - 2.2)
        a[lead] = pal[1]
        a[m & (r >= front - 1.2) & (th_ < 0.0)] = pal[0]
        trail = m & (r < front - 4.2)
        a[trail] = pal[3]
        if ticks and not inward and f < n - 1:
            nt = max(10, int(front / 4))
            for k in range(nt):
                ang = 2 * math.pi * k / nt + (0.15 if f % 2 else 0.0)
                ln = 2 + (k % 3) * 1.5 + f * 0.3
                for q in range(int(ln)):
                    put(a, c + math.cos(ang) * (front + 2 + q), c + math.sin(ang) * (front + 2 + q), pal[1] if q == 0 else pal[2])
        if sparks:
            n_sp = sparks[0]
            for k in range(n_sp):
                aa = g.random() * 2 * math.pi
                rr = front + 2 + g.random() * 5
                put(a, c + math.cos(aa) * rr, c + math.sin(aa) * rr, sparks[1])
        if extra:
            extra(a, f, c, c, front)
        a = finish(a)
        frames.append(a)
    return frames, (int(c), int(c))


def puffs(a, pts, pal):
    for (x, y, rr) in pts:
        blob(a, x, y, rr, pal)


def dust_ring(a, cx, cy, r, n, rr, pal, seed, jitter=2):
    g = rng(seed)
    for k in range(n):
        ang = 2 * math.pi * k / n + g.random() * 0.3
        d = r + g.random() * jitter
        blob(a, cx + math.cos(ang) * d, cy + math.sin(ang) * d * 0.9, rr * (0.9 + g.random() * 0.6), pal, 2)


def shards(a, cx, cy, n, r0, r1, pal, seed, size=1.5, rot=0.0):
    g = rng(seed)
    for k in range(n):
        ang = rot + 2 * math.pi * k / n + g.random() * 0.4
        d = r0 + (r1 - r0) * (0.55 + 0.45 * g.random())
        chunk(a, cx + math.cos(ang) * d, cy + math.sin(ang) * d, size * (0.7 + g.random() * 0.7), pal)


def beam_frames(n, w, h, pal, wobble=1.0, core=None):
    """A tileable horizontal beam: pivot at the origin (left middle)."""
    frames = []
    assert Z == 1.0, "beams follow the line the game gives them; draw them at Z = 1"
    for f in range(n):
        a = canvas(w, h)
        yy, xx = np.mgrid[0:h, 0:w]
        cy = h / 2
        wob = np.sin((xx + f * 5) * 2 * math.pi / 16) * wobble
        half = h / 2 - 2.5
        m = np.abs(yy + 0.5 - cy - wob * 0.6) <= half + np.sin((xx * 0.7 + f * 3) * 1.1) * 0.7
        paint(a, m, pal, max(1, h // 8))
        a = finish(a)
        frames.append(a)
    return frames, (0, h // 2)


def eye(a, cx, cy, pal, w=5, h=3):
    """A small open eye: lid, pupil."""
    hi, edge, mid, core = pal
    for dx in range(-w, w + 1):
        t = abs(dx) / w
        hh = int(round(h * (1 - t * t)))
        for dy in range(-hh, hh + 1):
            put(a, cx + dx, cy + dy, hi if dy < 0 and hh >= 2 else edge)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            put(a, cx + dx, cy + dy, core)
    put(a, cx - 1, cy - 1, hi)


# ------------------------------------------------------------------ registration
def add(name, frames, fps=14, loop=False, pivot=None, area=None, **meta):
    """Register a strip. pivot and area (the drawn radius of an area effect, giving radius_px) are in design
    pixels and are scaled by Z here."""
    fw, fh = frames[0].shape[1], frames[0].shape[0]
    if pivot is not None and Z != 1.0:
        pivot = (min(fw - 1, int(round(pivot[0] * Z))), min(fh - 1, int(round(pivot[1] * Z))))
    pivot = pivot or (fw // 2, fh // 2)
    if area is not None:
        meta["radius_px"] = int(round(area * Z))
    if Z != 1.0:
        meta["body_scale"] = Z  # drawn at the boss's scale (tools: the attack previews)
    STRIPS[name] = (style.strip(frames), len(frames), fps, dict(frame=(fw, fh), loop=loop, pivot=pivot, meta=meta))
    GROUPS.setdefault(_GROUP, []).append(name)


def group(name):
    global _GROUP
    _GROUP = name


def key(k, **parts):
    MAP[k] = parts


def fxid(name):
    return f"fx/{name}"


def landing(n=5, r=28, pal="earth", seed=1):
    size = int(2 * r + 10)
    c = size / 2
    frames = []
    for f in range(n):
        a = canvas(size, size)
        p = (f + 1) / n
        dust_ring(a, c, c, r * (0.35 + 0.65 * p), 14, max(3.2, 7 - 3 * p), PAL[pal], seed, 2)
        if f < 2:
            blob(a, c, c, r * 0.3 * (1 - f * 0.5), PAL[pal])
        a = finish(a)
        frames.append(a)
    return frames, (int(c), int(c))


# ================================================================== BOSS EFFECTS
def hoarfang():
    group("hoarfang")
    with body(WARDEN_Z):
        fr, pv, R = swing("hoarfang", WARDEN_Z, 5, 72, 45, 20, PAL["steel"], curve=0.07, fleck=RIME)
        add("hoarfang_cleave", fr, 16, pivot=pv, area=R)
    key("boss:hoarfang:cleave", cast=fxid("hoarfang_cleave"), anchor="caster", rotate=True)

    # Charge: a dust and ice trail behind him, pivot at his front edge on the right
    fr = []
    W, H = 72, 44
    _z = body(WARDEN_Z)
    _z.__enter__()
    for f in range(5):
        a = canvas(W, H)
        g = rng(11 + f)
        p = f / 4
        for k in range(7):
            x = W - 14 - k * (7 + 2 * p) - f * 1.5
            if x < 4:
                continue
            for s in (-1, 1):
                y = H / 2 + s * (9 + 6 * g.random() + p * 4)
                blob(a, x, y, 6.2 - k * 0.5 + (0.8 if f < 2 else 0), PAL["cold"], 2)
        for k in range(5):
            x = W - 6 - k * 11 - f * 2
            if x > 3:
                chunk(a, x, H / 2 + (k - 2) * 4, 1.5, PAL["steel"])
        a = finish(a)
        if f >= 3:
            a = thin(a, 0.3 * (f - 2))
        fr.append(a)
    add("hoarfang_charge_dust", fr, 16, pivot=(W - 1, H // 2))
    _z.__exit__(None, None, None)
    key("boss:hoarfang:charge", travel=fxid("hoarfang_charge_dust"), anchor="caster", rotate=True,
        note="trail drawn behind the dash, 32 px wide, pivot at his front")

    fr, pv = wave_frames(6, 0, 40, PAL["cold"], band=10, sparks=(6, WHITE),
                         extra=lambda a, f, cx, cy, front: shards(a, cx, cy, 8, 6, front + 3, PAL["cold"], 40 + f, 2.0))
    add("hoarfang_pillar_shatter", fr, 14, pivot=pv)
    key("boss:hoarfang:pillar_shards", impact=fxid("hoarfang_pillar_shatter"), anchor="ground")

    fr, pv = wave_frames(5, 0, 40, PAL["cold"], band=9, sparks=(5, WHITE))
    add("frost_slam", fr, 14, pivot=pv)
    key("monster:yeti:attack2", impact=fxid("frost_slam"), anchor="ground", note="Frost Slam, circle 40 px")
    key("boss:curator:frost_slam", impact=fxid("frost_slam"), anchor="caster")

    with body(WARDEN_Z):
        fr, pv = landing(5, 30, "cold", 5)
        add("landing_dust_cold", fr, 14, pivot=pv)
    key("boss:hoarfang:howl", cast=fxid("landing_dust_cold"), impact="fx/howl_ring", anchor="caster",
        note="leap landing dust, then the existing howl_ring")
    key("boss:hoarfang:icefall", reuse="fx/icefall_impact", travel="fx/icefall_shard", anchor="ground")
    key("boss:hoarfang:stagger", reuse="fx/hit_heavy", anchor="caster")


def warchief():
    group("warchief")
    with body(WARDEN_Z):
        fr, pv, R = swing("orc_warchief", WARDEN_Z, 5, 48, 75, 15, PAL["steel"], curve=0.1, fleck=RIME)
        add("orc_warchief_cleave", fr, 16, pivot=pv, area=R)
    key("boss:orc_warchief:cleave", cast=fxid("orc_warchief_cleave"), anchor="caster", rotate=True)

    def cracks(a, f, cx, cy, front):
        g = rng(77)
        for k in range(7):
            ang = 2 * math.pi * k / 7 + 0.2
            ln = (8 + g.random() * 10) * min(1, 0.4 + f * 0.3)
            line(a, cx + math.cos(ang) * 4, cy + math.sin(ang) * 4, cx + math.cos(ang) * (4 + ln), cy + math.sin(ang) * (4 + ln), BARK)
    fr, pv = wave_frames(5, 0, 24, PAL["earth"], band=7, extra=cracks, sparks=(4, FAIR))
    add("orc_warchief_skull_splitter", fr, 14, pivot=pv)
    key("boss:orc_warchief:skull_splitter", impact=fxid("orc_warchief_skull_splitter"), anchor="ground",
        note="circle 24 px; 36 px while Loomed (scale 1.5)")

    fr, pv = wave_frames(6, 14, 104, PAL["ember"], band=14, disc0=False, sparks=(8, FLAME))
    add("orc_warchief_war_cry", fr, 14, pivot=pv)
    key("boss:orc_warchief:war_cry", cast=fxid("orc_warchief_war_cry"), anchor="caster", note="circle 104 px")

    # banner aura: a thin ring of drifting embers, looping
    size = 2 * 96 + 10
    c = size / 2
    fr = []
    for f in range(4):
        a = canvas(size, size)
        r, th, _, _ = grid(size, size, c, c)
        m = (r <= 96) & (r >= 93)
        m &= (np.floor((th + math.pi) / (2 * math.pi) * 28 + f * 0.5).astype(int) % 2) == 0
        paint(a, m, PAL["blood"], 1)
        g = rng(300 + f)
        for k in range(18):
            ang = g.random() * 2 * math.pi
            rr = 90 * math.sqrt(g.random())
            put(a, c + math.cos(ang) * rr, c + math.sin(ang) * rr - f * 1.5, [FLAME, EMBER, BRICK][k % 3])
        fr.append(finish(a))
    add("orc_warchief_banner_aura", fr, 8, loop=True, pivot=(int(c), int(c)))
    key("boss:orc_warchief:war_banner", reuse="fx/orc_warchief_war_banner", impact=fxid("orc_warchief_banner_aura"),
        anchor="ground", note="ring 96 px round the planted banner; loops while the banner stands")

    # loom: the body swells; two outlines expanding off it
    fr = []
    _z = body(WARDEN_Z)
    _z.__enter__()
    for f in range(4):
        a = canvas(72, 72)
        c = 36
        for k, rad in enumerate((20 + f * 2, 28 + f * 2)):
            r, th, _, _ = grid(72, 72, c, c)
            m = (r <= rad) & (r >= rad - 3)
            m &= (np.floor((th + math.pi) / (2 * math.pi) * 18 + f + k * 3).astype(int) % 3) != 0
            paint(a, m, PAL["earth"], 1)
        fr.append(finish(a))
    add("orc_warchief_loom", fr, 8, loop=True, pivot=(36, 50))
    _z.__exit__(None, None, None)
    key("boss:orc_warchief:loom", cast=fxid("orc_warchief_loom"), anchor="caster")


def grusk():
    group("grusk")
    with body(WARDEN_Z):
        fr, pv, R = swing("grusk", WARDEN_Z, 5, 64, 60, 20, PAL["cold"], curve=0.08, fleck=WHITE)
        add("grusk_sweep", fr, 16, pivot=pv, area=R)
    key("boss:grusk:sweep", cast=fxid("grusk_sweep"), anchor="caster", rotate=True)

    fr, pv = wave_frames(6, 0, 40, PAL["cold"], band=10, sparks=(6, WHITE),
                         extra=lambda a, f, cx, cy, front: shards(a, cx, cy, 7, 4, front + 4, PAL["cold"], 90 + f, 2.0))
    add("grusk_floe_impact", fr, 14, pivot=pv)
    key("boss:grusk:floe_toss", travel="fx/grusk_floe", impact=fxid("grusk_floe_impact"), anchor="ground")
    key("boss:grusk:breath", travel="fx/grusk_breath", anchor="caster", rotate=True, reuse="fx/grusk_breath")

    def smoke_core(a, f, cx, cy, front):
        if f < 3:
            blob(a, cx, cy, 14 - f * 4, PAL["steel"])
    fr, pv = wave_frames(6, 40, 72, PAL["cold"], band=12, disc0=False, sparks=(6, WHITE), extra=smoke_core)
    # the circle of 40 px: first frames flash a filled disc, the splash ring then runs 40 to 72
    fr2 = []
    for f, a in enumerate(fr):
        b = a.copy()
        if f < 4:
            cc = dims(a)[1] / 2
            extra = canvas(*dims(a))
            blob(extra, cc, cc, 40 * (1 - f * 0.18), PAL["cold"], 3)
            extra = finish(extra)
            b = pixel.blend(extra, a, 0, 0) if False else extra
            m = a[..., 3] > 0
            b[m] = a[m]
            if f >= 2:
                b = thin(b, 0.2)
        fr2.append(b)
    add("grusk_smother", fr2, 14, pivot=pv)
    key("boss:grusk:smother", impact=fxid("grusk_smother"), anchor="ground", note="40 px blast then 40 to 72 px splash ring")

    # deep cold: a veil of rime sweeping the whole hall, drawn as a big wave with falling flakes
    def flakes(a, f, cx, cy, front):
        g = rng(500 + f)
        for k in range(26):
            ang = g.random() * 2 * math.pi
            rr = front * g.random()
            x, y = cx + math.cos(ang) * rr, cy + math.sin(ang) * rr + f * 2
            put(a, x, y, WHITE if k % 3 else RIME)
            put(a, x + 1, y, ICE)
    fr, pv = wave_frames(7, 12, 104, PAL["cold"], band=22, disc0=False, extra=flakes)
    add("grusk_deep_cold", fr, 12, pivot=pv)
    key("boss:grusk:deep_cold", cast=fxid("grusk_deep_cold"), anchor="caster",
        note="whole hall: game scales this to the hall (448 px)")


def last_vigil():
    group("last_vigil")
    with body(WARDEN_Z):
        fr, pv, R = swing("last_vigil", WARDEN_Z, 5, 72, 45, 20, PAL["steel"], curve=0.07, fleck=SOUL_LIGHT)
        add("last_vigil_cut", fr, 16, pivot=pv, area=R)
    key("boss:last_vigil:cut", cast=fxid("last_vigil_cut"), anchor="caster", rotate=True)

    fr, pv = wave_frames(5, 0, 32, PAL["steel"], band=9, sparks=(5, WHITE))
    add("last_vigil_hilt", fr, 14, pivot=pv)
    key("boss:last_vigil:hilt", impact=fxid("last_vigil_hilt"), anchor="caster", note="circle 32 px in front of him")

    fr = []
    W, H = 80, 40
    _z = body(WARDEN_Z)
    _z.__enter__()
    for f in range(5):
        a = canvas(W, H)
        g = rng(61 + f)
        for k in range(5):
            y = H / 2 + (k - 2) * 6
            ln = 52 - abs(k - 2) * 12 - f * 4
            x1 = W - 5 - f * 3
            x0 = max(4, x1 - ln)
            line(a, x0, y, x1, y, STEEL, 1)
            line(a, x0 + 2, y, x1, y, IRON if k % 2 else RIME, 1)
        a = finish(a)
        if f >= 3:
            a = thin(a, 0.3 * (f - 2))
        fr.append(a)
    add("last_vigil_lunge", fr, 16, pivot=(W - 1, H // 2))
    _z.__exit__(None, None, None)
    key("boss:last_vigil:lunge", travel=fxid("last_vigil_lunge"), anchor="caster", rotate=True)

    key("boss:last_vigil:lance", travel="fx/last_vigil_lance", reuse="fx/last_vigil_lance", anchor="line")

    def bell(a, f, cx, cy, front):
        if f < 3:  # an inner echo ring at the 48 px edge
            r, _, _, _ = grid(*dims(a), cx, cy)
            m = (r <= 48) & (r >= 45 - f)
            paint(a, m, PAL["dark"], 1)
    fr, pv = wave_frames(7, 48, 128, PAL["dark"], band=20, disc0=False, extra=bell, sparks=(8, SOUL_LIGHT))
    add("last_vigil_toll", fr, 12, pivot=pv)
    key("boss:last_vigil:toll", cast=fxid("last_vigil_toll"), anchor="caster", note="ring 48 to 128 px")
    key("boss:last_vigil:ward", reuse="fx/orc_ward", anchor="caster")


def ferrun():
    group("ferrun")

    def sparks(a, f, cx, cy, ):
        g = rng(120 + f)
        for k in range(5):
            put(a, cx + 22 + g.random() * 40 + f * 3, cy + (g.random() - 0.5) * 70, FLAME)
    with body(WARDEN_Z):
        fr, pv, R = swing("ferrun", WARDEN_Z, 5, 64, 45, 22, PAL["steel"], curve=0.06, fleck=FLAME, fx_extra=sparks)
        add("ferrun_hammer", fr, 16, pivot=pv, area=R)
    key("boss:ferrun:hammer", cast=fxid("ferrun_hammer"), anchor="caster", rotate=True)

    def anvil(a, f, cx, cy, front):
        if f < 4:
            shards(a, cx, cy, 8, 8, front + 4, PAL["steel"], 150 + f, 2.0)
    fr, pv = wave_frames(6, 0, 56, PAL["earth"], band=12, extra=anvil, sparks=(6, FLAME))
    add("ferrun_verdict", fr, 12, pivot=pv)
    key("boss:ferrun:verdict", impact=fxid("ferrun_verdict"), anchor="ground", note="circle 56 px round the anvil")

    fr, pv = wave_frames(7, 48, 112, PAL["fire"], band=18, disc0=False, sparks=(10, FLAME))
    add("ferrun_forge_brand", fr, 12, pivot=pv)
    key("boss:ferrun:forge_brand", cast=fxid("ferrun_forge_brand"), anchor="caster", note="ring 48 to 112 px")

    # lodestar: the hum, arcs drawn inward to him
    fr = []
    S = 140
    _z = body(WARDEN_Z)
    _z.__enter__()
    for f in range(5):
        a = canvas(S, S)
        c = S / 2
        g = rng(170)
        for k in range(8):
            ang = 2 * math.pi * k / 8 + 0.2
            for s in range(10):
                d0 = 62 - s * 6 - f * 3
                if d0 < 12:
                    continue
                bend = 0.18 * math.sin(s * 0.7 + f)
                x, y = c + math.cos(ang + bend) * d0, c + math.sin(ang + bend) * d0
                for ox in (0, 1):
                    for oy in (0, 1):
                        put(a, x + ox, y + oy, [WHITE, RIME, ICE][min(2, s // 3)] if (ox, oy) == (0, 0) else (IRON if s % 3 else SLATE))
        for k in range(10):
            ang = g.random() * 2 * math.pi
            d0 = 14 + g.random() * 40 - f * 2
            put(a, c + math.cos(ang) * d0, c + math.sin(ang) * d0, WHITE)
        blob(a, c, c, 6 + (f % 2), PAL["steel"])
        fr.append(finish(a))
    add("ferrun_lodestar", fr, 12, pivot=(S // 2, S // 2))
    _z.__exit__(None, None, None)
    key("boss:ferrun:lodestar", cast=fxid("ferrun_lodestar"), anchor="caster", note="the pull towards him, 42 ticks")

    fr = []
    for f in range(3):
        a = canvas(24, 24)
        rays_n = 6
        for k in range(rays_n):
            ang = 2 * math.pi * k / rays_n + 0.3
            for s in range(3 + f * 2):
                put(a, 12 + math.cos(ang) * (2 + s), 12 + math.sin(ang) * (2 + s), [WHITE, RIME, IRON, STEEL][min(3, s)])
        blob(a, 12, 12, 2.2 - f * 0.5, PAL["steel"]) if f < 2 else None
        fr.append(finish(a) if f < 2 else thin(finish(a), 0.4))
    add("ferrun_rivet_impact", fr, 16, pivot=(12, 12))
    key("boss:ferrun:volley", travel="fx/ferrun_rivet", impact=fxid("ferrun_rivet_impact"), anchor="line")
    with body(WARDEN_Z):
        fr, pv = landing(5, 30, "earth", 8)
        add("landing_dust", fr, 14, pivot=pv)
    key("boss:ferrun:leap", impact=fxid("landing_dust"), anchor="ground")


def hael():
    group("hael")
    with body(WARDEN_Z):
        fr, pv, R = swing("hael", WARDEN_Z, 5, 72, 45, 20, PAL["ash"], curve=0.06, fleck=RIME)
        add("hael_strike", fr, 16, pivot=pv, area=R)
    key("boss:hael:strike", cast=fxid("hael_strike"), anchor="caster", rotate=True)

    fr, pv = beam_frames(4, 32, 24, PAL["dark"])
    add("hael_lance", fr, 16, loop=True, pivot=pv)
    key("boss:hael:lance", travel=fxid("hael_lance"), anchor="line", note="beam 24 px wide: tile along the line")

    fr, pv = beam_frames(4, 32, 16, PAL["dark"], wobble=0.5)
    add("hael_sentinel_bolt", fr, 16, loop=True, pivot=pv)
    key("monster:sentinel:attack", travel=fxid("hael_sentinel_bolt"), anchor="line", note="16 px wide, 192 px")

    # rising wall: a 32 px segment pushes up out of the floor in a spray of grit
    fr = []
    for f in range(5):
        a = canvas(40, 44)
        up = [3, 9, 15, 19, 20][f]
        top = 36 - up
        m = np.zeros((44, 40), bool)
        m[top:38, 4:36] = True
        paint(a, m, PAL["ash"], 2)
        for x in range(4, 36, 8):  # brick lines
            if top + 4 < 36:
                a[top + 4:37, x] = INK if x != 4 else a[top + 4:37, x]
        if up > 5:
            a[top + 3, 6:34] = STEEL
        g = rng(200 + f)
        for k in range(8):
            put(a, 2 + g.random() * 36, 38 - g.random() * (up + 4), [IRON, STEEL, RIME][k % 3])
        a = finish(a)
        fr.append(a)
    add("hael_wall_rise", fr, 12, pivot=(20, 38))
    key("boss:hael:raise_walls", impact=fxid("hael_wall_rise"), anchor="ground", note="one 32 px segment, repeat along the outline")

    def toll_extra(a, f, cx, cy, front):
        if f < 4:
            blob(a, cx, cy, 8 - f * 2, PAL["dark"])
    fr, pv = wave_frames(7, 10, 120, PAL["dark"], band=20, disc0=False, extra=toll_extra, sparks=(8, SOUL_LIGHT))
    add("hael_toll", fr, 12, pivot=pv)
    key("boss:hael:toll", cast=fxid("hael_toll"), anchor="caster", note="whole court; game scales to the court")
    key("boss:hael:mark_quarry", reuse="fx/hael_mark", anchor="target")
    key("boss:hael:leap", impact=fxid("landing_dust"), anchor="ground")


def ocul():
    group("ocul")
    EYE = {"warding": PAL["glass"], "searing": PAL["fire"], "blinking": PAL["blue"], "stone_gaze": (FAIR, TAN, LEATHER, BARK),
           "draining": PAL["dark"], "mirror": PAL["poison"], "stilling": PAL["ash"], "lash": PAL["blood"]}
    # eight eye glyphs in a row: the eye opens before each attack
    cells = []
    with body(WARDEN_Z):
        for name, pal in EYE.items():
            a = canvas(16, 12)
            eye(a, 8, 6, pal, 6, 3)
            cells.append(finish(a))
        add("ocul_eyes", cells, 1, pivot=(8, 6))
    key("boss:ocul:eyes", reuse=fxid("ocul_eyes"), note="8 cells in order: warding, searing, blinking, stone_gaze, draining, mirror, stilling, lash")

    # warding: a half dome in front of him (hits from the front 180 deg deal half)
    fr = []
    _z = body(WARDEN_Z)
    _z.__enter__()
    for f in range(4):
        a = canvas(44, 76)
        c, cy = 6, 38
        r, th, _, _ = grid(44, 76, c, cy)
        m = (r <= 32 + (f % 2)) & (r >= 28) & (np.abs(th) <= math.pi / 2)
        m &= (np.floor((th + math.pi) / (2 * math.pi) * 40 + f).astype(int) % 5) != 0
        paint(a, m, PAL["glass"], 1)
        put(a, c + 31, cy - 9 + f * 2, WHITE)
        fr.append(finish(a))
    add("ocul_warding", fr, 8, loop=True, pivot=(6, 38))
    _z.__exit__(None, None, None)
    key("boss:ocul:warding", cast=fxid("ocul_warding"), anchor="caster", rotate=True, note="looping while the 300 ticks last")

    fr, pv = wave_frames(5, 0, 24, PAL["fire"], band=9, sparks=(5, FLAME))
    add("ocul_searing_impact", fr, 14, pivot=pv)
    key("boss:ocul:searing", travel="fx/ocul_searing_beam", impact=fxid("ocul_searing_impact"), anchor="line")

    def blink_eye(a, f, cx, cy, front):
        if f < 3:
            eye(a, int(cx), int(cy), PAL["blue"], 6, 3)
    fr, pv = wave_frames(7, 32, 112, PAL["blue"], band=18, disc0=False, extra=blink_eye, sparks=(8, RIME))
    add("ocul_blinking", fr, 12, pivot=pv)
    key("boss:ocul:blinking", impact=fxid("ocul_blinking"), anchor="ground", note="ring 32 to 112 px at the destination")

    # stone gaze: a fan of petrifying rays, 60 degrees, 160 px
    fr = []
    R = 160
    hw = math.radians(30)
    H = int(2 * R * math.sin(hw)) + 12
    W = R + 12
    for f in range(5):
        a = canvas(W, H)
        cy = H / 2
        r, th, _, _ = grid(W, H, 3, cy)
        front = R * min(1, (f + 1) / 3)
        m = (np.abs(th) <= hw) & (r <= front) & (r >= 8)
        ribs = np.cos(th * 13 + f * 0.5) > -0.15
        m &= ribs
        paint(a, m, (FAIR, TAN, LEATHER, BARK), 1)
        g = rng(660 + f)
        for k in range(10):
            d = 20 + g.random() * (front - 20)
            ang = (g.random() - 0.5) * 2 * hw
            chunk(a, 3 + math.cos(ang) * d, cy + math.sin(ang) * d, 1.5, (FAIR, TAN, LEATHER, BARK))
        a = finish(a)
        if f >= 3:
            a = thin(a, 0.3 * (f - 2))
        fr.append(a)
    add("ocul_stone_gaze", fr, 12, pivot=(3, H // 2))
    key("boss:ocul:stone_gaze", cast=fxid("ocul_stone_gaze"), anchor="caster", rotate=True, note="cone 60 deg, 160 px")

    # draining: soul tendrils pulled into the mark
    fr = []
    for f in range(5):
        a = canvas(72, 72)
        c = 36
        for k in range(7):
            ang = 2 * math.pi * k / 7 + f * 0.25
            for s in range(14):
                d0 = 33 - s * 2.2 - f * 1.2
                if d0 < 5:
                    continue
                bend = 0.5 * (1 - d0 / 33)
                put(a, c + math.cos(ang + bend) * d0, c + math.sin(ang + bend) * d0, [SOUL_LIGHT, SOUL_DARK][s % 2])
                put(a, c + math.cos(ang + bend) * d0 + 1, c + math.sin(ang + bend) * d0, SOUL_DARK)
        blob(a, c, c, 7 - f * 0.6, PAL["dark"])
        fr.append(finish(a))
    add("ocul_draining", fr, 12, pivot=(36, 36))
    key("boss:ocul:draining", impact=fxid("ocul_draining"), anchor="target", note="soul power drawn off the mark")

    # mirror: the green glass ring flares and shows two images
    fr = []
    _z = body(WARDEN_Z)
    _z.__enter__()
    for f in range(5):
        a = canvas(56, 56)
        c = 28
        r, th, _, _ = grid(56, 56, c, c)
        rad = 14 + f * 3
        m = (r <= rad) & (r >= rad - 4)
        m &= (np.floor((th + math.pi) / (2 * math.pi) * 12 + f * 0.7).astype(int) % 2) == 0
        paint(a, m, PAL["poison"], 1)
        shards(a, c, c, 6, rad - 2, rad + 8, PAL["poison"], 700 + f, 1.8)
        fr.append(finish(a) if f < 4 else thin(finish(a), 0.45))
    add("ocul_mirror", fr, 12, pivot=(28, 28))
    _z.__exit__(None, None, None)
    key("boss:ocul:mirror", cast=fxid("ocul_mirror"), anchor="caster")

    # stilling: the court goes quiet, rings drawn inward
    fr, pv = wave_frames(7, 16, 112, PAL["ash"], band=14, disc0=False, inward=True, sparks=(6, RIME))
    add("ocul_stilling", fr, 10, pivot=pv)
    key("boss:ocul:stilling", cast=fxid("ocul_stilling"), anchor="caster", note="the court; game scales to it")

    with body(WARDEN_Z):
        fr, pv, R = swing("ocul", WARDEN_Z, 5, 56, 45, 14, PAL["fire"], curve=0.08, fleck=FLAME)
        add("ocul_lash", fr, 16, pivot=pv, area=R)
    key("boss:ocul:lash", cast=fxid("ocul_lash"), anchor="caster", rotate=True)
    key("boss:ocul:blinking_eye", reuse=fxid("ocul_eyes"))


def morrowgrim():
    group("morrowgrim")
    with body(LORD_Z):
        fr, pv, R = swing("morrowgrim", LORD_Z, 5, 56, 60, 18, PAL["shadow"], ribs=3, curve=0.08, fleck=ICE)
        add("morrowgrim_rake", fr, 16, pivot=pv, area=R)
    key("boss:morrowgrim:rake", cast=fxid("morrowgrim_rake"), anchor="caster", rotate=True)

    fr = []
    W, H = 100, 40
    _z = body(LORD_Z)
    _z.__enter__()
    for f in range(5):
        a = canvas(W, H)
        g = rng(31 + f)
        for k in range(6):
            y = H / 2 + (k - 2.5) * 5
            x1 = W - 4 - f * 3
            x0 = max(4, x1 - 70 + abs(k - 2.5) * 12)
            line(a, x0, y, x1, y, SLATE)
            line(a, x0 + 4, y, x1, y, STEEL)
        for k in range(5):
            blob(a, W - 14 - k * 12 - f * 3, H / 2 + (g.random() - 0.5) * 26, 2.5, PAL["shadow"])
        a = finish(a)
        if f >= 3:
            a = thin(a, 0.3 * (f - 2))
        fr.append(a)
    add("morrowgrim_lope", fr, 16, pivot=(W - 1, H // 2))
    _z.__exit__(None, None, None)
    key("boss:morrowgrim:lope", travel=fxid("morrowgrim_lope"), anchor="caster", rotate=True)

    def wisps(a, f, cx, cy, front):
        g = rng(800 + f)
        for k in range(12):
            ang = g.random() * 2 * math.pi
            rr = front - 4 - g.random() * 14
            blob(a, cx + math.cos(ang) * rr, cy + math.sin(ang) * rr, 2.0 + g.random() * 1.5, PAL["shadow"])
    fr, pv = wave_frames(7, 16, 136, PAL["shadow"], band=22, disc0=False, extra=wisps)
    add("morrowgrim_dread_howl", fr, 12, pivot=pv)
    key("boss:morrowgrim:dread_howl", cast=fxid("morrowgrim_dread_howl"), anchor="caster", note="circle 136 px; lantern light blocks it")

    # shroud of doubt: dark smoke that wraps each delver's wedge
    fr = []
    for f in range(4):
        a = canvas(64, 64)
        g = rng(900)
        for k in range(10):
            ang = 2 * math.pi * k / 10 + f * 0.35
            d = 16 + 6 * math.sin(k * 2.1 + f)
            blob(a, 32 + math.cos(ang) * d, 32 + math.sin(ang) * d, 7 + (k % 3), PAL["shadow"])
        blob(a, 32, 32, 12, PAL["shadow"])
        fr.append(finish(a))
    add("morrowgrim_shroud", fr, 8, loop=True, pivot=(32, 32))
    key("boss:morrowgrim:shroud", cast=fxid("morrowgrim_shroud"), anchor="target", note="loops on every delver for the 300 ticks")
    key("boss:morrowgrim:rise", reuse="fx/undead_raise", anchor="caster")


def hollowmaw():
    group("hollowmaw")
    TOOTH = PAL["bone"]
    fr = []
    _z = body(LORD_Z)
    _z.__enter__()
    for f in range(5):
        a = canvas(48, 52)
        gap = [12, 9, 5, 2, 2][f]
        _, _, gx, gy = grid(48, 52, 0.0, 0.0)  # design coordinates of every pixel
        for k in range(5):
            x = 4 + k * 9
            for side, (y0, dy) in enumerate(((26 - gap - 12, 1), (26 + gap, 1))):
                # a fang: 12 rows tapering from 5 wide at the gum to a point
                i = (gy - y0) if side == 0 else (y0 + 12 - gy)
                wd = np.maximum(0.0, 4.0 - np.floor(i) / 3.0)
                m = (i >= 0) & (i < 12) & (np.abs(gx - (x + 2.5)) <= wd / 2 + 0.5)
                paint(a, m, TOOTH, 1)
        a = finish(a)
        if f == 4:
            a = thin(a, 0.7)
        fr.append(a)
    add("hollowmaw_rim_snap", fr, 14, pivot=(24, 26))
    _z.__exit__(None, None, None)
    key("boss:hollowmaw:rim_snap", impact=fxid("hollowmaw_rim_snap"), anchor="ground", note="one 40 px section of the 24 px ring; repeat round the rim")

    fr, pv = wave_frames(5, 0, 28, PAL["earth"], band=8, sparks=(5, FAIR),
                         extra=lambda a, f, cx, cy, front: shards(a, cx, cy, 6, 4, front + 3, PAL["earth"], 410 + f, 2.0))
    add("hollowmaw_disgorge_impact", fr, 14, pivot=pv)
    key("boss:hollowmaw:disgorge", travel="fx/hollowmaw_tooth", impact=fxid("hollowmaw_disgorge_impact"), anchor="ground")
    key("boss:hollowmaw:tongue_lash", travel="fx/hollowmaw_tongue", reuse="fx/hollowmaw_tongue", anchor="line")

    fr = []
    S = 176
    for f in range(5):
        a = canvas(S, S)
        c = S / 2
        g = rng(10)
        for k in range(14):
            ang = 2 * math.pi * k / 14 + 0.17
            ln = 16 + (k % 3) * 8
            d1 = 80 - ((f * 6 + k * 5) % 40) * 1.6
            d0 = d1 + ln
            line(a, c + math.cos(ang) * d0, c + math.sin(ang) * d0, c + math.cos(ang) * d1, c + math.sin(ang) * d1, BARK, 3)
            line(a, c + math.cos(ang) * (d0 - 5), c + math.sin(ang) * (d0 - 5), c + math.cos(ang) * d1, c + math.sin(ang) * d1, TAN, 2)
        for k in range(10):
            ang = g.random() * 2 * math.pi + f * 0.1
            d = 30 + ((g.random() * 50 - f * 7) % 55)
            chunk(a, c + math.cos(ang) * d, c + math.sin(ang) * d, 2.0, PAL["earth"])
        fr.append(finish(a))
    add("hollowmaw_inhale", fr, 12, loop=True, pivot=(S // 2, S // 2))
    key("boss:hollowmaw:inhale", cast=fxid("hollowmaw_inhale"), anchor="caster", note="whole shelf; streaks run inward, loops for 120 ticks")

    # shelf break: the 16 px ring cracks and drops
    fr = []
    for f in range(6):
        a = canvas(40, 40)
        g = rng(55)
        n = 3 + f
        for k in range(n):
            x, y = 6 + g.random() * 28, 6 + g.random() * 28
            for s in range(2 + f):
                x += (g.random() - 0.4) * 6
                y += (g.random() - 0.5) * 5
                put(a, x, y, INK)
                put(a, x + 1, y, INK)
        if f >= 2:
            for k in range(4):
                blob(a, 6 + g.random() * 28, 6 + g.random() * 28 + f * 1.5, 2.5 - 0.2 * f, PAL["earth"])
        if f >= 4:
            blob(a, 20, 20, 5 + f, PAL["earth"], 2)
            a[a[..., 3] > 0] = a[a[..., 3] > 0]
        a = a if f < 4 else a
        fr.append(finish(a))
    add("hollowmaw_shelf_break", fr, 10, pivot=(20, 20))
    key("boss:hollowmaw:shelf_break", impact=fxid("hollowmaw_shelf_break"), anchor="ground", note="a 32 px section of the cracking ring; repeat round it")


def veyran():
    group("veyran")
    fr = []
    k = reach("veyran", 48) / 48 / WARDEN_Z  # the thrust's length at the new reach, in design pixels
    W, H = 56 * k, 20
    _z = body(WARDEN_Z)
    _z.__enter__()
    for f in range(4):
        a = canvas(W, H)
        x1 = [26, 50, 52, 52][f] * k
        _, _, gx, gy = grid(W, H, 0.0, 0.0)
        t = np.clip((gx - 3) / max(1, x1 - 3), 0.0, 1.0)
        hh = (1 + np.floor(3 * t)) if x1 > 30 * k else np.ones_like(t)
        m = (gx >= 3) & (gx < x1) & (gy >= 10 - hh) & (gy < 10 + hh)
        m |= (gx >= x1) & (gx < x1 + 3) & (gy >= 9) & (gy < 11)
        paint(a, m, PAL["steel"], 1)
        if f < 3:
            put(a, x1 + 3, 10, WHITE)
        a = finish(a)
        if f == 3:
            a = thin(a, 0.5)
        fr.append(a)
    add("veyran_thrust", fr, 16, pivot=(0, 10))
    _z.__exit__(None, None, None)
    key("boss:veyran:thrusts", cast=fxid("veyran_thrust"), anchor="caster", rotate=True, note="three, 20 ticks apart, 48 px")

    with body(WARDEN_Z):
        fr, pv, R = swing("veyran", WARDEN_Z, 5, 72, 60, 20, PAL["blood"], curve=0.07, fleck=EMBER)
        add("veyran_crimson_arc", fr, 16, pivot=pv, area=R)
    key("boss:veyran:crimson_arc", cast=fxid("veyran_crimson_arc"), anchor="caster", rotate=True)

    def mist_extra(a, f, cx, cy, front):
        g = rng(930 + f)
        for k in range(8):
            ang = g.random() * 2 * math.pi
            rr = front * (0.4 + 0.6 * g.random())
            blob(a, cx + math.cos(ang) * rr, cy + math.sin(ang) * rr, 3.5, PAL["blood"])
    fr, pv = wave_frames(6, 0, 40, PAL["blood"], band=14, extra=mist_extra)
    add("veyran_mist_burst", fr, 12, pivot=pv)
    key("boss:veyran:mist_step", cast="fx/veyran_mist", impact=fxid("veyran_mist_burst"), anchor="ground", note="circle 40 px on the mark")

    fr, pv = beam_frames(4, 32, 10, PAL["blood"], wobble=1.0)
    add("veyran_feast_line", fr, 12, loop=True, pivot=pv)
    fr = []
    _z = body(WARDEN_Z)  # the heal lands on the Duke himself
    _z.__enter__()
    for f in range(5):
        a = canvas(56, 56)
        c = 28
        for k in range(8):
            ang = 2 * math.pi * k / 8 + 0.3
            d = 24 - f * 4
            if d > 4:
                blob(a, c + math.cos(ang) * d, c + math.sin(ang) * d, 2.2, PAL["blood"])
        blob(a, c, c, 4 + f * 1.6, PAL["blood"], 1)
        fr.append(finish(a) if f < 4 else thin(finish(a), 0.4))
    add("veyran_feast_heal", fr, 12, pivot=(28, 28))
    _z.__exit__(None, None, None)
    key("boss:veyran:feast", travel=fxid("veyran_feast_line"), impact=fxid("veyran_feast_heal"), anchor="line",
        note="a line from every Thrall to the Duke; the heal pulse lands on him")
    key("boss:veyran:heart", reuse="fx/veyran_heart", anchor="caster")


def halrec():
    group("halrec")
    with body(WARDEN_Z):
        fr, pv, R = swing("halrec", WARDEN_Z, 5, 64, 45, 18, PAL["steel"], curve=0.07, fleck=SOUL_LIGHT)
        add("halrec_cut", fr, 16, pivot=pv, area=R)
    key("boss:halrec:cut", cast=fxid("halrec_cut"), anchor="caster", rotate=True)

    fr = []
    W, H = 96, 44
    _z = body(WARDEN_Z)
    _z.__enter__()
    for f in range(5):
        a = canvas(W, H)
        for k in range(4):
            y = H / 2 + (k - 1.5) * 8
            x1 = W - 5 - f * 3
            x0 = max(4, x1 - 70 + abs(k - 1.5) * 12)
            line(a, x0, y, x1, y, SLATE)
            line(a, x0 + 5, y, x1, y, IRON)
        for k in range(4):
            blob(a, W - 12 - k * 15 - f * 3, H / 2 + (k % 2 * 2 - 1) * 14, 3, PAL["steel"])
        a = finish(a)
        if f >= 3:
            a = thin(a, 0.3 * (f - 2))
        fr.append(a)
    add("halrec_lunge", fr, 16, pivot=(W - 1, H // 2))
    _z.__exit__(None, None, None)
    key("boss:halrec:lunge", travel=fxid("halrec_lunge"), anchor="caster", rotate=True, note="160 px dash, 32 px wide")

    def links(a, f, cx, cy, front):
        n = 20
        for k in range(n):
            ang = 2 * math.pi * k / n
            x, y = cx + math.cos(ang) * front, cy + math.sin(ang) * front
            if k % 2 == 0:
                put(a, x, y, WHITE)
                put(a, x + 1, y, RIME)
    fr, pv = wave_frames(7, 40, 104, PAL["steel"], band=16, disc0=False, extra=links)
    add("halrec_shackle_ring", fr, 12, pivot=pv)
    key("boss:halrec:shackle_ring", cast=fxid("halrec_shackle_ring"), anchor="caster", note="ring 40 to 104 px")

    # oath of ruin: three dark sigils spin out across the hall
    fr = []
    S = 168
    for f in range(6):
        a = canvas(S, S)
        c = S / 2
        r, th, _, _ = grid(S, S, c, c)
        rad = 70 + (f % 2)
        m = (r <= rad) & (r >= rad - 5)
        m &= (np.floor((th + math.pi) / (2 * math.pi) * 24 + f).astype(int) % 3) != 0
        paint(a, m, PAL["dark"], 1)
        for k in range(3):
            ang = 2 * math.pi * k / 3 + f * 0.35
            x, y = c + math.cos(ang) * 52, c + math.sin(ang) * 52
            blob(a, x, y, 5 + (f % 2), PAL["dark"])
            put(a, x, y, WHITE)
            line(a, x, y, c, c, SOUL_DARK)
        blob(a, c, c, 8, PAL["dark"])
        fr.append(finish(a) if f < 5 else thin(finish(a), 0.5))
    add("halrec_oath_of_ruin", fr, 10, pivot=(S // 2, S // 2))
    key("boss:halrec:oath", cast="fx/halrec_oath_strike", impact=fxid("halrec_oath_of_ruin"), anchor="caster",
        note="whole hall: three sigils; the existing oath_strike lands on each delver")


def curator():
    group("curator")
    with body(LORD_Z):
        fr, pv, R = swing("curator", LORD_Z, 5, 72, 45, 18, PAL["steel"], curve=0.07, fleck=FAIR)
        add("curator_index", fr, 16, pivot=pv, area=R)
    key("boss:curator:index", cast=fxid("curator_index"), anchor="caster", rotate=True)

    # shelve: the bookcase topples away, slams, pages fly
    fr = []
    W, H = 72, 52
    for f in range(6):
        a = canvas(W, H)
        g = rng(140 + f)
        if f < 3:
            ext = 14 + f * 18
            m = np.zeros((H, W), bool)
            m[H // 2 - 14:H // 2 + 14, 4:4 + ext] = True
            paint(a, m, PAL["earth"], 2)
        else:
            dust_ring(a, 38, H / 2, 10 + (f - 3) * 9, 12, 5 - (f - 3), PAL["earth"], 142, 4)
        for k in range(6 + f):
            x = 10 + g.random() * 56
            y = 8 + g.random() * 36 - f * 1.5
            if f >= 2:
                for dx in (0, 1):
                    for dy in (0, 1):
                        put(a, x + dx, y + dy, FAIR if (dx + dy) % 2 == 0 else TAN)
        a = finish(a)
        if f == 5:
            a = thin(a, 0.5)
        fr.append(a)
    add("curator_shelve", fr, 12, pivot=(4, H // 2))
    key("boss:curator:shelve", impact=fxid("curator_shelve"), anchor="ground", rotate=True, note="64 x 32 px fall, away from the Curator")
    key("boss:curator:snare_trap", reuse="fx/snare_trap", anchor="ground")
    key("boss:curator:lunge", travel="fx/lunge_trail", reuse="fx/lunge_trail", anchor="caster", rotate=True)
    key("boss:curator:winter_howl", reuse="fx/howl_ring", anchor="caster")


def foreman():
    group("foreman")
    with body(WARDEN_Z):
        fr, pv, R = swing("foreman", WARDEN_Z, 5, 64, 45, 16, PAL["steel"], curve=0.07, fleck=FLAME)
        add("foreman_pick_swing", fr, 16, pivot=pv, area=R)
    key("boss:foreman:pick_swing", cast=fxid("foreman_pick_swing"), anchor="caster", rotate=True)

    def rocks(a, f, cx, cy, front):
        shards(a, cx, cy, 9, 6, front + 4, PAL["earth"], 250 + f, 2.2)
    fr, pv = wave_frames(6, 0, 40, PAL["earth"], band=12, extra=rocks, sparks=(5, FAIR))
    add("foreman_cave_in", fr, 12, pivot=pv)
    key("boss:foreman:cave_in", travel="fx/foreman_rubble", impact=fxid("foreman_cave_in"), anchor="ground")
    key("boss:foreman:blackdamp", reuse="fx/foreman_blackdamp", anchor="ground")
    key("boss:foreman:shift_change", reuse="fx/burrow_gnome_dust", anchor="ground")

    def flames(a, f, cx, cy, front):
        g = rng(333 + f)
        for k in range(6):
            ang = g.random() * 2 * math.pi
            rr = front * g.random()
            blob(a, cx + math.cos(ang) * rr, cy + math.sin(ang) * rr - f, 3.0 - f * 0.3, PAL["ember"])
    fr, pv = wave_frames(6, 0, 30, PAL["fire"], band=11, extra=flames, sparks=(6, FLAME))
    add("foreman_firedamp", fr, 12, pivot=pv)
    key("boss:foreman:firedamp", impact=fxid("foreman_firedamp"), anchor="ground", note="at every cloud, 16 px beyond its edge")


def likeness():
    group("likeness")
    with body(WARDEN_Z):
        R = reach("likeness", 32) / WARDEN_Z
        fr, pv = wave_frames(5, 0, R, PAL["glass"], band=9, sparks=(5, WHITE),
                             extra=lambda a, f, cx, cy, front: shards(a, cx, cy, 6, 6, front + 3, PAL["glass"], 440 + f,
                                                                      1.8))
        add("likeness_face_turn", fr, 14, pivot=pv, area=R)
    key("boss:likeness:face_turn", cast=fxid("likeness_face_turn"), anchor="caster", note="circle 32 px")

    fr = []
    _z = body(WARDEN_Z)
    _z.__enter__()
    for f in range(5):
        a = canvas(76, 76)
        c = 38
        g = rng(450)
        for k in range(12):
            ang = 2 * math.pi * k / 12
            d = 36 - f * 6 * (0.7 + 0.5 * ((k * 5) % 3) / 3)
            if d < 8:
                d = 8
            x, y = c + math.cos(ang) * d, c + math.sin(ang) * d
            chunk(a, x, y, 2.5 if f < 4 else 3.2, PAL["glass"])
        if f == 4:
            r, _, _, _ = grid(76, 76, c, c)
            paint(a, (r <= 26) & (r >= 23), PAL["glass"], 1)
        fr.append(finish(a))
    add("likeness_crystallise", fr, 12, pivot=(38, 38))
    _z.__exit__(None, None, None)
    key("boss:likeness:crystallise", cast=fxid("likeness_crystallise"), impact="fx/likeness_shell", anchor="caster")

    def glints(a, f, cx, cy, front):
        shards(a, cx, cy, 16, 10, front + 2, PAL["glass"], 460 + f, 2.0)
    fr, pv = wave_frames(7, 40, 120, PAL["glass"], band=18, disc0=False, extra=glints)
    add("likeness_shatterglass", fr, 12, pivot=pv)
    key("boss:likeness:shatterglass", impact=fxid("likeness_shatterglass"), anchor="caster", note="ring 40 to 120 px")


def mute_sovereign():
    group("mute_sovereign")
    with body(LORD_Z):
        fr, pv, R = swing("mute_sovereign", LORD_Z, 5, 64, 60, 20, PAL["ash"], curve=0.08, fleck=RIME)
        add("mute_sovereign_sceptre_arc", fr, 16, pivot=pv, area=R)
    key("boss:mute_sovereign:sceptre_arc", cast=fxid("mute_sovereign_sceptre_arc"), anchor="caster", rotate=True)

    fr, pv = beam_frames(4, 32, 24, PAL["ash"])
    add("mute_sovereign_edict", fr, 16, loop=True, pivot=pv)
    fr = []
    for f in range(6):
        a = canvas(40, 40)
        c = 20
        r, th, _, _ = grid(40, 40, c, c)
        rad = 17 - f * 1.5
        m = (r <= rad) & (r >= rad - 3)
        m &= (np.floor((th + math.pi) / (2 * math.pi) * 8 + f).astype(int) % 2) == 0
        paint(a, m, PAL["ash"], 1)
        line(a, c - 5, c, c + 5, c, RIME)
        line(a, c, c - 5, c, c + 5, RIME)
        fr.append(finish(a) if f < 5 else thin(finish(a), 0.5))
    add("mute_sovereign_seal", fr, 12, pivot=(20, 20))
    key("boss:mute_sovereign:edict", travel=fxid("mute_sovereign_edict"), impact=fxid("mute_sovereign_seal"), anchor="line",
        note="beam 24 px wide; the sealing rune lands on the farthest delver")

    fr, pv = wave_frames(6, 0, 32, PAL["ember"], band=10, sparks=(6, FLAME),
                         extra=lambda a, f, cx, cy, front: shards(a, cx, cy, 6, 6, front + 3, PAL["ash"], 520 + f, 2.0))
    add("mute_sovereign_court_burst", fr, 12, pivot=pv)
    key("boss:mute_sovereign:court_of_ash", impact=fxid("mute_sovereign_court_burst"), anchor="ground", note="then fx/mute_sovereign_ash_ground")
    key("boss:mute_sovereign:court_of_ash_ground", reuse="fx/mute_sovereign_ash_ground", anchor="ground")

    # breath: the Hush draws in to 40 px (from a 160 px ring)
    fr, pv = wave_frames(7, 36, 160, PAL["ash"], band=12, disc0=False, inward=True, sparks=(8, RIME))
    add("mute_sovereign_breath", fr, 10, pivot=pv)
    key("boss:mute_sovereign:breath", cast=fxid("mute_sovereign_breath"), anchor="caster", note="game scales to the phase's Hush radius")

    def decree(a, f, cx, cy, front):
        r, th, _, _ = grid(*dims(a), cx, cy)
        for rr in (front * 0.55, front * 0.3):
            paint(a, (r <= rr) & (r >= rr - 3), PAL["ash"], 1)
        g = rng(610 + f)
        for k in range(14):
            ang = g.random() * 2 * math.pi
            rr = front * g.random()
            blob(a, cx + math.cos(ang) * rr, cy + math.sin(ang) * rr, 2.5, PAL["ember"])
    fr, pv = wave_frames(8, 20, 160, PAL["ash"], band=26, disc0=False, extra=decree)
    add("mute_sovereign_decree", fr, 10, pivot=pv)
    key("boss:mute_sovereign:decree", impact=fxid("mute_sovereign_decree"), anchor="caster", note="everything inside the Hush; game scales")


def vhal():
    group("vhal")
    with body(LORD_Z):
        fr, pv, R = swing("vhal", LORD_Z, 5, 64, 90, 18, PAL["poison"], curve=0.04, fleck=VENOM)
        add("vhal_censer_swing", fr, 16, pivot=pv, area=R)
    key("boss:vhal:censer_swing", cast=fxid("vhal_censer_swing"), anchor="caster", rotate=True, note="180 deg arc, 64 px")

    def oozes(a, f, cx, cy, front):
        shards(a, cx, cy, 6, 4, front + 3, PAL["poison"], 620 + f, 2.0)
    fr, pv = wave_frames(6, 0, 28, PAL["poison"], band=10, extra=oozes, sparks=(5, VENOM))
    add("vhal_staff_impact", fr, 12, pivot=pv)
    key("boss:vhal:staff_fall", impact=fxid("vhal_staff_impact"), anchor="ground", note="at the tip; then fx/vhal_blight_pool")

    fr, pv = wave_frames(7, 48, 112, PAL["poison"], band=16, disc0=False, sparks=(8, VENOM))
    add("vhal_litany", fr, 12, pivot=pv)
    key("boss:vhal:litany", cast=fxid("vhal_litany"), anchor="caster", note="ring 48 to 112 px")

    fr = []
    for f in range(4):
        a = canvas(40, 40)
        g = rng(670)
        for k in range(8):
            x = 4 + (k * 5) % 32
            y = 20 + math.sin(k * 1.9 + f) * 12
            blob(a, x, y, 5 + (k % 3), PAL["poison"])
        fr.append(finish(a))
    add("vhal_procession_trail", fr, 8, loop=True, pivot=(20, 20))
    key("boss:vhal:procession", travel=fxid("vhal_procession_trail"), anchor="line", note="32 px wide, tile along the 192 px path")

    def rite(a, f, cx, cy, front):
        r, th, _, _ = grid(*dims(a), cx, cy)
        g = rng(680 + f)
        for k in range(20):
            ang = g.random() * 2 * math.pi
            rr = front * g.random()
            blob(a, cx + math.cos(ang) * rr, cy + math.sin(ang) * rr, 3.0, PAL["poison"])
    fr, pv = wave_frames(8, 20, 176, PAL["poison"], band=28, disc0=False, extra=rite)
    add("vhal_last_rite", fr, 10, pivot=pv)
    key("boss:vhal:last_rite", impact=fxid("vhal_last_rite"), anchor="caster", note="the whole 352 px crossing")
    key("boss:vhal:litany_pool", reuse="fx/vhal_blight_pool", anchor="ground")


def lords():
    group("lords")
    SEA = (RIME, ICE, STEEL, SLATE)
    # Leagueswallow: tail sweep across half the deck (192 x 32): a wall of water and spray
    fr = []
    W, H = 200, 44
    for f in range(6):
        a = canvas(W, H)
        front = 8 + (W - 16) * min(1, (f + 1) / 4)
        yy, xx = np.mgrid[0:H, 0:W]
        m = (yy >= 8) & (yy < 36) & (xx >= 4) & (xx < front)
        if f >= 3:
            m &= xx > front - 120 + (f - 3) * 40
        paint(a, m, SEA, 2)
        g = rng(3000 + f)
        for k in range(10):
            blob(a, front - g.random() * 30, 6 + g.random() * 32, 1.8, PAL["cold"])
        fr.append(finish(a))
    add("leagueswallow_tail_sweep", fr, 14, pivot=(0, H // 2))
    key("boss:leagueswallow:tail_sweep", cast=fxid("leagueswallow_tail_sweep"), anchor="caster", rotate=True,
        note="192 x 32 px over the facing half of the deck")

    fr = []
    for f in range(6):
        a = canvas(56, 64)
        c, base = 28, 52
        up = [8, 22, 34, 34, 22, 8][f]
        r, _, dx, dy = grid(56, 64, c, base)
        paint(a, (dy < 0) & (dy > -up) & (np.abs(dx) < 4), SEA, 1)
        for k in range(5):
            t = (k - 2) / 2
            blob(a, c + t * (3 + up * 0.15), base - up * (0.95 - 0.25 * abs(t)), 4.5 - abs(t), SEA, 1)
        paint(a, (np.abs(r - (8 + f * 2.5)) < 1.8) & (np.abs(dy) < 6), SEA, 1)
        fr.append(finish(a))
    add("leagueswallow_spout", fr, 12, pivot=(28, 52))
    key("boss:leagueswallow:spout", impact=fxid("leagueswallow_spout"), anchor="ground", note="circle 24 px on a station: drenched")

    key("boss:leagueswallow:boarding_coil", reuse="fx/leagueswallow_coil", anchor="ground", note="64 x 16 px across the deck; drawn in fam_lords")

    fr, pv = wave_frames(8, 20, 120, SEA, band=24, disc0=False, shadow=False)
    add("leagueswallow_undertow", fr, 10, pivot=pv)
    key("boss:leagueswallow:undertow", cast=fxid("leagueswallow_undertow"), anchor="ground", note="whole ship; scale to the ship")
    key("boss:leagueswallow:ram", reuse="fx/hit_heavy", anchor="ground", note="hull impact at the bow; scale up")
    key("boss:leagueswallow:swallow", cast=fxid("leagueswallow_undertow"), anchor="ground", note="inner and middle lanes; scale up")

    # Nightfather
    with body(LORD_Z):
        fr, pv, R = swing("nightfather", LORD_Z, 5, 72, 70, 22, PAL["shadow"], curve=0.08, fleck=ICE)
        add("nightfather_reaping_arm", fr, 16, pivot=pv, area=R)
    key("boss:nightfather:reaping_arm", cast=fxid("nightfather_reaping_arm"), anchor="caster", rotate=True)

    key("boss:nightfather:grasp", reuse="fx/nightfather_grasp", anchor="target", note="circle 28 px, Root 45 ticks; drawn in fam_lords")

    fr = []
    for f in range(6):
        a = canvas(40, 44)
        for k in range(6):
            blob(a, 20 + (k - 2.5) * 3 * (1 + f * 0.2), 34 - ((k * 4 + f * 3) % 18) - 4, 3.0 - f * 0.25, PAL["ash"], 1)
        if f < 3:
            for q in range([10, 8, 5][f]):
                put(a, 20, 28 - q, FLAME if q < 3 else EMBER)
        fr.append(finish(a))
    add("nightfather_snuff", fr, 12, pivot=(20, 34))
    key("boss:nightfather:snuff", impact=fxid("nightfather_snuff"), anchor="ground", note="on the brazier")

    fr, pv = wave_frames(8, 10, 120, PAL["ash"], band=30, disc0=False, sparks=(8, ICE))
    add("nightfather_long_dark", fr, 10, pivot=pv)
    key("boss:nightfather:long_dark", cast=fxid("nightfather_long_dark"), anchor="caster", note="the whole bowl (224 px): scale to it")

    fr = []
    W, H = 64, 16
    for f in range(5):
        a = canvas(W, H)
        for x in range(2, W - 2):
            y = 8 + math.sin((x + f * 4) * 0.35) * 3
            put(a, x, y, SOUL_LIGHT if (x + f) % 6 < 4 else SOUL_DARK)
            put(a, x, y + 1, SOUL_DARK)
            put(a, x, y - 1, SOUL_DARK)
        fr.append(finish(a))
    add("nightfather_discord_thread", fr, 12, loop=True, pivot=(0, H // 2))
    fr = []
    for f in range(5):
        a = canvas(40, 40)
        for k in range(8):
            ang = 2 * math.pi * k / 8 + f * 0.4
            blob(a, 20 + math.cos(ang) * (4 + f * 3), 20 + math.sin(ang) * (4 + f * 3), 2.4, PAL["dark"], 1)
        fr.append(finish(a))
    add("nightfather_discord_swap", fr, 14, pivot=(20, 20))
    key("boss:nightfather:discord", travel=fxid("nightfather_discord_thread"), impact=fxid("nightfather_discord_swap"), anchor="line",
        note="thread between the two delvers; swap burst on each end")
    fr, pv = wave_frames(9, 20, 128, PAL["ash"], band=40, disc0=False)
    add("nightfather_total_night", fr, 10, pivot=pv)
    key("boss:nightfather:total_night", cast=fxid("nightfather_total_night"), anchor="caster", note="whole bowl outside lit circles; scale to 224 px")

    # Dawnkeeper
    SUN = (WHITE, LANTERN, FAIR, TAN)
    GOLD = (WHITE, FLAME, TAN, LEATHER)
    fr, pv = beam_frames(4, 32, 24, SUN, wobble=0.8)
    add("dawnkeeper_lance_of_morning", fr, 16, loop=True, pivot=pv)
    fr, pv = wave_frames(5, 0, 24, SUN, band=9, sparks=(6, WHITE))
    add("dawnkeeper_lance_impact", fr, 14, pivot=pv)
    key("boss:dawnkeeper:lance_of_morning", travel=fxid("dawnkeeper_lance_of_morning"), impact=fxid("dawnkeeper_lance_impact"),
        anchor="line", note="24 px wide, gnomon to the rim")

    def rays_ext(a, f, cx, cy, front):
        for k in range(16):
            ang = 2 * math.pi * k / 16
            for q in range(5):
                put(a, cx + math.cos(ang) * (front - 8 - q), cy + math.sin(ang) * (front - 8 - q), WHITE if q < 2 else FAIR)
    fr, pv = wave_frames(7, 64, 128, SUN, band=18, disc0=False, extra=rays_ext, shadow=False)
    add("dawnkeeper_gloria", fr, 12, pivot=pv)
    key("boss:dawnkeeper:gloria", cast=fxid("dawnkeeper_gloria"), anchor="caster", note="ring 64 to 128 px")

    key("boss:dawnkeeper:mercy", reuse="fx/dawnkeeper_mercy", anchor="ground", note="circle 32 px: the gift then the burst; drawn in fam_lords")

    fr = []
    R, hw = 176, math.radians(20)
    H = int(2 * R * math.sin(hw)) + 14
    W = R + 14
    for f in range(4):
        a = canvas(W, H)
        r, th, _, _ = grid(W, H, 3, H / 2)
        m = (np.abs(th) <= hw) & (r <= R) & (r >= 10)
        m &= np.cos(th * 11 + f * 0.8) > -0.3
        paint(a, m, (WHITE, WHITE, FAIR, TAN), 2)
        fr.append(finish(a))
    add("dawnkeeper_second_sun", fr, 8, loop=True, pivot=(3, H // 2))
    key("boss:dawnkeeper:second_sun", cast=fxid("dawnkeeper_second_sun"), anchor="caster", rotate=True,
        note="40 deg wedge, loops while it turns")

    def flash(a, f, cx, cy, front):
        if f >= 6:
            r, _, _, _ = grid(*dims(a), cx, cy)
            a[r <= front - 4] = WHITE
    fr, pv = wave_frames(9, 20, 176, SUN, band=30, disc0=False, extra=flash, shadow=False)
    add("dawnkeeper_noonfall", fr, 10, pivot=pv)
    key("boss:dawnkeeper:noonfall", cast=fxid("dawnkeeper_noonfall"), impact="fx/world_noonfall_close", anchor="caster",
        note="whole dial: build-up then a 60-tick flash; scale to 176 px")


# ================================================================== WORLD EVENTS
def world():
    group("world")
    # Noonfall closing: the floor dissolves into noon light. A column of warm light rises over a fading floor edge.
    fr = []
    W, H = 128, 128
    for f in range(8):
        a = canvas(W, H)
        p = f / 7
        cx, base = W / 2, 100
        yy, xx = np.mgrid[0:H, 0:W]
        # floor patch (a flat diamond) eaten away from its edge in chunks
        rx, ry = 56 * (1 - p * 0.55), 22 * (1 - p * 0.55)
        fm = (((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - base) / ry) ** 2) <= 1.0
        hsh = ((xx // 4) * 73856093 ^ (yy // 4) * 19349663) % 100 / 100.0
        edge = (((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - base) / ry) ** 2) >= (1 - 0.5 * p) ** 2
        fm &= ~(edge & (hsh < 0.25 + 0.6 * p))
        paint(a, fm, (FAIR, TAN, LEATHER, BARK), 2)
        # the column of light
        top = max(4, base - 14 - int(p * 84))
        wcol = 10 + 10 * math.sin(math.pi * min(1, p * 1.2 + 0.2))
        cm = (np.abs(xx + 0.5 - cx) <= wcol) & (yy >= top) & (yy <= base)
        cm &= (yy - top >= 8) | (np.abs(xx + 0.5 - cx) <= wcol * (yy - top + 1) / 9.0)
        halo = (np.abs(xx + 0.5 - cx) <= wcol + 5) & (yy >= top + 6) & (yy <= base) & ~cm
        halo &= ((xx + yy) % 2 == 0) | (p > 0.5)
        paint(a, halo, (FAIR, FAIR, TAN, TAN), 1)
        paint(a, cm, (WHITE, WHITE, WHITE, LANTERN), 3)
        cl = cm & (np.abs(xx + 0.5 - cx) <= wcol * 0.35)
        a[cl] = WHITE
        # rays fanning from the base of the column
        for k in range(9):
            ang = -math.pi / 2 + (k - 4) * 0.28
            ln = 18 + 22 * p + (k % 3) * 6
            for q in range(int(ln)):
                put(a, cx + math.cos(ang) * (wcol + 4 + q), base - 14 + math.sin(ang) * (wcol + 4 + q) * 1.6, LANTERN if q < ln * 0.5 else FAIR)
        # motes rising
        g = rng(3300 + f)
        for k in range(14):
            mx = cx + (g.random() - 0.5) * (wcol * 2 + 22)
            my = base - ((g.random() * 90 + f * 9) % 92)
            put(a, mx, my, WHITE if k % 2 else LANTERN)
            if k % 3 == 0:
                put(a, mx, my - 1, FAIR)
        a = finish(a)
        if f == 7:
            a = thin(a, 0.55)
        fr.append(a)
    add("world_noonfall_close", fr, 10, pivot=(W // 2, H // 2))
    key("world:noonfall_close", cast=fxid("world_noonfall_close"), anchor="ground", note="full-screen: scale to the view; plays once as the floor closes")

    # portal opening: a ring of soul light, 48 px ring, opens from a point
    def portal_ring(a, f, rad, spin, bright=True):
        S = a.shape[0]
        c = S / 2
        r, th, _, _ = grid(S, S, c, c)
        m = (r <= rad) & (r >= rad - 5)
        paint(a, m, PAL["soul"], 1)
        a[m & (r >= rad - 2)] = SOUL_LIGHT
        a[m & (r >= rad - 1) & (th < 0)] = WHITE
        a[m & (r < rad - 3)] = SOUL_DARK
        inner = (r <= rad - 6)
        a[inner & (a[..., 3] == 0)] = (DEEP[0], DEEP[1], DEEP[2], 255)
        return c
    fr = []
    for f in range(7):
        a = canvas(112, 112)
        rad = [6, 14, 24, 36, 46, 49, 48][f]
        c = portal_ring(a, f, rad, f)
        if f >= 3:
            for k in range(8):
                ang = 2 * math.pi * k / 8 + f * 0.5
                put(a, c + math.cos(ang) * (rad + 4), c + math.sin(ang) * (rad + 4), WHITE)
        fr.append(finish(a))
    add("world_portal_open", fr, 12, pivot=(56, 56))
    fr = []
    for f in range(6):
        a = canvas(112, 112)
        c = portal_ring(a, f, 48, f * 1.0)
        r, th, _, _ = grid(112, 112, c, c)
        for k in range(3):  # swirl arms inside
            for s in range(18):
                ang = th.mean() + k * 2.1 + s * 0.22 + f * 0.55
                d = 6 + s * 1.9
                put(a, c + math.cos(ang) * d, c + math.sin(ang) * d, [SOUL_LIGHT, SOUL_DARK, SOUL_LIGHT][s // 6])
        g = rng(990 + f)
        for k in range(6):
            ang = g.random() * 2 * math.pi
            put(a, c + math.cos(ang) * 52, c + math.sin(ang) * 52 - f % 3, WHITE)
        fr.append(finish(a))
    add("world_portal_loop", fr, 10, loop=True, pivot=(56, 56))
    key("world:portal_open", cast=fxid("world_portal_open"), travel=fxid("world_portal_loop"), anchor="ground",
        note="48 px ring: open once, then loop the portal while it stands")

    # bell toll in the city: warm rings and a shiver in the air
    fr = []
    for f in range(6):
        a = canvas(112, 112)
        c = 56
        r, th, _, _ = grid(112, 112, c, c)
        for k, rr in enumerate((10 + f * 8, 2 + f * 5)):
            if rr < 2:
                continue
            m = (r <= rr) & (r >= rr - (3 if k == 0 else 2))
            m &= (np.floor((th + math.pi) / (2 * math.pi) * 24 + f).astype(int) % 3) != 0
            paint(a, m, (WHITE, FAIR, TAN, LEATHER), 1)
        g = rng(1100 + f)
        for k in range(8):
            ang = g.random() * 2 * math.pi
            d = 12 + f * 7 + g.random() * 6
            put(a, c + math.cos(ang) * d, c + math.sin(ang) * d, LANTERN if k % 2 == 0 else FAIR)
        a = finish(a)
        if f >= 4:
            a = thin(a, 0.3 * (f - 3))
        fr.append(a)
    add("world_bell_toll", fr, 10, pivot=(56, 56))
    key("world:bell_toll", cast=fxid("world_bell_toll"), anchor="ground", note="at the bell; repeat on each toll")

    # rift quake: cracks open in the ground and glow, grit jumps
    fr = []
    for f in range(6):
        a = canvas(160, 160)
        c = 80
        g = rng(1200)
        for k in range(9):
            ang = 2 * math.pi * k / 9 + g.random() * 0.4
            x, y = c, c
            ln = (20 + g.random() * 52) * min(1, 0.3 + f * 0.25)
            n = int(ln)
            for s in range(n):
                ang += (g.random() - 0.5) * 0.5
                x += math.cos(ang)
                y += math.sin(ang)
                put(a, x, y, INK)
                put(a, x + 1, y, INK)
                if f >= 2:
                    put(a, x, y - 1, SOUL_DARK if f < 4 else SOUL_LIGHT)
        for k in range(14):
            ang = g.random() * 2 * math.pi
            d = 10 + g.random() * 60
            put(a, c + math.cos(ang) * d, c + math.sin(ang) * d - ((f + k) % 3) * 2, [TAN, LEATHER, BARK][k % 3])
        fr.append(a)
    add("world_rift_quake", fr, 8, loop=True, pivot=(80, 80))
    key("world:rift_quake", cast=fxid("world_rift_quake"), anchor="ground", note="at the rift anchor; 90 ticks of shaking, loops")

    # torch flame: carried torch, light flicker
    fr = []
    for f in range(4):
        a = canvas(16, 22)
        for y in range(12, 21):
            put(a, 8, y, BARK)
            put(a, 7, y, LEATHER)
        h = [9, 11, 8, 10][f]
        for y in range(2, 13):
            t = (y - 2) / 10
            half = int(round(3 * math.sin(math.pi * min(1, (12 - y + 2) / h * 0.9 + 0.1))))
            for x in range(8 - half, 8 + half + 1):
                col = FLAME if abs(x - 8) > half * 0.5 else LANTERN
                if y > 8:
                    col = EMBER if abs(x - 8) > 1 else FLAME
                if 13 - y <= h:
                    put(a, x + (1 if f == 2 else 0) * (1 if y < 5 else 0), y, col)
        for k in range(2):
            put(a, 4 + k * 8 + (f % 2), 3 + (f * 3 + k * 5) % 7, LANTERN)
        fr.append(finish(a))
    add("world_torch_flame", fr, 10, loop=True, pivot=(8, 20))
    key("world:torch_flicker", cast=fxid("world_torch_flame"), anchor="caster",
        note="torch flame; scale the 96 px light radius by 1 +- 1 px between frames (frames 0,1,2,3 = -1,+1,-2,0 px)")


def hazards():
    group("hazards")
    # lava splash: a jet and droplets over a ring of ripples
    fr = []
    for f in range(6):
        a = canvas(40, 44)
        c, base = 20, 34
        up = [6, 16, 22, 20, 12, 4][f]
        r2, _, dx, dy = grid(40, 44, c, base)
        rr = 5 + f * 3
        ripple = (np.abs(r2 - rr) < 2.2) & (np.abs(dy) < rr * 0.45 + 1)
        paint(a, ripple, PAL["fire"], 1)
        if f < 5:
            w0 = [5, 5, 4, 4, 3][f]
            jet = (dy < 0) & (dy > -up) & (np.abs(dx) < w0 * (1 - (-dy) / (up + 6) * 0.6))
            paint(a, jet, PAL["fire"], 1)
        for k in range(7):
            t = (k - 3) / 3.0
            hgt = up * (0.9 - 0.5 * abs(t)) + (4 if f in (2, 3) else 0)
            x = c + t * (6 + f * 2.2)
            y = base - hgt + (f >= 4) * 6
            if f in (0, 5) and k % 2:
                continue
            blob(a, x, y, 2.0 if k % 2 else 1.5, PAL["fire"], 1)
        fr.append(finish(a))
    add("hazard_lava_splash", fr, 12, pivot=(20, 34))
    key("world:hazard:lava_splash", impact=fxid("hazard_lava_splash"), anchor="ground")

    def plume(name, pal, h, w, seed, n=9, drift=0.2, embers=False):
        fr = []
        for f in range(4):
            a = canvas(w, h)
            for k in range(n):
                t = ((k / n) + f / (4 * n)) % 1.0
                y = h - 6 - t * (h - 12)
                rr = 3.5 + t * (w / 2 - 6)
                x = w / 2 + math.sin(k * 2.3 + f * 0.7) * (1 + t * w * drift)
                blob(a, x, max(y, rr + 1.5), rr, pal, 2)
            if embers:
                for k in range(5):
                    put(a, 5 + (k * 9 + f * 4) % (w - 10), 8 + (k * 13) % (h - 20), EMBER if k % 2 else FLAME)
            for dx in (-3, 3):
                put(a, w // 2 + dx, h - 2, SLATE)
            fr.append(finish(a))
        add(name, fr, 8, loop=True, pivot=(w // 2, h - 4))

    plume("hazard_steam_vent", (WHITE, RIME, RIME, ICE), 56, 32, 1, 9, 0.18)
    key("world:hazard:steam_vent", cast=fxid("hazard_steam_vent"), anchor="ground")
    plume("hazard_ash_plume", PAL["ash"], 68, 44, 2, 10, 0.25, True)
    key("world:hazard:ash_plume", cast=fxid("hazard_ash_plume"), anchor="ground")

    # falling rock: drops in, lands in a dust ring
    fr = []
    for f in range(6):
        a = canvas(32, 48)
        if f < 3:
            y = [8, 22, 36][f]
            blob(a, 16, y, 5.5, PAL["earth"], 1)
            put(a, 16, y + 5, TAN)
            for k in range(2):
                put(a, 14 + k * 4, y - 6 - k * 3, LEATHER)
            sh = pixel.disc_mask(32, 48, 16, 42, 4 + f)
            a[sh & (a[..., 3] == 0)] = (INK[0], INK[1], INK[2], 255)
        else:
            dust_ring(a, 16, 38, 5 + (f - 3) * 5, 8, 4 - (f - 3) * 0.7, PAL["earth"], 1400, 2)
            shards(a, 16, 36, 5, 4, 10 + (f - 3) * 4, PAL["earth"], 1401 + f, 1.8)
        a = finish(a)
        if f == 5:
            a = thin(a, 0.5)
        fr.append(a)
    add("hazard_falling_rock", fr, 12, pivot=(16, 42))
    key("world:hazard:falling_rock", travel=fxid("hazard_falling_rock"), anchor="ground", note="24 px circle on the ground")

    # spike trap: spikes shoot up across the plate tile and the four beside it (a plus, 3 x 3 tiles of 16)
    fr = []
    for f in range(5):
        a = canvas(52, 52)
        h = [2, 8, 11, 11, 5][f]
        cells = [(1, 1), (0, 1), (2, 1), (1, 0), (1, 2)]
        for (cx_, cy_) in cells:
            ox, oy = 2 + cx_ * 16, 2 + cy_ * 16
            for sx in range(2):
                for sy in range(2):
                    x, y = ox + 4 + sx * 8, oy + 5 + sy * 7
                    m = np.zeros((52, 52), bool)
                    for i in range(h):
                        wd = max(1, 2 - i // 5)
                        m[y - i, x - wd + 1: x + wd] = True
                    paint(a, m, PAL["steel"], 1)
        fr.append(finish(a))
    add("hazard_spike_trap", fr, 14, pivot=(26, 26))
    key("world:hazard:spike_trap", impact=fxid("hazard_spike_trap"), anchor="ground", note="the plate tile and the four beside it")

    # dart: the dart with a poison tip, and the wall's puff
    fr = []
    for f in range(2):
        a = canvas(18, 7)
        line(a, 2, 3, 13, 3, LEATHER)
        put(a, 14, 3, IRON)
        put(a, 15, 3, RIME)
        put(a, 14, 2, GOBLIN)
        put(a, 14, 4, GOBLIN)
        put(a, 2 + f, 2, BARK)
        put(a, 2 + f, 4, BARK)
        put(a, 3, 3 - f, VENOM) if f else None
        fr.append(finish(a))
    add("hazard_dart", fr, 12, loop=True, pivot=(15, 4))
    fr = []
    for f in range(4):
        a = canvas(16, 16)
        dust_ring(a, 8, 8, 2 + f * 2, 6, 2.4 - f * 0.4, PAL["earth"], 1500, 1)
        fr.append(finish(a))
    add("hazard_dart_puff", fr, 14, pivot=(8, 8))
    key("world:hazard:dart", cast=fxid("hazard_dart_puff"), travel=fxid("hazard_dart"), anchor="line", rotate=True,
        note="three darts along the row")

    # bog bubble
    fr = []
    for f in range(6):
        a = canvas(20, 20)
        c = 10
        rad = [1.5, 3, 4.5, 5, 6, 0][f]
        if f < 5:
            r, _, _, _ = grid(20, 20, c, c + 3)
            m = r <= rad
            paint(a, m, (VENOM, VENOM, GOBLIN, PINE), 1)
            if rad > 3:
                put(a, c - 2, c + 3 - 2, WHITE)
        else:
            for k in range(5):
                ang = 2 * math.pi * k / 5
                put(a, c + math.cos(ang) * 6, c + 3 + math.sin(ang) * 6, VENOM)
        fr.append(finish(a))
    add("hazard_bog_bubble", fr, 8, pivot=(10, 13))
    key("world:hazard:bog_bubble", cast=fxid("hazard_bog_bubble"), anchor="ground")

    # rising water: a swell of ripples with a foam lip, looping
    fr = []
    for f in range(6):
        a = canvas(40, 24)
        for row, y in enumerate((6, 12, 18)):
            for x in range(2, 38):
                yy = y + math.sin((x + f * 4 + row * 5) * 0.5) * 1.5
                put(a, x, yy, ICE if row else RIME)
                put(a, x, yy + 1, STEEL)
        for k in range(5):
            put(a, 4 + (k * 8 + f * 3) % 32, 3 + (k * 5) % 16, WHITE)
        fr.append(a)
    add("hazard_rising_water", fr, 8, loop=True, pivot=(20, 12))
    key("world:hazard:rising_water", cast=fxid("hazard_rising_water"), anchor="ground", note="drawn over the shore tiles as the water rises; no outline")


def loot():
    group("loot")
    # chest opening: lid up, glint burst
    fr = []
    for f in range(6):
        a = canvas(40, 40)
        c = 20
        lid = [0, 3, 8, 11, 12, 12][f]
        body = np.zeros((40, 40), bool)
        body[24:34, 10:30] = True
        paint(a, body, PAL["earth"], 1)
        a[27, 10:30] = IRON
        lidm = np.zeros((40, 40), bool)
        lidm[16 - lid // 2:24 - lid // 3, 10:30] = True
        if lid:
            lidm[:] = False
            lidm[24 - 6 - lid: 24 - lid // 2, 10:30] = True
        else:
            lidm[18:24, 10:30] = True
        paint(a, lidm, PAL["earth"], 1)
        if f >= 1:
            for k in range(7):
                ang = -math.pi / 2 + (k - 3) * 0.4
                for s in range(2 + f * 2):
                    put(a, c + math.cos(ang) * (4 + s), 24 + math.sin(ang) * (4 + s) - 2, [WHITE, FAIR, TAN][min(2, s // 3)])
        if f >= 2:
            for (x, y) in [(8, 10), (32, 12), (20, 4)]:
                put(a, x, y - (f - 2), WHITE)
                put(a, x + 1, y - (f - 2), FAIR)
                put(a, x - 1, y - (f - 2), FAIR)
                put(a, x, y - 1 - (f - 2), FAIR)
                put(a, x, y + 1 - (f - 2), FAIR)
        fr.append(finish(a))
    add("world_chest_open", fr, 10, pivot=(20, 34))
    key("world:chest_open", cast=fxid("world_chest_open"), anchor="ground")

    fr = []
    for f in range(4):
        a = canvas(18, 18)
        c = 9
        arm = [2, 4, 5, 3][f]
        for d in range(-arm, arm + 1):
            put(a, c + d, c, WHITE if abs(d) < 2 else FAIR)
            put(a, c, c + d, WHITE if abs(d) < 2 else FAIR)
        put(a, c, c, WHITE)
        if f in (1, 2):
            put(a, c - 3, c - 3, RIME)
            put(a, c + 3, c + 3, RIME)
        fr.append(a)
    add("world_item_sparkle", fr, 8, loop=True, pivot=(9, 9))
    key("world:item_drop_sparkle", cast=fxid("world_item_sparkle"), anchor="ground", note="loops on a dropped item; tint by rarity if the game wants")

    # a delver's remains: a small cairn with a thread of soul light
    fr = []
    for f in range(4):
        a = canvas(24, 28)
        body = np.zeros((28, 24), bool)
        body[18:24, 6:18] = True
        body[14:19, 8:16] = True
        paint(a, body, (FAIR, TAN, LEATHER, BARK), 1)
        for k in range(3):
            put(a, 9 + k * 3, 19, BARK)
        put(a, 11, 12, RIME)
        put(a, 12, 11, RIME)
        h = [5, 7, 6, 8][f]
        for s in range(h):
            put(a, 12 + math.sin(s * 0.9 + f) * 1.2, 11 - s, [SOUL_LIGHT, SOUL_DARK][s % 2] if s < h - 1 else WHITE)
        fr.append(finish(a))
    add("world_remains_marker", fr, 6, loop=True, pivot=(12, 24))
    key("world:remains_marker", cast=fxid("world_remains_marker"), anchor="ground", note="a dead delver's pack and body; the soul wisp rises while it can be picked up")


# ================================================================== build and sheet
BUILDERS = [hoarfang, warchief, grusk, last_vigil, ferrun, hael, ocul, morrowgrim, hollowmaw, veyran, halrec, curator,
            foreman, likeness, mute_sovereign, vhal, lords, world, hazards, loot]


def build(only: list[str] | None = None) -> None:
    STRIPS.clear()
    MAP.clear()
    GROUPS.clear()
    for fn in BUILDERS:
        fn()
    fam = style.Family("fam_fx_bosses")
    total = 0
    for name, (strip, n, fps, d) in sorted(STRIPS.items()):
        fam.sheet(strip, "fx", name, d["frame"], n, fps=fps, loop=d["loop"], pivot=d["pivot"], extra=d["meta"] or None)
        total += n
    fam.write()
    # Keys by the simulation's boss ids and move names (simids.py), and moves drawn with another's effect.
    MAP.setdefault("boss:morrowgrim:doubts", {"anchor": "ground", "reuse": "fx/morrowgrim_doubt",
                                              "note": "three false shapes on the wedge borders"})
    MAP.setdefault("boss:orc_warchief:shaman_ward", {"anchor": "target", "reuse": "fx/orc_ward",
                                                    "note": "on the channelling shaman for its 300 ticks"})
    # The Orc Overlord (fam_overlord.py) strikes with the Warchief's moves: his keys reuse the Warchief's.
    for k in [k for k in MAP if k.startswith("boss:orc_warchief:")]:
        MAP.setdefault(k.replace("boss:orc_warchief:", "boss:orc_overlord:"), {"reuse": k})
    (OUT / "map_bosses.json").write_text(json.dumps(simids.rename_map_keys(MAP), indent=1, sort_keys=True) + "\n",
                                         encoding="utf-8")
    print(f"fam_fx_bosses: {len(STRIPS)} strips, {total} frames, {len(MAP)} map keys")
    sheets()


def sheets() -> None:
    for grp, names in GROUPS.items():
        sh = Sheet(f"fx_bosses_{grp}", width=1500)
        sh.title(f"{grp} on the cave floor and on snow, 1x")
        for name in names:
            strip = STRIPS[name][0]
            sh.add(strip, name, k=1, bg=style.DEEP, gap=8)
            sh.add(strip, None, k=1, bg=BG_SNOW, gap=14)
        sh.title(f"{grp} at 2x")
        for name in names:
            strip = STRIPS[name][0]
            if strip.shape[1] <= 700:
                sh.add(strip, name, k=2, bg=style.DEEP)
        sh.save()
    print("sheets: tools/art/sheets/fx_bosses_<group>.png")


if __name__ == "__main__":
    build()
