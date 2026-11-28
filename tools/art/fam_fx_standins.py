"""Dedicated effects for six monster attacks that used to borrow another effect.

    python tools/art/build_all.py fam_fx_standins

Writes game/assets/sprites/fx/<monster>_<effect>.png, the manifest fragment fam_fx_standins.json and the
contact sheet tools/art/sheets/fx_standins.png. The six entries in map_combat.json are edited by hand (see
MAP_KEYS below); this module only checks that they point at strips it makes.

Monster style: shaded outside in (light rim, mid band, dark core) and wrapped in a 1 px Ink edge. No SIGNAL,
no FROST, no LANTERN. Directional effects are drawn facing right, pivot at the caster, and the game turns them
(map "rotate": true). Sizes follow the notes in 08 Monsters/Families.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from fam_fx_bosses import erosion_depth, finish, grid, paint, put, line, thin, wrap
from pixel import canvas, disc_mask, rng
from sheet import BG_SNOW, Sheet
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RIME,
                   SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

OUT = style.SPRITES / "fx"
STRIPS: dict[str, dict] = {}

SOUL = (SOUL_LIGHT, SOUL_LIGHT, SOUL_DARK, DEEP)
SEA = (RIME, ICE, STEEL, SLATE)
WOOD = (TAN, TAN, LEATHER, BARK)
EMBERP = (FLAME, FLAME, EMBER, BRICK)
STONE = (RIME, IRON, STEEL, SLATE)
VENOMP = (VENOM, VENOM, GOBLIN, PINE)
BRINE = (RIME, IRON, GOBLIN, PINE)

MAP_KEYS = ["monster:siren_queen:attack", "monster:goblin_hornblower:attack", "monster:gorgon:attack",
            "monster:jinx_sovereign:attack", "monster:marionettist:attack", "monster:brinefather:attack2"]


def add(name, frames, fps, pivot, loop=False, **meta):
    fh, fw = frames[0].shape[:2]
    STRIPS[name] = dict(img=style.strip(frames), n=len(frames), frame=(fw, fh), fps=fps, loop=loop, pivot=pivot,
                        meta=meta)


def disc_a(a, cx, cy, r):
    return disc_mask(a.shape[1], a.shape[0], cx, cy, r)


def band(a, cx, cy, r0, r1, wob=0.0, ph=0.0, k=5):
    """Ring mask r0..r1 whose radius wobbles (a sound wave)."""
    h, w = a.shape[:2]
    rr, ang, _, _ = grid(w, h, cx, cy)
    d = rr - wob * np.sin(ang * k + ph)
    return (d >= r0) & (d < r1)


# ------------------------------------------------------------------ 1 siren song
def note(a, x, y, col, flip=False):
    """An eighth note about 7 px tall: head, stem, flag."""
    m = np.zeros(a.shape[:2], bool)
    m |= disc_a(a, x, y, 3.4)
    pts = [(x + dx_, y - 1 - i) for i in range(11) for dx_ in (2, 3)]
    pts += [(x + 3 + i // 2 + 1, y - 11 + i) for i in range(6)] + [(x + 3 + i // 2 + 1, y - 10 + i) for i in range(6)]
    for px_, py_ in pts:
        if 0 <= int(py_) < m.shape[0] and 0 <= int(px_) < m.shape[1]:
            m[int(py_), int(px_)] = True
    a[m] = col
    return m


def siren_song():
    N, c = 256, 128
    radii = [20, 48, 76, 102, 120, 126]
    fade = [1, 1, 1, 0.8, 0.55, 0.3]
    r = rng(11)
    spots = [(i * 0.9 + 0.3, int(r.integers(0, 4))) for i in range(7)]
    frames = []
    for f, rad in enumerate(radii):
        a = canvas(N, N)
        for k, (rr0, pal, wob, ph) in enumerate(((rad, SOUL, 3.0, f * 0.9), (rad * 0.7, SEA, 2.0, -f * 0.7),
                                                 (rad * 0.42, SOUL, 1.5, f * 0.5))):
            if rr0 < 6:
                continue
            m = band(a, c, c, rr0 - 4, rr0 + 4, wob, ph)
            if k == 0 and f >= 3:
                m = m & (thin(np.full((N, N, 4), 255, np.uint8), fade[f])[..., 3] > 0)
            paint(a, m, pal, 1)
        # notes ride the outer wave
        for i, (ang0, ph) in enumerate(spots):
            ang = ang0 + f * 0.12
            nr = rad * (0.7 if i % 2 else 1.0)
            if nr < 12 or (f >= 4 and i % 2):
                continue
            nx = c + math.cos(ang) * nr
            ny = c + math.sin(ang) * nr + (f % 2) * 0
            note(a, nx, ny, SOUL_LIGHT if i % 2 == 0 else RIME)
        # the soul core where the song starts
        if f < 3:
            paint(a, disc_a(a, c, c, 5 - f), SOUL, 1)
        frames.append(finish(a))
    add("siren_queen_song", frames, 10, (c, c), radius_px=128,
        note="charm song: soul violet and pale sea waves with notes; every delver within 128 px")


# ------------------------------------------------------------------ 2 hornblower horn
def chevron(a, x, y, col, s=3):
    for i in range(s + 1):
        put(a, x - i, y + i, col)
        put(a, x + i, y + i, col)
        put(a, x - i, y + i + 1, col)
        put(a, x + i, y + i + 1, col)


def horn_blast():
    N, c = 128, 64
    radii = [8, 20, 34, 46, 56, 62]
    fade = [1, 1, 0.9, 0.7, 0.5, 0.3]
    frames = []
    allx = np.full((N, N, 4), 255, np.uint8)
    for f, rad in enumerate(radii):
        a = canvas(N, N)
        # three sound rings, brown outside, ember inside
        m = band(a, c, c, rad - 3, rad + 2, 2.0, f * 0.8, 4)
        if f >= 3:
            m &= thin(allx, fade[f])[..., 3] > 0
        paint(a, m, WOOD, 1)
        if rad > 14:
            m2 = band(a, c, c, rad * 0.62 - 2, rad * 0.62 + 2, 1.5, -f, 4)
            paint(a, m2, EMBERP, 1)
        if rad > 30:
            m3 = band(a, c, c, rad * 0.3 - 1, rad * 0.3 + 2, 1.0, f, 4)
            paint(a, m3, WOOD, 1)
        # the bell of the horn flares at the centre
        if f < 3:
            paint(a, disc_a(a, c, c, 7 - 2 * f), EMBERP, 1)
        # rally burst: rising chevrons in ember and tan over the nearby goblins, from frame 2
        if f >= 2:
            for i in range(6):
                ang = 2 * math.pi * i / 6 + 0.5
                x = c + math.cos(ang) * 34
                y = c + math.sin(ang) * 22 - (f - 2) * 3
                chevron(a, int(x), int(y), FLAME if i % 2 else TAN)
                chevron(a, int(x), int(y) - 4, EMBER if i % 2 else LEATHER, 2)
        frames.append(finish(a))
    add("goblin_hornblower_horn", frames, 12, (c, c), radius_px=64,
        note="war-horn blast: brown and ember rings, rally chevrons rise over nearby goblins")


# ------------------------------------------------------------------ 3 gorgon gaze and crust
def gaze_cone():
    W, H, oy = 100, 100, 50
    reach = [28, 52, 76, 96, 96, 96]
    frames = []
    allx = np.full((H, W, 4), 255, np.uint8)
    for f in range(6):
        a = canvas(W, H)
        rr, ang, dx, dy = grid(W, H, 1, oy)
        R = reach[f]
        cone = (rr < R) & (np.abs(ang) < math.radians(30)) & (dx > 0)
        # the body of the gaze: a dissolved stone haze, darker towards the eyes
        haze = cone & (thin(allx, 0.5 + 0.1 * (f % 2))[..., 3] > 0) & (rr > 8)
        a[haze & (rr < R * 0.5)] = SLATE
        a[haze & (rr >= R * 0.5)] = DEEP
        # stone-grey edges of the cone
        edge = cone & (np.abs(np.abs(ang) - math.radians(30)) < 0.06)
        a[edge] = IRON
        a[edge & (rr < R * 0.55)] = RIME
        # concentric petrifying arcs travel outward in venom green
        for k in range(3):
            rad = (f * 14 + k * 30) % 96 + 8
            if rad < R:
                arc = cone & (np.abs(rr - rad) < 1.6)
                a[arc] = VENOM if k != 1 else GOBLIN
        # the beam on the axis: venom core with a pale heart
        axis = cone & (np.abs(dy) < 2.2)
        paint(a, axis, VENOMP, 1)
        a[cone & (np.abs(dy) < 0.9) & (rr > 6)] = RIME
        # the eye flash at the origin
        paint(a, disc_a(a, 5, oy, 5 if f < 4 else 4), STONE, 1)
        put(a, 5, oy, VENOM)
        frames.append(finish(a))
    add("gorgon_stone_gaze", frames, 14, (1, oy), loop=False, radius_px=96, cone_deg=60, rotate=True,
        note="petrifying gaze cone 96 px, 60 degrees; drawn facing right, pivot at the Gorgon's eyes")


def stone_crust():
    N, c = 48, 24
    frames = []
    r = rng(5)
    seeds = [(int(r.integers(8, 40)), int(r.integers(8, 40))) for _ in range(9)]
    for f in range(6):
        a = canvas(N, N)
        reach = [5, 9, 13, 17, 19, 20][f]
        rr, _, _, _ = grid(N, N, c, c)
        crust = np.zeros((N, N), bool)
        for sx, sy in seeds:
            d = np.hypot(np.arange(N)[None, :] + 0.5 - sx, np.arange(N)[:, None] + 0.5 - sy)
            crust |= (d < 3 + f * 0.8) & (rr < reach)
        crust |= rr < reach * 0.5
        crust = pixel.erode(pixel.dilate(crust))
        paint(a, crust, STONE, 1)
        # venom creeps in the cracks along the crust's inner edge
        dep = erosion_depth(crust)
        a[crust & (dep == 3) & (np.arange(N)[None, :] % 4 < 2)] = VENOM
        if f >= 2:
            for ang in (0.4, 2.0, 3.6, 5.1):
                line(a, c, c, c + math.cos(ang) * reach * 0.8, c + math.sin(ang) * reach * 0.8,
                     GOBLIN if f < 5 else VENOM)
        if f == 5:
            a = thin(a, 0.92)
        frames.append(finish(a))
    add("gorgon_stone_crust", frames, 10, (c, c), note="creeping stone crust on the delver hit by the gaze")


# ------------------------------------------------------------------ 4 jinx evil eye and ill fortune
def eye_glyph(a, cx, cy, open_, col_ring):
    """An almond eye: lid curves, slit pupil. open_ in 0..1."""
    h, w = a.shape[:2]
    _, _, dx, dy = grid(w, h, cx, cy)
    hw = 13
    hh = 1 + 6 * open_
    inside = (np.abs(dx) < hw) & (np.abs(dy) < hh * (1 - (np.abs(dx) / hw) ** 2))
    paint(a, inside, (RIME, RIME, SOUL_LIGHT, SOUL_DARK), 1)
    if open_ > 0.4:
        pupil = (np.abs(dx) < 2.2) & (np.abs(dy) < hh * 0.95) & inside
        a[pupil] = INK
        a[(np.abs(dx) < 0.8) & (np.abs(dy) < hh * 0.7) & inside] = SOUL_LIGHT
    return inside


def evil_eye():
    W, H = 40, 40
    cy = 18
    frames = []
    for f in range(7):
        a = canvas(W, H)
        op = [0.0, 0.3, 0.7, 1.0, 1.0, 0.8, 0.4][f]
        eye_glyph(a, 20, cy, op, SOUL)
        # curse rays: down-strokes of soul colour beneath the eye, longer as it opens
        if f >= 2:
            for i, x in enumerate((9, 14, 20, 26, 31)):
                ln = 4 + (i % 2) * 3 + f
                for k in range(ln):
                    yy = cy + 9 + k
                    if yy < H:
                        put(a, x, yy, SOUL_LIGHT if k < ln - 2 else SOUL_DARK)
        # a lash row above
        if op > 0.4:
            for x in range(8, 33, 4):
                put(a, x, cy - int(7 * op) - 2 + abs(x - 20) // 6, SOUL_DARK)
        frames.append(finish(a))
    add("jinx_sovereign_evil_eye", frames, 12, (20, 20), note="curse eye over the caster; -10 percent damage, no crits")
    return frames


def pips(a, x, y, n, col=INK):
    pos = {1: [(0, 0)], 2: [(-1, -1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 4: [(-1, -1), (1, -1), (-1, 1), (1, 1)],
           5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)], 6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)]}
    for dx, dy in pos[n]:
        put(a, x + dx * 2, y + dy * 2, col)


def ill_fortune():
    N, c = 48, 24
    r = rng(3)
    dice = [(r.uniform(0, 6.28), r.uniform(8, 19), int(r.integers(1, 7))) for _ in range(5)]
    frames = []
    for f in range(6):
        a = canvas(N, N)
        reach = [10, 17, 21, 22, 22, 22][f]
        fade = [1, 1, 1, 0.8, 0.6, 0.35][f]
        # the hex: a six-pointed ring turning slowly
        rr, ang, dx, dy = grid(N, N, c, c)
        k = 6
        hexd = rr * np.cos(((ang + f * 0.12) % (2 * math.pi / k)) - math.pi / k)
        hx = (hexd > reach - 3) & (hexd < reach)
        if f >= 3:
            hx &= thin(np.full((N, N, 4), 255, np.uint8), fade)[..., 3] > 0
        paint(a, hx, SOUL, 1)
        # inner points
        tri = np.abs(((ang + f * 0.12 + math.pi / 6) % (2 * math.pi / 3)) - math.pi / 3) < 0.07
        a[tri & (rr < reach - 4) & (rr > 5)] = SOUL_DARK
        # dice scatter outwards then settle
        t = [0.2, 0.55, 0.85, 1.0, 1.0, 1.0][f]
        for ang0, rad0, n in dice:
            rad = rad0 * t
            x = int(c + math.cos(ang0 + f * 0.3) * rad)
            y = int(c + math.sin(ang0 + f * 0.3) * rad)
            if f >= 5 and n % 2:
                continue
            pal = (WHITE, RIME, SOUL_LIGHT, SOUL_DARK)
            d = np.zeros((N, N), bool)
            d[y - 3:y + 3, x - 3:x + 3] = True
            paint(a, d, pal, 1)
            pips(a, x, y, n, INK)
        frames.append(finish(a))
    add("jinx_sovereign_ill_fortune", frames, 12, (c, c), radius_px=24,
        note="soul hex with scattering dice; circle of 24 px on its target")


# ------------------------------------------------------------------ 5 marionettist puppets
def puppet(a, x, base, lift, swing, rise):
    """A wooden puppet with brass joints. base = foot line; lift raises it; swing sways dangling limbs."""
    top = base - 20 - lift
    head = (x, top + 3)
    hm = disc_a(a, head[0], head[1], 3.4)
    paint(a, hm, WOOD, 1)
    torso = np.zeros(a.shape[:2], bool)
    torso[top + 7:top + 15, x - 3:x + 3] = True
    paint(a, torso, WOOD, 1)
    # brass joints: neck, shoulders, hips
    for jx, jy in ((x, top + 7), (x - 3, top + 8), (x + 2, top + 8), (x - 2, top + 15), (x + 1, top + 15)):
        put(a, jx, jy, FAIR)
        put(a, jx, jy + 1, TAN)
    sw = swing
    # arms and legs hang from the strings: stiff when risen
    hang = 1.0 - rise
    for sgn, hx in ((-1, x - 4), (1, x + 3)):
        ax = hx + sgn * (2 + int(3 * hang)) + int(sw * sgn)
        line(a, hx, top + 8, ax, top + 15 + int(2 * (1 - hang)), LEATHER, 2)
        put(a, ax, top + 15 + int(2 * (1 - hang)), TAN)
    for hx, lsw in ((x - 2, -1), (x + 1, 1)):
        fx = hx + int(sw * lsw * hang)
        line(a, hx, top + 15, fx, base - lift + 1 - int(4 * hang) + int(3 * hang), LEATHER, 2)
        put(a, fx, base - lift + 1 - int(4 * hang) + int(3 * hang), TAN)
    return top


def puppets():
    W, H, base = 64, 60, 54
    frames = []
    for f in range(7):
        a = canvas(W, H)
        rise = [0.0, 0.2, 0.45, 0.7, 0.9, 1.0, 1.0][f]
        lift = int(rise * 6)
        sw = [0, 2, -2, 2, -1, 0, 0][f]
        pa = canvas(W, H)
        tops = []
        for px_, mirror in ((20, 1), (44, -1)):
            tops.append((px_, puppet(pa, px_, base, int(lift * (0.8 if mirror < 0 else 1)), sw * mirror, rise)))
        # strings of light from above the cell down to head, hands and knees, tightening with the rise
        st = np.zeros((H, W, 4), np.uint8)
        for px_, top in tops:
            for ox, oy in ((0, 3), (-6, 14), (6, 14), (-2, 16)):
                tx, ty = px_ + ox, top + oy
                sx = px_ + (ox // 2)
                n = max(1, abs(ty))
                for i in range(n + 1):
                    x = int(round(sx + (tx - sx) * i / n))
                    y = i
                    if y < ty - 1:
                        put(st, x, y, RIME if (i + f) % 5 else WHITE)
        a = pa.copy()
        # strings sit behind the puppet but over the floor
        s_m = st[..., 3] > 0
        a[s_m & (pa[..., 3] == 0)] = st[s_m & (pa[..., 3] == 0)]
        # crossbar controllers at the top
        for px_, _ in tops:
            for x in range(px_ - 7, px_ + 8):
                put(a, x, 0, TAN)
                put(a, x, 1, LEATHER)
        # ground dust as it comes up
        if f <= 3:
            for dx in range(-9, 10, 3):
                put(a, 20 + dx, base + 2 - (f % 2), FAIR if dx % 2 else TAN)
                put(a, 44 + dx, base + 2 - (f % 2), FAIR if dx % 2 else TAN)
        frames.append(finish(a))
    add("marionettist_puppets", frames, 10, (32, base), note="two wooden puppets with brass joints pulled up by strings of light")


# ------------------------------------------------------------------ 6 brinefather breath
def brine_breath():
    W, H, oy = 100, 140, 70
    reach = [30, 55, 80, 96, 96, 96]
    cols = ((IRON, GOBLIN), (RIME, IRON))
    frames = []
    allx = np.full((H, W, 4), 255, np.uint8)
    for f in range(6):
        a = canvas(W, H)
        R = reach[f]
        r = rng(40 + f)
        rr, ang, dx, dy = grid(W, H, 1, oy)
        cone = (rr < R) & (np.abs(ang) < math.radians(45)) & (dx > 0)
        # green-grey water body: chunky, ragged at the edge, darker in the middle
        body = cone & (thin(allx, 0.72)[..., 3] > 0) & (np.abs(ang) < math.radians(40)) & (rr > 5)
        if f >= 4:
            body &= thin(allx, [1, 1, 1, 1, 0.65, 0.4][f])[..., 3] > 0
        paint(a, body, BRINE, 1)
        a[body & (np.abs(dy) < 6 + rr * 0.12) & (rr > 10) & (rr < R - 6)] = PINE
        # foam: bright blobs along the leading edge and the edges of the cone
        for i in range(22):
            t = r.uniform(0.25, 1.0)
            rad = R * t
            if f >= 4 and t < 0.5:
                continue
            ag = math.radians(r.uniform(-43, 43)) * (0.4 + 0.6 * t)
            x, y = 1 + math.cos(ag) * rad, oy + math.sin(ag) * rad
            br = 1.5 + 3.5 * t
            paint(a, disc_a(a, x, y, br), (WHITE, RIME, IRON, STEEL), 1)
        # droplets flying out past the front
        for i in range(10):
            t = r.uniform(0.7, 1.05)
            ag = math.radians(r.uniform(-45, 45))
            x, y = 1 + math.cos(ag) * R * t, oy + math.sin(ag) * R * t
            if x < W - 2:
                paint(a, disc_a(a, x, y, 1.6), (RIME, RIME, IRON, IRON), 0)
        # the mouth: a brine spout at the origin
        paint(a, disc_a(a, 5, oy, 6 if f < 4 else 4), BRINE, 1)
        frames.append(finish(a))
    add("brinefather_brine_breath", frames, 14, (1, oy), radius_px=96, cone_deg=90, rotate=True,
        note="brine spray cone 96 px, 90 degrees; green-grey water and foam, not frost; drawn facing right")


# ------------------------------------------------------------------ build
def sheet() -> str:
    sh = Sheet("fx_standins", width=1500)
    names = list(STRIPS)
    sh.title("six monster attacks, 1x on the cave floor and on snow")
    for name in names:
        s = STRIPS[name]["img"]
        sh.add(s, name, k=1, bg=style.DEEP, gap=6)
        sh.add(s, None, k=1, bg=BG_SNOW, gap=14)
    sh.title("2x")
    for name in names:
        s = STRIPS[name]["img"]
        if s.shape[1] <= 740:
            sh.add(s, name, k=2, bg=style.DEEP)
    return sh.save()


def build() -> None:
    STRIPS.clear()
    for fn in (siren_song, horn_blast, gaze_cone, stone_crust, evil_eye, ill_fortune, puppets, brine_breath):
        fn()
    fam = style.Family("fam_fx_standins")
    total = 0
    for name, s in STRIPS.items():
        fam.sheet(s["img"], "fx", name, s["frame"], s["n"], fps=s["fps"], loop=s["loop"], pivot=s["pivot"],
                  extra=s["meta"] or None)
        total += s["n"]
    fam.write()
    print(f"fam_fx_standins: {len(STRIPS)} strips, {total} frames, sheet {sheet()}")


if __name__ == "__main__":
    build()
