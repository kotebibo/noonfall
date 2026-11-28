"""Aberrations: Slime, Gorgon, Wailwing, Aegis Wisp and Jinx Sovereign.

    python tools/art/build_all.py fam_aberrations

Monsters that break a rule, so there is no shared body plan, only a shared habit: each one wears the rule
it breaks. The Slime is a wobbling blob with its core showing; the Gorgon a serpent-tailed woman with a
crown of vipers and burning eyes; the Wailwing a man-faced bird; the Aegis Wisp an orb in a ward ring that
goes dark when the ward breaks; the Jinx Sovereign a masked king in a ring of loose dice. Writes
game/assets/sprites/monster/<id>_<anim>.png, fx/<id>_<effect>.png, tools/art/manifests/fam_aberrations.json
and tools/art/sheets/fam_aberrations.png.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from famkit import Creature, M, Mat, Rig, bp_attack, bp_death, bp_move, biped, build_family, fit_len, ik, lerp, polar
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RIME, SLATE,
                   SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

M.update({
    "slime": Mat([PINE, GOBLIN, VENOM, RIME], 1, lit=0.55, mid=0.1, hi=0.92),
    "slime_core": Mat([DEEP, PINE, GOBLIN], 1, lit=0.7, mid=0.0),
    "gorgon_skin": Mat([DEEP, SLATE, STEEL, ICE, RIME], 2, lit=0.58, mid=0.05, hi=0.95),
    "gorgon_dark": Mat([DEEP, SLATE, STEEL, ICE, RIME], 1, lit=0.7, mid=0.0),
    "viper": Mat([PINE, GOBLIN, VENOM, RIME], 1, lit=0.6, mid=0.05),
    "feather": Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.5, mid=0.0, hi=0.9),
    "feather_dark": Mat([INK, DEEP, SLATE, STEEL, ICE], 1, lit=0.7, mid=-0.05),
    "wing_skin": Mat([DEEP, SLATE, STEEL, ICE], 1, lit=0.6, mid=0.0),
    "man": Mat([BARK, LEATHER, TAN, FAIR, RIME], 3, lit=0.6, mid=0.1, hi=0.95),
    "orb": Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.5, mid=0.0, hi=0.85),
    "ab_robe": Mat([INK, DEEP, SOUL_DARK, SOUL_LIGHT], 1, lit=0.62, mid=0.0),
    "ab_robe_dark": Mat([INK, DEEP, SOUL_DARK, SOUL_LIGHT], 0, lit=0.7, mid=-0.1),
    "mask": Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.55, mid=0.05, hi=0.9),
    "die": Mat([SLATE, STEEL, RIME, WHITE], 2, lit=0.5, mid=0.0),
})


# ================================================================ Slime (24 x 24)
def slime_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: sx, sy (stretch, 1 = rest), bx (px), lean (px forward), hop (px up), mouth, melt (0..1), drip."""
    r = Rig(24, 24, pivot=(12.0, 22.0))
    sx, sy = P.get("sx", 1.0), P.get("sy", 1.0)
    bx = P.get("bx", 0.0)
    hop = P.get("hop", 0.0)
    lean = P.get("lean", 0.0)
    melt = P.get("melt", 0.0)
    side = facing == "side"
    a = 8.0 * sx * (1.0 - 0.1 * side)
    b = 7.0 * sy * (1.0 - 0.55 * melt)
    cx = 12.0 + bx
    cy = 21.5 - b - hop
    pts = []
    ph = P.get("ph", 0.0)
    for i in range(36):
        t = i / 36 * math.tau
        wob = 1.0 + 0.05 * math.sin(3 * t + ph) + 0.03 * math.sin(5 * t - ph)
        x = cx + math.cos(t) * a * wob + (lean * (1 - math.sin(t)) * 0.0)
        y = cy + math.sin(t) * b * wob
        pts.append((x + lean * (-math.sin(t)) * 0.8, min(y, 21.5)))
    r.poly("slime", pts, 2.0, mode="dome")
    # the core, darker, a little off-centre; bubbles
    r.ellipse("slime_core", cx + 1.0 + lean * 0.3, cy + 1.2 * sy, a * 0.4, b * 0.45, 2.4)
    for dx, dy in ((-3.0, 2.0), (3.5, -1.0), (-1.0, -3.0)):
        r.dot(RIME, cx + dx * sx, cy + dy * sy, 2.8)
    if melt > 0.3:
        r.ellipse("slime", cx, 21.0, a * 1.1, 1.3, 1.0)
    if facing != "up":
        ey = cy - 0.6 * sy
        if side:
            ex = cx + 3.0 + lean * 0.6
            r.dot(WHITE, ex, ey, 3.0)
            r.dot(INK, ex + 0.6, ey + 0.3, 3.1)
            if P.get("mouth", 0):
                r.line(INK, ex - 0.4, ey + 3.0, ex + 2.0, ey + 3.0, 3.1)
        else:
            for k in (-1, 1):
                r.dot(WHITE, cx + k * 2.4 * sx, ey, 3.0)
                r.dot(INK, cx + k * 2.4 * sx, ey + 0.6, 3.1)
            if P.get("mouth", 0):
                r.line(INK, cx - 1.6, ey + 3.0, cx + 1.6, ey + 3.0, 3.1)
    if P.get("drip"):
        r.dot(VENOM, cx - 4.0, 21.0, 4.0, force=True)
        r.dot(GOBLIN, cx - 4.0, 22.0, 4.0, force=True)
    return r.render()


def slime_copy_frame(facing: str, P: dict) -> np.ndarray:
    """The Slime's Split (T-050 slime_copy): the same jelly at about two thirds of its size."""
    Q = dict(P)
    Q["sx"] = P.get("sx", 1.0) * 0.64
    Q["sy"] = P.get("sy", 1.0) * 0.64
    Q["bx"] = P.get("bx", 0.0) * 0.64
    Q["hop"] = P.get("hop", 0.0) * 0.64
    Q["lean"] = P.get("lean", 0.0) * 0.64
    return slime_frame(facing, Q)


def slime_poses(anim, facing):
    if anim == "idle":
        return [dict(ph=0.0), dict(ph=1.0, sx=1.06, sy=0.93)]
    if anim == "move":  # a squelching hop
        return [dict(sx=1.15, sy=0.82, ph=0.0), dict(sx=0.9, sy=1.15, hop=2.0, ph=1.0), dict(sx=0.85, sy=1.2, hop=3.0, ph=2.0),
                dict(sx=1.2, sy=0.8, ph=3.0)]
    if anim == "attack":  # Engulf: squats back, then flings itself over the target
        s = 1.0 if facing == "side" else 0.0
        return [dict(sx=1.2, sy=0.8, lean=-1.5 * s, bx=-1.0 * s, mouth=1),
                dict(sx=0.95, sy=1.25, lean=-1.0 * s, bx=-1.0 * s, mouth=1),
                dict(sx=1.3, sy=0.75, lean=3.0 * s, bx=2.0 * s, mouth=1, hop=0.0),
                dict(sx=1.12, sy=0.9, lean=1.0 * s, bx=1.0 * s)]
    if anim == "death":
        return [dict(sx=1.1, sy=0.95, ph=0.0), dict(sx=1.25, sy=0.75, melt=0.0, ph=1.0), dict(sx=1.4, sy=0.7, melt=0.6, ph=2.0),
                dict(sx=1.5, sy=0.6, melt=1.0, ph=3.0)]
    raise KeyError(anim)


# ================================================================ Gorgon (32 x 32)
def gorgon_back(C):
    r, u, H = C.r, C.u, C.H
    # the crown of vipers: six snakes writhing from the head
    k = C.P.get("wr", 0.0)
    n = 6
    for i in range(n):
        a = -math.pi * (0.1 + 0.8 * i / (n - 1)) - 0.0
        base = (H[0] + math.cos(a) * 2.6 * u, H[1] - 1.0 * u + math.sin(a) * 2.2 * u)
        wob = math.sin(k * 2.1 + i * 1.3) * 0.5
        p1 = polar(base, a + wob, 2.4 * u)
        p2 = polar(p1, a - wob * 1.4, 2.0 * u)
        z = 4.6
        r.limb("viper", [base, p1, p2], [1.0 * u, 0.9 * u, 0.7 * u], z)
        r.dot(FLAME if C.P.get("gaze", 0) else VENOM, p2[0], p2[1], z + 0.2)


def gorgon_legs(C):
    r, u, B = C.r, C.u, C.B
    ts = C.P.get("ts", 0.0)
    hip = (B[0], B[1] + 4.0 * u)
    if C.side:
        p = [hip, (hip[0] - 1.0 * u, hip[1] + 4.0 * u), (C.cx - 4.0 + ts * 2.0, C.base - 4.0), (C.cx - 8.0 + ts * 3.0, C.base - 2.0), (C.cx - 11.0 + ts * 3.0, C.base - 4.0)]
    else:
        p = [hip, (hip[0] + ts * 0.5, hip[1] + 4.0 * u), (C.cx + 4.0 + ts * 2.0, C.base - 4.0), (C.cx + ts, C.base - 2.0), (C.cx - 5.0 + ts * 2.0, C.base - 3.0)]
    r.limb("viper", p, [4.4 * u, 3.8 * u, 3.0 * u, 2.2 * u, 1.0 * u], 1.0)
    for i in range(1, 4):
        q = ((p[i][0] + p[i + 1][0]) / 2, (p[i][1] + p[i + 1][1]) / 2)
        r.dot(PINE, q[0], q[1] - 1.0, 1.5)
        r.dot(RIME, q[0] + 1.0, q[1], 1.5)


def gorgon_torso(C):
    r, u, B = C.r, C.u, C.B
    r.poly("viper", [(B[0] - 4.2 * u, B[1] + 1.0 * u), (B[0] + 4.2 * u, B[1] + 1.0 * u), (B[0] + 3.6 * u, B[1] + 5.4 * u), (B[0] - 3.6 * u, B[1] + 5.4 * u)], 2.2, mode="dome")
    r.ellipse("brass", B[0], B[1] - 2.2 * u, 3.8 * u, 2.0 * u, 2.3, sep=True)  # a golden breast-plate


def gorgon_head(C):
    r, u, H = C.r, C.u, C.H
    jaw = C.P.get("jaw", 0.0)
    gz = C.P.get("gaze", 0)
    r.ellipse("gorgon_skin", *H, 3.4 * u, 3.8 * u, 5.0, sep=True)
    if C.facing == "up":
        return
    if C.front:
        for sx in (-1, 1):
            r.ellipse("coral" if False else "mouth", H[0] + sx * 1.6 * u, H[1] - 0.4 * u, 1.2 * u, 1.0 * u, 5.3, cast=False)
            r.dot(FLAME if gz else EMBER, H[0] + sx * 1.6 * u, H[1] - 0.4 * u, 5.6)
            if gz:
                r.dot(WHITE, H[0] + sx * 1.6 * u, H[1] - 0.4 * u, 5.8)
        r.ellipse("mouth", H[0], H[1] + 2.2 * u, 1.2 * u, (0.4 + 0.9 * jaw) * u, 5.3)
        if jaw > 0.5:
            r.dot(WHITE, H[0] - 0.6 * u, H[1] + 1.8 * u, 5.8)
            r.dot(WHITE, H[0] + 0.6 * u, H[1] + 1.8 * u, 5.8)
    else:
        r.ellipse("mouth", H[0] + 2.0 * u, H[1] - 0.4 * u, 1.2 * u, 1.0 * u, 5.3, cast=False)
        r.dot(FLAME if gz else EMBER, H[0] + 2.0 * u, H[1] - 0.4 * u, 5.6)
        r.ellipse("mouth", H[0] + 2.6 * u, H[1] + 2.2 * u, 1.0 * u, (0.4 + 0.9 * jaw) * u, 5.3)


GORGON = dict(W=32, H=32, base=29, u=1.0, skin="gorgon_skin", dark="gorgon_dark", arm="gorgon_skin", ty=-14.0, trx=4.2, try_=5.4,
              hy0=-18.0, hrx=3.4, hry=3.8, sw=4.8, sy0=-16.0, nolegs=True, hand_ymin=9.0, arm_r=1.4, back=gorgon_back,
              legs=gorgon_legs, torso=gorgon_torso, head=gorgon_head, hgt=24.0)


def gorgon_frame(facing, P):
    return biped(GORGON, facing, P)


def gorgon_poses(anim, facing):
    arms = dict(wh=(2.0, 7.5), oh=(2.0, 7.5))
    if anim == "idle":
        return [dict(arms, ts=-0.6, wr=0.0), dict(arms, ts=0.6, by=0.4, wr=1.0)]
    if anim == "move":
        return [dict(arms, ts=(-1, 0, 1, 0)[i], by=(0, -0.7, 0, -0.7)[i], wr=i) for i in range(4)]
    if anim == "attack":  # Stone Gaze: the head lifts, the eyes flare
        return [dict(wh=(3.5, 4.0), oh=(3.5, 4.0), gaze=1, wr=0.0, hy=-0.6, jaw=0.3), dict(wh=(4.0, 2.0), oh=(4.0, 2.0), gaze=1, wr=1.0, hy=-1.0, jaw=0.5),
                dict(arms, gaze=1, wr=2.0, hy=-0.6), dict(arms, gaze=0, wr=3.0)]
    if anim == "attack2":  # Viper Spit
        return [dict(P, jaw=1.0, wr=i) for i, P in enumerate(bp_attack(1.0, facing, "thrust")[:4])]
    if anim == "death":
        out = bp_death(GORGON, fall=-1.5, dx=13.0, lie=7.0)
        return [dict(P, ts=1.0, wr=i) for i, P in enumerate(out)]
    raise KeyError(anim)


# ================================================================ Jinx Sovereign (48 x 48)
def jinx_back(C):
    r, u, B = C.r, C.u, C.B
    # a high collar of black feathers behind the head and shoulders
    if C.facing != "up":
        r.poly("ab_robe_dark", [(B[0] - 7.0 * u, B[1] - 5.0 * u), (B[0] - 4.0 * u, B[1] - 12.0 * u), (B[0] - 1.0 * u, B[1] - 8.0 * u),
                                (B[0] + 2.0 * u, B[1] - 13.0 * u), (B[0] + 4.0 * u, B[1] - 8.0 * u), (B[0] + 7.0 * u, B[1] - 12.0 * u),
                                (B[0] + 8.0 * u, B[1] - 4.0 * u)], 0.3, mode="dome")


def jinx_legs(C):
    r, u, B = C.r, C.u, C.B
    ts = C.P.get("ts", 0.0)
    pts = [(B[0] - 5.0 * u, B[1] + 3.0 * u), (B[0] + 5.0 * u, B[1] + 3.0 * u), (B[0] + 7.0 * u, C.base - 3.0)]
    for k in range(5):
        pts.append((B[0] + 7.0 * u - k * 3.5 * u + ts * (1 if k % 2 else -1), C.base - 1.0 - (k % 2) * 3.0))
    pts.append((B[0] - 7.0 * u, C.base - 3.0))
    r.poly("ab_robe", pts, 1.0, mode="dome")
    r.line(SOUL_LIGHT, B[0], B[1] + 4.0 * u, B[0] + ts * 0.5, C.base - 4.0, 1.5)


def jinx_torso(C):
    r, u, B = C.r, C.u, C.B
    r.ellipse("brass", B[0], B[1] - 1.0 * u, 3.0 * u, 1.4 * u, 2.4, sep=True) if C.facing == "down" else None
    r.dot(SOUL_LIGHT, B[0] - 2.4 * u, B[1] + 1.0 * u, 2.5)
    r.dot(SOUL_LIGHT, B[0] + 2.8 * u, B[1] + 3.0 * u, 2.5)


def jinx_head(C):
    r, u, H = C.r, C.u, C.H
    eye = C.P.get("eye", 0.0)
    r.ellipse("ab_robe_dark", H[0], H[1] - 0.4 * u, 4.4 * u, 4.6 * u, 4.9, sep=True)  # the hood
    # the crown: five spikes tipped with Rime
    for k, dx in enumerate((-3.2, -1.6, 0.0, 1.6, 3.2)):
        h = (3.4, 4.8, 6.0, 4.8, 3.4)[k]
        r.poly("brass", [(H[0] + dx * u - 0.8, H[1] - 3.6 * u), (H[0] + dx * u + 0.8, H[1] - 3.6 * u), (H[0] + dx * u, H[1] - (3.6 + h) * u)], 5.3, mode="edge")
        r.dot(RIME, H[0] + dx * u, H[1] - (3.6 + h) * u, 5.5)
    if C.facing == "up":
        return
    cx = H[0] + (1.4 * u if C.side else 0.0)
    r.ellipse("mask", cx, H[1] + 0.4 * u, 2.8 * u if not C.side else 2.2 * u, 3.4 * u, 5.4, sep=True)
    r.line(IRON, cx - 1.0 * u, H[1] - 2.6 * u, cx + 0.4 * u, H[1] + 0.6 * u, 5.7)  # the crack
    r.dot(INK, cx - 1.2 * u if not C.side else cx, H[1] + 0.2 * u, 5.7)
    # the Evil Eye, one big iris that opens in the attack
    ex = cx + (0.8 * u if not C.front else 0.0)
    r.ellipse("mouth", ex + (0.0 if not C.front else 0.8 * u), H[1] + 0.2 * u, (1.0 + 0.6 * eye) * u, (1.0 + 0.8 * eye) * u, 5.6, cast=False)
    r.dot(FLAME if eye else EMBER, ex + (0.8 * u if C.front else 0.0), H[1] + 0.2 * u, 5.9)
    r.line(INK, cx - 1.4 * u, H[1] + 2.6 * u, cx + 1.4 * u, H[1] + 2.6 * u, 5.7)


def dice(C):
    """Four loose dice orbiting it: bad luck made visible."""
    r, u, B = C.r, C.u, C.B
    ph = C.P.get("orb", 0.0)
    for i in range(4):
        a = ph + i * math.pi / 2
        x = B[0] + math.cos(a) * 10.0 * u
        y = B[1] - 2.0 * u + math.sin(a) * 3.0 * u - 4.0 * u * (i % 2)
        z = 6.5 if math.sin(a) > 0 else 0.2
        r.poly("die", [(x - 1.8, y - 1.8), (x + 1.8, y - 1.8), (x + 1.8, y + 1.8), (x - 1.8, y + 1.8)], z, mode="dome")
        r.dot(INK, x - 0.6, y - 0.6, z + 0.1)
        r.dot(INK, x + 0.8, y + 0.8, z + 0.1)
        if i % 2 == 0:
            r.dot(INK, x + 0.8, y - 0.6, z + 0.1)
            r.dot(INK, x - 0.6, y + 0.8, z + 0.1)


def jinx_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("ab_robe", hand[0], hand[1], 1.6 * u, 1.5 * u, z + 0.1)
    for k in (-1, 0, 1):
        r.line(RIME, hand[0] + k * 1.0 * u, hand[1] + 1.0 * u, hand[0] + k * 1.3 * u, hand[1] + 3.4 * u, z + 0.2)
    if C.P.get("curse", 0) and kind == "w":
        for i in range(4):
            a = i * 1.7 + C.P.get("orb", 0)
            p = polar((hand[0], hand[1] - 2.0), a, 2.4 + i * 0.4)
            r.dot(SOUL_LIGHT if i % 2 else WHITE, p[0], p[1], 9, force=True)


JINX = dict(W=48, H=48, base=45, u=1.4, skin="ab_robe", dark="ab_robe_dark", arm="ab_robe", ty=-13.6, trx=4.8, try_=5.6, hy0=-21.0,
            hrx=3.8, hry=4.0, sw=5.8, sy0=-17.0, nolegs=True, hand_ymin=11.0, arm_l1=4.4, arm_l2=4.8, arm_r=1.5, back=jinx_back,
            legs=jinx_legs, torso=jinx_torso, head=jinx_head, hand=jinx_hand, front=dice, hgt=24.0)


def jinx_frame(facing, P):
    return biped(JINX, facing, P)


def jinx_poses(anim, facing):
    rest = dict(wh=(2.5, 7.5), oh=(2.5, 7.5))
    if anim == "idle":
        return [dict(rest, ts=-0.6, orb=0.0), dict(rest, ts=0.6, by=-0.7, orb=0.4)]
    if anim == "move":
        return [dict(rest, ts=(-1, 0, 1, 0)[i], by=(0, -0.9, 0, -0.9)[i], orb=0.5 * i) for i in range(4)]
    if anim == "attack":  # Ill Fortune
        return [dict(P, orb=0.5 * i, curse=1 if i < 3 else 0, ts=(-0.6, 0.6, -0.6, 0.6)[i]) for i, P in enumerate(bp_attack(1.4, facing, "cast", lean=0.5)[:4])]
    if anim == "attack2":  # Evil Eye: the eye opens, the hand points
        return [dict(wh=(3.0, 1.0), oh=(1.5, 6.0), eye=0.3, orb=0.0), dict(wh=(4.0, -1.0), oh=(1.5, 6.0), eye=1.0, orb=0.5, hy=-0.8),
                dict(wh=(5.0, 0.0), oh=(1.5, 6.0), eye=1.0, orb=1.0), dict(wh=(2.5, 5.0), oh=(1.5, 7.0), eye=0.4, orb=1.5)]
    if anim == "death":
        out = bp_death(JINX, fall=-1.5, dx=17.0, lie=12.0)
        return [dict(P, ts=1.0, orb=0.7 * i) for i, P in enumerate(out)]
    raise KeyError(anim)


# ================================================================ Aegis Wisp (32 x 32)
def aegis_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: hover, halo (1 intact, 0 broken), spin (ring phase), charge (0..1), flare (0..1 the dome), blink, shrink."""
    r = Rig(32, 32, pivot=(16.0, 29.0))
    hv = P.get("hover", 0.0)
    halo = P.get("halo", 1.0)
    spin = P.get("spin", 0.0)
    charge = P.get("charge", 0.0)
    flare = P.get("flare", 0.0)
    shrink = P.get("shrink", 0.0)
    cx, cy = 16.0, 16.0 - hv + shrink * 6.0
    rr = (6.0 - shrink * 3.5) + charge * 0.8
    # the ward ring: three plates turning round the orb, dark when broken
    ring_c = (WHITE, RIME, ICE) if halo > 0.5 else (STEEL, SLATE, SLATE)
    n = 12
    for i in range(n):
        a = spin + i * math.tau / n
        x = cx + math.cos(a) * (11.0 + flare * 2.0 - shrink * 4.0)
        y = cy + math.sin(a) * (4.2 + flare * 1.0)
        front_ = math.sin(a) > 0
        if halo < 0.5 and i % 3 == 0:
            continue  # the broken ring has gaps
        col = ring_c[0] if i % 4 == 0 else ring_c[1] if i % 2 == 0 else ring_c[2]
        z = 6.0 if front_ else 0.3
        r.dot(col, x, y, z, force=True)
        r.dot(col, x + 1, y, z, force=True) if i % 4 == 0 else None
    r.ellipse("orb", cx, cy, rr, rr, 2.0, sep=True)
    r.ellipse("orb", cx, cy, rr * 0.6, rr * 0.6, 2.4, cast=False)
    if facing != "up":
        ex = cx + (1.4 if facing == "side" else 0.0)
        if P.get("blink"):
            r.line(DEEP, ex - 2.0, cy, ex + 2.0, cy, 3.0)
        else:
            r.ellipse("slime_core" if False else "shade_dark_eye", ex, cy, 2.0, 1.6, 3.0, cast=False)
            r.dot(WHITE, ex - 0.4, cy - 0.4, 3.2)
    else:
        r.dot(WHITE, cx - 1.0, cy - 1.0, 3.0)
    # sparks off the orb when charging
    for i in range(int(charge * 6)):
        a = i * 1.9 + spin
        p = polar((cx, cy), a, rr + 2.0 + i * 0.6)
        r.dot(WHITE if i % 2 else RIME, p[0], p[1], 9, force=True)
    return r.render()


M["shade_dark_eye"] = Mat([INK, DEEP, SLATE, STEEL], 1, lit=0.7, mid=0.0)


def aegis_poses(anim, facing):
    if anim == "idle":
        return [dict(hover=0.0, spin=0.0), dict(hover=1.0, spin=0.5, blink=0)]
    if anim == "move":
        return [dict(hover=(0.0, 1.0, 0.0, 1.0)[i], spin=0.5 * i) for i in range(4)]
    if anim == "attack":  # Mote Lance: the orb brightens, then fires
        return [dict(hover=0.5, spin=0.0, charge=0.5), dict(hover=1.0, spin=0.8, charge=1.0), dict(hover=0.0, spin=1.6, charge=0.2),
                dict(hover=0.5, spin=2.4, charge=0.0)]
    if anim == "attack2":  # Aegis Dome: the ring flares wide
        return [dict(hover=0.5, spin=0.0, flare=0.4), dict(hover=1.0, spin=0.8, flare=1.0), dict(hover=1.0, spin=1.6, flare=1.0), dict(hover=0.5, spin=2.4, flare=0.5)]
    if anim == "death":
        return [dict(hover=1.0, halo=0.0, spin=0.0, blink=1), dict(hover=0.0, halo=0.0, spin=0.6, shrink=0.3), dict(hover=-1.0, halo=0.0, spin=1.2, shrink=0.6, charge=0.8),
                dict(hover=-2.0, halo=0.0, spin=1.8, shrink=1.0, charge=1.0)]
    raise KeyError(anim)


# ================================================================ Wailwing (48 x 48)
def wing(r, sh, sx, f, L, z, mat_, side=False, n=5):
    """A fan of flight feathers from the shoulder sh. f: -1 beaten down .. +1 raised."""
    th = (math.pi + 0.1 + 0.9 * f) if side else ((0.0 if sx > 0 else math.pi) - sx * 1.0 * f)
    for k in range(n):
        spread = (k - (n - 1) / 2) * (0.2 if not side else 0.17)
        a = th + (spread * (1 if sx > 0 else -1) if not side else spread)
        ln = L * (1.0 - 0.06 * abs(k - 1.5))
        tip = polar(sh, a, ln)
        nx, ny = -math.sin(a), math.cos(a)
        r.poly(mat_, [(sh[0] + nx * 2.2, sh[1] + ny * 2.2), tip, (sh[0] - nx * 2.2, sh[1] - ny * 2.2)], z + k * 0.01, mode="edge", sep=(k == 0))
    r.ellipse(mat_, sh[0], sh[1], 3.2, 2.6, z + 0.2)


def wail_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: hover (px up), f (wing beat -1..1), tuck (0..1 wings folded for the stoop), head (dx, dy), mouth (0..1), wail (0..1), rot/off."""
    r = Rig(48, 48, pivot=(24.0, 44.0))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    hv = P.get("hover", 0.0)
    f = P.get("f", 0.0)
    tuck = P.get("tuck", 0.0)
    hx, hy = P.get("head", (0.0, 0.0))
    mouth = P.get("mouth", 0.0)
    wl = P.get("wail", 0.0)
    side = facing == "side"
    front = facing == "down"
    cx, cy = 24.0 + P.get("bx", 0.0), 26.0 - hv
    L = 17.0 * (1.0 - 0.45 * tuck)
    if side:
        cx -= 1.0
        # far wing (behind), talons, tail, body, near wing, head
        wing(r, (cx - 1.0, cy - 4.0), -1, f * 0.8, L * 0.9, 0.3, "feather_dark", side=True)
        for dx in (-1.5, 2.5):
            r.limb("man" if False else "wood_dark", [(cx + dx, cy + 7.0), (cx + dx + 1.0, cy + 11.0 - hv * 0.2), (cx + dx + 3.0 - tuck * 1.0, cy + 13.0)], [1.2, 1.0, 0.8], 0.8)
            r.line(BARK, cx + dx + 3.0, cy + 13.0, cx + dx + 6.0, cy + 14.0, 0.9)
            r.line(BARK, cx + dx + 3.0, cy + 13.0, cx + dx + 5.0, cy + 15.0, 0.9)
        r.poly("feather", [(cx - 6.0, cy + 2.0), (cx - 15.0, cy + 6.0), (cx - 13.0, cy + 9.0), (cx - 5.0, cy + 6.0)], 0.9, mode="edge")
        r.ellipse("feather", cx, cy, 8.0, 8.4, 2.0, a=-0.3, sep=True)
        r.ellipse("belly", cx + 2.0, cy + 3.0, 4.8, 4.8, 2.1)
        wing(r, (cx, cy - 4.0), 1, f, L, 3.0, "feather", side=True)
        H = (cx + 9.0 + hx, cy - 8.0 + hy)
        r.limb("feather", [(cx + 3.0, cy - 4.0), (cx + 6.0 + hx * 0.5, cy - 6.0 + hy * 0.5), H], [3.2, 2.6, 2.2], 2.4)
        # a man's face on a bird's neck, in a wild mane
        r.ellipse("feather_dark", H[0] - 1.5, H[1] - 1.0, 4.4, 4.4, 4.0)
        r.ellipse("man", H[0] + 1.0, H[1] + 0.4, 3.4, 3.8, 5.0, sep=True)
        r.dot(INK, H[0] + 2.6, H[1] - 0.6, 5.5)
        r.dot(FLAME, H[0] + 2.6, H[1] - 1.0, 5.6) if False else None
        r.ellipse("mouth", H[0] + 3.2, H[1] + 2.0, 0.9 + 0.4 * mouth, 0.6 + 1.8 * mouth, 5.4)
        r.line(BARK, H[0] + 1.4, H[1] - 1.8, H[0] + 3.6, H[1] - 1.4, 5.5)
        if wl > 0:
            for k in range(3):
                for a in (-0.7, -0.35, 0.0, 0.35, 0.7):
                    p = polar((H[0] + 4.0, H[1] + 2.0), a, 4.0 + k * 3.5 * wl + 2.0)
                    r.dot(SOUL_LIGHT if k % 2 == 0 else SOUL_DARK, p[0], p[1], 9, force=True)
    else:
        # wings spread wide to the sides; talons below the body
        zs = 0.3 if not front else 0.5
        for sx in (-1, 1):
            wing(r, (cx + sx * 4.0, cy - 3.0), sx, f, L, zs + (0.0 if front else 3.0), "feather" if not front else "feather_dark")
        for dx in (-2.5, 2.5):
            r.limb("wood_dark", [(cx + dx, cy + 7.0), (cx + dx, cy + 11.0), (cx + dx + (1 if dx > 0 else -1), cy + 13.0 + tuck)], [1.2, 1.0, 0.8], 0.8)
            for k in (-1, 0, 1):
                r.line(BARK, cx + dx + (1 if dx > 0 else -1), cy + 13.0 + tuck, cx + dx + (1 if dx > 0 else -1) + k * 1.4, cy + 15.5 + tuck, 0.9)
        if not front:
            r.poly("feather", [(cx - 4.0, cy + 6.0), (cx - 5.0, cy + 15.0), (cx, cy + 12.0), (cx + 5.0, cy + 15.0), (cx + 4.0, cy + 6.0)], 2.0, mode="edge")
        r.ellipse("feather", cx, cy, 7.4, 9.0, 2.0, sep=True)
        if front:
            r.ellipse("belly", cx, cy + 2.4, 4.6, 5.4, 2.1)
            for k in range(3):
                r.line(STEEL, cx - 3.0 + k * 3.0, cy + 1.0, cx - 3.0 + k * 3.0, cy + 6.0, 2.2)
            H = (cx + hx, cy - 9.0 + hy)
            r.ellipse("feather_dark", H[0], H[1] - 1.0, 6.0, 5.4, 4.0)
            r.ellipse("man", H[0], H[1] + 0.4, 3.6, 4.2, 5.0, sep=True)
            r.dot(WHITE, H[0] - 1.6, H[1] - 0.6, 5.4)
            r.dot(WHITE, H[0] + 1.6, H[1] - 0.6, 5.4)
            r.dot(INK, H[0] - 1.6, H[1] - 0.2, 5.6)
            r.dot(INK, H[0] + 1.6, H[1] - 0.2, 5.6)
            r.line(BARK, H[0] - 2.8, H[1] - 1.8, H[0] - 0.8, H[1] - 1.2, 5.5)
            r.line(BARK, H[0] + 2.8, H[1] - 1.8, H[0] + 0.8, H[1] - 1.2, 5.5)
            r.ellipse("mouth", H[0], H[1] + 2.6, 1.0 + 0.6 * mouth, 0.6 + 1.8 * mouth, 5.4)
            if wl > 0:
                for k in range(3):
                    for a in (-0.8, -0.4, 0.0, 0.4, 0.8):
                        p = polar((H[0], H[1] + 3.0), math.pi / 2 + a, 4.0 + k * 3.0 * wl + 2.0)
                        r.dot(SOUL_LIGHT if k % 2 == 0 else SOUL_DARK, p[0], p[1], 9, force=True)
        else:
            H = (cx + hx, cy - 9.0 + hy)
            r.ellipse("feather_dark", H[0], H[1], 5.0, 4.6, 4.0, sep=True)
            for k in range(3):
                r.line(STEEL, cx - 3.0 + k * 3.0, cy - 3.0, cx - 3.0 + k * 3.0, cy + 5.0, 2.2)
    return r.render()


M["belly"] = M.get("belly") or Mat([SLATE, STEEL, ICE, RIME, WHITE], 3, lit=0.6, mid=0.1, hi=0.95)


def wail_poses(anim, facing):
    side = facing == "side"
    if anim == "idle":
        return [dict(hover=0.0, f=0.2), dict(hover=1.0, f=-0.4)]
    if anim == "move":
        return [dict(hover=0.0, f=1.0), dict(hover=1.0, f=0.0), dict(hover=2.0, f=-1.0), dict(hover=1.0, f=0.0)]
    if anim == "attack":  # Stoop: wings thrown up (held), then folded in a dive, talons first
        return [dict(hover=3.0, f=1.0, mouth=0.3, head=(-1 if side else 0, 1)), dict(hover=4.0, f=1.0, tuck=0.2, mouth=0.4),
                dict(hover=-3.0, f=-0.2, tuck=1.0, head=(2 if side else 0, 2), mouth=0.8, bx=2.0 if side else 0),
                dict(hover=0.0, f=0.3, tuck=0.4, mouth=0.2)]
    if anim == "attack2":  # Wasting Wail: head flung back, mouth wide, rings
        return [dict(hover=1.0, f=0.4, mouth=0.4, head=(-1 if side else 0, 1)), dict(hover=2.0, f=0.6, mouth=1.0, head=(-1 if side else 0, 0), wail=0.2),
                dict(hover=2.0, f=0.6, mouth=1.0, wail=0.6), dict(hover=1.0, f=0.4, mouth=0.8, wail=1.0)]
    if anim == "death":
        return [dict(hover=2.0, f=1.0, mouth=1.0), dict(hover=0.0, f=0.4, mouth=1.0, rot=-0.2 if False else 0.0, tuck=0.5),
                dict(hover=-3.0, f=-0.6, tuck=0.9, head=(0, 3)), dict(hover=-5.0, f=-1.0, tuck=1.0, head=(0, 4), mouth=0.2)]
    raise KeyError(anim)


# ================================================================ effects
def fx_dome() -> tuple:
    """Aegis Dome: a ward of 32 px radius (64 x 64): a bright rim and drifting motes, 4 frames."""
    frames = []
    g = pixel.rng(55)
    pts = [(g.random() * math.tau, math.sqrt(g.random()) * 28) for _ in range(18)]
    for i in range(4):
        im = pixel.canvas(64, 64)
        yy, xx = np.mgrid[0:64, 0:64]
        d = np.sqrt((xx + 0.5 - 32) ** 2 + (yy + 0.5 - 32) ** 2)
        im[(d <= 31.5) & (d > 29.5)] = ICE if i % 2 == 0 else RIME
        ring = (d <= 29.5) & (d > 28.5)
        im[ring & (((xx + yy + i * 3) % 6) < 2)] = WHITE
        # hexagon ward cells, faint
        for k, (a, rr) in enumerate(pts):
            x, y = int(32 + math.cos(a + i * 0.1) * rr), int(32 + math.sin(a + i * 0.1) * rr)
            pixel.px(im, x, y, RIME if k % 3 else WHITE)
        frames.append(im)
    return style.strip(frames), (64, 64), 8, True, (32, 32)


def fx_lance() -> tuple:
    """Mote Lance: a thin white lance pointing right, 40 x 8, 4 frames."""
    frames = []
    for i in range(4):
        im = pixel.canvas(40, 8)
        pixel.rect(im, 6, 3, 34, 5, WHITE)
        pixel.rect(im, 2, 3, 6, 5, RIME)
        pixel.px(im, 34, 3, RIME), pixel.px(im, 35, 3, ICE), pixel.px(im, 35, 4, ICE), pixel.px(im, 36, 4, ICE)
        for k in range(6):
            pixel.px(im, 4 + k * 5 + (i % 2) * 2, 2 + (k % 2) * 4, ICE)
        frames.append(pixel.outline(im, INK))
    return style.strip(frames), (40, 8), 14, True, (4, 4)


def fx_wail() -> tuple:
    """Wasting Wail: ring arcs of Soul colour spreading in a 90 degree cone to the right (80 x 80), 5 frames."""
    frames = []
    for i in range(5):
        im = pixel.canvas(80, 80)
        for k in range(3):
            rad = 10 + i * 12 + k * 8
            if rad > 78:
                continue
            for t in range(-45, 46, 1):
                a = math.radians(t)
                x, y = int(2 + math.cos(a) * rad), int(40 + math.sin(a) * rad)
                if 0 <= x < 80 and 0 <= y < 80:
                    pixel.px(im, x, y, SOUL_LIGHT if k == 0 else SOUL_DARK)
                    if t % 6 == 0:
                        pixel.px(im, x, y, WHITE if k == 0 else SOUL_LIGHT)
        frames.append(im)
    return style.strip(frames), (80, 80), 10, False, (2, 40)


def fx_spit() -> tuple:
    frames = []
    for i in range(4):
        im = pixel.canvas(14, 14)
        pixel.paint_mask(im, pixel.disc_mask(14, 14, 7, 7, 4.4 - (i % 2) * 0.6), PINE)
        pixel.paint_mask(im, pixel.disc_mask(14, 14, 6.5, 6.5, 3.0), GOBLIN)
        pixel.paint_mask(im, pixel.disc_mask(14, 14, 6, 6, 1.4), VENOM)
        frames.append(pixel.outline(im, INK))
    return style.strip(frames), (14, 14), 12, True, (7, 7)


def build() -> None:
    cs = [
        Creature("slime", 24, 24, 21, slime_frame, slime_poses),
        Creature("slime_copy", 24, 24, 21, slime_copy_frame, slime_poses),
        Creature("gorgon", 32, 32, 28, gorgon_frame, gorgon_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("wailwing", 48, 48, 44, wail_frame, wail_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("aegis_wisp", 32, 32, 28, aegis_frame, aegis_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("jinx_sovereign", 48, 48, 44, jinx_frame, jinx_poses, ("idle", "move", "attack", "attack2", "death")),
    ]
    fx = {"aegis_wisp_dome": fx_dome(), "aegis_wisp_lance": fx_lance(), "wailwing_wail": fx_wail(), "gorgon_viper_spit": fx_spit()}
    build_family("aberrations", cs, fx)


if __name__ == "__main__":
    build()
