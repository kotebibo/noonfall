"""Undead: Ghoul, Ghoul Thrall, Wraith, Gravefiend, Charnel Golem, the three Ossuary Knights (Leech, Lance, Ward),
Barrow Knight and Grave Regent. The Vampire and the Thrice-Risen are wardens and are drawn with the bosses.

    python tools/art/build_all.py fam_undead

One hand: cold grey flesh and yellowed bone, Soul-light eyes (never Frost, never Signal), rags, rusted iron and
Soul-dark cloth. Ghoul, thrall, Gravefiend, golem, knights and Regent use monkit's biped; the Wraith is a floating
cloak with its own small rig. Death is the collapse into a heap (the core rises again), so the last frame is a
heap of bones or cloth. The Ossuary Knight's three orders (monsters.json "orders", drawn at its spawn as
Monster.order) are three sheets, their plume the tell: ossuary_knight (the red order, Leech: red plume, sword;
also the knight with no order), ossuary_knight_white (the Lance: white plume, long lance) and ossuary_knight_grey
(the Ward: grey plume, shield); the client draws monster/<kind>_<order> when it exists. blood_thrall is a
knight bled for Duke Veyran's Feast (the Sanguine Bastion's alcoves): bone stained maroon, a torn black plume,
a blood-dark sword. Also fx/undead_raise, fx/grave_knell, fx/charnel_burst, fx/undead_core.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from monkit import *  # noqa: F401,F403
from monkit import (BIPED, biped_attack, biped_death, biped_frame, biped_idle, biped_walk, fx_disc, fx_ellipse_ring,
                    fx_line, fx_outline, fxc, mat, run_family)
from fam_orcs import blade_poly

mat("u_flesh", [SLATE, STEEL, ICE, RIME], 1, lit=0.62, mid=0.08)
mat("u_flesh_d", [DEEP, SLATE, STEEL, ICE], 1, lit=0.78, mid=0.0)
mat("u_bone", [LEATHER, TAN, FAIR, RIME, WHITE], 2, lit=0.6, mid=0.05)
mat("u_bone_d", [BARK, LEATHER, TAN, FAIR], 2, lit=0.8, mid=-0.1)
mat("u_rag", [DEEP, SLATE, STEEL, ICE], 1, lit=0.64, mid=0.05)
mat("u_soul", [DEEP, SOUL_DARK, SOUL_LIGHT], 1, lit=0.62, mid=0.06)
mat("u_soul_d", [DEEP, SOUL_DARK, SOUL_LIGHT], 0, lit=0.8, mid=-0.1)
mat("u_iron", [DEEP, SLATE, IRON, RIME], 1, lit=0.55, mid=0.0, hi=0.9)
mat("u_iron_d", [DEEP, SLATE, IRON, RIME], 0, lit=0.8, mid=-0.1)
mat("u_black", [DEEP, DEEP, SLATE, STEEL], 1, lit=0.55, mid=0.0)
mat("u_corpse", [BARK, LEATHER, TAN, FAIR], 1, lit=0.62, mid=0.06)
mat("u_rust", [MAROON, BARK, LEATHER, TAN], 1, lit=0.6, mid=0.0)
mat("u_raw", [MAROON, BRICK, EMBER, FLAME], 1, lit=0.62, mid=0.06)
mat("k_bone", [IRON, ICE, RIME, WHITE], 2, lit=0.6, mid=0.05)
mat("k_bone_d", [STEEL, IRON, ICE, RIME], 1, lit=0.8, mid=-0.1)
mat("k_red", [MAROON, BRICK, EMBER, FLAME], 2, lit=0.6, mid=0.0)
mat("k_white", [STEEL, ICE, RIME, WHITE], 2, lit=0.6, mid=0.0)
mat("k_grey", [SLATE, STEEL, IRON, ICE], 2, lit=0.6, mid=0.0)
mat("k_bled", [DEEP, MAROON, BRICK, BARK], 2, lit=0.6, mid=0.0)
mat("k_bled_bone", [MAROON, BRICK, ICE, RIME], 2, lit=0.6, mid=0.05)
mat("k_bled_bone_d", [DEEP, MAROON, BRICK, ICE], 1, lit=0.8, mid=-0.1)


def sockets(r, c, spread=1.9, dy=-0.2, size=1, soul=True):
    s, H = c.s, c.H
    z = c.zh + 1.0
    if c.front:
        for dx in (-spread, spread - 0.4):
            r.dot(INK, H[0] + dx * s, H[1] + dy * s, z)
            r.dot(INK, H[0] + dx * s, H[1] + dy * s + 1, z)
            if soul:
                r.dot(SOUL_LIGHT, H[0] + dx * s, H[1] + dy * s + 0.2, z + 0.1)
    elif c.side:
        r.dot(INK, H[0] + 1.6 * s, H[1] + dy * s, z)
        r.dot(INK, H[0] + 1.6 * s, H[1] + dy * s + 1, z)
        if soul:
            r.dot(SOUL_LIGHT, H[0] + 1.6 * s, H[1] + dy * s + 0.2, z + 0.1)


def teeth(r, c, wide=2.6, y=2.8, jaw=0.0):
    s, H = c.s, c.H
    z = c.zh + 1.0
    if c.front:
        if jaw > 0.4:
            r.ellipse("mouth", H[0], H[1] + (y + 0.4) * s, wide * s, 0.8 + jaw * 0.9, z)
        r.line(INK, H[0] - wide * s, H[1] + y * s, H[0] + wide * s, H[1] + y * s, z)
        for k in range(-2, 3):
            r.dot(WHITE, H[0] + k * 1.0 * s, H[1] + (y - 0.8) * s, z + 0.1)
    elif c.side:
        r.line(INK, H[0] + 0.8 * s, H[1] + (y + 0.2) * s, H[0] + 3.6 * s, H[1] + (y + 0.2) * s + jaw, z)
        for k in range(3):
            r.dot(WHITE, H[0] + (1.4 + k * 0.9) * s, H[1] + (y - 0.6) * s, z + 0.1)


# ------------------------------------------------------------------ ghoul and thrall
def ghoul_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    sk = S["skin"]
    jaw = P.get("jaw", 0.0)
    z = c.zh
    if c.side:
        r.ellipse(sk, *H, 3.8 * s, 3.6 * s, z)
        r.capsule(sk, H[0] + 1.2 * s, H[1] + 1.8 * s, H[0] + 3.8 * s, H[1] + 1.6 * s, 1.8 * s, 1.5 * s, z + 0.2)
        r.shaggy("u_rag", H[0] - 1.4 * s, H[1] - 1.6 * s, 3.4 * s, 2.2 * s, z + 0.3, tufts=4, depth=0.3, a0=3.2, a1=6.2)
        r.tri(sk, (H[0] - 2.4 * s, H[1] - 0.8 * s), (H[0] - 2.2 * s, H[1] + 1.0 * s), (H[0] - 5.0 * s, H[1] - 2.0 * s), z - 0.2)
    else:
        r.ellipse(sk, *H, 4.2 * s, 3.8 * s, z)
        r.shaggy("u_rag", H[0], H[1] - 2.4 * s, 3.6 * s, 1.5 * s, z + 0.3, tufts=5, depth=0.3, a0=3.4, a1=6.0)
        for sx in (-1, 1):
            r.tri(sk, (H[0] + sx * 3.8 * s, H[1] - 0.6 * s), (H[0] + sx * 4.0 * s, H[1] + 1.0 * s), (H[0] + sx * 6.2 * s, H[1] - 2.4 * s), z - 0.2)
    sockets(r, c)
    teeth(r, c, 2.4, 2.8, jaw)


def ghoul_torso(r, c):
    s, T, S = c.s, c.T, c.S
    a = -0.5 if c.side else 0.0
    r.ellipse(S["skin"], *T, S["trx"] * s * (0.92 if c.side else 1.0), S["try_"] * s, c.zt, a=a)
    if not c.up:
        for k in (-1, 0, 1):  # ribs
            r.line(DEEP, T[0] - 2.6 * s + (1.0 * s if c.side else 0), T[1] - 1.8 * s + k * 1.8 * s, T[0] + 1.6 * s, T[1] - 1.8 * s + k * 1.8 * s, c.zt + 0.1)
    else:
        r.line(DEEP, T[0], T[1] - 3.6 * s, T[0], T[1] + 2.6 * s, c.zt + 0.1)
    lo = T[1] + 3.4 * s
    if c.side:
        pts = [(T[0] - 3.2 * s, lo), (T[0] + 3.0 * s, lo), (T[0] + 2.6 * s, lo + 2.8 * s), (T[0] + 0.6 * s, lo + 3.6 * s), (T[0] - 1.4 * s, lo + 2.6 * s), (T[0] - 3.0 * s, lo + 3.2 * s)]
    else:
        pts = [(T[0] - 3.6 * s, lo), (T[0] + 3.6 * s, lo), (T[0] + 3.0 * s, lo + 3.0 * s), (T[0] + 1.0 * s, lo + 3.8 * s), (T[0] - 1.0 * s, lo + 3.0 * s), (T[0] - 3.2 * s, lo + 3.6 * s)]
    r.poly("u_rag", pts, 3.0)


def claw_dots(n=3, down=2.2):
    def fn(r, c):
        s = c.s
        for h_ in (c.wh, c.oh):
            for k in range(n):
                r.dot(RIME, h_[0] + (k - (n - 1) / 2) * 1.1 * s, h_[1] + down * s, 7.0)
    return fn


GHOUL = dict(w=32, h=32, s=1.0, skin="u_flesh", dark="u_flesh_d", hip=9.0, tor=14.0, trx=4.2, try_=4.6, head_h=20.4, hfwd=4.2, lr=1.15,
             arm=(5.8, 6.0), head=ghoul_head, torso=ghoul_torso, post=claw_dots(), foot_r=2.0)
THRALL = {**GHOUL, "w": 24, "h": 24, "s": 0.74, "hip": 8.0, "tor": 12.6, "head_h": 19.0}


def ghoul_attack(facing):
    out = biped_attack("thrust", facing, 8.0)
    for k, P in enumerate(out):
        P["jaw"] = 1.0 if k in (0, 2) else 0.4
        if facing == "side":
            P["oh"] = (P["wh"][0] - 1.0, P["wh"][1] + 1.5)
    return out


# ------------------------------------------------------------------ skeleton knights and the barrow knight
def knight_skull(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    z = c.zh
    plume = S["plume"]
    bone = S.get("bone", "k_bone")
    if c.side:
        r.ellipse(bone, *H, 3.6 * s, 3.4 * s, z)
        r.capsule(bone, H[0] + 1.2 * s, H[1] + 1.6 * s, H[0] + 3.2 * s, H[1] + 1.6 * s, 1.5 * s, 1.3 * s, z + 0.1)
        r.shaggy("u_iron", H[0] - 0.2 * s, H[1] - 1.9 * s, 3.8 * s, 2.1 * s, z + 0.4, tufts=1, depth=0.0, a0=3.3, a1=6.1)
        r.poly("u_iron", [(H[0] - 3.4 * s, H[1] - 1.0 * s), (H[0] - 2.2 * s, H[1] + 2.4 * s), (H[0] - 0.4 * s, H[1] + 0.8 * s)], z + 0.5, mode="edge")
        for k in range(4):
            r.tri(plume, (H[0] - 2.2 * s + k * 1.0 * s, H[1] - 3.2 * s), (H[0] - 1.2 * s + k * 1.0 * s, H[1] - 3.4 * s), (H[0] - 4.8 * s + k * 0.2 * s, H[1] - 6.8 * s + k * 0.8 * s), z + 0.6)
    else:
        r.ellipse(bone, *H, 4.0 * s, 3.7 * s, z)
        if c.front:
            r.ellipse(bone, H[0], H[1] + 2.2 * s, 2.8 * s, 2.0 * s, z + 0.1)
        r.shaggy("u_iron", H[0], H[1] - 1.9 * s, 4.2 * s, 2.1 * s, z + 0.4, tufts=1, depth=0.0, a0=3.3, a1=6.1)
        if c.front:
            r.line("u_iron" and DEEP, H[0], H[1] - 3.0 * s, H[0], H[1] + 0.2 * s, z + 0.5)  # nasal bar shadow
            for sx in (-1, 1):
                r.poly("u_iron", [(H[0] + sx * 3.8 * s, H[1] - 0.4 * s), (H[0] + sx * 3.4 * s, H[1] + 3.0 * s), (H[0] + sx * 2.4 * s, H[1] + 1.0 * s)], z + 0.5, mode="edge")
        for k in (-1, 0, 1):
            r.tri(plume, (H[0] + k * 1.6 * s - 1.0 * s, H[1] - 3.6 * s), (H[0] + k * 1.6 * s + 1.0 * s, H[1] - 3.6 * s), (H[0] + k * 2.0 * s, H[1] - 7.6 * s), z + 0.6)
    sockets(r, c)
    if c.front:
        teeth(r, c, 1.8, 3.0, P.get("jaw", 0.0))


def knight_torso(r, c):
    s, T, S = c.s, c.T, c.S
    a = -0.5 if c.side else 0.0
    bled = "bone" in S                    # a Blood Thrall: the bone stained, the spine running red
    r.ellipse(S.get("bone", "k_bone"), *T, S["trx"] * s * (0.92 if c.side else 1.0) * 0.9, S["try_"] * s, c.zt, a=a)
    # the ribcage, open below a short breastplate: dark gaps between the ribs, a spine behind
    if c.front:
        for k in range(4):
            y = T[1] - 0.4 * s + k * 1.5 * s
            r.line(INK, T[0] - 3.2 * s, y, T[0] - 0.8 * s, y, c.zt + 0.05)
            r.line(INK, T[0] + 0.8 * s, y, T[0] + 3.2 * s, y, c.zt + 0.05)
        r.line(BRICK if bled else WHITE, T[0], T[1] - 0.6 * s, T[0], T[1] + 5.0 * s, c.zt + 0.06)
    elif c.side:
        for k in range(4):
            y = T[1] - 0.4 * s + k * 1.5 * s
            r.line(INK, T[0] - 1.6 * s, y, T[0] + 2.4 * s, y + 0.4, c.zt + 0.05)
    else:
        for k in range(4):
            y = T[1] - 1.4 * s + k * 1.5 * s
            r.line(INK, T[0] - 3.0 * s, y, T[0] - 0.8 * s, y + 0.6, c.zt + 0.05)
            r.line(INK, T[0] + 0.8 * s, y + 0.6, T[0] + 3.0 * s, y, c.zt + 0.05)
        for k in range(6):
            r.dot((BRICK if k % 2 == 0 else MAROON) if bled else (WHITE if k % 2 == 0 else ICE), T[0], T[1] - 3.4 * s + k * 1.5 * s, c.zt + 0.1)
    lo = T[1] + 3.4 * s  # a pelvis of bone, then a short tattered tabard
    r.ellipse(S.get("dark", "k_bone_d") if bled else "k_bone_d", T[0], lo + 0.6 * s, 3.0 * s, 1.5 * s, c.zt + 0.02)
    # a rusted gorget and breastplate over the upper chest only
    if c.side:
        r.ellipse("u_iron", T[0] + 0.4 * s, T[1] - 2.0 * s, 3.2 * s, 2.4 * s, 3.0, a=-0.4)
    else:
        r.poly("u_iron", [(T[0] - c.trx * 0.95, T[1] - 3.6 * s), (T[0] + c.trx * 0.95, T[1] - 3.6 * s), (T[0] + c.trx * 0.75, T[1] - 0.2 * s), (T[0], T[1] + 0.6 * s), (T[0] - c.trx * 0.75, T[1] - 0.2 * s)], 3.0)
        if c.front:
            r.line(RIME, T[0] - 2.4 * s, T[1] - 2.8 * s, T[0] - 1.0 * s, T[1] - 2.8 * s, 3.1)
            r.dot(S["plume_dot"], T[0], T[1] - 1.2 * s, 3.2)
    r.poly("u_rag", [(T[0] - 2.8 * s, lo + 1.2 * s), (T[0] + 2.8 * s, lo + 1.2 * s), (T[0] + 2.4 * s, lo + 4.0 * s), (T[0] + 0.8 * s, lo + 3.0 * s), (T[0] - 0.4 * s, lo + 4.4 * s), (T[0] - 2.4 * s, lo + 3.4 * s)], 3.4)
    r.line(S["plume_dot"], T[0] - 2.6 * s, lo + 1.8, T[0] + 2.6 * s, lo + 1.8, 3.5)
    for sx in (-1, 1) if not c.side else (1,):
        r.ellipse("u_iron", T[0] + sx * (c.trx * 0.95 if not c.side else 0.6), T[1] - 3.2 * s, 2.2 * s, 1.8 * s, 6.0 if not c.up else 2.6)


def sword_w(r, c):
    s, h = c.s, c.wh
    from fam_orcs import wa
    a = wa(c)
    z = 7.0 if not c.up else 1.4
    r.capsule("u_rust", *polar(h, a + math.pi, 2.2 * s), *polar(h, a, 1.2 * s), 0.7 * s, 0.7 * s, z - 0.1, cast=False)
    r.line(IRON, *polar(polar(h, a, 1.6 * s), a + 1.57, 1.8 * s), *polar(polar(h, a, 1.6 * s), a - 1.57, 1.8 * s), z + 0.05)
    blade_poly(r, polar(h, a, 2.0 * s), a, 9.0 * s, 1.5 * s, "blade", z)


def lance_w(r, c):
    s, h = c.s, c.wh
    from fam_orcs import wa
    a = wa(c)
    z = 7.0 if not c.up else 1.4
    r.capsule("u_rust", *polar(h, a + math.pi, 5.0 * s), *polar(h, a, 9.0 * s), 0.7 * s, 0.6 * s, z - 0.1, cast=False)
    tip = polar(h, a, 14.0 * s)
    nx, ny = -math.sin(a), math.cos(a)
    b = polar(h, a, 9.0 * s)
    r.poly("blade", [(b[0] + nx * 1.4 * s, b[1] + ny * 1.4 * s), tip, (b[0] - nx * 1.4 * s, b[1] - ny * 1.4 * s)], z, mode="edge", cast=False)
    r.dot(WHITE, *polar(h, a + math.pi, 4.4 * s), z + 0.1)


def ward_w(r, c):
    """Sword in the weapon hand and a round shield on the other arm."""
    sword_w(r, c)
    s, h = c.s, c.oh
    z = 7.2 if not c.up else 1.6
    r.ellipse("u_iron", h[0] + (0.8 * s if c.side else 0), h[1] - 0.6 * s, 3.4 * s, 3.8 * s, z if not c.up else 1.0)
    r.ellipse("k_grey", h[0] + (0.8 * s if c.side else 0), h[1] - 0.6 * s, 1.5 * s, 1.7 * s, (z + 0.1) if not c.up else 1.1)
    r.dot(RIME, h[0] + (0.8 * s if c.side else 0), h[1] - 0.6 * s, (z + 0.2) if not c.up else 1.2)


def knight_spec(plume, dotc, weapon):
    return {**BIPED, "w": 32, "h": 32, "s": 1.0, "skin": "k_bone", "dark": "k_bone_d", "hip": 9.5, "tor": 15.4, "trx": 4.6, "try_": 4.8, "head_h": 22.4,
            "lr": 0.9, "arm": (4.8, 5.0), "head": knight_skull, "torso": knight_torso, "plume": plume, "plume_dot": dotc, "weapon": weapon, "foot_r": 1.9}


def knight_attack(kind):
    def fn(facing):
        if kind == "lance":
            out = biped_attack("thrust", facing, 9.0)
            for P in out:
                P["jaw"] = 0.0
            return out
        out = biped_attack("overhead", facing, 8.0)
        return out
    return fn


# barrow knight: full black plate, horned helm, greatsword and a ragged cape
def barrow_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    z = c.zh
    if c.side:
        r.ellipse("u_black", *H, 3.8 * s, 3.6 * s, z)
        r.capsule("u_black", H[0] + 1.0 * s, H[1] + 1.4 * s, H[0] + 3.2 * s, H[1] + 1.6 * s, 1.8 * s, 1.5 * s, z + 0.1)
        r.dot(SOUL_LIGHT, H[0] + 1.8 * s, H[1] - 0.2 * s, z + 1.0)
        r.dot(SOUL_LIGHT, H[0] + 2.8 * s, H[1] - 0.2 * s, z + 1.0)
        r.limb("horn", [(H[0] - 0.4 * s, H[1] - 2.8 * s), (H[0] - 2.4 * s, H[1] - 5.2 * s), (H[0] - 1.0 * s, H[1] - 7.6 * s)], [1.2 * s, 1.0 * s, 0.4 * s], z + 0.3, sep=True)
        r.line(IRON, H[0] - 1.0 * s, H[1] - 1.6 * s, H[0] + 3.0 * s, H[1] - 1.6 * s, z + 0.5)
    else:
        r.ellipse("u_black", *H, 4.2 * s, 3.9 * s, z)
        if c.front:
            r.line(IRON, H[0] - 3.6 * s, H[1] - 0.6 * s, H[0] + 3.6 * s, H[1] - 0.6 * s, z + 0.5)
            r.line(DEEP, H[0] - 3.0 * s, H[1] + 0.2 * s, H[0] + 3.0 * s, H[1] + 0.2 * s, z + 0.5)
            r.dot(SOUL_LIGHT, H[0] - 1.8 * s, H[1] - 0.1 * s, z + 1.0)
            r.dot(SOUL_LIGHT, H[0] + 1.4 * s, H[1] - 0.1 * s, z + 1.0)
            r.line(IRON, H[0], H[1] + 0.8 * s, H[0], H[1] + 3.6 * s, z + 0.5)
        for sx in (-1, 1):
            r.limb("horn", [(H[0] + sx * 3.4 * s, H[1] - 2.0 * s), (H[0] + sx * 5.6 * s, H[1] - 3.6 * s), (H[0] + sx * 5.0 * s, H[1] - 6.8 * s)], [1.3 * s, 1.0 * s, 0.4 * s], z + 0.3, sep=True)


def barrow_cape(r, c):
    s, T = c.s, c.T
    if c.front:
        for sx in (-1, 1):
            r.poly("u_soul", [(T[0] + sx * 4.6 * s, T[1] - 3.6 * s), (T[0] + sx * 6.0 * s, T[1] + 6.0 * s), (T[0] + sx * 4.0 * s, T[1] + 4.6 * s), (T[0] + sx * 3.0 * s, T[1] + 7.0 * s), (T[0] + sx * 2.0 * s, T[1] + 3.0 * s)], 0.8)
    elif c.side:
        r.poly("u_soul", [(T[0] - 2.6 * s, T[1] - 3.8 * s), (T[0] - 7.0 * s, T[1] + 5.6 * s), (T[0] - 4.6 * s, T[1] + 4.4 * s), (T[0] - 3.4 * s, T[1] + 7.2 * s), (T[0] - 1.6 * s, T[1] + 3.0 * s)], 0.8)
    else:
        r.poly("u_soul", [(T[0] - 5.0 * s, T[1] - 4.0 * s), (T[0] + 5.0 * s, T[1] - 4.0 * s), (T[0] + 6.4 * s, T[1] + 7.0 * s), (T[0] + 3.4 * s, T[1] + 5.6 * s), (T[0] + 1.0 * s, T[1] + 8.0 * s), (T[0] - 1.8 * s, T[1] + 5.8 * s), (T[0] - 4.4 * s, T[1] + 7.4 * s), (T[0] - 6.2 * s, T[1] + 6.4 * s)], 4.5)
        r.line(SOUL_LIGHT, T[0] - 4.0 * s, T[1] - 3.6 * s, T[0] + 4.0 * s, T[1] - 3.6 * s, 4.6)


def barrow_torso(r, c):
    s, T, S = c.s, c.T, c.S
    a = -0.5 if c.side else 0.0
    r.ellipse("u_black", *T, S["trx"] * s * (0.92 if c.side else 1.0), S["try_"] * s, c.zt, a=a)
    if c.front:
        r.line(IRON, T[0], T[1] - 4.0 * s, T[0], T[1] + 3.8 * s, c.zt + 0.1)
        r.line(IRON, T[0] - 3.4 * s, T[1] - 1.0 * s, T[0] + 3.4 * s, T[1] - 1.0 * s, c.zt + 0.1)
        r.dot(SOUL_LIGHT, T[0], T[1] - 1.0 * s, c.zt + 0.2)
    lo = T[1] + 3.6 * s
    r.poly("u_black", [(T[0] - 4.4 * s, lo), (T[0] + 4.4 * s, lo), (T[0] + 4.0 * s, lo + 3.2 * s), (T[0], lo + 4.0 * s), (T[0] - 4.0 * s, lo + 3.2 * s)], 3.0)
    r.line(SOUL_LIGHT, T[0] - 4.2 * s, lo, T[0] + 4.2 * s, lo, 3.1)
    for sx in (-1, 1) if not c.side else (1,):
        r.ellipse("u_iron", T[0] + sx * (c.trx * 0.95 if not c.side else 0.6), T[1] - 3.4 * s, 2.8 * s, 2.2 * s, 6.0 if not c.up else 2.6)


def greatsword(r, c):
    s, h = c.s, c.wh
    from fam_orcs import wa
    a = wa(c)
    z = 7.0 if not c.up else 1.4
    r.capsule("u_black", *polar(h, a + math.pi, 2.6 * s), *polar(h, a, 1.2 * s), 0.8 * s, 0.8 * s, z - 0.1, cast=False)
    cg = polar(h, a, 1.6 * s)
    r.line(IRON, *polar(cg, a + 1.57, 2.6 * s), *polar(cg, a - 1.57, 2.6 * s), z + 0.05)
    blade_poly(r, polar(h, a, 2.0 * s), a, 10.0 * s, 2.0 * s, "blade", z)
    r.dot(SOUL_LIGHT, *polar(h, a, 7.0 * s), z + 0.1)


BARROW = {**BIPED, "w": 32, "h": 32, "s": 1.0, "skin": "u_black", "dark": "u_iron_d", "hip": 9.0, "tor": 15.6, "trx": 5.0, "try_": 5.0, "head_h": 22.6, "lr": 1.6,
          "arm": (4.8, 5.0), "head": barrow_head, "torso": barrow_torso, "pre": barrow_cape, "weapon": greatsword, "foot_r": 2.2}


# ------------------------------------------------------------------ gravefiend and the Regent: robed casters
def hood_head(soul_eyes=True, crown=False):
    def fn(r, c):
        s, H, S, P = c.s, c.H, c.S, c.P
        z = c.zh
        if c.side:
            r.ellipse("u_soul", *H, 4.2 * s, 4.0 * s, z)
            r.ellipse("u_soul_d", H[0] + 1.6 * s, H[1] + 0.2 * s, 2.4 * s, 2.6 * s, z + 0.1)
            r.tri("u_soul", (H[0] - 2.8 * s, H[1] - 2.0 * s), (H[0] - 1.4 * s, H[1] + 2.4 * s), (H[0] - 5.8 * s, H[1] + 0.6 * s), z - 0.1)
            r.dot(SOUL_LIGHT, H[0] + 2.4 * s, H[1] - 0.2 * s, z + 1.0)
        else:
            r.ellipse("u_soul", *H, 4.6 * s, 4.3 * s, z)
            if c.front:
                r.ellipse("u_soul_d", H[0], H[1] + 0.6 * s, 3.0 * s, 3.0 * s, z + 0.1)
                r.dot(SOUL_LIGHT, H[0] - 1.4 * s, H[1] + 0.1 * s, z + 1.0)
                r.dot(SOUL_LIGHT, H[0] + 1.0 * s, H[1] + 0.1 * s, z + 1.0)
                if P.get("jaw", 0) > 0.4:
                    r.line(WHITE, H[0] - 1.0 * s, H[1] + 2.2 * s, H[0] + 1.0 * s, H[1] + 2.2 * s, z + 1.0)
            else:
                r.line(SOUL_DARK, H[0], H[1] - 3.6 * s, H[0], H[1] + 3.0 * s, z + 0.1)
        if crown:
            pts = []
            for k in range(5):
                pts.append((H[0] - 3.2 * s + k * 1.6 * s, H[1] - 3.4 * s))
                pts.append((H[0] - 2.4 * s + k * 1.6 * s, H[1] - 6.0 * s))
            r.poly("u_iron", [(H[0] - 3.4 * s, H[1] - 2.8 * s)] + pts[:-1] + [(H[0] + 3.4 * s, H[1] - 2.8 * s)], z + 0.5, mode="edge")
            r.dot(SOUL_LIGHT, H[0], H[1] - 4.4 * s, z + 0.7)
    return fn


def long_robe(wide=5.6, trim=SOUL_LIGHT):
    def fn(r, c):
        s, T = c.s, c.T
        lo = T[1] + 1.0 * s
        w = wide * s
        if c.side:
            pts = [(T[0] - 4.2 * s, T[1] - 4.0 * s), (T[0] + 3.6 * s, T[1] - 4.0 * s), (T[0] + w * 0.9, lo + 8.0 * s), (T[0] + 2.2 * s, lo + 9.4 * s), (T[0] + 0.4 * s, lo + 8.2 * s),
                   (T[0] - 1.6 * s, lo + 9.6 * s), (T[0] - w * 0.9, lo + 8.0 * s)]
        else:
            pts = [(T[0] - c.trx, T[1] - 4.0 * s), (T[0] + c.trx, T[1] - 4.0 * s), (T[0] + w, lo + 8.0 * s), (T[0] + 3.2 * s, lo + 9.6 * s), (T[0] + 1.2 * s, lo + 8.0 * s),
                   (T[0] - 1.0 * s, lo + 9.8 * s), (T[0] - 3.2 * s, lo + 8.2 * s), (T[0] - w, lo + 9.2 * s)]
        r.poly("u_soul", pts, 3.0)
        if not c.up:
            r.line(trim, pts[-2][0] + 1, pts[-2][1] - 1, pts[2][0] - 1, pts[2][1] - 1, 3.1)
        if c.front:
            r.line(SOUL_DARK, T[0] - 0.4, T[1] - 3.0 * s, T[0] - 0.4, lo + 7.0 * s, 3.1)
    return fn


def staff_w(top="skull", bell=False):
    def fn(r, c):
        from fam_orcs import wa
        s, h = c.s, c.wh
        a = wa(c)
        z = 7.0 if not c.up else 1.4
        r.capsule("u_rust", *polar(h, a + math.pi, 6.0 * s), *polar(h, a, 9.0 * s), 0.8 * s, 0.7 * s, z - 0.1, cast=False)
        tp = polar(h, a, 10.2 * s)
        if bell:
            r.ellipse("u_iron", tp[0], tp[1] + 1.4 * s, 2.0 * s, 2.2 * s, z, cast=False)
            r.dot(RIME, tp[0] - 0.8, tp[1] + 0.6 * s, z + 0.1)
            r.dot(SOUL_LIGHT, tp[0], tp[1] + 3.4 * s, z + 0.1)
        else:
            r.ellipse("u_bone", tp[0], tp[1], 2.2 * s, 1.9 * s, z, cast=False)
            r.dot(INK, tp[0] - 0.8 * s, tp[1] - 0.2, z + 0.1)
            r.dot(INK, tp[0] + 0.8 * s, tp[1] - 0.2, z + 0.1)
        g = c.P.get("glow", 0.0)
        if g > 0:
            r.dot(SOUL_LIGHT, tp[0], tp[1] - 3.0 * s, z + 0.1)
            r.dot(SOUL_DARK, tp[0] - 1.4 * s, tp[1] - 2.2 * s, z + 0.1)
            r.dot(SOUL_DARK, tp[0] + 1.4 * s, tp[1] - 2.2 * s, z + 0.1)
    return fn


bony_hands = lambda r, c: [r.dot(RIME, h_[0] + k * 1.1 * c.s, h_[1] + 1.8 * c.s, 7.0) for h_ in (c.wh, c.oh) for k in (-1, 0, 1)]

GRAVEFIEND = {**BIPED, "w": 32, "h": 32, "s": 1.0, "skin": "u_bone", "dark": "u_bone_d", "hip": 9.5, "tor": 15.4, "trx": 4.6, "try_": 4.6, "head_h": 22.4, "lr": 1.0,
              "arm": (4.8, 5.0), "head": hood_head(), "torso_deco": long_robe(5.4), "weapon": staff_w("skull"), "legs": False, "post": None}
REGENT = {**BIPED, "w": 48, "h": 48, "s": 1.45, "skin": "u_bone", "dark": "u_bone_d", "hip": 9.5, "tor": 15.4, "trx": 4.4, "try_": 4.8, "head_h": 22.8, "lr": 0.95,
          "arm": (5.2, 5.6), "head": hood_head(crown=True), "torso_deco": long_robe(6.0, SOUL_LIGHT), "weapon": staff_w(bell=True), "legs": False}


def caster_attack(facing):
    out = biped_attack("cast", facing)
    for P in out:
        P["glow"] = 1.0
        P["jaw"] = 1.0
    out[0]["glow"] = 0.4
    for k in (0, 1, 3):
        out[k]["wa"] = -1.35
    return out


# ------------------------------------------------------------------ the Charnel Golem (48 x 48): a heap of the dead on its feet
M["_deep"] = M.get("_deep") or Mat([INK, DEEP, DEEP, SLATE], 2, lit=0.9, mid=-1.0)
DEEP_M = "_deep"
mat("g_flesh", [SLATE, STEEL, ICE, RIME], 1, lit=0.6, mid=0.06)
mat("g_flesh_d", [DEEP, SLATE, STEEL, ICE], 1, lit=0.78, mid=0.0)
mat("g_rot", [BARK, LEATHER, TAN, FAIR], 1, lit=0.62, mid=0.06)
mat("g_grey", [DEEP, SLATE, STEEL, ICE], 2, lit=0.62, mid=0.06)
mat("g_bone", [ICE, RIME, WHITE, WHITE], 1, lit=0.58, mid=0.05)


def g_skull(r, x, y, rx, ry, z, jaw=True, flip=1.0):
    """A skull set into the heap: bone dome, two dark sockets, a row of teeth."""
    r.ellipse("g_bone", x, y, rx, ry, z, sep=True)
    r.ellipse("g_bone", x, y + ry * 0.55, rx * 0.7, ry * 0.55, z + 0.02)
    e = max(1.0, rx * 0.36)
    r.ellipse("g_bone", x, y, rx, ry, z, sep=True)
    for sx in (-1, 1):
        r.ellipse("g_bone" and DEEP_M, x + sx * rx * 0.42, y - ry * 0.05, e * 0.8, e * 0.95, z + 0.1)
    r.line(INK, x - rx * 0.5, y + ry * 0.85, x + rx * 0.5, y + ry * 0.85, z + 0.15)
    for k in (-1, 0, 1):
        r.dot(WHITE, x + k * rx * 0.34, y + ry * 0.6, z + 0.2)


def g_ribs(r, x, y, rx, ry, z, n=4):
    r.ellipse("g_bone", x, y, rx, ry, z, sep=True)
    for k in range(n):
        yy = y - ry * 0.7 + k * (ry * 1.4 / max(1, n - 1))
        r.line(INK, x - rx * 0.8, yy, x - rx * 0.12, yy, z + 0.1)
        r.line(INK, x + rx * 0.12, yy, x + rx * 0.8, yy, z + 0.1)
    r.line(WHITE, x, y - ry * 0.8, x, y + ry * 0.8, z + 0.12)


def golem_torso(r, c):
    s, T, S = c.s, c.T, c.S
    z = c.zt
    side = c.side
    kx = 0.7 if side else 1.0
    r.ellipse("g_flesh_d", *T, S["trx"] * s * (0.98 if side else 1.08), S["try_"] * s * 1.05, z)
    # a heap of fused bodies: grey and pale lumps, each a torso or a limb sunk into the mass
    lumps = [(-4.4, -2.4, 3.2, 2.8, "g_grey"), (4.2, -1.2, 3.2, 2.8, "g_rot"), (-3.6, 2.6, 3.4, 2.6, "g_flesh"),
             (3.8, 3.2, 3.0, 2.4, "g_grey"), (0.0, 4.6, 3.6, 2.0, "g_flesh_d"), (-0.4, -4.4, 3.2, 2.0, "g_flesh")]
    for dx, dy, rx, ry, m in lumps:
        r.ellipse(m, T[0] + dx * s * kx, T[1] + dy * s, rx * s * kx, ry * s, z + 0.1, sep=True)
    if c.up:
        # the back: a spine with ribs either side, a skull grown into the shoulder
        for k in range(6):
            yy = T[1] - 4.4 * s + k * 1.8 * s
            r.dot(WHITE, T[0], yy, z + 0.3)
            r.line(INK, T[0] - 4.0 * s, yy + 0.5, T[0] - 1.0 * s, yy, z + 0.25)
            r.line(INK, T[0] + 1.0 * s, yy, T[0] + 4.0 * s, yy + 0.5, z + 0.25)
        g_skull(r, T[0] + 3.4 * s, T[1] + 3.4 * s, 2.4 * s, 2.2 * s, z + 0.3)
    else:
        g_ribs(r, T[0] + 1.0 * s * kx, T[1] - 0.6 * s, 3.6 * s * kx, 3.2 * s, z + 0.3, 4)
        g_skull(r, T[0] - 3.8 * s * kx, T[1] - 1.8 * s, 2.6 * s * kx, 2.4 * s, z + 0.3)
        g_skull(r, T[0] + 3.8 * s * kx, T[1] + 3.8 * s, 2.2 * s * kx, 2.0 * s, z + 0.3)
        g_skull(r, T[0] - 0.4 * s, T[1] + 4.4 * s, 1.7 * s * kx, 1.6 * s, z + 0.32)
        # extra limbs sprouting from the heap
        lm = [(T[0] - 5.0 * s * kx, T[1] + 1.6 * s, T[0] - 7.4 * s * kx, T[1] + 6.4 * s, "g_grey"),
              (T[0] + 5.4 * s * kx, T[1] - 3.0 * s, T[0] + 7.6 * s * kx, T[1] + 1.6 * s, "g_flesh"),
              (T[0] - 1.0 * s, T[1] - 5.6 * s, T[0] - 3.2 * s, T[1] - 8.2 * s, "g_flesh")]
        for x0, y0, x1, y1, m in lm:
            r.limb(m, [(x0, y0), (x1, y1)], [1.5 * s, 1.0 * s], z + 0.2, sep=True)
            r.ellipse(m, x1, y1 + 0.5 * s, 1.1 * s, 1.1 * s, z + 0.25)
            for k in (-1, 0, 1):
                r.dot(RIME, x1 + k * 0.9 * s, y1 + 1.8 * s, z + 0.3)
    # a skirt of rags, limbs and bones
    lo = T[1] + 4.6 * s
    r.poly("g_flesh_d", [(T[0] - 6.0 * s, lo), (T[0] + 6.0 * s, lo), (T[0] + 5.4 * s, lo + 3.4 * s), (T[0] + 2.4 * s, lo + 4.4 * s), (T[0] - 0.4 * s, lo + 3.2 * s), (T[0] - 3.4 * s, lo + 4.4 * s), (T[0] - 5.6 * s, lo + 3.2 * s)], 3.0)
    for k in range(4):
        r.line(RIME, T[0] - 4.2 * s + k * 2.7 * s, lo + 1.0 * s, T[0] - 3.4 * s + k * 2.7 * s, lo + 3.0 * s, 3.1)


def golem_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    z = c.zh
    jaw = P.get("jaw", 0.0)
    # a skull-faced head sunk between heaped shoulders, a second face in the crown
    if c.side:
        r.ellipse("g_bone", *H, 3.6 * s, 3.4 * s, z)
        r.capsule("g_bone", H[0] + 1.2 * s, H[1] + 1.8 * s, H[0] + 3.6 * s, H[1] + 1.8 * s + jaw, 1.8 * s, 1.5 * s, z + 0.1)
        r.dot(INK, H[0] + 1.8 * s, H[1] - 0.2 * s, z + 0.5)
        r.dot(INK, H[0] + 1.8 * s, H[1] + 0.8 * s, z + 0.5)
        r.dot(SOUL_LIGHT, H[0] + 1.8 * s, H[1] + 0.2 * s, z + 0.6)
        r.ellipse("g_flesh", H[0] - 2.0 * s, H[1] - 2.2 * s, 2.0 * s, 1.6 * s, z + 0.2, sep=True)
    else:
        r.ellipse("g_bone", *H, 4.0 * s, 3.5 * s, z)
        r.ellipse("g_flesh", H[0] + 2.6 * s, H[1] - 2.8 * s, 2.0 * s, 1.6 * s, z + 0.2, sep=True)
        if c.front:
            r.ellipse("g_bone", H[0], H[1] + 2.2 * s, 2.8 * s, 1.8 * s + jaw * 0.4, z + 0.1)
            for sx in (-1, 1):
                r.ellipse(DEEP_M, H[0] + sx * 1.9 * s, H[1] - 0.2 * s, 1.3 * s, 1.5 * s, z + 0.4)
                r.dot(SOUL_LIGHT, H[0] + sx * 1.9 * s, H[1] - 0.1 * s, z + 0.6)
            r.line(INK, H[0] - 2.2 * s, H[1] + 2.8 * s, H[0] + 2.2 * s, H[1] + 2.8 * s, z + 0.5)
            for k in (-2, -1, 0, 1, 2):
                r.dot(WHITE, H[0] + k * 0.9 * s, H[1] + 2.2 * s, z + 0.6)


GOLEM = {**BIPED, "w": 48, "h": 48, "s": 1.5, "skin": "g_flesh", "dark": "g_flesh_d", "hip": 8.0, "tor": 13.8, "trx": 5.8, "try_": 5.6, "head_h": 19.6, "hfwd": 2.6, "lr": 1.9,
         "arm": (5.0, 5.4), "head": golem_head, "torso": golem_torso, "post": claw_dots(3, 2.6), "foot_r": 2.6, "hip_w": 2.8, "stance": 3.8}


def golem_attack(facing):
    out = biped_attack("overhead", facing, 7.0)
    for P in out[:2]:
        P["jaw"] = 1.0
    return out


# ------------------------------------------------------------------ the Wraith (32 x 32): a floating cloak
mat("w_cloak", [DEEP, SLATE, STEEL, ICE], 1, lit=0.6, mid=0.05)
mat("w_cloak_d", [DEEP, SLATE, STEEL, ICE], 0, lit=0.8, mid=-0.1)


def wraith_frame(facing, P):
    """Pose keys: by (bob), hx, hy, reach (arm length 0..1, forward), arm_up (0..1), lean, collapse (0..1)."""
    if P.get("dead"):
        return wraith_dead()
    r = Rig(32, 32, pivot=(16.0, 30.0))
    cx = 16.0
    by = P.get("by", 0.0)
    lean = P.get("lean", 0.0)
    reach = P.get("reach", 0.0)
    up = P.get("arm_up", 0.0)
    col = P.get("collapse", 0.0)
    hy = P.get("hy", 0.0)
    top = 8.0 + by + col * 8.0
    side, front = facing == "side", facing == "down"
    ox = lean + (-1.0 if side else 0.0)
    # cloak body: a tall cone, tattered hem in a ragged zigzag
    hem_y = 28.0 - col * 2.0
    wd = 7.0 + col * 3.0
    pts = [(cx + ox - 3.4, top + 3.0), (cx + ox + 3.4, top + 3.0), (cx + ox + wd, hem_y - 3.0)]
    n = 7
    for i in range(n + 1):
        t = i / n
        x = cx + ox + wd - (2 * wd) * t
        y = hem_y + (2.6 if i % 2 else -0.6) + math.sin(i * 1.7 + P.get("flow", 0.0)) * 0.8
        pts.append((x, y))
    pts.append((cx + ox - wd, hem_y - 3.0))
    r.poly("w_cloak", pts, 2.0, mode="dome")
    # inner folds
    r.line(DEEP, cx + ox - 1.6, top + 6.0, cx + ox - 2.6, hem_y - 1.0, 2.1)
    r.line(DEEP, cx + ox + 2.0, top + 7.0, cx + ox + 3.2, hem_y - 1.0, 2.1)
    # arms: long bony arms that reach
    for sx in ((1,) if side else (-1, 1)):
        sh = (cx + ox + sx * 3.8, top + 5.4)
        if side:
            end = (sh[0] + 4.0 + reach * 9.0, sh[1] + 3.0 - up * 8.0 - reach * 2.0)
        else:
            end = (sh[0] + sx * (3.0 + reach * 1.0), sh[1] + 5.0 + (reach * 7.0 if front else -reach * 7.0) - up * 9.0)
        el = ik(sh, end, 5.0, 5.4, 1 if sx > 0 else -1)
        r.limb("u_flesh_d" if sx < 0 else "u_flesh", [sh, el, end], [1.2, 0.9, 0.8], 5.0 if sx > 0 else 1.5)
        for k in (-1, 0, 1):
            r.dot(RIME, end[0] + k * 1.0, end[1] + 1.4, 5.5, force=True)
    # hood and the face within it
    H = (cx + ox + P.get("hx", 0.0) + (1.5 if side else 0.0), top + hy)
    r.ellipse("w_cloak", *H, 4.4, 4.4, 4.0)
    if side:
        r.tri("w_cloak", (H[0] - 3.0, H[1] - 2.0), (H[0] - 2.0, H[1] + 3.2), (H[0] - 6.4, H[1] + 2.0), 3.9)
        r.ellipse("u_black", H[0] + 1.8, H[1] + 0.4, 2.2, 2.6, 4.1)
        r.dot(SOUL_LIGHT, H[0] + 2.6, H[1], 5.0)
    elif front:
        r.ellipse("u_black", H[0], H[1] + 0.8, 3.0, 3.0, 4.1)
        r.dot(SOUL_LIGHT, H[0] - 1.4, H[1] + 0.4, 5.0)
        r.dot(SOUL_LIGHT, H[0] + 1.0, H[1] + 0.4, 5.0)
        if P.get("jaw", 0) > 0.4:
            r.ellipse("mouth", H[0], H[1] + 2.6, 1.0, 0.8, 5.0)
    img = r.render()
    # ethereal: the hem is a dither of holes rather than a clean edge
    h, w = img.shape[:2]
    for y in range(int(hem_y) - 1, h):
        for x in range(w):
            if img[y, x, 3] and img[y, x][:3].tolist() != list(INK[:3]) and (x + y) % 2 == 0 and y > hem_y + 0.5:
                img[y, x] = 0
    return pixel_ink(img)


def pixel_ink(img):
    """Re-outline after the dither so the ragged hem keeps its Ink line."""
    body = (img[..., 3] > 0) & ~((img[..., 0] == INK[0]) & (img[..., 1] == INK[1]) & (img[..., 2] == INK[2]))
    img[(img[..., 0] == INK[0]) & (img[..., 1] == INK[1]) & (img[..., 2] == INK[2]) & (img[..., 3] > 0)] = 0
    ring = pixel.dilate(body) & ~body
    img[ring] = INK
    return img


def wraith_dead():
    r = Rig(32, 32, pivot=(16.0, 30.0))
    # the cloak slumps into an empty heap with a pale skull-less hood
    pts = [(3.0, 28.0), (6.0, 24.0), (12.0, 22.0), (20.0, 22.4), (26.0, 25.0), (29.0, 28.0), (24.0, 29.0), (19.0, 27.6), (14.0, 29.0), (8.0, 27.8)]
    r.poly("w_cloak", pts, 2.0, mode="dome")
    r.line(DEEP, 8.0, 27.0, 13.0, 24.0, 2.1)
    r.line(DEEP, 16.0, 26.0, 22.0, 24.0, 2.1)
    r.ellipse("w_cloak", 9.0, 24.0, 3.0, 2.2, 3.0)
    r.dot(SOUL_DARK, 9.4, 24.0, 4.0)
    r.limb("u_bone", [(19.0, 26.0), (23.0, 27.4), (26.0, 27.0)], [1.0, 0.9, 0.7], 4.0)
    return r.render()


def wraith_poses(anim, facing):
    if anim == "idle":
        return [dict(by=0.0, flow=0.0), dict(by=-1.2, flow=1.2, hy=-0.4)]
    if anim == "move":
        return [dict(by=-0.4, flow=0.0, lean=0.6), dict(by=-1.2, flow=1.0, lean=0.0), dict(by=-0.4, flow=2.0, lean=-0.6), dict(by=-1.2, flow=3.0, lean=0.0)]
    if anim == "attack":
        return [dict(by=-1.0, reach=0.1, arm_up=0.8, lean=-0.6, flow=1.0), dict(by=-1.4, reach=0.5, arm_up=0.5, lean=0.0, flow=2.0),
                dict(by=-0.4, reach=1.0, arm_up=0.0, lean=1.4, flow=3.0, jaw=1.0), dict(by=-0.8, reach=0.5, arm_up=0.0, lean=0.4, flow=4.0)]
    if anim == "death":
        return [dict(by=-1.6, reach=0.0, arm_up=1.0, hy=-1.0, jaw=1.0), dict(by=1.0, collapse=0.35, arm_up=0.6, flow=2.0),
                dict(by=2.0, collapse=0.8, arm_up=0.2, flow=3.0), dict(dead=True)]
    raise KeyError(anim)


def wraith_creature():
    return dict(id="wraith", w=32, h=32, frame=wraith_frame, poses=wraith_poses, anims=("idle", "move", "attack", "death"), S={})


# ------------------------------------------------------------------ creatures
def undead_creature(cid, S, attack, death="bones"):
    S2 = {**BIPED, **S}
    w, h = S2["w"], S2["h"]

    def poses(anim, facing):
        if anim == "idle":
            return biped_idle()
        if anim == "move":
            return biped_walk(facing)
        if anim == "attack":
            return attack(facing)
        if anim == "death":
            return biped_death()
        raise KeyError(anim)
    return dict(id=cid, w=w, h=h, frame=biped_frame(S2), poses=poses, anims=("idle", "move", "attack", "death"), S=S2)


def build_all():
    leech = knight_spec("k_red", BRICK, sword_w)
    lance = knight_spec("k_white", RIME, lance_w)
    ward = knight_spec("k_grey", STEEL, ward_w)
    bled = {**knight_spec("k_bled", MAROON, sword_w), "skin": "k_bled_bone", "dark": "k_bled_bone_d", "bone": "k_bled_bone"}
    return [undead_creature("ghoul", GHOUL, ghoul_attack),
            undead_creature("ghoul_thrall", THRALL, ghoul_attack),
            wraith_creature(),
            undead_creature("gravefiend", GRAVEFIEND, caster_attack),
            undead_creature("charnel_golem", GOLEM, golem_attack),
            undead_creature("ossuary_knight", leech, knight_attack("sword")),
            undead_creature("ossuary_knight_white", lance, knight_attack("lance")),
            undead_creature("ossuary_knight_grey", ward, knight_attack("sword")),
            undead_creature("blood_thrall", bled, knight_attack("sword")),
            undead_creature("barrow_knight", BARROW, knight_attack("sword")),
            undead_creature("grave_regent", REGENT, caster_attack)]


# ------------------------------------------------------------------ effects
def raise_fx(i):
    img = fxc(32, 32)
    t = (i + 1) / 5
    c = 16
    fx_ellipse_ring(img, c, 24, 3 + 11 * t, 1.5 + 4 * t, SOUL_DARK, 1.4)
    fx_ellipse_ring(img, c, 24, 2 + 8 * t, 1 + 3 * t, SOUL_LIGHT, 1.0)
    g = np.random.default_rng(60 + i)
    for k in range(5):
        x = c + (g.random() - 0.5) * 18 * t
        y = 24 - g.random() * 20 * t
        fx_line(img, x, y, x, y + 2, SOUL_LIGHT if k % 2 else WHITE)
    if t > 0.4:  # a hand clawing out
        hy = 24 - 8 * min(1.0, t * 1.3)
        fx_line(img, c, 24, c, hy, STEEL)
        fx_line(img, c + 1, 24, c + 1, hy, ICE)
        for k in (-1, 0, 1):
            pixel.px(img, c + k * 1, int(hy) - 1, RIME)
    return fx_outline(img, DEEP)


def knell_fx(i):
    img = fxc(56, 40)
    t = (i + 1) / 4
    fx_ellipse_ring(img, 28, 21, 8 + 18 * t, 5 + 12 * t, SOUL_LIGHT, 1.6)
    fx_ellipse_ring(img, 28, 21, 6 + 14 * t, 4 + 9 * t, SOUL_DARK, 1.2)
    for k in range(8):
        a = k * 0.785 + t
        fx_disc(img, 28 + math.cos(a) * (10 + 16 * t), 21 + math.sin(a) * (6 + 10 * t), 1.0, WHITE if k % 2 else SOUL_LIGHT)
    return fx_outline(img, DEEP)


def burst_fx(i):
    img = fxc(64, 48)
    t = (i + 1) / 5
    g = np.random.default_rng(80 + i)
    c = (32, 26)
    fx_disc(img, c[0], c[1], 4 + 14 * t, BRICK if t < 0.8 else MAROON)
    fx_disc(img, c[0] - 1, c[1] - 1, 3 + 10 * t, EMBER)
    for k in range(10):
        a = g.random() * 6.283
        d = (6 + 18 * t) * (0.7 + 0.5 * g.random())
        fx_disc(img, c[0] + math.cos(a) * d, c[1] + math.sin(a) * d * 0.7, 1.6, BRICK if k % 3 else RIME)
    return fx_outline(img, MAROON)


def core_fx(i):
    img = fxc(16, 16)
    pulse = [2.6, 3.2, 3.8, 3.2][i]
    fx_disc(img, 8, 9, pulse + 1.6, SOUL_DARK)
    fx_disc(img, 8, 9, pulse, SOUL_LIGHT)
    fx_disc(img, 7, 8, pulse * 0.45, WHITE)
    pixel.px(img, 8, 14, STEEL)
    return fx_outline(img, DEEP)


def undead_fx(fam, sheet):
    from sheet import BG_SNOW
    sheet.title("undead effects: raise, knell, flesh burst, core")
    items = [("undead_raise", style.strip([raise_fx(i) for i in range(5)]), (32, 32), 5, (16, 24)),
             ("grave_knell", style.strip([knell_fx(i) for i in range(4)]), (56, 40), 4, (28, 21)),
             ("charnel_burst", style.strip([burst_fx(i) for i in range(5)]), (64, 48), 5, (32, 26)),
             ("undead_core", style.strip([core_fx(i) for i in range(4)]), (16, 16), 4, (8, 9))]
    for name, img, fr, n, pv in items:
        fam.sheet(img, "fx", name, fr, n, fps=10, loop=name == "undead_core", pivot=pv)
        sheet.add(img, name, k=3)
        sheet.add(img, "snow", k=3, bg=BG_SNOW)


def build(review_only=None) -> None:
    run_family("undead", build_all(), review_only=review_only, extra=undead_fx)
