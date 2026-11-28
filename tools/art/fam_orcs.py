"""Orcs: the Orc Javelineer, Orc Raider, Orc Bonebreaker and Orc Shaman (the Warchief and the Overlord are bosses
and belong to the boss art).

    python tools/art/build_all.py fam_orcs

One body plan: broad, hunched, long-armed, dark-green skin (the slice goblin's dark ramp), a heavy jaw with upward
tusks, Brick war paint, hide and iron. Raider: cleaver and mohawk. Bonebreaker: larger (48), bare-chested, a stone-
headed maul. Javelineer: headband, quiver and a javelin. Shaman: skull headdress, ragged robe, a skull staff, and a
second strip (chant) for Warding Chant. Built on monkit's biped. fx/orc_javelin, fx/orc_hex_bolt, fx/orc_ward.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from monkit import *  # noqa: F401,F403
from monkit import (BIPED, biped_attack, biped_death, biped_frame, biped_idle, biped_walk, fx_disc, fx_ellipse_ring,
                    fx_outline, fxc, fx_line, mat, run_family)

mat("o_skin", [DEEP, PINE, GOBLIN, VENOM], 1, lit=0.66, mid=0.06)
mat("o_skin_d", [DEEP, PINE, GOBLIN, VENOM], 0, lit=0.8, mid=-0.2)
mat("o_hide", [MAROON, BARK, LEATHER, TAN], 1, lit=0.62, mid=0.05)
mat("o_hair", [DEEP, MAROON, BARK, LEATHER], 1, lit=0.6, mid=0.05)
mat("o_bone", [BARK, LEATHER, TAN, FAIR, RIME], 2, lit=0.55, mid=0.0)
mat("o_robe", [DEEP, MAROON, BRICK, EMBER], 1, lit=0.62, mid=0.05)
mat("o_iron", [DEEP, SLATE, IRON, RIME], 1, lit=0.55, mid=0.0)


def wa(c, default_up=-1.25):
    """Weapon angle: along the arm when attacking, upright at rest."""
    P = c.P
    if "wa" in P:
        return P["wa"]
    if P.get("wh") is None:
        return default_up if not c.side else -1.2
    d = (c.wh[0] - c.wsh[0], c.wh[1] - c.wsh[1])
    return math.atan2(d[1], d[0])


def orc_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    sk = S["skin"]
    zh, zd = c.zh, c.zh + 1.0
    jaw = P.get("jaw", 0.0)
    hair = S.get("hair")
    if c.side:
        r.tri(sk, (H[0] - 2.4 * s, H[1] - 1.0 * s), (H[0] - 2.2 * s, H[1] + 1.2 * s), (H[0] - 5.2 * s, H[1] - 2.6 * s), 4.0)
        r.ellipse(sk, *H, 4.2 * s, 3.9 * s, zh)
        r.capsule(sk, H[0] + 1.0 * s, H[1] + 2.0 * s, H[0] + 3.8 * s, H[1] + 1.8 * s, 2.0 * s, 1.9 * s, zh + 0.2)
        r.line(WHITE, H[0] + 3.4 * s, H[1] + 1.6 * s, H[0] + 3.6 * s, H[1] - 0.6 * s, zd)  # tusk
        r.line(INK, H[0] + 1.2 * s, H[1] + 3.0 * s, H[0] + 3.6 * s, H[1] + 3.0 * s + jaw, zd)
        r.dot(FLAME, H[0] + 1.8 * s, H[1] - 0.2 * s, zd)
        r.line(DEEP, H[0] + 0.6 * s, H[1] - 1.3 * s, H[0] + 3.0 * s, H[1] - 0.6 * s, zd)
        if S.get("paint"):
            r.line(BRICK, H[0] - 0.4 * s, H[1] + 0.6 * s, H[0] + 0.8 * s, H[1] + 2.6 * s, zd)
    else:
        for sx in (-1, 1):
            r.tri(sk, (H[0] + sx * 3.8 * s, H[1] - 1.0 * s), (H[0] + sx * 4.2 * s, H[1] + 1.0 * s), (H[0] + sx * 6.8 * s, H[1] - 2.8 * s), 4.0)
        r.ellipse(sk, *H, 4.8 * s, 4.2 * s, zh)
        if c.front:
            r.ellipse(sk, H[0], H[1] + 2.4 * s, 4.2 * s, 2.4 * s, zh + 0.1)
            r.dot(FLAME, H[0] - 2.2 * s, H[1] - 0.2 * s, zd)
            r.dot(FLAME, H[0] + 1.8 * s, H[1] - 0.2 * s, zd)
            r.line(DEEP, H[0] - 3.4 * s, H[1] - 1.8 * s, H[0] - 1.0 * s, H[1] - 0.8 * s, zd)
            r.line(DEEP, H[0] + 3.0 * s, H[1] - 1.8 * s, H[0] + 0.6 * s, H[1] - 0.8 * s, zd)
            if jaw > 0.5:
                r.ellipse("mouth", H[0], H[1] + 3.2 * s, 2.4 * s, 0.8 + jaw * 0.8, zd)
            else:
                r.line(INK, H[0] - 2.2 * s, H[1] + 3.2 * s, H[0] + 1.8 * s, H[1] + 3.2 * s, zd)
            for sx in (-1, 1):
                r.line(WHITE, H[0] + sx * 2.8 * s - 0.4, H[1] + 3.2 * s, H[0] + sx * 2.8 * s - 0.4, H[1] + 1.0 * s, zd + 0.1)
            if S.get("paint"):
                r.line(BRICK, H[0] - 3.8 * s, H[1] + 0.4 * s, H[0] - 2.0 * s, H[1] + 2.4 * s, zd)
                r.line(BRICK, H[0] + 3.4 * s, H[1] + 0.4 * s, H[0] + 1.6 * s, H[1] + 2.4 * s, zd)
    if hair:
        hair(r, c)


def mohawk(r, c):
    s, H = c.s, c.H
    if c.side:
        for k in range(4):
            r.tri("o_hair", (H[0] - 2.6 * s + k * 1.5 * s, H[1] - 3.2 * s), (H[0] - 1.2 * s + k * 1.5 * s, H[1] - 3.4 * s), (H[0] - 3.4 * s + k * 1.5 * s, H[1] - 6.4 * s), 5.5)
    elif c.front:
        for k in (-1, 0, 1):
            r.tri("o_hair", (H[0] + k * 1.6 * s - 1.0 * s, H[1] - 3.6 * s), (H[0] + k * 1.6 * s + 1.0 * s, H[1] - 3.6 * s), (H[0] + k * 1.8 * s, H[1] - 7.2 * s), 5.5)
    else:
        for k in (-1, 0, 1):
            r.tri("o_hair", (H[0] + k * 1.6 * s - 1.0 * s, H[1] - 1.0 * s), (H[0] + k * 1.6 * s + 1.0 * s, H[1] - 1.0 * s), (H[0] + k * 1.8 * s, H[1] - 6.0 * s), 5.5)
        r.ellipse("o_hair", H[0], H[1] - 0.4 * s, 1.6 * s, 3.0 * s, 5.6)


def headband(r, c):
    s, H = c.s, c.H
    if c.front:
        r.line(BRICK, H[0] - 4.4 * s, H[1] - 1.8 * s, H[0] + 4.4 * s, H[1] - 1.8 * s, 5.5)
        r.line(MAROON, H[0] - 4.2 * s, H[1] - 1.0 * s, H[0] + 4.2 * s, H[1] - 1.0 * s, 5.5)
        r.line(BRICK, H[0] + 4.4 * s, H[1] - 1.8 * s, H[0] + 6.4 * s, H[1] + 0.4 * s, 5.5)
    elif c.side:
        r.line(BRICK, H[0] - 3.8 * s, H[1] - 1.6 * s, H[0] + 3.4 * s, H[1] - 1.8 * s, 5.5)
        r.line(BRICK, H[0] - 3.8 * s, H[1] - 1.6 * s, H[0] - 6.4 * s, H[1] - 0.2 * s, 5.5)
    else:
        r.line(BRICK, H[0] - 4.4 * s, H[1] - 0.8 * s, H[0] + 4.4 * s, H[1] - 0.8 * s, 5.5)
        r.line(BRICK, H[0], H[1] - 0.8 * s, H[0] - 1.0 * s, H[1] + 2.4 * s, 5.5)


def stud_bald(r, c):
    s, H = c.s, c.H
    if c.front:
        for k in (-1, 0, 1):
            r.dot(RIME, H[0] + k * 2.0 * s, H[1] - 3.2 * s, 5.5)
        r.line(BARK, H[0] - 2.6 * s, H[1] - 2.8 * s, H[0] - 1.4 * s, H[1] - 1.2 * s, 5.4)  # a scar
    elif c.side:
        for k in range(3):
            r.dot(RIME, H[0] - 1.6 * s + k * 1.8 * s, H[1] - 3.6 * s, 5.5)
    else:
        for k in (-1, 0, 1):
            r.dot(RIME, H[0] + k * 2.0 * s, H[1] - 2.6 * s, 5.5)


def skull_dress(r, c):
    """The shaman's headdress: a skull on the brow and feathers raked back."""
    s, H = c.s, c.H
    if c.front:
        r.ellipse("o_bone", H[0], H[1] - 4.6 * s, 2.6 * s, 2.0 * s, 5.6)
        r.dot(INK, H[0] - 1.0 * s, H[1] - 4.6 * s, 5.8)
        r.dot(INK, H[0] + 0.6 * s, H[1] - 4.6 * s, 5.8)
        for sx in (-1, 1):
            r.limb("o_robe", [(H[0] + sx * 3.0 * s, H[1] - 4.6 * s), (H[0] + sx * 5.2 * s, H[1] - 7.6 * s)], [1.0 * s, 0.6 * s], 5.4)
            r.dot(RIME, H[0] + sx * 5.4 * s, H[1] - 8.0 * s, 5.5)
    elif c.side:
        r.ellipse("o_bone", H[0] + 0.8 * s, H[1] - 3.6 * s, 2.6 * s, 2.2 * s, 5.6)
        r.dot(INK, H[0] + 1.6 * s, H[1] - 3.6 * s, 5.8)
        r.limb("o_robe", [(H[0] - 2.0 * s, H[1] - 4.0 * s), (H[0] - 5.4 * s, H[1] - 6.6 * s)], [1.0 * s, 0.6 * s], 5.4)
        r.dot(RIME, H[0] - 5.8 * s, H[1] - 7.0 * s, 5.5)
    else:
        for sx in (-1, 1):
            r.limb("o_robe", [(H[0] + sx * 2.0 * s, H[1] - 3.0 * s), (H[0] + sx * 4.6 * s, H[1] - 6.8 * s)], [1.2 * s, 0.6 * s], 5.4)
        r.ellipse("o_bone", H[0], H[1] - 1.6 * s, 2.4 * s, 2.0 * s, 5.6)


def pauldrons(r, c):
    s, T = c.s, c.T
    if c.side:
        r.ellipse("o_iron", T[0] + 0.4 * s, T[1] - 3.2 * s, 2.6 * s, 2.0 * s, 6.0)
    else:
        for sx in (-1, 1):
            r.ellipse("o_iron", T[0] + sx * c.trx * 0.95, T[1] - 3.4 * s, 2.4 * s, 2.0 * s, 6.0 if c.front else 2.6)
            if c.front:
                r.dot(RIME, T[0] + sx * c.trx * 0.95 - 0.6, T[1] - 4.0 * s, 6.1)


def jerkin(c1="o_hide"):
    def fn(r, c):
        s, T = c.s, c.T
        if c.side:
            r.ellipse(c1, T[0] - 0.4 * s, T[1] + 0.2 * s, 3.6 * s, 4.4 * s, 3.0, a=-0.4)
            r.line(BARK, T[0] - 3.0 * s, T[1] + 3.4 * s, T[0] + 2.0 * s, T[1] + 3.6 * s, 3.1)
        else:
            r.ellipse(c1, T[0], T[1] + 0.4 * s, c.trx * 0.92, c.try_ * 0.96, 3.0)
            r.line(BARK, T[0] - c.trx * 0.9, T[1] + 2.8 * s, T[0] + c.trx * 0.9, T[1] + 2.8 * s, 3.1)
            if c.front:
                r.line(BARK, T[0] - 1.0 * s, T[1] - 3.4 * s, T[0] + 1.0 * s, T[1] + 2.6 * s, 3.1)
        lo = T[1] + 3.4 * s
        r.poly("o_hide", [(T[0] - 4.2 * s, lo), (T[0] + 4.2 * s, lo), (T[0] + 3.6 * s, lo + 3.4 * s), (T[0] + 1.2 * s, lo + 4.2 * s), (T[0] - 1.2 * s, lo + 3.4 * s), (T[0] - 3.8 * s, lo + 3.8 * s)], 3.05)
    return fn


def bare_chest(r, c):
    s, T = c.s, c.T
    if c.front:
        for sx in (-1, 1):
            r.ellipse("o_skin", T[0] + sx * 2.4 * s, T[1] - 1.2 * s, 2.4 * s, 2.0 * s, 2.5)
        for k in range(5):  # a necklace of teeth
            r.dot(WHITE if k % 2 else FAIR, T[0] - 3.0 * s + k * 1.5 * s, T[1] - 3.6 * s + (1.4 - abs(k - 2) * 0.7) * s, 3.2)
        r.line(BRICK, T[0] - 3.4 * s, T[1] + 0.6 * s, T[0] - 1.4 * s, T[1] + 2.6 * s, 3.1)
        r.line(BRICK, T[0] + 3.4 * s, T[1] + 0.6 * s, T[0] + 1.4 * s, T[1] + 2.6 * s, 3.1)
    lo = T[1] + 3.6 * s
    r.poly("o_hide", [(T[0] - 4.8 * s, lo), (T[0] + 4.8 * s, lo), (T[0] + 4.2 * s, lo + 3.6 * s), (T[0] + 1.4 * s, lo + 4.6 * s), (T[0] - 1.4 * s, lo + 3.6 * s), (T[0] - 4.2 * s, lo + 4.0 * s)], 3.05)
    r.line(IRON, T[0] - 4.6 * s, lo, T[0] + 4.6 * s, lo, 3.2)


def robe(r, c):
    s, T = c.s, c.T
    lo = T[1] + 2.0 * s
    if c.side:
        pts = [(T[0] - 3.8 * s, lo - 2 * s), (T[0] + 3.6 * s, lo - 2 * s), (T[0] + 4.0 * s, lo + 5.0 * s), (T[0] + 2.0 * s, lo + 6.4 * s), (T[0] + 0.2 * s, lo + 5.2 * s), (T[0] - 2.0 * s, lo + 6.6 * s), (T[0] - 4.2 * s, lo + 5.0 * s)]
    else:
        pts = [(T[0] - c.trx, lo - 2 * s), (T[0] + c.trx, lo - 2 * s), (T[0] + 5.2 * s, lo + 5.0 * s), (T[0] + 3.0 * s, lo + 6.4 * s), (T[0] + 1.0 * s, lo + 5.2 * s), (T[0] - 1.2 * s, lo + 6.6 * s), (T[0] - 3.4 * s, lo + 5.2 * s), (T[0] - 5.2 * s, lo + 6.0 * s)]
    r.poly("o_robe", pts, 3.0)
    r.line(MAROON, pts[1][0] - 1, pts[1][1] + 2, pts[3][0], pts[3][1] - 1, 3.1)
    if c.front:
        r.line(LEATHER, T[0] - c.trx * 0.8, T[1] + 1.4 * s, T[0] + c.trx * 0.8, T[1] + 1.4 * s, 3.2)
        r.dot(RIME, T[0], T[1] + 1.4 * s, 3.3)


def quiver(r, c):
    s, T = c.s, c.T
    if c.side:
        r.capsule("o_hide", T[0] - 3.4 * s, T[1] - 4.6 * s, T[0] - 2.0 * s, T[1] + 3.0 * s, 1.6 * s, 1.4 * s, 0.7)
        for k in range(3):
            r.line(TAN, T[0] - 4.0 * s + k * 0.8, T[1] - 5.4 * s, T[0] - 4.6 * s + k * 0.8, T[1] - 9.0 * s, 0.75)
    elif c.up:
        r.capsule("o_hide", T[0] + 2.0 * s, T[1] - 4.0 * s, T[0] + 1.4 * s, T[1] + 3.4 * s, 1.8 * s, 1.5 * s, 4.0)
        for k in range(3):
            r.line(TAN, T[0] + 1.0 * s + k * 1.0, T[1] - 4.6 * s, T[0] + 0.4 * s + k * 1.4, T[1] - 8.4 * s, 4.1)
    else:
        for k in range(2):
            r.line(TAN, T[0] + 4.4 * s + k, T[1] - 4.0 * s, T[0] + 5.6 * s + k, T[1] - 7.6 * s, 0.9)


# ------------------------------------------------------------------ weapons
def blade_poly(r, base, ang, length, width, mat_, z, notch=True):
    nx, ny = -math.sin(ang), math.cos(ang)
    tip = polar(base, ang, length)
    b1 = polar(base, ang, length * 0.35)
    pts = [(base[0] + nx * width * 0.3, base[1] + ny * width * 0.3), (b1[0] + nx * width, b1[1] + ny * width), (tip[0] + nx * width * 0.6, tip[1] + ny * width * 0.6),
           tip, (b1[0] - nx * width * 0.45, b1[1] - ny * width * 0.45), (base[0] - nx * width * 0.3, base[1] - ny * width * 0.3)]
    r.poly(mat_, pts, z, mode="edge", cast=False)


def cleaver(r, c):
    s, h = c.s, c.wh
    a = wa(c)
    z = 7.0 if not c.up else 1.4
    r.capsule("o_hide", *polar(h, a + math.pi, 2.4 * s), *polar(h, a, 1.6 * s), 0.8 * s, 0.8 * s, z - 0.1, cast=False)
    blade_poly(r, polar(h, a, 1.4 * s), a, 8.2 * s, 2.4 * s, "blade", z)
    r.dot(SLATE, *polar(polar(h, a, 5.6 * s), a + 1.57, 1.2 * s), z + 0.05)


def maul(r, c):
    s, h = c.s, c.wh
    a = wa(c)
    z = 7.0 if not c.up else 1.4
    r.capsule("o_hide", *polar(h, a + math.pi, 3.0 * s), *polar(h, a, 9.0 * s), 0.9 * s, 0.9 * s, z - 0.1, cast=False)
    hd = polar(h, a, 10.6 * s)
    nx, ny = -math.sin(a), math.cos(a)
    ux, uy = math.cos(a), math.sin(a)
    w, l = 3.8 * s, 4.0 * s
    pts = [(hd[0] - ux * l + nx * w, hd[1] - uy * l + ny * w), (hd[0] + ux * l + nx * w, hd[1] + uy * l + ny * w),
           (hd[0] + ux * l - nx * w, hd[1] + uy * l - ny * w), (hd[0] - ux * l - nx * w, hd[1] - uy * l - ny * w)]
    r.poly("stone", pts, z, mode="dome", cast=False)
    for k in (-1, 1):
        q = (hd[0] + nx * w * 0.6 * k, hd[1] + ny * w * 0.6 * k)
        r.dot(WHITE if k > 0 else RIME, q[0], q[1], z + 0.1)  # bone studs
    r.line(BARK, *polar(h, a, 6.0 * s), *polar(h, a, 7.4 * s), z + 0.05)


def javelin(r, c):
    s, h = c.s, c.wh
    if c.P.get("jav") is False:
        return
    a = wa(c)
    z = 7.0 if not c.up else 1.4
    r.capsule("cord", *polar(h, a + math.pi, 4.4 * s), *polar(h, a, 6.0 * s), 0.55 * s, 0.55 * s, z - 0.1, cast=False)
    tip = polar(h, a, 10.6 * s)
    nx, ny = -math.sin(a), math.cos(a)
    b = polar(h, a, 6.4 * s)
    r.poly("blade", [(b[0] + nx * 1.1 * s, b[1] + ny * 1.1 * s), tip, (b[0] - nx * 1.1 * s, b[1] - ny * 1.1 * s)], z, mode="edge", cast=False)
    r.dot(BRICK, *polar(h, a + math.pi, 3.8 * s), z + 0.1)


def staff(r, c):
    s, h = c.s, c.wh
    a = wa(c)
    z = 7.0 if not c.up else 1.4
    r.capsule("o_hide", *polar(h, a + math.pi, 5.0 * s), *polar(h, a, 8.4 * s), 0.8 * s, 0.7 * s, z - 0.1, cast=False)
    tp = polar(h, a, 9.4 * s)
    r.ellipse("o_bone", tp[0], tp[1], 2.4 * s, 2.0 * s, z, cast=False)
    r.dot(INK, tp[0] - 0.8 * s, tp[1] - 0.2, z + 0.1)
    r.dot(INK, tp[0] + 0.8 * s, tp[1] - 0.2, z + 0.1)
    g = c.P.get("glow", 0.0)
    f = (tp[0], tp[1] - 3.0 * s)
    r.ellipse("o_hide", tp[0], tp[1] - 1.6 * s, 0.8 * s, 1.0 * s, z - 0.05, cast=False)
    r.dot(VENOM, f[0], f[1], z + 0.1)
    if g > 0:
        r.dot(VENOM, f[0] - 1.4 * s, f[1] + 0.6 * s, z + 0.1)
        r.dot(GOBLIN, f[0] + 1.4 * s, f[1] + 0.6 * s, z + 0.1)
        r.dot(WHITE, f[0], f[1] - 1.2 * s, z + 0.1)


def orc_creature(cid, S, weapon, attack, extra=None, chant=None):
    S2 = {**BIPED, **S, "weapon": weapon}
    w, h = S2["w"], S2["h"]

    def poses(anim, facing):
        if anim == "idle":
            return biped_idle()
        if anim == "move":
            return biped_walk(facing)
        if anim == "attack":
            return attack(facing)
        if anim == "chant" and chant:
            return chant(facing)
        if anim == "death":
            return [dict(p, jav=False) for p in biped_death()]
        raise KeyError(anim)
    anims = ("idle", "move", "attack") + (("chant",) if chant else ()) + ("death",)
    return dict(id=cid, w=w, h=h, frame=biped_frame(S2), poses=poses, anims=anims, S=S2)


BASE = dict(w=32, h=32, s=1.0, skin="o_skin", dark="o_skin_d", hip=9.0, tor=15.0, trx=5.4, try_=5.0, head_h=21.6, hfwd=3.0, lr=1.7,
            arm=(4.8, 5.0), head=orc_head, foot_r=2.2, hip_w=2.2, stance=3.2)

RAIDER = {**BASE, "hair": mohawk, "paint": True, "torso_deco": lambda r, c: (jerkin()(r, c), pauldrons(r, c))}
BONE = {**BASE, "w": 48, "h": 48, "s": 1.4, "hair": stud_bald, "paint": True, "trx": 5.8, "try_": 5.4, "head_h": 21.0, "lr": 1.8,
        "hip": 8.5, "torso_deco": lambda r, c: (bare_chest(r, c), pauldrons(r, c)), "arm": (5.0, 5.2)}
JAVEL = {**BASE, "hair": headband, "torso_deco": lambda r, c: (jerkin("o_hide")(r, c), quiver(r, c)), "trx": 5.0, "arm": (5.0, 5.2)}
SHAMAN = {**BASE, "hair": skull_dress, "torso_deco": robe, "trx": 4.8, "try_": 4.6, "head_h": 21.6, "lr": 1.45, "hip": 9.5, "legs": True}


def raider_attack(facing):
    out = biped_attack("overhead", facing, 8.0)
    for P in out[:2]:
        P["jaw"] = 0.9
    return out


def bone_attack(facing):
    out = biped_attack("overhead", facing, 7.5)
    for P in out[:2]:
        P["jaw"] = 0.9
    return out


def javel_attack(facing):
    out = biped_attack("shoot", facing)
    out[2]["jav"] = False
    out[3]["jav"] = False
    for k in (2, 3):
        pass
    return out


def shaman_attack(facing):
    out = biped_attack("cast", facing)
    for P in out:
        P["glow"] = 1.0
    out[0]["glow"] = 0.4
    for k in (0, 1, 3):
        out[k]["wa"] = -1.35
    return out


def upright(frames):
    return [dict(p, wa=-1.35) for p in frames]


def shaman_chant(facing):
    return upright(_chant(facing))


def _chant(facing):
    if facing == "side":
        return [dict(by=0.0, hy=-0.6, wh=(4.2, -5.0), oh=(1.0, -9.0), glow=0.4), dict(by=-0.6, hy=-1.0, wh=(4.4, -5.4), oh=(1.0, -10.0), glow=1.0),
                dict(by=0.0, hy=-0.6, wh=(4.2, -5.0), oh=(0.6, -9.4), glow=1.0), dict(by=-0.4, hy=-1.0, wh=(4.4, -5.4), oh=(1.0, -10.0), glow=1.0)]
    d = -1 if facing == "down" else 1
    return [dict(by=0.0, wh=(d * -5.0, -3.0), oh=(d * 5.0, -9.0), glow=0.4), dict(by=-0.6, hy=-0.8, wh=(d * -5.2, -3.4), oh=(d * 5.6, -10.0), glow=1.0),
            dict(by=0.0, wh=(d * -5.0, -3.0), oh=(d * 5.2, -9.4), glow=1.0), dict(by=-0.6, hy=-0.8, wh=(d * -5.2, -3.4), oh=(d * 5.6, -10.0), glow=1.0)]


def build_all():
    return [orc_creature("orc_raider", RAIDER, cleaver, raider_attack),
            orc_creature("orc_bonebreaker", BONE, maul, bone_attack),
            orc_creature("orc_javelineer", JAVEL, javelin, javel_attack),
            orc_creature("orc_shaman", SHAMAN, staff, shaman_attack, chant=shaman_chant)]


# ------------------------------------------------------------------ effects
def javelin_fx():
    img = fxc(26, 7)
    for x in range(2, 20):
        img[3, x] = TAN
        img[2, x] = FAIR if x < 16 else TAN
    for k in range(4):
        for dy in range(-(3 - k) + 1, (3 - k)):
            img[3 + dy, 19 + k] = RIME if dy <= 0 else IRON
    img[3, 23] = WHITE
    for x in (2, 3, 4):
        img[2, x] = BRICK
        img[4, x] = BRICK
    return fx_outline(img)


def hex_fx(i):
    img = fxc(20, 20)
    t = i / 3
    fx_disc(img, 10, 10, 6.5 - t * 1.0, GOBLIN)
    fx_disc(img, 9.5, 9.5, 5.0 - t * 0.8, VENOM)
    fx_disc(img, 9, 9, 2.6, WHITE if i % 2 == 0 else RIME)
    g = np.random.default_rng(40 + i)
    for k in range(6):
        a = g.random() * 6.283
        pixel.px(img, int(10 + math.cos(a) * 8.4), int(10 + math.sin(a) * 8.4), VENOM if k % 2 else LEATHER)
    return fx_outline(img, PINE)


def ward_fx(i):
    img = fxc(48, 32)
    t = i / 3
    fx_ellipse_ring(img, 24, 17, 21, 12, VENOM, 1.4)
    fx_ellipse_ring(img, 24, 17, 18 - t * 2, 10 - t * 1.5, GOBLIN, 1.2)
    for k in range(8):
        a = k * 0.785 + t * 0.8
        x, y = 24 + math.cos(a) * 20, 17 + math.sin(a) * 11.5
        fx_disc(img, x, y, 1.2, WHITE if (k + i) % 2 == 0 else VENOM)
    return fx_outline(img, PINE)


def orc_fx(fam, sheet):
    from sheet import BG_SNOW
    sheet.title("orc effects: javelin, hex bolt, ward")
    jv = javelin_fx()
    fam.single(jv, "fx", "orc_javelin", pivot=(25, 3), extra={"note": "projectile, flies right"})
    hx = style.strip([hex_fx(i) for i in range(4)])
    fam.sheet(hx, "fx", "orc_hex_bolt", (20, 20), 4, fps=12, loop=True, pivot=(10, 10))
    wd = style.strip([ward_fx(i) for i in range(4)])
    fam.sheet(wd, "fx", "orc_ward", (48, 32), 4, fps=8, loop=True, pivot=(24, 17), extra={"note": "ring on the ground around a warded orc (96 px)"})
    for img, name in ((jv, "orc_javelin"), (hx, "orc_hex_bolt"), (wd, "orc_ward")):
        sheet.add(img, name, k=4)
        sheet.add(img, "snow", k=4, bg=BG_SNOW)


def build(review_only=None) -> None:
    run_family("orcs", build_all(), review_only=review_only, extra=orc_fx)
