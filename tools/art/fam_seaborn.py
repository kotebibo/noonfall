"""Seaborn: Siren Queen, Rotgull Serpent, Tide Broker, Squallmaw, Trench Colossus and the Brinefather.

    python tools/art/build_all.py fam_seaborn

Monsters of the Saltdeep. A cool family: Deep, Slate and Steel hides with Ice and Rime foam, Pine and
Goblin weed and scale, Brick coral, and Flame eyes. The Queen and the Broker use the biped plan
(famkit.biped); the Colossus is a biped waist-deep in a ring of water; the Serpent, Squallmaw and
Brinefather are built as chains of capsules. Writes game/assets/sprites/monster/<id>_<anim>.png,
fx/<id>_<effect>.png, tools/art/manifests/fam_seaborn.json and tools/art/sheets/fam_seaborn.png.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from famkit import (Creature, M, Mat, Rig, bp_attack, bp_death, bp_move, biped, build_family, fit_len, ik, lerp,
                    polar)
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RIME, SLATE,
                   SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

M.update({
    "sea": Mat([DEEP, SLATE, STEEL, ICE, RIME], 2, lit=0.55, mid=0.05, hi=0.95),
    "sea_dark": Mat([DEEP, SLATE, STEEL, ICE, RIME], 1, lit=0.7, mid=0.0),
    "sea_deep": Mat([INK, DEEP, SLATE, STEEL, ICE], 1, lit=0.6, mid=0.0, hi=0.95),
    "belly": Mat([SLATE, STEEL, ICE, RIME, WHITE], 3, lit=0.6, mid=0.1, hi=0.95),
    "weed": Mat([DEEP, PINE, GOBLIN, VENOM], 1, lit=0.62, mid=0.05),
    "weed_lt": Mat([DEEP, PINE, GOBLIN, VENOM], 2, lit=0.68, mid=0.05),
    "coral": Mat([MAROON, BRICK, EMBER, FLAME], 1, lit=0.62, mid=0.05),
    "siren": Mat([SLATE, STEEL, ICE, RIME, WHITE], 2, lit=0.6, mid=0.1, hi=0.95),
    "siren_dark": Mat([SLATE, STEEL, ICE, RIME, WHITE], 1, lit=0.7, mid=0.0),
    "paper": Mat([LEATHER, TAN, FAIR, RIME], 2, lit=0.6, mid=0.1),
    "se_gold": Mat([BARK, LEATHER, TAN, FAIR], 2, lit=0.55, mid=0.05),
    "se_iron": Mat([INK, DEEP, SLATE, STEEL, IRON], 2, lit=0.55, mid=0.0, hi=0.9),
})


def chain(r: Rig, m, pts, radii, z, sep=False):
    r.limb(m, pts, radii, z, sep=sep)


def waterline(r: Rig, cy: float, half: float, cx: float, z: float = 9.0, phase: int = 0, rows: int = 2):
    """A ring of ripples at the waterline: Slate with Ice and Rime crests, drawn as fixed pixels."""
    n = int(half * 2)
    for i in range(n):
        x = cx - half + i
        dx = (x - cx) / half
        y = cy + (1.0 - dx * dx) ** 0.5 * 1.6 * 0 + (1 if (i + phase) % 4 < 2 else 0)
        col = RIME if (i + phase) % 6 == 0 else ICE if (i + phase) % 3 == 0 else STEEL
        r.dot(col, x, y, z, force=True)
        if rows > 1 and (i + phase) % 5 == 2:
            r.dot(SLATE, x, y + 1.5, z, force=True)


# ================================================================ Siren Queen (32 x 32)
def siren_back(C):
    r, u, H, B = C.r, C.u, C.H, C.B
    sway = C.P.get("ts", 0.0)
    # long weed-green hair falling behind her
    if C.facing == "down":
        r.poly("weed", [(H[0] - 4.6 * u, H[1] - 1.0 * u), (H[0] + 4.6 * u, H[1] - 1.0 * u), (H[0] + 6.0 * u, B[1] + 5.0 * u),
                        (H[0] + 3.0 * u + sway, B[1] + 8.0 * u), (H[0] - 3.0 * u + sway, B[1] + 7.0 * u), (H[0] - 6.0 * u, B[1] + 5.0 * u)],
               0.3, mode="dome")
    elif C.facing == "side":
        r.poly("weed", [(H[0] - 1.0 * u, H[1] - 3.0 * u), (H[0] + 2.0 * u, H[1] - 3.0 * u), (H[0] - 2.0 * u, B[1] + 3.0 * u),
                        (H[0] - 7.0 * u + sway, B[1] + 9.0 * u), (H[0] - 5.0 * u, B[1] + 2.0 * u), (H[0] - 5.0 * u, H[1])],
               0.3, mode="dome")
    else:
        r.poly("weed", [(H[0] - 4.2 * u, H[1] - 2.0 * u), (H[0] + 4.2 * u, H[1] - 2.0 * u), (H[0] + 5.0 * u, B[1] + 6.0 * u),
                        (H[0] + 2.0 * u + sway, B[1] + 9.0 * u), (H[0] - 2.0 * u + sway, B[1] + 8.0 * u), (H[0] - 5.0 * u, B[1] + 6.0 * u)],
               2.6, mode="dome", sep=True)


def siren_legs(C):
    """No legs: a scaled fish tail that curls and ends in a fan."""
    r, u, B = C.r, C.u, C.B
    ts = C.P.get("ts", 0.0)
    hip = (B[0], B[1] + 4.0 * u)
    if C.side:
        p = [hip, (hip[0] - 1.0 * u, hip[1] + 5.0 * u), (C.cx - 4.0 * u + ts * 2.0, C.base - 5.0), (C.cx - 7.0 * u + ts * 3.5, C.base - 2.0)]
    else:
        p = [hip, (hip[0] + ts * 0.6, hip[1] + 5.0 * u), (C.cx + ts * 3.0, C.base - 6.0), (C.cx + 2.0 + ts * 4.0, C.base - 2.5)]
    r.limb("weed", p, [4.4 * u, 3.8 * u, 2.6 * u, 1.4 * u], 1.0)
    # a pale belly stripe and the fan
    e = p[-1]
    if C.side:
        r.poly("weed_lt", [(e[0], e[1]), (e[0] - 5.0, e[1] - 4.0), (e[0] - 4.0, e[1] + 0.5), (e[0] - 5.0, e[1] + 3.0)], 1.2, mode="edge")
    else:
        r.poly("weed_lt", [(e[0], e[1] - 0.5), (e[0] - 5.0, e[1] + 2.0), (e[0] - 3.0, e[1] + 0.5), (e[0] - 0.4, e[1] + 3.0),
                           (e[0] + 3.0, e[1] + 0.5), (e[0] + 5.0, e[1] + 2.0)], 1.2, mode="edge")
    for k in range(3):
        q = lerp_pt3(p, 0.25 + 0.2 * k)
        r.dot(VENOM, q[0] + 0.5, q[1], 1.5)
        r.dot(PINE, q[0] - 1.0, q[1] + 1.0, 1.5)


def lerp_pt3(p, t):
    i = min(int(t * (len(p) - 1)), len(p) - 2)
    f = t * (len(p) - 1) - i
    return (p[i][0] + (p[i + 1][0] - p[i][0]) * f, p[i][1] + (p[i + 1][1] - p[i][1]) * f)


def siren_torso(C):
    r, u, B = C.r, C.u, C.B
    # shell bodice
    r.ellipse("coral", B[0], B[1] - 1.8 * u, 4.4 * u, 2.4 * u, 2.2, sep=True)
    r.dot(FAIR, B[0] - 1.2 * u, B[1] - 2.4 * u, 2.5)
    r.dot(FAIR, B[0] + 1.6 * u, B[1] - 2.4 * u, 2.5)
    r.poly("weed", [(B[0] - 4.0 * u, B[1] + 2.0 * u), (B[0] + 4.0 * u, B[1] + 2.0 * u), (B[0] + 3.4 * u, B[1] + 5.8 * u),
                    (B[0] - 3.4 * u, B[1] + 5.8 * u)], 2.2, mode="dome")


def siren_head(C):
    r, u, H = C.r, C.u, C.H
    jaw = C.P.get("jaw", 0.0)
    r.ellipse("siren", *H, 3.6 * u, 3.9 * u, 5.0, sep=True)
    # a crown of coral spikes
    for k, dx in enumerate((-2.8, -1.0, 1.0, 2.8)):
        r.poly("coral", [(H[0] + dx * u - 0.9, H[1] - 3.0 * u), (H[0] + dx * u + 0.9, H[1] - 3.0 * u),
                         (H[0] + dx * u * 1.3, H[1] - (5.4 + (k % 2)) * u)], 5.3, mode="edge")
    if C.facing == "up":
        return
    if C.front:
        r.ellipse("weed", H[0], H[1] - 2.4 * u, 3.8 * u, 1.4 * u, 5.15)
        r.dot(FLAME, H[0] - 1.6 * u, H[1] - 0.2 * u, 5.6)
        r.dot(FLAME, H[0] + 1.6 * u, H[1] - 0.2 * u, 5.6)
        r.ellipse("mouth", H[0], H[1] + 2.0 * u, (1.0 + 0.5 * jaw) * u, (0.5 + 0.9 * jaw) * u, 5.4)
    else:
        r.ellipse("weed", H[0] - 0.6 * u, H[1] - 2.4 * u, 3.2 * u, 1.4 * u, 5.15)
        r.dot(FLAME, H[0] + 1.8 * u, H[1] - 0.2 * u, 5.6)
        r.ellipse("mouth", H[0] + 2.4 * u, H[1] + 2.0 * u, (0.8 + 0.4 * jaw) * u, (0.5 + 0.9 * jaw) * u, 5.4)
    for k in range(int(C.P.get("song", 0))):  # the song, as arcs of Ice
        rad = 6 + k * 3
        for a in (-0.5, 0.0, 0.5):
            p = polar((H[0] + (2.4 * u if C.side else 0), H[1] + 2.0 * u), a + (0.0 if C.side else math.pi / 2), rad)
            r.dot(ICE if k % 2 == 0 else RIME, p[0], p[1], 9, force=True)


SIREN = dict(W=32, H=32, base=29, u=1.0, skin="siren", dark="siren_dark", arm="siren", ty=-14.0, trx=4.0, try_=5.4, hy0=-20.5,
             hrx=3.6, hry=3.9, sw=4.8, sy0=-17.2, nolegs=True, hand_ymin=9.0, arm_l1=4.2, arm_l2=4.2, arm_r=1.4,
             back=siren_back, legs=siren_legs, torso=siren_torso, head=siren_head, hgt=24.0)


def siren_frame(facing, P):
    return biped(SIREN, facing, P)


def siren_poses(anim, facing):
    arms = dict(wh=(2.0, 7.5), oh=(2.0, 7.5))
    if anim == "idle":
        return [dict(arms, ts=-0.6), dict(arms, ts=0.6, by=0.5, hy=0.3)]
    if anim == "move":  # swims along: the tail beats and the body bobs
        return [dict(arms, ts=-1.0, by=0.0), dict(arms, ts=0.0, by=-0.8), dict(arms, ts=1.0, by=0.0), dict(arms, ts=0.0, by=-0.8)]
    if anim == "attack":  # Siren Song: arms wide, mouth open
        return [dict(P, jaw=1.0, ts=t, song=s) for P, t, s in zip(bp_attack(1.0, facing, "cast")[:4], (-0.5, 0.5, -0.5, 0.5), (0, 1, 2, 1))]
    if anim == "attack2":  # Drowning Hymn: both hands thrust down at the target
        out = []
        for i, P in enumerate(bp_attack(1.0, facing, "thrust")[:4]):
            P = dict(P)
            P["oh"] = P["wh"]
            P.update(jaw=0.7, ts=(-0.4, 0.4, -0.4, 0.4)[i], song=(0, 0, 1, 1)[i])
            out.append(P)
        return out
    if anim == "death":
        return [dict(P, ts=(0.5, 1.0, 1.0, 0.5)[i]) for i, P in enumerate(bp_death(SIREN, fall=-1.5, dx=13.0, lie=9.0))]
    raise KeyError(anim)


# ================================================================ Tide Broker (32 x 32)
def broker_back(C):
    r, u, B = C.r, C.u, C.B
    r.poly("weed", [(B[0] - 5.0 * u, B[1] - 1.0 * u), (B[0] + 5.0 * u, B[1] - 1.0 * u), (B[0] + 6.4 * u, C.base - 1.0),
                    (B[0] + 2.0 * u, C.base - 3.0), (B[0] - 2.0 * u, C.base - 0.4), (B[0] - 6.4 * u, C.base - 1.0)], 0.4, mode="dome")


def broker_torso(C):
    r, u, B = C.r, C.u, C.B
    r.poly("weed_lt", [(B[0] - 4.8 * u, B[1] - 4.6 * u), (B[0] + 4.8 * u, B[1] - 4.6 * u), (B[0] + 4.2 * u, B[1] + 5.6 * u),
                       (B[0] - 4.2 * u, B[1] + 5.6 * u)], 2.2, mode="dome")
    if C.facing == "down":
        for k in range(3):
            r.dot(TAN, B[0], B[1] - 2.0 * u + k * 2.4 * u, 2.5)
    for dx, dy in ((-3.0, -3.0), (3.2, 0.0), (-2.4, 3.4), (2.6, 4.0)):  # barnacles
        r.dot(RIME, B[0] + dx * u * (0.7 if C.side else 1.0), B[1] + dy * u, 2.6)
    r.poly("rock_dark" if False else "sea_dark", [(B[0] - 5.0 * u, B[1] - 4.8 * u), (B[0] + 5.0 * u, B[1] - 4.8 * u),
                                                   (B[0] + 3.0 * u, B[1] - 3.0 * u), (B[0] - 3.0 * u, B[1] - 3.0 * u)], 2.3, mode="edge")  # collar


def broker_head(C):
    r, u, H = C.r, C.u, C.H
    jaw = C.P.get("jaw", 0.0)
    r.ellipse("belly", *H, 4.2 * u, 3.6 * u, 5.0, sep=True)
    # a tall sea-green hat
    r.poly("weed", [(H[0] - 5.0 * u, H[1] - 2.6 * u), (H[0] + 5.0 * u, H[1] - 2.6 * u), (H[0] + 3.0 * u, H[1] - 7.0 * u),
                    (H[0] - 3.0 * u, H[1] - 7.0 * u)], 5.3, mode="dome", sep=True)
    r.line(TAN, H[0] - 3.4 * u, H[1] - 3.6 * u, H[0] + 3.4 * u, H[1] - 3.6 * u, 5.5)
    if C.facing == "up":
        return
    if C.front:
        for sx in (-1, 1):
            r.ellipse("belly", H[0] + sx * 2.4 * u, H[1] - 1.0 * u, 1.6 * u, 1.6 * u, 5.2, sep=True)
            r.dot(WHITE, H[0] + sx * 2.4 * u, H[1] - 1.0 * u, 5.5)
            r.dot(INK, H[0] + sx * 2.4 * u + 0.3, H[1] - 0.6 * u, 5.6)
        r.line(DEEP, H[0] - 2.6 * u, H[1] + 1.6 * u, H[0] + 2.6 * u, H[1] + 1.6 * u, 5.4)
        r.ellipse("mouth", H[0], H[1] + 2.0 * u, 2.2 * u, (0.4 + 0.8 * jaw) * u, 5.4)
        r.dot(RIME, H[0] - 1.2 * u, H[1] + 1.8 * u, 5.7)
        r.dot(RIME, H[0] + 1.2 * u, H[1] + 1.8 * u, 5.7)
    else:
        r.ellipse("belly", H[0] + 2.8 * u, H[1] - 1.0 * u, 1.8 * u, 1.8 * u, 5.2, sep=True)
        r.dot(WHITE, H[0] + 3.0 * u, H[1] - 1.0 * u, 5.5)
        r.dot(INK, H[0] + 3.4 * u, H[1] - 0.8 * u, 5.6)
        r.line(DEEP, H[0] + 0.8 * u, H[1] + 1.8 * u, H[0] + 4.0 * u, H[1] + 1.8 * u, 5.4)
        r.ellipse("mouth", H[0] + 3.2 * u, H[1] + 2.2 * u, 1.6 * u, (0.4 + 0.8 * jaw) * u, 5.4)


def broker_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("belly", hand[0], hand[1], 1.6 * u, 1.5 * u, z + 0.1)
    un = C.P.get("scroll", 0.0)
    if kind == "w":
        # the contract: a rolled paper, unrolled in Unfair Terms
        if un > 0:
            r.poly("paper", [(hand[0] - 5.0, hand[1] - 9.0), (hand[0] + 5.0, hand[1] - 9.0), (hand[0] + 5.0, hand[1] - 1.0), (hand[0] - 5.0, hand[1] - 1.0)],
                   z + 0.4, mode="dome", sep=True)
            for k in range(3):
                r.line(BARK, hand[0] - 3.4, hand[1] - 7.4 + k * 2.2, hand[0] + 3.4, hand[1] - 7.4 + k * 2.2, z + 0.5)
            r.dot(BRICK, hand[0] + 3.0, hand[1] - 2.4, z + 0.6)
        else:
            r.capsule("paper", hand[0] - 3.0, hand[1] - 2.0, hand[0] + 3.0, hand[1] - 3.0, 1.4, 1.4, z + 0.3)
            r.dot(BRICK, hand[0], hand[1] - 2.4, z + 0.5)


BROKER = dict(W=32, H=32, base=29, u=1.0, skin="belly", dark="sea_dark", arm="weed_lt", legmat="sea_dark", ty=-13.0, trx=4.6,
              try_=5.2, hy0=-20.0, sw=5.4, sy0=-16.0, leg_r=1.5, hand_ymin=11.0, back=broker_back, torso=broker_torso,
              head=broker_head, hand=broker_hand, hgt=24.0)


def broker_frame(facing, P):
    return biped(BROKER, facing, P)


def broker_poses(anim, facing):
    if anim == "idle":
        return [dict(wh=(1.0, 6.0), oh=(1.0, 8.0)), dict(by=0.5, wh=(1.0, 6.4), oh=(1.0, 8.0))]
    if anim == "move":
        return [dict(P, wh=(1.0, 6.0)) for P in bp_move(1.0, facing, 1.5, 1.1, arms=0.3)]
    if anim == "attack":  # Collection: the open hand, then the grab
        return [dict(P, jaw=1.0) for P in bp_attack(1.0, facing, "cast")[:4]]
    if anim == "attack2":  # Unfair Terms: the contract held up and unrolled
        return [dict(wh=(2.5, -5.0), oh=(2.5, 5.0), scroll=0.0, jaw=0.5), dict(wh=(2.0, -6.0), oh=(2.0, 4.0), scroll=1.0, jaw=1.0, hy=-0.6),
                dict(wh=(2.0, -6.0), oh=(2.0, 4.0), scroll=1.0, jaw=1.0), dict(wh=(1.5, -3.0), oh=(1.5, 6.0), scroll=0.0)]
    if anim == "death":
        return bp_death(BROKER)
    raise KeyError(anim)


# ================================================================ Trench Colossus (48 x 48)
def colossus_legs(C):
    r, u = C.r, C.u
    cx, base = C.cx, C.base
    # the water: a dark disc round his waist with rimed ripples
    r.ellipse("sea_deep", cx, base - 6.0, 17.0, 5.0, 3.0)
    r.ellipse("sea_dark", cx, base - 6.5, 15.0, 3.8, 3.1)
    ph = int(C.P.get("ripple", 0))
    waterline(r, base - 8.5, 15, cx, 9.0, ph, rows=1)
    waterline(r, base - 3.5, 12, cx, 9.0, ph + 2, rows=1)


def colossus_torso(C):
    r, u, B = C.r, C.u, C.B
    # a wading giant: broad shoulders, a chest in two plates, ribs, a belt of weed at the waterline
    if not C.side:
        for sx in (-1, 1):
            r.ellipse("sea", B[0] + sx * 4.6 * u, B[1] - 3.6 * u, 3.4 * u, 2.6 * u, 2.1, a=sx * 0.35, sep=True)
        if C.front:
            for sx in (-1, 1):
                r.ellipse("sea", B[0] + sx * 2.2 * u, B[1] - 1.4 * u, 2.8 * u, 2.4 * u, 2.2, sep=True)
            for k in range(3):
                r.line(DEEP, B[0] - 2.4 * u, B[1] + 1.8 * u + k * 1.4 * u, B[0] + 2.4 * u, B[1] + 1.8 * u + k * 1.4 * u, 2.3)
            r.line(DEEP, B[0], B[1] - 3.0 * u, B[0], B[1] + 5.0 * u, 2.3)
        else:
            r.line(SLATE, B[0], B[1] - 4.0 * u, B[0], B[1] + 5.0 * u, 2.3)
            for k in range(3):
                r.line(DEEP, B[0] - 4.0 * u, B[1] - 2.0 * u + k * 2.2 * u, B[0] - 1.0 * u, B[1] - 1.4 * u + k * 2.2 * u, 2.3)
                r.line(DEEP, B[0] + 4.0 * u, B[1] - 2.0 * u + k * 2.2 * u, B[0] + 1.0 * u, B[1] - 1.4 * u + k * 2.2 * u, 2.3)
    else:
        r.ellipse("sea", B[0] + 1.6 * u, B[1] - 1.2 * u, 3.4 * u, 3.4 * u, 2.2, sep=True)
        for k in range(3):
            r.line(DEEP, B[0] - 1.0 * u, B[1] + 1.8 * u + k * 1.4 * u, B[0] + 3.0 * u, B[1] + 1.8 * u + k * 1.4 * u, 2.3)
    for k in range(7):
        r.dot(PINE if k % 2 else GOBLIN, B[0] - 6.0 * u + k * 2.0 * u, B[1] + 5.4 * u, 2.9)
    # barnacle crusts and a coral growth
    spots = ((-3.4, -3.6), (3.0, -2.4), (-1.0, 1.4), (3.6, 3.0), (-3.8, 2.4)) if not C.side else ((-2.4, -3.6), (1.6, -2.0), (-1.0, 2.0))
    for dx, dy in spots:
        r.dot(RIME, B[0] + dx * u, B[1] + dy * u, 2.6)
        r.dot(ICE, B[0] + dx * u + 1, B[1] + dy * u, 2.6)
    if C.facing != "down":
        for k in range(3):
            r.dot(PINE, B[0] - 3.0 * u + k * 2.4 * u, B[1] - 5.0 * u, 2.6)
    r.poly("coral", [(B[0] + 2.4 * u, B[1] - 5.0 * u), (B[0] + 3.4 * u, B[1] - 8.6 * u), (B[0] + 4.4 * u, B[1] - 5.2 * u)], 2.7, mode="edge") if C.facing == "down" else None


def colossus_head(C):
    r, u, H = C.r, C.u, C.H
    r.ellipse("sea_dark", H[0], H[1] + 3.2 * u, 3.0 * u, 2.2 * u, 4.9)  # the neck, so the head stands clear of the shoulders
    r.ellipse("sea", *H, 3.4 * u, 3.1 * u, 5.0, sep=True)
    if C.facing != "up":  # a heavy brow shelf and a weed beard
        bx = H[0] + (1.0 * u if C.side else 0.0)
        r.line(DEEP, bx - 3.0 * u, H[1] - 1.2 * u, bx + 3.0 * u, H[1] - 1.2 * u, 5.3)
        for k in range(5):
            r.dot(PINE if k % 2 else GOBLIN, bx - 2.4 * u + k * 1.2 * u, H[1] + 3.0 * u + (k % 2), 5.3)
    # a brow ridge of barnacles, weed for hair
    for k in range(4):
        r.dot(PINE if k % 2 else GOBLIN, H[0] - 3.0 * u + k * 2.0 * u, H[1] - 3.4 * u, 5.3)
    if C.facing == "up":
        return
    if C.front:
        r.dot(FLAME, H[0] - 1.4 * u, H[1], 5.6)
        r.dot(FLAME, H[0] + 1.4 * u, H[1], 5.6)
        r.line(DEEP, H[0] - 1.6 * u, H[1] + 1.8 * u, H[0] + 1.6 * u, H[1] + 1.8 * u, 5.4)
    else:
        r.dot(FLAME, H[0] + 1.8 * u, H[1], 5.6)
        r.line(DEEP, H[0] + 0.8 * u, H[1] + 1.8 * u, H[0] + 3.0 * u, H[1] + 1.8 * u, 5.4)


def anchor(r, hand, ang, z, u):
    ln = fit_len(r, hand, ang, 13.0 * u, margin=6.0)
    tip = polar(hand, ang, ln)
    r.capsule("se_iron", *polar(hand, ang + math.pi, 2.0 * u), *tip, 0.8 * u, 0.8 * u, z, cast=False)
    nx, ny = -math.sin(ang), math.cos(ang)
    c = polar(tip, ang + math.pi, 1.0 * u)
    r.line(IRON, c[0] + nx * 3.6 * u, c[1] + ny * 3.6 * u, c[0] - nx * 3.6 * u, c[1] - ny * 3.6 * u, z + 0.3, force=True)
    for s_ in (-1, 1):
        f0 = (tip[0] + nx * s_ * 3.4 * u, tip[1] + ny * s_ * 3.4 * u)
        r.poly("se_iron", [tip, f0, polar(f0, ang, 2.2 * u), polar(tip, ang, 2.6 * u)], z + 0.2, mode="edge", cast=False)
    r.dot(RIME, tip[0], tip[1], z + 0.4)


def colossus_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("sea" if kind == "w" else "sea_dark", hand[0], hand[1] + 0.4 * u, 2.4 * u, 2.2 * u, z + 0.1, sep=True)
    if kind == "w" and C.P.get("anchor", 1):
        anchor(r, hand, C.hand_ang, z + 0.2, u)


def colossus_pad(C, sh, z, kind):
    C.r.ellipse("sea_dark", sh[0], sh[1] - 0.4 * C.u, 2.6 * C.u, 2.2 * C.u, z, sep=True)
    C.r.dot(RIME, sh[0] - 1.0 * C.u, sh[1] - 1.6 * C.u, z + 0.1)


COLOSSUS = dict(W=48, H=48, base=45, u=1.5, skin="sea", dark="sea_dark", arm="sea", ty=-11.0, trx=5.4, try_=6.0, hy0=-21.0,
                hrx=3.6, hry=3.2, sw=6.4, sy0=-15.4, nolegs=True, hand_ymin=10.0, arm_l1=5.2, arm_l2=5.6, arm_r=1.9,
                head_fwd=1.6, legs=colossus_legs, torso=colossus_torso, head=colossus_head, hand=colossus_hand,
                shoulder_pad=colossus_pad, hgt=22.0)


def colossus_frame(facing, P):
    return biped(COLOSSUS, facing, P)


def colossus_poses(anim, facing):
    u = 1.5
    rest = dict(wh=(3.2, -2.6), oh=(3.6, 6.2))  # the anchor-hammer propped upright at the shoulder
    if anim == "idle":
        return [dict(rest, ripple=0), dict(rest, ripple=2, by=0.5 * u, hy=0.3 * u)]
    if anim == "move":  # he never walks: he sways in the swell
        return [dict(rest, ripple=0, bx=-0.6 * u), dict(rest, ripple=2, by=0.5 * u), dict(rest, ripple=4, bx=0.6 * u), dict(rest, ripple=6, by=0.5 * u)]
    if anim == "attack":  # Trench Hammer
        return [dict(P, ripple=2 * i) for i, P in enumerate(bp_attack(u, facing, "slam", lean=0.5)[:4])]
    if anim == "death":  # he topples into the water
        return [dict(rest, ripple=0, hy=-1.0 * u, bx=-0.6 * u), dict(rest, ripple=2, by=2.0 * u, hy=1.0 * u),
                dict(rest, ripple=4, by=4.0 * u, hy=1.5 * u, anchor=0), dict(rest, ripple=6, by=5.0 * u, hy=2.0 * u, anchor=0)]
    raise KeyError(anim)


# ================================================================ Rotgull Serpent (48 x 48)
def _scales(r, pts, rad, z, step=2.2):
    """Scale marks along a chain: staggered dark crescents with a pale glint, so the hide reads as scaled."""
    k = 0
    for (x0, y0), (x1, y1), r0, r1 in zip(pts, pts[1:], rad, rad[1:]):
        n = max(1, int(math.hypot(x1 - x0, y1 - y0) / step))
        nx, ny = -(y1 - y0), (x1 - x0)
        ln = math.hypot(nx, ny) or 1.0
        nx, ny = nx / ln, ny / ln
        for i in range(n):
            f = i / n
            x, y, ra = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, r0 + (r1 - r0) * f
            off = (0.45 if (k + i) % 2 else -0.15) * ra
            r.dot(SLATE, x + nx * off, y + ny * off, z)
            r.dot(ICE, x + nx * (off + 0.9) - 1.0, y + ny * (off + 0.9) - 1.0, z)
        k += 1


def serpent_frame(facing: str, P: dict) -> np.ndarray:
    """A sea serpent rising from the water in long scaled coils. Pose keys: sway (-1..1), rise (px), head (hx, hy px),
    beak (jaws open 0..1), wing (gull feathers flared 0..1), spit (px, bile), rot/off for the fall, sink."""
    r = Rig(48, 48, pivot=(24.0, 44.0))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    sway = P.get("sway", 0.0)
    rise = P.get("rise", 0.0)
    hx, hy = P.get("head", (0.0, 0.0))
    jaw = P.get("beak", 0.0)
    wing = P.get("wing", 0.0)
    spit = P.get("spit", 0.0)
    side = facing == "side"
    front = facing == "down"
    sink = P.get("sink", 0.0)
    wy = 41.0 + sink * 0.35  # the waterline
    ph = int(sway * 2) + 2

    def water():
        r.ellipse("sea_deep", 24.0, wy + 1.0, 22.0, 5.4, 3.0)
        r.ellipse("sea_dark", 24.0, wy + 0.4, 20.0, 4.0, 3.1)
        waterline(r, wy - 2.0, 19, 24.0, 9.0, ph, rows=1)
        waterline(r, wy + 2.5, 15, 24.0, 9.0, ph + 2, rows=1)

    if side:
        # two arched coils behind the neck, and a tail tip breaking the water at the left
        arches = [[(7.0, wy), (9.5, wy - 8.0), (13.5, wy - 10.0), (18.0, wy - 5.0), (19.0, wy + 1.0)],
                  [(17.0, wy), (21.0, wy - 11.0), (27.0, wy - 13.0), (32.0, wy - 6.0), (33.0, wy + 1.0)]]
        for i, pts in enumerate(arches):
            rad = [2.6, 3.8, 4.0, 3.6, 3.0]
            r.limb("sea" if i else "sea_dark", pts, rad, 1.0 + i * 0.3, sep=True)
            _scales(r, pts, rad, 1.5 + i * 0.3)
        tail = [(5.5, wy - 1.0), (4.5, wy - 7.0), (6.5, wy - 12.0), (4.5, wy - 15.0)]
        r.limb("sea_dark", tail, [2.4, 1.8, 1.2, 0.5], 0.8)
        p = [(36.0, wy + 1.0), (37.0 + sway, 33.0), (32.0 + sway * 2, 24.0 - rise * 0.3), (31.0 + hx * 0.4 + sway, 17.0 - rise * 0.6 + hy * 0.4)]
        H = (32.0 + hx + sway, 12.5 - rise + hy)
        rad = [4.8, 4.4, 3.6, 3.0]
        # gull feathers: a fan of grey-white plumes along the back of the neck
        for k in range(5):
            q = (lerp(p[1][0], p[3][0], k / 4.0) - 3.0, lerp(p[1][1], p[3][1], k / 4.0) - 1.0)
            a = math.pi + 0.5 + 0.18 * k - 0.5 * wing
            r.poly("belly", [(q[0] + 2.0, q[1] - 1.2), (q[0] + 2.0, q[1] + 1.4), polar(q, a, 5.0 + 2.0 * wing - 0.4 * k)], 0.9, mode="edge")
        r.limb("sea", p, rad, 2.0, sep=True)
        _scales(r, p, rad, 2.5)
        for q in p[1:]:  # the pale belly along the front of the neck
            r.dot(RIME, q[0] + 2.2, q[1], 2.6)
            r.dot(ICE, q[0] + 2.2, q[1] + 1.4, 2.6)
        water()
        zh = 5.0
        # serpent head: a long wedge, brow ridge, slit eye, fangs, forked tongue
        r.ellipse("sea", *H, 3.6, 3.0, zh, sep=True)
        r.capsule("sea", H[0] + 1.6, H[1] + 0.2, H[0] + 8.0, H[1] + 1.2, 2.4, 1.3, zh + 0.1)
        jo = 0.4 + jaw * 3.2
        r.capsule("belly", H[0] + 1.2, H[1] + 2.0, H[0] + 7.2, H[1] + 2.4 + jo, 1.5, 0.8, zh - 0.1)
        if jaw > 0.2:
            r.capsule("mouth", H[0] + 2.0, H[1] + 1.6, H[0] + 7.0, H[1] + 1.8 + jo * 0.9, 1.0, 0.8, zh + 0.05)
            r.dot(WHITE, H[0] + 4.0, H[1] + 2.0, zh + 0.6)
            r.dot(WHITE, H[0] + 6.4, H[1] + 2.0, zh + 0.6)
            r.dot(WHITE, H[0] + 5.0, H[1] + 2.6 + jo * 0.7, zh + 0.6)
            r.line(EMBER, H[0] + 7.4, H[1] + 2.2 + jo * 0.5, H[0] + 10.6, H[1] + 2.0 + jo * 0.3, zh + 0.5)
            r.dot(EMBER, H[0] + 10.8, H[1] + 1.2 + jo * 0.2, zh + 0.5)
            r.dot(EMBER, H[0] + 10.8, H[1] + 2.8 + jo * 0.4, zh + 0.5)
        r.dot(EMBER, H[0] + 7.0, H[1] + 2.4 + jo, zh + 0.6)  # the gull's red bill spot, on the lower jaw
        r.dot(INK, H[0] + 8.0, H[1] + 0.4, zh + 0.6)
        r.line(DEEP, H[0] + 0.4, H[1] - 1.6, H[0] + 3.6, H[1] - 0.8, zh + 0.5)  # brow
        r.dot(FLAME, H[0] + 1.6, H[1] - 0.6, zh + 0.7)
        r.dot(INK, H[0] + 2.2, H[1] - 0.6, zh + 0.75)
        for k in range(3):  # a crest of white feathers swept back from the skull
            r.poly("belly", [(H[0] - 1.0 + k * 0.4, H[1] - 2.4), (H[0] + 0.8 + k * 0.4, H[1] - 2.8), (H[0] - 5.0 - k * 0.6, H[1] - 4.8 + k * 1.8)], zh + 0.3, mode="edge")
        if spit > 0:
            r.ellipse("weed_lt", H[0] + 10.6 + spit * 0.6, H[1] + 2.4, 1.8, 1.6, 9.0)
            r.dot(VENOM, H[0] + 10.6 + spit * 0.6, H[1] + 2.0, 9.5)
        return r.render()
    # down / up: coils seen from the front, the neck rising from them, the tail tip curling out at the right
    for i, (cy, rx, ry, m) in enumerate(((wy - 3.0, 17.0, 5.4, "sea_dark"), (wy - 7.0, 11.5, 4.6, "sea"))):
        r.ellipse(m, 24.0, cy, rx, ry, 1.0 + i * 0.4, sep=True)
        for j in range(-1, 2):
            for q in range(-3, 4):
                x = 24.0 + q * rx * 0.28 + (rx * 0.14 if j % 2 else 0)
                y = cy + j * ry * 0.45
                if abs(x - 24.0) < rx * 0.92:
                    r.dot(SLATE, x, y, 1.6 + i * 0.4)
                    r.dot(ICE, x - 1.0, y - 1.0, 1.6 + i * 0.4)
    tail = [(36.0, wy - 5.0), (41.0, wy - 8.0), (43.0, wy - 14.0), (40.0, wy - 19.0)]
    r.limb("sea_dark", tail, [3.0, 2.4, 1.6, 0.6], 0.8)
    p = [(24.0, wy - 8.0), (23.0 + sway * 2, 28.0 - rise * 0.3), (25.0 + sway * 2, 21.0 - rise * 0.6), (24.0 + hx * 0.4 + sway, 15.0 - rise * 0.8 + hy * 0.4)]
    H = (24.0 + hx + sway, 11.0 - rise + hy)
    rad = [5.0, 4.4, 3.8, 3.2]
    for sx in (-1, 1):  # gull feathers flared either side of the neck
        w0 = (p[1][0] + sx * 2.5, p[1][1] - 1.0)
        for k in range(4):
            a = -math.pi / 2 + sx * (0.7 + 0.3 * k + 0.4 * wing)
            tip = polar(w0, a, 6.5 + k * 0.4 + 2.0 * wing)
            r.poly("belly", [(w0[0], w0[1] - 1.0), (w0[0] + sx * 1.2, w0[1] + 1.0), tip], 1.6 if not front else 2.6, mode="edge")
    r.limb("sea", p, rad, 2.0, sep=True)
    _scales(r, p, rad, 2.6)
    if front:
        for q in p[1:]:
            r.dot(RIME, q[0], q[1] + 0.5, 2.7)
    water()
    zh = 5.0
    if front:
        r.ellipse("sea", *H, 4.4, 3.6, zh, sep=True)
        r.ellipse("sea", H[0], H[1] + 3.4, 2.8, 3.0, zh + 0.1, sep=True)  # the snout, coming at the viewer
        for sx in (-1, 1):
            r.poly("sea", [(H[0] + sx * 3.4, H[1] - 1.4), (H[0] + sx * 5.6, H[1] - 0.4), (H[0] + sx * 3.6, H[1] + 1.4)], zh - 0.1, mode="edge")
            r.dot(FLAME, H[0] + sx * 2.4, H[1] - 0.6, zh + 0.7)
            r.dot(INK, H[0] + sx * 2.4, H[1] - 0.6 + 1, zh + 0.75)
            r.line(DEEP, H[0] + sx * 1.0, H[1] - 1.8, H[0] + sx * 3.8, H[1] - 1.2, zh + 0.5)
            r.dot(INK, H[0] + sx * 0.9, H[1] + 3.2, zh + 0.7)  # nostrils
        if jaw > 0.2:
            r.ellipse("mouth", H[0], H[1] + 5.4 + jaw, 2.0, 0.8 + jaw * 1.2, zh + 0.2)
            r.dot(WHITE, H[0] - 1.6, H[1] + 4.6, zh + 0.6)
            r.dot(WHITE, H[0] + 1.4, H[1] + 4.6, zh + 0.6)
            r.line(EMBER, H[0], H[1] + 7.0 + jaw, H[0], H[1] + 9.0 + jaw, zh + 0.5)
        else:
            r.line(DEEP, H[0] - 1.8, H[1] + 5.2, H[0] + 1.8, H[1] + 5.2, zh + 0.5)
        r.dot(EMBER, H[0], H[1] + 5.8 + jaw * 0.6, zh + 0.6)
        for k in (-1, 0, 1):  # crest feathers over the brow
            r.poly("belly", [(H[0] + k * 1.8 - 1.0, H[1] - 2.8), (H[0] + k * 1.8 + 1.0, H[1] - 2.8), (H[0] + k * 2.6, H[1] - 6.6 + abs(k))], zh + 0.3, mode="edge")
        if spit > 0:
            r.ellipse("weed_lt", H[0], H[1] + 9.0 + spit, 1.8, 1.8, 9.0)
    else:
        r.ellipse("sea", *H, 4.4, 3.6, zh, sep=True)
        r.poly("sea", [(H[0] - 2.0, H[1] - 1.0), (H[0] + 2.0, H[1] - 1.0), (H[0], H[1] - 6.0)], zh - 0.1, mode="edge")
        for k in range(5):  # crest and dorsal plumes
            r.poly("belly", [(H[0] - 2.4 + k * 1.2, H[1] - 0.4), (H[0] - 1.4 + k * 1.2, H[1] - 0.4), (H[0] - 2.0 + k * 1.0, H[1] + 4.0 - abs(k - 2) * 0.6)], zh + 0.3, mode="edge")
        r.line(SLATE, H[0], H[1] + 2.0, H[0], p[1][1] + 4.0, 2.7)
    return r.render()


def serpent_poses(anim, facing):
    side = facing == "side"
    if anim == "idle":
        return [dict(sway=-0.6), dict(sway=0.6, rise=0.6)]
    if anim == "move":  # it never leaves its stack: it weaves
        return [dict(sway=-1.0, head=(-1, 0)), dict(sway=0.0, rise=1.0), dict(sway=1.0, head=(1, 0)), dict(sway=0.0, rise=1.0)]
    if anim == "attack":  # Gull Volley: wings flared, head drawn back, then thrust
        return [dict(wing=1.0, beak=0.3, head=(-3 if side else 0, 2), rise=-1.0),
                dict(wing=1.0, beak=0.6, head=(-3 if side else 0, 2), rise=-1.5),
                dict(wing=0.6, beak=1.0, head=(3 if side else 0, -1), rise=1.5),
                dict(wing=0.2, beak=0.4, rise=0.5)]
    if anim == "attack2":  # Bile Spit
        return [dict(wing=0.3, beak=0.5, head=(-2 if side else 0, 1)),
                dict(wing=0.2, beak=1.0, head=(-2 if side else 0, 1), rise=-0.5),
                dict(wing=0.2, beak=1.0, head=(1 if side else 0, 0), spit=1.0),
                dict(wing=0.1, beak=0.4, spit=4.0)]
    if anim == "death":
        return [dict(wing=1.0, beak=1.0, head=(0, -2)), dict(wing=0.5, beak=1.0, sway=1.0, rise=-3.0, head=(0, 4)),
                dict(wing=0.2, beak=0.6, sway=1.5, rise=-6.0, head=(0, 8), sink=2.0), dict(wing=0.0, beak=0.2, rise=-9.0, head=(0, 12), sink=4.0)]
    raise KeyError(anim)


# ================================================================ Squallmaw (48 x 48)
def maw_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: by, bx, legs (4 dx), lift (4 dy), jaw (0..1), lash (-1..1 tail), swirl (0..1), rot/off."""
    r = Rig(48, 48, pivot=(24.0, 44.0))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    r.sy = P.get("sy", 1.0)
    bx, by = P.get("bx", 0.0), P.get("by", 0.0)
    jaw = P.get("jaw", 0.0)
    ld = P.get("legs", (0, 0, 0, 0))
    ll = P.get("lift", (0, 0, 0, 0))
    lash = P.get("lash", 0.0)
    swirl = P.get("swirl", 0.0)
    side = facing == "side"
    front = facing == "down"
    if side:
        cx, cy = 22.0 + bx, 28.0 + by
        # far fins, tail, then the body
        for k, (fx, m) in enumerate(((-6.0, "sea_deep"), (9.0, "sea_deep"))):
            hip = (cx + fx, cy + 5.0)
            foot = (cx + fx + 2.0 + ld[k], 43.0 + ll[k])
            knee = ik(hip, foot, 6.0, 6.0, 1.0)
            if knee[1] > foot[1] - 1.0:
                knee = ik(hip, foot, 6.0, 6.0, -1.0)
            r.limb(m, [hip, knee, foot], [2.4, 1.8, 1.2], 0.5, grp=r.group())
            r.poly(m, [(foot[0] - 2.0, foot[1] + 0.6), (foot[0] + 4.0, foot[1] + 0.8), (foot[0] + 0.0, foot[1] - 1.4)], 0.6, mode="edge")
        tail = [(cx - 10.0, cy + 1.0), (cx - 14.0, cy + 2.0 + lash * 2.0), (cx - 16.5, cy - 1.0 + lash * 3.0)]
        r.limb("sea", tail, [5.0, 3.4, 1.4], 1.0)
        r.poly("sea_dark", [(tail[-1][0] + 1.0, tail[-1][1]), (tail[-1][0] - 3.0, tail[-1][1] - 5.0), (tail[-1][0] - 2.0, tail[-1][1]),
                            (tail[-1][0] - 3.0, tail[-1][1] + 5.0)], 1.1, mode="edge")
        r.ellipse("sea", cx, cy, 14.0, 9.6, 2.0, a=0.0, sep=True)
        r.ellipse("belly", cx + 2.0, cy + 4.6, 10.0, 4.2, 2.1)
        # the dorsal fin, with sparks of the storm in it
        r.poly("sea_dark", [(cx - 8.0, cy - 8.0), (cx - 3.0, cy - 17.0), (cx + 3.0, cy - 9.0), (cx + 7.0, cy - 15.0), (cx + 9.0, cy - 7.0)], 2.2, mode="edge", sep=True)
        r.dot(WHITE, cx - 3.0, cy - 15.0, 2.9)
        r.dot(ICE, cx + 7.0, cy - 13.5, 2.9)
        # the head with the great maw, to the right
        hx_, hy_ = cx + 13.0, cy - 1.0
        r.ellipse("sea", hx_, hy_ - 1.0, 8.0, 6.4, 3.0, sep=True)
        j = 2.0 + jaw * 8.0
        r.poly("mouth", [(hx_ - 1.0, hy_ + 0.6), (hx_ + 9.0, hy_ + 0.4), (hx_ + 8.0, hy_ + j + 1.0), (hx_ - 1.0, hy_ + 3.0 + j * 0.5)], 3.1, mode="flat", cast=False)
        r.poly("belly", [(hx_ - 2.0, hy_ + 2.0 + jaw * 2.0), (hx_ + 9.0, hy_ + 1.0 + jaw * 4.0), (hx_ + 9.0, hy_ + 4.0 + j), (hx_ - 1.0, hy_ + 5.0 + j * 0.6)], 3.3, mode="dome", sep=True)
        for k in range(5):
            xx = hx_ + 0.0 + k * 2.0
            r.line(WHITE, xx, hy_ + 0.8, xx, hy_ + 2.8, 3.6)
            r.line(WHITE, xx + 0.4, hy_ + 2.4 + j - 1.0 + jaw * 2.0, xx + 0.4, hy_ + 4.2 + j + jaw * 2.0 - 2.0, 3.6)
        r.dot(FLAME, hx_ + 3.0, hy_ - 4.0, 3.7)
        r.dot(FLAME, hx_ + 4.0, hy_ - 4.0, 3.7)
        # the near fins
        for k, fx in ((2, 0.0), (3, 12.0)):
            hip = (cx + fx, cy + 5.0)
            foot = (cx + fx + 3.0 + ld[k], 43.0 + ll[k])
            knee = ik(hip, foot, 6.0, 6.0, 1.0)
            if knee[1] > foot[1] - 1.0:
                knee = ik(hip, foot, 6.0, 6.0, -1.0)
            g = r.group()
            r.limb("sea", [hip, knee, foot], [2.8, 2.0, 1.4], 4.0, grp=g, sep=True)
            r.poly("sea", [(foot[0] - 2.0, foot[1] + 0.6), (foot[0] + 5.0, foot[1] + 0.8), (foot[0] + 0.0, foot[1] - 1.6)], 4.1, mode="edge", grp=g)
        if swirl > 0:
            for k in range(6):
                a = k * 1.1 + swirl * 2.0
                p = polar((hx_ + 12.0, hy_ + 2.0), a, 3.0 + k * 0.9)
                r.dot(RIME if k % 2 else ICE, p[0], p[1], 9, force=True)
    else:
        cx, cy = 24.0 + bx, 28.0 + by
        for sx in (-1, 1):
            for k, fy in enumerate((-2.0, 6.0)):
                hip = (cx + sx * 10.0, cy + fy)
                foot = (cx + sx * 17.0 + ld[k], 41.0 + k * 2.0 + ll[k])
                knee = (hip[0] + sx * 5.0, hip[1] + 1.0)
                g = r.group()
                r.limb("sea_dark", [hip, knee, foot], [2.8, 2.0, 1.4], 0.5, grp=g)
                r.poly("sea_dark", [(foot[0] - 3.0, foot[1] + 1.0), (foot[0] + 3.0, foot[1] + 1.0), (foot[0], foot[1] - 1.4)], 0.6, mode="edge", grp=g)
        r.ellipse("sea", cx, cy, 14.0, 11.0, 2.0, sep=True)
        if front:
            r.ellipse("belly", cx, cy + 3.0, 8.0, 6.0, 2.1)
            # the head-on maw: a huge dark mouth ringed with teeth
            r.ellipse("sea", cx, cy - 4.0, 9.0, 7.0, 3.0, sep=True)
            j = 2.0 + jaw * 5.0
            r.ellipse("mouth", cx, cy - 0.5, 7.0, j + 1.0, 3.2)
            for k in range(7):
                xx = cx - 6.0 + k * 2.0
                r.line(WHITE, xx, cy - 0.5 - j, xx, cy - 0.5 - j + 2.0, 3.6)
                r.line(WHITE, xx + 1.0, cy - 0.5 + j - 2.0, xx + 1.0, cy - 0.5 + j, 3.6)
            r.dot(FLAME, cx - 4.0, cy - 8.4, 3.7)
            r.dot(FLAME, cx + 4.0, cy - 8.4, 3.7)
            r.poly("sea_dark", [(cx - 2.0, cy - 11.0), (cx, cy - 16.0), (cx + 2.0, cy - 11.0)], 2.4, mode="edge")
            if swirl > 0:
                for k in range(6):
                    a = k * 1.1 + swirl * 2.0
                    p = polar((cx, cy + 7.0), a, 4.0 + k * 0.9)
                    r.dot(RIME if k % 2 else ICE, p[0], p[1] * 1.0, 9, force=True)
        else:
            r.poly("sea_dark", [(cx - 4.0, cy - 8.0), (cx - 1.0, cy - 16.0), (cx + 3.0, cy - 9.0), (cx + 6.0, cy - 14.0), (cx + 8.0, cy - 6.0)], 2.4, mode="edge", sep=True)
            r.dot(WHITE, cx - 1.0, cy - 14.0, 2.9)
            for k in range(3):
                r.line(STEEL, cx - 7.0 + k * 6.0, cy - 6.0, cx - 7.0 + k * 6.0, cy + 6.0, 2.5)
            r.limb("sea", [(cx, cy + 9.0), (cx + lash * 3.0, cy + 13.0), (cx + lash * 5.0, cy + 17.0)], [4.0, 2.8, 1.4], 2.6)
    return r.render()


def maw_poses(anim, facing):
    side = facing == "side"
    if anim == "idle":
        return [dict(jaw=0.1), dict(jaw=0.2, by=0.6, lash=0.5)]
    if anim == "move":
        return [dict(lift=(-1.5, 0, -1.5, 0), legs=(2, 0, 2, 0), lash=-0.5), dict(by=-0.8, lash=0.0),
                dict(lift=(0, -1.5, 0, -1.5), legs=(0, 2, 0, 2), lash=0.5), dict(by=-0.8, lash=0.0)]
    if anim == "attack":  # Maw Snap: the jaw gapes, then clamps
        return [dict(jaw=1.0, by=-0.6, bx=-1.0 if side else 0), dict(jaw=1.0, by=-1.0, bx=-1.0 if side else 0),
                dict(jaw=0.0, by=1.0, bx=2.0 if side else 0), dict(jaw=0.2, by=0.4, bx=1.0 if side else 0)]
    if anim == "attack2":  # Undertow: it inhales, the water spiralling in
        return [dict(jaw=0.6, swirl=0.0, by=-0.4), dict(jaw=0.9, swirl=0.4, by=-0.8), dict(jaw=1.0, swirl=0.8, by=-0.8),
                dict(jaw=0.5, swirl=1.2, by=0.0)]
    if anim == "death":
        return [dict(jaw=1.0, by=-0.6, lash=0.8), dict(jaw=0.8, by=1.6, lift=(-1, -1, -1, -1)),
                dict(jaw=0.6, by=3.4, lift=(-2, -2, -2, -2), legs=(-1, -1, -1, -1)), dict(jaw=0.5, by=5.0, lift=(-3, -3, -3, -3), legs=(-2, -2, -2, -2), lash=0.0)]
    raise KeyError(anim)


# ================================================================ Brinefather (64 x 64)
def brine_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: rise (px the head lifts), swell (px), jaw (0..1), mist (0..1 Brine Breath), wave (ripple phase),
    sink (px the whole body sinks), lunge (px forward)."""
    r = Rig(64, 64, pivot=(32.0, 60.0))
    rise = P.get("rise", 0.0)
    jaw = P.get("jaw", 0.0)
    mist = P.get("mist", 0.0)
    wave = int(P.get("wave", 0))
    sink = P.get("sink", 0.0)
    lunge = P.get("lunge", 0.0)
    side = facing == "side"
    front = facing == "down"
    if side:
        # an arch of body breaching from the water at the left, the head to the right
        p = [(11.0, 53.0 + sink), (15.0, 43.0 + sink), (21.0 - lunge * 0.3, 34.0 - rise * 0.4 + sink), (28.0 + lunge * 0.3, 29.0 - rise * 0.8 + sink),
             (35.0 + lunge * 0.4, 28.0 - rise + sink)]
        r.limb("sea", p, [8.0, 9.5, 10.0, 9.0, 8.0], 1.5, sep=False)
        for k in range(len(p) - 1):  # the pale belly along the underside
            q = lerp_pt(p[k], p[k + 1], 0.5)
            r.ellipse("belly", q[0] + 1.0, q[1] + 6.0, 6.0, 2.6, 1.6)
        # dorsal spines
        for k, (qx, qy) in enumerate(p[:-1]):
            r.poly("sea_deep", [(qx - 2.0, qy - 9.0), (qx - 6.0 + k, qy - 17.0 - k), (qx + 3.0, qy - 10.0)], 1.7, mode="edge")
        hx_, hy_ = p[-1][0] + 8.0, p[-1][1] + 1.0
        r.ellipse("sea", hx_, hy_ - 2.0, 10.0, 8.0, 3.0, sep=True)
        j = 3.0 + jaw * 12.0
        r.poly("mouth", [(hx_ - 2.0, hy_ + 1.0), (hx_ + 12.0, hy_ + 1.0), (hx_ + 11.0, hy_ + j + 2.0), (hx_ - 2.0, hy_ + 4.0 + j * 0.4)], 3.2, mode="flat", cast=False)
        r.poly("sea", [(hx_ - 3.0, hy_ + 3.0 + jaw * 3.0), (hx_ + 12.0, hy_ + 2.0 + jaw * 6.0), (hx_ + 12.0, hy_ + 5.0 + j), (hx_ - 2.0, hy_ + 7.0 + j * 0.5)], 3.3, mode="dome", sep=True)
        for k in range(6):
            xx = hx_ + k * 2.2
            r.line(WHITE, xx, hy_ + 1.2, xx, hy_ + 4.4, 3.6)
            r.line(WHITE, xx + 0.6, hy_ + 3.6 + j * 0.9 + jaw * 3.0 - 1.0, xx + 0.6, hy_ + 6.6 + j + jaw * 3.0 - 2.0, 3.6)
        r.dot(FLAME, hx_ + 3.0, hy_ - 6.0, 3.8)
        r.dot(FLAME, hx_ + 4.0, hy_ - 6.0, 3.8)
        r.dot(FLAME, hx_ + 3.0, hy_ - 5.0, 3.8)
        # barbels like whiskers
        r.limb("weed", [(hx_ + 6.0, hy_ + 8.0 + j), (hx_ + 3.0, hy_ + 13.0 + j), (hx_ + 6.0, hy_ + 17.0 + j)], [1.2, 1.0, 0.7], 3.4)
        if mist > 0:
            for k in range(14):
                a = -0.4 + (k % 5) * 0.2
                d = 2.0 + k * 0.4 * mist
                p2 = polar((hx_ + 9.0, hy_ + 4.0), a, d)
                r.dot(RIME if k % 3 else WHITE, p2[0], p2[1], 9, force=True)
                r.dot(ICE, p2[0] + 1, p2[1] + 1, 9, force=True)
    elif front:
        cx = 32.0
        # the body behind, arching up out of the water; the head thrust at the camera
        r.ellipse("sea_dark", cx, 38.0 + sink, 22.0, 18.0, 0.8, sep=True)
        for k in range(5):
            r.poly("sea_deep", [(cx - 12.0 + k * 6.0 - 2.0, 24.0 + sink), (cx - 12.0 + k * 6.0, 14.0 + sink - (k % 2) * 3.0), (cx - 12.0 + k * 6.0 + 2.0, 24.0 + sink)], 0.9, mode="edge")
        r.ellipse("sea", cx, 34.0 + sink - rise * 0.5, 20.0, 15.0, 2.0, sep=True)
        j = 3.0 + jaw * 11.0
        cyh = 36.0 + sink - rise * 0.5
        r.ellipse("mouth", cx, cyh + 2.0, 15.0, 4.0 + j * 0.6, 3.1)
        for k in range(9):
            xx = cx - 14.0 + k * 3.4
            r.line(WHITE, xx, cyh - 2.0 - j * 0.5, xx, cyh + 0.6 - j * 0.5, 3.6)
            r.line(WHITE, xx + 1.0, cyh + 4.0 + j * 0.5, xx + 1.0, cyh + 7.0 + j * 0.5, 3.6)
        r.dot(FLAME, cx - 9.0, cyh - 10.0, 3.8)
        r.dot(FLAME, cx - 8.0, cyh - 10.0, 3.8)
        r.dot(FLAME, cx + 9.0, cyh - 10.0, 3.8)
        r.dot(FLAME, cx + 8.0, cyh - 10.0, 3.8)
        r.ellipse("sea_dark", cx, cyh - 4.0, 3.0, 2.0, 3.0)
        for sx in (-1, 1):
            r.limb("weed", [(cx + sx * 12.0, cyh + 8.0 + j * 0.5), (cx + sx * 15.0, cyh + 14.0 + j * 0.5), (cx + sx * 12.0, cyh + 19.0 + j * 0.5)], [1.4, 1.1, 0.8], 3.4)
        if mist > 0:
            for k in range(16):
                a = math.pi / 2 + (k % 7 - 3) * 0.22
                p2 = polar((cx, cyh + 8.0 + j * 0.5), a, 3.0 + k * 0.5 * mist)
                r.dot(RIME if k % 3 else WHITE, p2[0], p2[1], 9, force=True)
    else:
        cx = 32.0
        r.ellipse("sea_dark", cx, 40.0 + sink, 20.0, 16.0, 0.8)
        r.ellipse("sea", cx, 36.0 + sink - rise * 0.4, 17.0, 17.0, 2.0, sep=True)
        for k in range(6):
            r.poly("sea_deep", [(cx - 2.5, 14.0 + k * 5.0 + sink - rise * 0.4), (cx, 8.0 + k * 5.0 + sink - rise * 0.4), (cx + 2.5, 14.0 + k * 5.0 + sink - rise * 0.4)], 2.4 + k * 0.05, mode="edge", sep=True)
        for sx in (-1, 1):
            r.poly("sea_dark", [(cx + sx * 12.0, 30.0 + sink), (cx + sx * 24.0, 22.0 + sink), (cx + sx * 20.0, 36.0 + sink)], 1.0, mode="edge")
    # the sea at his waist
    r.ellipse("sea_deep", 32.0, 58.0, 28.0, 5.0, 9.5, cast=False) if False else None
    for i in range(52):
        x = 6 + i
        y = 58 + (1 if (i + wave) % 4 < 2 else 0)
        col = RIME if (i + wave) % 6 == 0 else ICE if (i + wave) % 3 == 0 else STEEL
        r.dot(col, x, y, 9, force=True)
        if (i + wave) % 5 == 2:
            r.dot(SLATE, x, y + 1.0, 9, force=True)
    return r.render()


def lerp_pt(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def brine_poses(anim, facing):
    side = facing == "side"
    if anim == "idle":
        return [dict(wave=0), dict(wave=2, rise=1.5)]
    if anim == "move":
        return [dict(wave=0, lunge=-1.0), dict(wave=2, rise=1.5), dict(wave=4, lunge=1.0), dict(wave=6, rise=1.5)]
    if anim == "attack":  # Breach: it gathers, heaves up, crashes down
        return [dict(wave=0, sink=1.0, rise=-1.0, jaw=0.3), dict(wave=2, sink=0.0, rise=4.0, jaw=0.7),
                dict(wave=4, sink=-1.0, rise=7.0, jaw=1.0, lunge=2.0), dict(wave=6, sink=1.0, rise=-2.0, jaw=0.2, lunge=2.0)]
    if anim == "attack2":  # Brine Breath
        return [dict(wave=0, rise=2.0, jaw=0.8, mist=0.0), dict(wave=2, rise=3.0, jaw=1.0, mist=0.3),
                dict(wave=4, rise=3.0, jaw=1.0, mist=0.8), dict(wave=6, rise=2.0, jaw=0.7, mist=1.0)]
    if anim == "death":
        return [dict(wave=0, rise=6.0, jaw=1.0), dict(wave=2, sink=0.5, rise=2.0, jaw=0.8), dict(wave=4, sink=1.0, rise=-3.0, jaw=0.5),
                dict(wave=6, sink=1.5, rise=-8.0, jaw=0.3)]
    raise KeyError(anim)


# ================================================================ effects
def fx_feather() -> tuple:
    """Gull Volley: a barbed grey feather-spear, pointing right, 20 x 8, 4 frames."""
    frames = []
    for i in range(4):
        im = pixel.canvas(20, 8)
        pixel.rect(im, 4, 3, 15, 5, ICE)
        pixel.rect(im, 4, 3, 15, 4, RIME)
        pixel.px(im, 15, 3, WHITE), pixel.px(im, 16, 4, ICE), pixel.px(im, 15, 4, ICE)
        for k in range(3):
            x = 5 + k * 3
            pixel.px(im, x, 2 + (i + k) % 2, STEEL), pixel.px(im, x, 5 - (i + k) % 2, STEEL)
        pixel.px(im, 3, 3 + i % 2, VENOM), pixel.px(im, 2, 4, GOBLIN)
        frames.append(pixel.outline(im, INK))
    return style.strip(frames), (20, 8), 12, True, (10, 4)


def fx_bile() -> tuple:
    frames = []
    for i in range(4):
        im = pixel.canvas(14, 14)
        pixel.paint_mask(im, pixel.disc_mask(14, 14, 7, 7, 4.2 - (i % 2) * 0.5), GOBLIN)
        pixel.paint_mask(im, pixel.disc_mask(14, 14, 6.5, 6.5, 2.6), VENOM)
        pixel.px(im, 6, 5, WHITE)
        for k in range(2):
            a = i * 1.6 + k * 3.1
            pixel.px(im, int(7 + math.cos(a) * 5.4), int(7 + math.sin(a) * 5.4), VENOM)
        frames.append(pixel.outline(im, INK))
    return style.strip(frames), (14, 14), 12, True, (7, 7)


def fx_whirl() -> tuple:
    """The Maelstrom's turning water, 64 x 64 (a ring of foam arcs), 6 frames."""
    frames = []
    for i in range(6):
        im = pixel.canvas(64, 64)
        for arm in range(4):
            for t in range(60):
                a = arm * math.pi / 2 + t * 0.075 + i * 0.26
                rad = 4 + t * 0.5
                x, y = int(31.5 + math.cos(a) * rad), int(31.5 + math.sin(a) * rad * 0.9)
                pixel.px(im, x, y, WHITE if t % 9 == 0 else RIME if t % 3 == 0 else ICE)
                if t > 18:
                    pixel.px(im, x + 1, y, STEEL)
        frames.append(im)
    return style.strip(frames), (64, 64), 8, True, (32, 32)


def build() -> None:
    cs = [
        Creature("siren_queen", 32, 32, 28, siren_frame, siren_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("rotgull_serpent", 48, 48, 44, serpent_frame, serpent_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("tide_broker", 32, 32, 28, broker_frame, broker_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("squallmaw", 48, 48, 43, maw_frame, maw_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("trench_colossus", 48, 48, 44, colossus_frame, colossus_poses),
        Creature("brinefather", 64, 64, 60, brine_frame, brine_poses, ("idle", "move", "attack", "attack2", "death")),
    ]
    fx = {"rotgull_serpent_feather": fx_feather(), "rotgull_serpent_bile": fx_bile(), "brinefather_maelstrom": fx_whirl()}
    build_family("seaborn", cs, fx)


if __name__ == "__main__":
    build()
