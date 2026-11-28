"""Fiends: Cinder Dead, Pyre Wisp, Ifrit and Tainted Shade.

    python tools/art/build_all.py fam_fiends

The burning things of the Cinder Reach. Charred Ink and Maroon bodies cracked open to Ember and Flame
(Flame is the brightest a body gets: Lantern stays reserved), so a fiend is always the lit thing in the
frame. The Cinder Dead, Ifrit and Shade use the biped plan (famkit.biped); the Wisp is a flame with a
face. Every death flares up. Writes game/assets/sprites/monster/<id>_<anim>.png, fx/<id>_<effect>.png,
tools/art/manifests/fam_fiends.json and tools/art/sheets/fam_fiends.png.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from famkit import Creature, M, Mat, Rig, bp_attack, bp_death, bp_move, biped, build_family, fit_len, ik, lerp, polar
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, ICE, INK, IRON, LEATHER, MAROON, RIME, SLATE, SOUL_DARK,
                   SOUL_LIGHT, STEEL, TAN, WHITE)

M.update({
    "fi_flame": Mat([MAROON, BRICK, EMBER, FLAME], 2, lit=0.6, mid=-0.2),
    "fi_core": Mat([BRICK, EMBER, FLAME, WHITE], 2, lit=0.4, mid=-0.6),
    "fi_skin": Mat([INK, MAROON, BRICK, EMBER], 1, lit=0.62, mid=0.05),
    "fi_skin_dark": Mat([INK, MAROON, BRICK, EMBER], 0, lit=0.7, mid=0.0),
    "fi_bone": Mat([MAROON, BARK, LEATHER, TAN, FAIR], 2, lit=0.6, mid=0.05),
    "shade": Mat([INK, DEEP, SOUL_DARK, SOUL_LIGHT], 1, lit=0.6, mid=0.0),
    "shade_dark": Mat([INK, DEEP, SOUL_DARK, SOUL_LIGHT], 0, lit=0.7, mid=-0.1),
})


def flames(C, n=6, spread=1.0, rise=1.0):
    """Tongues of fire licking over the body (the death burst): fixed pixels that follow the pose."""
    r, u, B = C.r, C.u, C.B
    k = C.P.get("burn", 0.0)
    if k <= 0:
        return
    pts = [(-3.2, -6.0), (2.8, -7.0), (-4.2, -1.0), (4.0, -2.0), (0.0, -9.0), (-1.6, 3.0), (2.4, 2.4), (-5.0, -4.0)][:n]
    for i, (dx, dy) in enumerate(pts):
        x, y = B[0] + dx * u * spread, B[1] + dy * u
        h = int(1 + k * 3 * rise + (i % 2))
        for t in range(h):
            r.dot(FLAME if t == h - 1 else EMBER if t > 0 else BRICK, x, y - t, 9, force=True)
        if k > 0.6 and i % 2 == 0:
            r.dot(WHITE, x, y - h + 1, 9, force=True)


def cracks(r, B, u, facing, k=1):
    """Ember cracks in the char."""
    if facing == "down":
        segs = [(-3.0, -3.0, -1.0, 0.0), (-1.0, 0.0, -2.0, 3.0), (2.4, -4.0, 1.4, -1.0), (1.4, -1.0, 3.0, 2.0)]
    elif facing == "side":
        segs = [(-2.0, -3.0, -0.4, 0.0), (-0.4, 0.0, -1.6, 3.0), (1.6, -4.0, 1.0, -1.0)]
    else:
        segs = [(-2.6, -4.0, -1.0, -1.0), (-1.0, -1.0, -2.0, 2.0), (2.0, -3.0, 1.0, 1.0)]
    for x0, y0, x1, y1 in segs:
        r.line(EMBER if k else BRICK, B[0] + x0 * u, B[1] + y0 * u, B[0] + x1 * u, B[1] + y1 * u, 2.5)
    r.dot(FLAME, B[0] + segs[0][2] * u, B[1] + segs[0][3] * u, 2.6)


# ================================================================ Cinder Dead (24 x 24)
def dead_torso(C):
    r, u, B = C.r, C.u, C.B
    cracks(r, B, u, C.facing, C.P.get("glow", 1))
    # ribs showing through
    if C.facing == "down":
        for k in range(3):
            r.line(MAROON, B[0] - 2.6 * u, B[1] - 2.0 * u + k * 2.0 * u, B[0] + 2.6 * u, B[1] - 2.0 * u + k * 2.0 * u, 2.2)


def dead_head(C):
    r, u, H = C.r, C.u, C.H
    fl = int(C.P.get("fl", 0))
    r.ellipse("fi_skin", *H, 3.8 * u, 3.8 * u, 5.0, sep=True)
    # a crest of fire, flickering
    for k, dx in enumerate((-2.4, 0.0, 2.4)):
        h = (2.4, 3.6, 2.4)[k] + ((fl + k) % 3) * 0.6
        x0 = H[0] + dx * u
        r.poly("fi_flame", [(x0 - 1.4 * u, H[1] - 2.6 * u), (x0 + 1.4 * u, H[1] - 2.6 * u), (x0 + (0.5 if (fl + k) % 2 else -0.5), H[1] - 2.6 * u - h * u)],
               5.2, mode="edge")
    r.dot(FLAME, H[0], H[1] - 3.4 * u - 1, 5.4)
    if C.facing == "up":
        return
    if C.front:
        r.ellipse("mouth", H[0], H[1] + 2.0 * u, 1.8 * u, 0.9 * u + C.P.get("jaw", 0) * 0.6, 5.3)
        for sx in (-1, 1):
            r.ellipse("fi_core", H[0] + sx * 1.6 * u, H[1] - 0.4 * u, 1.1 * u, 1.0 * u, 5.4, cast=False)
    else:
        r.ellipse("mouth", H[0] + 2.2 * u, H[1] + 2.0 * u, 1.4 * u, 0.9 * u + C.P.get("jaw", 0) * 0.6, 5.3)
        r.ellipse("fi_core", H[0] + 2.0 * u, H[1] - 0.4 * u, 1.1 * u, 1.0 * u, 5.4, cast=False)


def claw_hand(C, hand, kind, z, sx, m="fi_skin"):
    r, u = C.r, C.u
    r.ellipse(m, hand[0], hand[1], 1.5 * u, 1.4 * u, z + 0.1)
    if C.facing != "up":
        for k in (-1, 1):
            r.dot(EMBER, hand[0] + k * 1.0 * u, hand[1] + 2.0 * u, z + 0.2)


DEAD = dict(W=24, H=24, base=22, u=0.85, skin="fi_skin", dark="fi_skin_dark", arm="fi_skin", legmat="fi_skin_dark", ty=-11.0,
            trx=3.8, try_=5.0, hy0=-16.6, hrx=3.8, hry=3.8, sw=4.6, sy0=-14.2, hip_y=-7.2, leg_r=1.3, arm_l1=4.2, arm_l2=4.6,
            arm_r=1.3, hand_ymin=8.0, torso=dead_torso, head=dead_head, hand=claw_hand, front=flames, hgt=21.0)


def dead_frame(facing, P):
    return biped(DEAD, facing, P)


def dead_poses(anim, facing):
    u = DEAD["u"]
    rest = dict(wh=(1.0, 9.0), oh=(1.0, 9.0))
    if anim == "idle":
        return [dict(rest, fl=0), dict(rest, fl=1, by=0.5, hy=0.3)]
    if anim == "move":
        return [dict(P, fl=i, wh=(P.get("wh", (1, 8))[0], 9.0), oh=(P.get("oh", (1, 8))[0], 9.0)) for i, P in enumerate(bp_move(u, facing, 1.8, 1.2, 0.6, 0.6))]
    if anim == "attack":  # Cinder Lunge
        return [dict(P, fl=i, jaw=1.0) for i, P in enumerate(bp_attack(u, facing, "thrust")[:4])]
    if anim == "death":  # it falls and bursts into flame
        out = bp_death(DEAD, fall=-1.5, dx=10.0, lie=5.0)
        return [dict(P, fl=i, burn=b) for i, (P, b) in enumerate(zip(out, (0.3, 0.7, 1.0, 0.8)))]
    raise KeyError(anim)


# ================================================================ Pyre Wisp (24 x 24)
def wisp_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: hover (px up), fl (flicker 0..3), tilt (radians, stoop), stretch (tail px), glow, burn, dead."""
    r = Rig(24, 24, pivot=(12.0, 22.0))
    r.rot = P.get("tilt", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    fl = int(P.get("fl", 0))
    hv = P.get("hover", 0.0)
    st = P.get("stretch", 0.0)
    burn = P.get("burn", 0.0)
    side = facing == "side"
    cx, cy = 12.0 + P.get("bx", 0.0), 11.0 - hv
    rx = 5.0 if not side else 4.4
    ry = 5.6
    # the tail of flame trailing below (or behind, in the side view)
    if side:
        for k in range(3):
            tx, ty = cx - 3.0 - k * (3.0 + st * 0.4), cy + 3.0 + k * (1.2 + st * 0.3)
            r.ellipse("fi_flame", tx, ty, 3.0 - k * 0.8, 2.4 - k * 0.5, 1.0 - k * 0.1)
    else:
        for k in range(3):
            tx, ty = cx + ((fl + k) % 2 - 0.5) * 1.2, cy + 4.0 + k * (2.6 + st * 0.5)
            r.ellipse("fi_flame", tx, ty, 3.4 - k * 0.9, 2.8 - k * 0.5, 1.0 - k * 0.1)
    # the body: a teardrop of fire with flickering tips
    r.shaggy("fi_flame", cx, cy, rx, ry, 2.0, tufts=4, depth=0.55, a0=math.pi + 0.35, a1=2 * math.pi - 0.35, phase=fl * 0.25)
    r.ellipse("fi_core", cx, cy + 0.8, rx * 0.62, ry * 0.6, 2.4, cast=False)
    if facing == "up":
        r.ellipse("fi_core", cx, cy + 0.5, rx * 0.3, ry * 0.3, 2.6, cast=False)
        r.dot(WHITE, cx, cy, 3.0)
    else:
        ex = cx + (1.6 if side else 0.0)
        for sx in ((1,) if side else (-1, 1)):
            r.ellipse("shade_dark", ex + sx * (0.0 if side else 1.8), cy + 0.6, 1.1, 1.5, 3.0, cast=False)
        r.ellipse("shade_dark", ex + (0.8 if side else 0.0), cy + 3.2, 1.2, 0.7, 3.0, cast=False)
    for i in range(int(burn * 6)):
        a = i * 1.7 + fl
        p = polar((cx, cy), a, 7 + i * 0.6)
        r.dot(FLAME if i % 2 else EMBER, p[0], p[1], 9, force=True)
    return r.render()


def wisp_poses(anim, facing):
    if anim == "idle":
        return [dict(fl=0, hover=0.0), dict(fl=2, hover=1.0)]
    if anim == "move":
        return [dict(fl=i, hover=(0.0, 1.0, 0.0, 1.0)[i], bx=(-0.5, 0, 0.5, 0)[i]) for i in range(4)]
    if anim == "attack":  # Pyre Stoop: it rears up, then dives
        return [dict(fl=0, hover=1.0, stretch=0.0), dict(fl=1, hover=1.6, stretch=0.0),
                dict(fl=2, hover=-0.5, stretch=1.0, tilt=0.0 if facing != "side" else 0.25, burn=0.3),
                dict(fl=3, hover=0.0, stretch=0.6, burn=0.2)]
    if anim == "death":
        return [dict(fl=0, hover=1.0, burn=0.5), dict(fl=1, hover=0.0, burn=1.0), dict(fl=2, hover=-1.0, burn=0.8), dict(fl=3, hover=-2.0, burn=0.3)]
    raise KeyError(anim)


# ================================================================ Ifrit (32 x 32)
def ifrit_back(C):
    r, u, B = C.r, C.u, C.B
    # smoke-dark mantle behind the shoulders
    if C.facing == "up":
        return
    r.poly("fi_skin_dark", [(B[0] - 5.0 * u, B[1] - 5.0 * u), (B[0] + 5.0 * u, B[1] - 5.0 * u), (B[0] + 6.0 * u, B[1] + 6.0 * u),
                            (B[0] - 6.0 * u, B[1] + 6.0 * u)], 0.3, mode="dome")


def ifrit_legs(C):
    """No legs: a column of flame that twists to a point."""
    r, u, B = C.r, C.u, C.B
    fl = int(C.P.get("fl", 0))
    bx = C.bx
    tip = (C.cx + bx + (0.8 if fl % 2 else -0.8), C.base - 2.0)
    r.shaggy("fi_flame", C.cx + bx, B[1] + 6.0 * u, 4.4 * u, 6.0 * u, 1.0, tufts=4, depth=0.3, a0=0.3, a1=math.pi - 0.3, phase=fl * 0.3)
    r.poly("fi_flame", [(B[0] - 4.0 * u, B[1] + 3.0 * u), (B[0] + 4.0 * u, B[1] + 3.0 * u), tip], 1.2, mode="dome")
    r.poly("fi_core", [(B[0] - 1.8 * u, B[1] + 4.0 * u), (B[0] + 1.8 * u, B[1] + 4.0 * u), (tip[0], tip[1] - 3.0)], 1.4, mode="dome", cast=False)


def ifrit_torso(C):
    r, u, B = C.r, C.u, C.B
    cracks(r, B, u, C.facing)
    # a gold belt and bracers
    r.poly("brass", [(B[0] - 4.0 * u, B[1] + 3.0 * u), (B[0] + 4.0 * u, B[1] + 3.0 * u), (B[0] + 4.0 * u, B[1] + 4.6 * u), (B[0] - 4.0 * u, B[1] + 4.6 * u)], 2.4, mode="dome")


def ifrit_head(C):
    r, u, H = C.r, C.u, C.H
    fl = int(C.P.get("fl", 0))
    r.ellipse("fi_skin", *H, 3.6 * u, 3.8 * u, 5.0, sep=True)
    # horns, and a beard and brow of fire
    for sx in (-1, 1):
        r.poly("fi_bone", [(H[0] + sx * 2.2 * u, H[1] - 2.6 * u), (H[0] + sx * 4.0 * u, H[1] - 3.4 * u), (H[0] + sx * 5.0 * u, H[1] - 5.6 * u)], 5.3, mode="edge")
    for k, dx in enumerate((-1.6, 0.0, 1.6)):
        h = 2.0 + ((fl + k) % 3) * 0.6
        r.poly("fi_flame", [(H[0] + dx * u - 1.0, H[1] - 3.2 * u), (H[0] + dx * u + 1.0, H[1] - 3.2 * u), (H[0] + dx * u, H[1] - 3.2 * u - h)], 5.2, mode="edge")
    if C.facing == "up":
        return
    jaw = C.P.get("jaw", 0.0)
    if C.front:
        for sx in (-1, 1):
            r.ellipse("fi_core", H[0] + sx * 1.6 * u, H[1] - 0.2 * u, 1.1 * u, 0.9 * u, 5.4, cast=False)
        r.ellipse("mouth", H[0], H[1] + 2.2 * u, 1.6 * u, (0.5 + 0.8 * jaw) * u, 5.3)
        r.poly("fi_flame", [(H[0] - 2.0 * u, H[1] + 3.0 * u), (H[0] + 2.0 * u, H[1] + 3.0 * u), (H[0], H[1] + 6.4 * u + (fl % 2))], 5.2, mode="edge")
    else:
        r.ellipse("fi_core", H[0] + 2.0 * u, H[1] - 0.2 * u, 1.1 * u, 0.9 * u, 5.4, cast=False)
        r.ellipse("mouth", H[0] + 2.6 * u, H[1] + 2.2 * u, 1.2 * u, (0.5 + 0.8 * jaw) * u, 5.3)
        r.poly("fi_flame", [(H[0] + 1.0 * u, H[1] + 3.0 * u), (H[0] + 3.4 * u, H[1] + 3.0 * u), (H[0] + 2.0 * u, H[1] + 6.0 * u + (fl % 2))], 5.2, mode="edge")


def ifrit_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("fi_skin", hand[0], hand[1], 1.6 * u, 1.5 * u, z + 0.1)
    r.poly("brass", [(hand[0] - 1.8 * u, hand[1] - 2.6 * u), (hand[0] + 1.8 * u, hand[1] - 2.6 * u), (hand[0] + 1.6 * u, hand[1] - 0.8 * u), (hand[0] - 1.6 * u, hand[1] - 0.8 * u)], z + 0.15, mode="dome")
    g = C.P.get("charge", 0.0)
    if g > 0 and kind == "w":
        for i in range(int(2 + g * 3)):
            a = i * 2.1 + C.P.get("fl", 0)
            p = polar((hand[0], hand[1] - 2.0), a, 2.0 + i * 0.5)
            r.dot(FLAME if i % 2 else WHITE, p[0], p[1], 9, force=True)


IFRIT = dict(W=32, H=32, base=29, u=1.0, skin="fi_skin", dark="fi_skin_dark", arm="fi_skin", ty=-13.4, trx=5.0, try_=5.4,
             hy0=-20.0, hrx=3.6, hry=3.8, sw=6.0, sy0=-17.0, nolegs=True, hand_ymin=10.0, arm_l1=4.2, arm_l2=4.6, arm_r=1.8,
             back=ifrit_back, legs=ifrit_legs, torso=ifrit_torso, head=ifrit_head, hand=ifrit_hand, front=flames, hgt=24.0)


def ifrit_frame(facing, P):
    return biped(IFRIT, facing, P)


def ifrit_poses(anim, facing):
    rest = dict(wh=(2.5, 7.0), oh=(2.5, 7.0))
    if anim == "idle":
        return [dict(rest, fl=0), dict(rest, fl=1, by=-0.6)]
    if anim == "move":
        return [dict(rest, fl=i, by=(-0.4, -1.0, -0.4, -1.0)[i], bx=(-0.4, 0, 0.4, 0)[i]) for i in range(4)]
    if anim == "attack":  # Cinderbolt
        return [dict(P, fl=i, charge=(0.6, 1.0, 0.0, 0.0)[i]) for i, P in enumerate(bp_attack(1.0, facing, "cast")[:4])]
    if anim == "attack2":  # Forked Arc: both arms thrown up, three-pronged
        return [dict(wh=(3.0, -4.0), oh=(3.0, -4.0), fl=0, charge=0.5), dict(wh=(4.0, -8.0), oh=(4.0, -8.0), fl=1, by=-0.8, charge=1.0, jaw=1.0),
                dict(wh=(4.0, -8.0), oh=(4.0, -8.0), fl=2, by=-0.8, charge=1.0, jaw=1.0), dict(wh=(2.5, 3.0), oh=(2.5, 3.0), fl=3, charge=0.3)]
    if anim == "death":
        out = bp_death(IFRIT, fall=-1.5, dx=13.0, lie=7.0)
        return [dict(P, fl=i, burn=b) for i, (P, b) in enumerate(zip(out, (0.3, 0.7, 1.0, 0.8)))]
    raise KeyError(anim)


# ================================================================ Tainted Shade (32 x 32)
def shade_back(C):
    r, u, B = C.r, C.u, C.B
    sw = C.P.get("ts", 0.0)
    # a ragged shroud that trails down and ends in tendrils
    pts = [(B[0] - 5.0 * u, B[1] - 2.0 * u), (B[0] + 5.0 * u, B[1] - 2.0 * u), (B[0] + 6.0 * u, C.base - 5.0)]
    for k in range(5):
        x = B[0] + 6.0 * u - k * 3.0 * u
        pts.append((x + sw * (1 if k % 2 else -1), C.base - 1.0 - (k % 2) * 3.0))
    pts.append((B[0] - 6.0 * u, C.base - 5.0))
    r.poly("shade", pts, 1.0, mode="dome")


def shade_torso(C):
    r, u, B = C.r, C.u, C.B
    r.dot(SOUL_LIGHT, B[0] - 2.0 * u, B[1] - 3.0 * u, 2.5)
    r.dot(SOUL_LIGHT, B[0] + 2.4 * u, B[1] + 1.0 * u, 2.5)
    r.line(SOUL_DARK, B[0] - 1.0 * u, B[1] - 1.0 * u, B[0] + 1.0 * u, B[1] + 4.0 * u, 2.5)


def shade_head(C):
    r, u, H = C.r, C.u, C.H
    r.ellipse("shade", *H, 3.8 * u, 4.2 * u, 5.0, sep=True)
    # a hood drawn to a crooked point
    r.poly("shade_dark", [(H[0] - 3.6 * u, H[1] - 1.0 * u), (H[0] + 3.6 * u, H[1] - 1.0 * u), (H[0] + 1.0 * u, H[1] - 5.4 * u)], 5.2, mode="dome", sep=True)
    if C.facing == "up":
        return
    if C.front:
        r.ellipse("shade_dark", H[0], H[1] + 0.4 * u, 2.8 * u, 2.4 * u, 5.4)
        r.dot(EMBER, H[0] - 1.4 * u, H[1] + 0.2 * u, 5.7)
        r.dot(EMBER, H[0] + 1.4 * u, H[1] + 0.2 * u, 5.7)
        r.dot(FLAME, H[0] - 1.4 * u, H[1] + 0.2 * u, 5.8)
        r.dot(FLAME, H[0] + 1.4 * u, H[1] + 0.2 * u, 5.8)
    else:
        r.ellipse("shade_dark", H[0] + 1.4 * u, H[1] + 0.4 * u, 2.4 * u, 2.4 * u, 5.4)
        r.dot(FLAME, H[0] + 2.2 * u, H[1] + 0.2 * u, 5.8)
        r.dot(EMBER, H[0] + 1.4 * u, H[1] + 0.2 * u, 5.7)


def shade_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("shade", hand[0], hand[1], 1.5 * u, 1.4 * u, z + 0.1)
    if C.facing != "up":
        for k in (-1, 0, 1):  # long claws
            r.line(SOUL_LIGHT, hand[0] + k * 1.0 * u, hand[1] + 1.0 * u, hand[0] + k * 1.4 * u, hand[1] + 3.6 * u, z + 0.2)


def shade_pool(C):
    """Smear: a pool of black on the ground under it."""
    k = C.P.get("pool", 0.0)
    if k <= 0:
        return
    r = C.r
    r.ellipse("shade_dark", C.cx, C.base - 2.0, 6.0 + 6.0 * k, 1.6 + 1.6 * k, 0.1, cast=False, recv=False)
    for i in range(int(2 + 3 * k)):
        x = C.cx - 8 + i * 4
        r.dot(SOUL_DARK, x, C.base - 2.0 + (i % 2), 0.2, force=True)


SHADE = dict(W=32, H=32, base=29, u=1.0, skin="shade", dark="shade_dark", arm="shade", ty=-14.0, trx=4.4, try_=5.4, hy0=-20.0,
             hrx=3.8, hry=4.2, sw=5.2, sy0=-17.2, nolegs=True, hand_ymin=9.0, arm_l1=4.6, arm_l2=5.0, arm_r=1.5,
             back=shade_back, torso=shade_torso, head=shade_head, hand=shade_hand, front=flames, hgt=24.0)


def shade_frame(facing, P):
    return biped(SHADE, facing, P)


def shade_poses(anim, facing):
    rest = dict(wh=(2.0, 8.5), oh=(2.0, 8.5))
    if anim == "idle":
        return [dict(rest, ts=-0.6), dict(rest, ts=0.6, by=-0.6, hy=-0.3)]
    if anim == "move":
        return [dict(rest, ts=(-1, 0, 1, 0)[i], by=(0, -0.8, 0, -0.8)[i], bx=(-0.4, 0, 0.4, 0)[i]) for i in range(4)]
    if anim == "attack":  # Shade Lunge
        return [dict(P, ts=(-0.8, 0.0, 1.0, 0.4)[i]) for i, P in enumerate(bp_attack(1.0, facing, "thrust")[:4])]
    if anim == "attack2":  # Smear: it sinks and spreads black
        return [dict(rest, by=0.5, pool=0.2, wh=(3.0, 4.0), oh=(3.0, 4.0)), dict(rest, by=1.5, pool=0.5, wh=(4.0, 6.0), oh=(4.0, 6.0)),
                dict(rest, by=2.0, pool=1.0, wh=(5.0, 8.0), oh=(5.0, 8.0)), dict(rest, by=0.5, pool=0.6)]
    if anim == "death":
        out = bp_death(SHADE, fall=-1.5, dx=13.0, lie=6.0)
        return [dict(P, ts=1.0, burn=b) for P, b in zip(out, (0.3, 0.7, 1.0, 0.8))]
    raise KeyError(anim)


# ================================================================ effects
def fx_flare() -> tuple:
    """Death Flare: a 32 px radius burst of fire (64 x 64), 6 frames: swell, flash, ragged flames, embers."""
    frames = []
    for i in range(6):
        im = pixel.canvas(64, 64)
        yy, xx = np.mgrid[0:64, 0:64]
        d = np.sqrt((xx + 0.5 - 32) ** 2 + (yy + 0.5 - 32) ** 2)
        rad = (10, 20, 28, 31, 31, 28)[i]
        if i < 5:
            ang = np.arctan2(yy + 0.5 - 32, xx + 0.5 - 32)
            wob = 1.5 * np.sin(ang * 7 + i * 1.7) + 1.0 * np.sin(ang * 13 - i)
            m = d <= rad + wob * (0.4 + 0.1 * i)
            core = d <= (rad - 5 + wob * 0.3)
            hot = d <= (rad - 11 + wob * 0.3)
            im[m] = BRICK if i > 2 else EMBER
            im[core] = EMBER if i > 2 else FLAME
            im[hot] = FLAME if i > 1 else WHITE
            if i == 1:
                im[d <= rad - 14] = WHITE
        else:
            g = pixel.rng(9)
            for k in range(46):
                a = g.random() * math.tau
                rr = math.sqrt(g.random()) * 29
                x, y = int(32 + math.cos(a) * rr), int(32 + math.sin(a) * rr - (k % 4))
                pixel.px(im, x, y, FLAME if k % 3 == 0 else EMBER if k % 3 == 1 else BRICK)
        if i < 5:
            im[(d <= rad + 2) & (d > rad + 1)] = INK if False else 0
        frames.append(im)
    return style.strip(frames), (64, 64), 14, False, (32, 32)


def fx_cinderbolt() -> tuple:
    frames = []
    for i in range(4):
        im = pixel.canvas(16, 16)
        pixel.paint_mask(im, pixel.disc_mask(16, 16, 9, 8, 4.2), EMBER)
        pixel.paint_mask(im, pixel.disc_mask(16, 16, 9, 8, 2.8 - (i % 2) * 0.4), FLAME)
        pixel.paint_mask(im, pixel.disc_mask(16, 16, 9.5, 8, 1.2), WHITE)
        for k in range(4):
            x = 4 - k * 1.2
            pixel.px(im, int(x), int(8 + (k + i) % 2 - 0.5 + (k % 2)), FLAME if k < 2 else EMBER)
        frames.append(pixel.outline(im, INK))
    return style.strip(frames), (16, 16), 12, True, (9, 8)


def fx_forked_arc() -> tuple:
    """Forked Arc: a forking bolt dropping onto a circle (24 x 40), 4 frames, in Ice and White."""
    frames = []
    g = pixel.rng(31)
    for i in range(4):
        im = pixel.canvas(24, 40)
        x = 12
        for y in range(0, 36):
            x += int(g.integers(-1, 2)) if y % 3 == 0 else 0
            x = min(max(x, 6), 17)
            pixel.px(im, x, y, WHITE)
            pixel.px(im, x + 1, y, ICE)
            if y in (12, 22) and i % 2 == 0:
                for t in range(1, 6):
                    pixel.px(im, x + (t if y == 12 else -t), y + t, ICE)
        pixel.paint_mask(im, pixel.ellipse_mask(24, 40, 12, 37, 8, 2.4) & ~pixel.ellipse_mask(24, 40, 12, 37, 5, 1.2), ICE if i % 2 else RIME)
        frames.append(pixel.outline(im, INK))
    return style.strip(frames), (24, 40), 14, False, (12, 37)


def fx_smear() -> tuple:
    """The Shade's Smear: a 32 px radius pool (64 x 64) that spreads, then ripples; Ink, Deep and Soul."""
    frames = []
    for i in range(4):
        im = pixel.canvas(64, 64)
        yy, xx = np.mgrid[0:64, 0:64]
        ang = np.arctan2(yy + 0.5 - 32, xx + 0.5 - 32)
        d = np.sqrt((xx + 0.5 - 32) ** 2 + (yy + 0.5 - 32) ** 2)
        rad = (22, 28, 31, 31)[i] + 1.4 * np.sin(ang * 5 + i)
        m = d <= rad
        im[m] = DEEP
        im[d <= rad - 3] = INK
        for k in range(8):
            a = k * 0.8 + i * 0.3
            rr = 10 + (k % 4) * 4
            x, y = int(32 + math.cos(a) * rr), int(32 + math.sin(a) * rr)
            if m[y, x]:
                pixel.px(im, x, y, SOUL_DARK)
                if i % 2 == 0:
                    pixel.px(im, x + 1, y, SOUL_LIGHT)
        frames.append(im)
    return style.strip(frames), (64, 64), 6, True, (32, 32)


def build() -> None:
    cs = [
        Creature("cinder_dead", 24, 24, 21, dead_frame, dead_poses),
        Creature("pyre_wisp", 24, 24, 21, wisp_frame, wisp_poses),
        Creature("ifrit", 32, 32, 28, ifrit_frame, ifrit_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("tainted_shade", 32, 32, 28, shade_frame, shade_poses, ("idle", "move", "attack", "attack2", "death")),
    ]
    fx = {"fiend_death_flare": fx_flare(), "ifrit_cinderbolt": fx_cinderbolt(), "ifrit_forked_arc": fx_forked_arc(),
          "tainted_shade_smear": fx_smear()}
    build_family("fiends", cs, fx)


if __name__ == "__main__":
    build()
