"""Scaled: Saurian Scout, Drake, Hoardscale and Slatehide.

    python tools/art/build_all.py fam_scaled

Reptiles with a long snout, a dorsal crest and a heavy tail: the Scout is a marsh-ochre lizard on two legs with a
javelin (biped), the Drake a red wyvern that hovers (flier plan, with a second strip, stoop, for its swoop), the
Hoardscale a gilded quadruped dragon with a pearl on its brow, the Slatehide a hulking slate-plated brute. Beasts'
quad rig and the flier from monkit. fx: drake_breath, hoardscale_breath (60 degree cones), slatehide_shed (the ring
it throws off with its plates), saurian_javelin (barbed).
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from monkit import *  # noqa: F401,F403
from monkit import (BIPED, FLIER, QUAD, biped_attack, biped_death, biped_frame, biped_idle, biped_walk, flier_frame,
                    fx_disc, fx_ellipse_ring, fx_line, fx_outline, fxc, mat, quad_death, quad_frame, quad_idle,
                    quad_walk, run_family)
from fam_orcs import javelin, wa
from fam_beasts import charge, slam, tail_curve, quad_creature, pounce

mat("s_ochre", [BARK, LEATHER, TAN, FAIR], 2, lit=0.62, mid=0.06)
mat("s_ochre_d", [BARK, LEATHER, TAN, FAIR], 1, lit=0.8, mid=0.0)
mat("s_belly", [LEATHER, TAN, FAIR, RIME], 2, lit=0.62, mid=0.06)
mat("s_crest", [PINE, GOBLIN, VENOM], 1, lit=0.6, mid=0.05)
mat("s_red", [MAROON, BRICK, EMBER, FLAME], 1, lit=0.62, mid=0.06)
mat("s_red_d", [MAROON, BRICK, EMBER, FLAME], 0, lit=0.8, mid=-0.1)
mat("s_redb", [BRICK, EMBER, FLAME, FAIR], 1, lit=0.62, mid=0.06)
mat("s_wing", [MAROON, BRICK, EMBER, FLAME], 0, lit=0.5, mid=0.0)
mat("s_wing_d", [DEEP, MAROON, BRICK, EMBER], 0, lit=0.7, mid=-0.1)
mat("s_gold", [BARK, LEATHER, TAN, FAIR, RIME], 2, lit=0.6, mid=0.06)
mat("s_gold_d", [MAROON, BARK, LEATHER, TAN], 2, lit=0.8, mid=0.0)
mat("s_goldb", [LEATHER, TAN, FAIR, RIME], 2, lit=0.62, mid=0.06)
mat("s_slate", [DEEP, SLATE, STEEL, ICE], 1, lit=0.6, mid=0.06)
mat("s_slate_d", [DEEP, DEEP, SLATE, STEEL], 1, lit=0.8, mid=0.0)
mat("s_slateb", [SLATE, STEEL, ICE, RIME], 1, lit=0.62, mid=0.06)
mat("s_plate", [DEEP, SLATE, STEEL, IRON, RIME], 2, lit=0.55, mid=0.0, hi=0.9)


# ------------------------------------------------------------------ the Saurian Scout (32 x 32)
def lizard_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    sk = S["skin"]
    z = c.zh
    jaw = P.get("jaw", 0.0)
    if c.side:
        r.ellipse(sk, *H, 3.2 * s, 3.0 * s, z)
        r.capsule(sk, H[0] + 1.4 * s, H[1] + 0.6 * s, H[0] + 5.8 * s, H[1] + 1.2 * s, 1.9 * s, 1.0 * s, z + 0.2)
        r.capsule("s_belly", H[0] + 1.0 * s, H[1] + 2.0 * s, H[0] + 5.0 * s, H[1] + 2.2 * s, 1.0 * s, 0.6 * s, z + 0.1)
        if jaw > 0:
            r.capsule("mouth", H[0] + 1.6 * s, H[1] + 2.0 * s, H[0] + 5.0 * s, H[1] + (2.0 + 1.6 * jaw) * s, 1.0 * s, 0.7 * s, z + 0.15)
        r.dot(FLAME, H[0] + 1.2 * s, H[1] - 0.6 * s, z + 1)
        r.dot(INK, H[0] + 1.6 * s, H[1] - 0.6 * s, z + 1.05)
        for k in range(3):
            spine_blade(r, (H[0] - 1.4 * s - k * 1.4 * s, H[1] - 2.2 * s + k * 0.5 * s), -2.3 - k * 0.2, 3.0 * s, z + 0.3, width=0.9 * s, mat="s_crest")
    else:
        r.ellipse(sk, *H, 3.6 * s, 3.2 * s, z)
        if c.front:
            r.ellipse(sk, H[0], H[1] + 2.4 * s, 2.0 * s, 2.0 * s, z + 0.1)
            r.ellipse("s_belly", H[0], H[1] + 3.0 * s, 1.5 * s, 1.2 * s, z + 0.2)
            r.dot(FLAME, H[0] - 2.2 * s, H[1] - 0.4 * s, z + 1)
            r.dot(FLAME, H[0] + 1.8 * s, H[1] - 0.4 * s, z + 1)
            r.dot(INK, H[0] - 2.2 * s, H[1] - 0.4 * s + 1, z + 1.05)
            r.dot(INK, H[0] + 1.8 * s, H[1] - 0.4 * s + 1, z + 1.05)
            r.dot(INK, H[0] - 0.6 * s, H[1] + 2.6 * s, z + 1)
            r.dot(INK, H[0] + 0.6 * s, H[1] + 2.6 * s, z + 1)
            if jaw > 0.4:
                r.ellipse("mouth", H[0], H[1] + 4.2 * s, 1.2 * s, 0.6 + jaw * 0.6, z + 1)
        for k, dx in enumerate((-2.4, 0.0, 2.4)):
            spine_blade(r, (H[0] + dx * s, H[1] - 2.8 * s), -math.pi / 2 + dx * 0.15, 3.4 * s, z + 0.3, width=0.9 * s, mat="s_crest")


def lizard_tail(r, c):
    s, T, S, P = c.s, c.T, c.S, c.P
    sk = S["dark"]
    if c.side:
        a = math.pi - 0.2 + P.get("tail", 0.0)
        p0 = (T[0] - 2.6 * s, T[1] + 3.6 * s)
        p1 = polar(p0, a + 0.1, 4.6 * s)
        p2 = polar(p1, a + 0.35, 4.4 * s)
        p3 = polar(p2, a + 0.2, 3.6 * s)
        r.limb(sk, [p0, p1, p2, p3], [1.9 * s, 1.5 * s, 1.1 * s, 0.6 * s], 0.4)
    elif c.up:
        p0 = (T[0], T[1] + 3.8 * s)
        r.limb(sk, [p0, (p0[0] + 0.6 * s, p0[1] + 4.6 * s), (p0[0] - 0.6 * s, p0[1] + 8.4 * s)], [1.8 * s, 1.4 * s, 0.7 * s], 4.5)
    else:
        p0 = (T[0] + 1.0 * s, T[1] + 4.4 * s)
        r.limb(sk, [p0, (p0[0] + 3.4 * s, p0[1] + 3.0 * s), (p0[0] + 6.0 * s, p0[1] + 2.6 * s)], [1.7 * s, 1.3 * s, 0.6 * s], 0.5)


def lizard_torso(r, c):
    s, T, S = c.s, c.T, c.S
    a = -0.5 if c.side else 0.0
    r.ellipse(S["skin"], *T, S["trx"] * s * (0.92 if c.side else 1.0), S["try_"] * s, c.zt, a=a)
    if c.front:
        r.ellipse("s_belly", T[0], T[1] + 0.6 * s, 2.8 * s, 3.8 * s, c.zt + 0.1)
        for k in range(4):
            r.line(LEATHER, T[0] - 2.0 * s, T[1] - 2.0 * s + k * 1.8 * s, T[0] + 2.0 * s, T[1] - 2.0 * s + k * 1.8 * s, c.zt + 0.2)
    if c.up:
        for k in range(3):
            spine_blade(r, (T[0], T[1] - 3.0 * s + k * 2.6 * s), -math.pi / 2, 3.0 * s, c.zt + 0.3, width=0.9 * s, mat="s_crest")
    # a leather harness and loin wrap
    lo = T[1] + 3.2 * s
    r.poly("loin", [(T[0] - 3.6 * s, lo), (T[0] + 3.6 * s, lo), (T[0] + 3.0 * s, lo + 3.2 * s), (T[0], lo + 4.0 * s), (T[0] - 3.0 * s, lo + 3.2 * s)], 3.0)
    if c.front or c.side:
        r.line(BARK, T[0] - 3.4 * s, T[1] - 3.0 * s, T[0] + 3.0 * s, T[1] + 2.6 * s, 3.1)


SCOUT = {**BIPED, "w": 32, "h": 32, "s": 1.0, "skin": "s_ochre", "dark": "s_ochre_d", "hip": 9.4, "tor": 15.0, "trx": 4.4, "try_": 4.6, "head_h": 21.6, "hfwd": 3.4,
         "lr": 1.3, "arm": (4.8, 5.0), "head": lizard_head, "torso": lizard_torso, "pre": lizard_tail, "weapon": javelin, "foot_r": 2.4}


def scout_attack(facing):
    out = biped_attack("shoot", facing)
    out[2]["jav"] = False
    out[3]["jav"] = False
    return out


# ------------------------------------------------------------------ the Drake (48 x 48): a hovering red wyvern
def drake_head(r, c):
    s, H, P = c.s, c.H, c.P
    jaw = P.get("jaw", 0.0)
    z = 4.0
    if c.side:
        r.limb("horn", [(H[0] - 1.4 * s, H[1] - 2.6 * s), (H[0] - 4.2 * s, H[1] - 4.0 * s), (H[0] - 6.8 * s, H[1] - 3.4 * s)], [1.2 * s, 0.9 * s, 0.4 * s], z - 0.2)
        r.ellipse("s_red", *H, 4.0 * s, 3.4 * s, z)
        r.capsule("s_red", H[0] + 2.0 * s, H[1] + 0.6 * s, H[0] + 7.0 * s, H[1] + 1.4 * s, 2.4 * s, 1.5 * s, z + 0.1)
        r.capsule("s_redb", H[0] + 1.4 * s, H[1] + 2.4 * s, H[0] + 6.2 * s, H[1] + (2.6 + 2.6 * jaw) * s, 1.4 * s, 0.9 * s, z + 0.05)
        if jaw > 0.3:
            r.capsule("mouth", H[0] + 2.0 * s, H[1] + 2.0 * s, H[0] + 6.4 * s, H[1] + (2.2 + 2.0 * jaw) * s, 1.4 * s, 1.0 * s, z + 0.08)
            for k in range(3):
                r.dot(WHITE, H[0] + (3.4 + k * 1.2) * s, H[1] + 2.0 * s, z + 1)
        r.dot(FLAME, H[0] + 1.6 * s, H[1] - 1.0 * s, z + 1)
        r.dot(INK, H[0] + 2.0 * s, H[1] - 1.0 * s, z + 1.05)
        r.dot(INK, H[0] + 7.0 * s, H[1] + 0.2 * s, z + 1)
    else:
        if not c.front:  # from behind: the snout tip shows past the crown
            r.ellipse("s_red", H[0], H[1] - 3.4 * s, 2.4 * s, 2.2 * s, z - 0.2)
            r.dot(INK, H[0] - 0.8 * s, H[1] - 4.8 * s, z + 1)
            r.dot(INK, H[0] + 0.6 * s, H[1] - 4.8 * s, z + 1)
        r.ellipse("s_red", *H, 4.4 * s, 3.8 * s, z)
        if c.front:
            r.ellipse("s_red", H[0], H[1] + 3.0 * s, 2.8 * s, 2.8 * s, z + 0.05, sep=True)  # the snout
            r.ellipse("s_redb", H[0], H[1] + 3.6 * s, 2.2 * s, 1.8 * s, z + 0.1)
            if jaw > 0.3:
                r.ellipse("mouth", H[0], H[1] + 3.8 * s, 2.0 * s, 0.8 + jaw * 1.2, z + 0.2)
                r.dot(WHITE, H[0] - 1.2 * s, H[1] + 3.0 * s, z + 1)
                r.dot(WHITE, H[0] + 0.8 * s, H[1] + 3.0 * s, z + 1)
            r.dot(FLAME, H[0] - 2.4 * s, H[1] - 0.6 * s, z + 1)
            r.dot(FLAME, H[0] + 2.0 * s, H[1] - 0.6 * s, z + 1)
            r.dot(INK, H[0] - 0.8 * s, H[1] + 3.2 * s, z + 1)
            r.dot(INK, H[0] + 0.6 * s, H[1] + 3.2 * s, z + 1)
        for sx in (-1, 1):
            r.limb("horn", [(H[0] + sx * 3.0 * s, H[1] - 2.2 * s), (H[0] + sx * 5.6 * s, H[1] - 3.6 * s), (H[0] + sx * 5.6 * s, H[1] - 6.6 * s)], [1.3 * s, 1.0 * s, 0.4 * s], z + 0.3)


def drake_tail(r, c):
    s, B, S, P = c.s, c.B, c.S, c.P
    m = S["dark"]
    if c.side:
        a = math.pi + 0.1
        p0 = (B[0] - 4.0 * s, B[1] + 1.0 * s)
        pts = [p0]
        p = p0
        for k, (ln, da) in enumerate(((5.0, 0.0), (5.0, 0.25), (5.0, 0.3), (3.4, 0.2))):
            a += da
            p = polar(p, a, ln * s)
            pts.append(p)
        r.limb(m, pts, [2.4 * s, 2.0 * s, 1.5 * s, 1.0 * s, 0.4 * s], 0.5)
        r.poly("s_wing_d", [pts[-1], polar(pts[-1], a + 0.9, 3.4 * s), polar(pts[-1], a, 4.0 * s), polar(pts[-1], a - 0.9, 3.4 * s)], 0.6, mode="edge")
    else:
        dy = -1 if c.front else 1
        p0 = (B[0], B[1] + dy * 3.0 * s)
        r.limb(m, [p0, (p0[0] + 1.0 * s, p0[1] + dy * 5.0 * s), (p0[0] - 0.6 * s, p0[1] + dy * 9.0 * s), (p0[0] + 0.4 * s, p0[1] + dy * 12.0 * s)],
               [2.6 * s, 2.0 * s, 1.4 * s, 0.6 * s], 0.5 if c.front else 4.5)


def drake_post(r, c):
    s, B, P = c.s, c.B, c.P
    # a row of belly plates on the front and back spines on the neck
    if c.front:
        for k in range(3):
            r.line(FAIR, B[0] - 2.0 * s, B[1] + (k - 1) * 1.6 * s, B[0] + 2.0 * s, B[1] + (k - 1) * 1.6 * s, 3.0)


DRAKE = dict(w=48, h=48, s=1.0, hover=8.0, body=(7.0, 5.2), body_y=14.0, neck=(7.0, 3.2), head_r=(4.2, 3.6), wing_len=17.0, wing_chord=9.0, wing_n=5,
             mat="s_red", dark="s_red_d", wmat="s_wing", wdark="s_wing_d", rib_col=EMBER, tail=drake_tail, head=drake_head, legs=True, post=drake_post)


def drake_poses(anim, facing):
    if anim == "idle":
        return [dict(wing=0.1), dict(wing=0.8, by=0.8)]
    if anim == "move":
        return [dict(wing=0.0, by=-0.6), dict(wing=0.5, by=0.4), dict(wing=1.0, by=1.0), dict(wing=0.5)]
    if anim == "attack":  # Drake Breath, from the hover: head back (held), breathe, hold, close
        return [dict(wing=0.2, hy=-2.0, hx=-1.0, jaw=0.4), dict(wing=0.5, hy=-1.0, jaw=1.0, by=-0.6), dict(wing=0.2, hy=0.4, hx=1.0, jaw=1.0), dict(wing=0.5, jaw=0.3)]
    if anim == "stoop":  # the swoop: wings up (held), dive, claws, pull up
        return [dict(wing=0.0, by=-2.0, hy=-1.0), dict(wing=0.1, by=-3.0, jaw=0.4), dict(wing=0.9, by=5.0, hx=3.0, hy=2.0, jaw=1.0, bx=1.0), dict(wing=0.4, by=1.0, jaw=0.3)]
    if anim == "death":
        return [dict(wing=0.2, hy=-1.4, hx=-0.8, jaw=1.0), dict(wing=0.9, by=3.0, hy=1.0), dict(wing=0.6, by=7.0, rot=-0.6, off=(1.0, -1.0)), dict(dead=True)]
    raise KeyError(anim)


def drake_creature():
    S2 = {**FLIER, **DRAKE}
    return dict(id="drake", w=48, h=48, frame=flier_frame(S2), poses=drake_poses, anims=("idle", "move", "attack", "stoop", "death"), S=S2)


# ------------------------------------------------------------------ dragon heads for the quads (Hoardscale, Slatehide)
def dragon_side(horns=True, blunt=False, pearl=False):
    def fn(r, c):
        s, H, S, P = c.s, c.H, c.S, c.P
        fur, belly = S["fur"], S["belly"]
        jaw = P.get("jaw", 0.0)
        if horns:
            r.limb("horn", [(H[0] - 1.0 * s, H[1] - 2.4 * s), (H[0] - 4.0 * s, H[1] - 4.2 * s), (H[0] - 7.0 * s, H[1] - 3.4 * s)], [1.5 * s, 1.1 * s, 0.4 * s], 3.4)
        r.ellipse(fur, *H, 3.6 * s, 3.0 * s, 3.6)
        sn = 4.4 if blunt else 6.4
        r.capsule(fur, H[0] + 1.6 * s, H[1] + 0.4 * s, H[0] + sn * s, H[1] + 1.0 * s, (2.6 if blunt else 2.0) * s, (1.8 if blunt else 1.2) * s, 3.7)
        r.capsule(belly, H[0] + 1.2 * s, H[1] + 2.2 * s, H[0] + (sn - 0.8) * s, H[1] + (2.4 + 2.2 * jaw) * s, 1.3 * s, 0.9 * s, 3.62)
        if jaw > 0.3:
            r.capsule("mouth", H[0] + 2.0 * s, H[1] + 2.0 * s, H[0] + (sn - 0.4) * s, H[1] + (2.0 + 1.6 * jaw) * s, 1.3 * s, 1.0 * s, 3.65)
            for k in range(3):
                r.dot(WHITE, H[0] + (3.2 + k * 1.2) * s, H[1] + 2.0 * s, 4.6)
        if P.get("lying"):
            r.line(INK, H[0] + 1.0 * s, H[1] - 0.8 * s, H[0] + 2.4 * s, H[1] - 0.6 * s, 4.5)
        else:
            r.dot(FLAME, H[0] + 1.4 * s, H[1] - 0.8 * s, 4.5)
            r.dot(MAROON, H[0] + 1.8 * s, H[1] - 1.5 * s, 4.5)
        r.dot(INK, H[0] + (sn + 0.6) * s, H[1] + 0.2 * s, 4.5)
        if pearl:
            r.dot(WHITE, H[0] + 0.4 * s, H[1] - 2.2 * s, 4.6)
            r.dot(RIME, H[0] + 1.2 * s, H[1] - 2.2 * s, 4.6)
    return fn


def dragon_front(horns=True, blunt=False, pearl=False):
    def fn(r, c):
        s, H, S, P = c.s, c.H, c.S, c.P
        fur, belly = S["fur"], S["belly"]
        jaw = P.get("jaw", 0.0)
        if horns:
            for sx in (-1, 1):
                r.limb("horn", [(H[0] + sx * 3.0 * s, H[1] - 2.0 * s), (H[0] + sx * 5.4 * s, H[1] - 3.6 * s), (H[0] + sx * 5.6 * s, H[1] - 6.6 * s)], [1.5 * s, 1.1 * s, 0.4 * s], 4.2)
        r.ellipse(fur, *H, 4.0 * s, 3.5 * s, 4.5)
        r.ellipse(belly, H[0], H[1] + 2.4 * s, 2.6 * s * (1.2 if blunt else 1.0), 2.0 * s, 4.6)
        if jaw > 0.3:
            r.ellipse("mouth", H[0], H[1] + 3.6 * s, 1.8 * s, 0.6 + jaw * 1.0, 4.65)
            r.dot(WHITE, H[0] - 1.2 * s, H[1] + 3.0 * s, 5.0)
            r.dot(WHITE, H[0] + 0.8 * s, H[1] + 3.0 * s, 5.0)
        r.dot(INK, H[0] - 0.8 * s, H[1] + 2.0 * s, 5.0)
        r.dot(INK, H[0] + 0.6 * s, H[1] + 2.0 * s, 5.0)
        r.dot(FLAME, H[0] - 2.4 * s, H[1] - 0.6 * s, 5.0)
        r.dot(FLAME, H[0] + 2.0 * s, H[1] - 0.6 * s, 5.0)
        if pearl:
            r.dot(WHITE, H[0], H[1] - 2.0 * s, 5.0)
            r.dot(RIME, H[0], H[1] - 1.0 * s, 5.0)
    return fn


def dorsal(mat_, n=5, ln=4.5, rake=-0.4):
    def fn(r, c):
        s = c.s
        sp = c.P.get("spine", 1.0)
        if c.side:
            for i in range(n):
                u = (i + 0.4) / n
                bx_ = lerp(c.C[0] + 1.0 * s, c.Hh[0] - 1.0 * s, u)
                by_ = lerp(c.C[1] - 2.6 * s, c.Hh[1] - 2.4 * s, u) - 0.4
                spine_blade(r, (bx_, by_), -math.pi * 0.5 + rake, ln * s * (0.7 + 0.4 * math.sin(u * 3.1)), 3.0, width=1.3 * s, mat=mat_, sep=True)
        else:
            for yy in (c.Hq[1] - 0.8 * s, c.Bd[1] - 0.8 * s, c.C[1] - 1.4 * s):
                spine_blade(r, (c.C[0], yy), -math.pi / 2, ln * s * 0.8, 3.3, width=1.2 * s, mat=mat_, sep=True)
    return fn


def gem_belly(r, c):
    """The hoard: pearls and coins stuck in the scales."""
    s = c.s
    if c.side:
        for k in range(9):  # gilt scales along the flank
            r.dot(FLAME, c.Hh[0] + (k * 1.6 - 1.0) * s, c.Hh[1] - 2.0 * s + (k % 3) * 1.4 * s, 3.4)
        for dx, dy, col in ((-3.0, -0.4, WHITE), (0.4, 0.6, RIME), (-5.0, 0.8, FAIR), (2.6, -0.8, WHITE)):
            r.dot(col, c.C[0] + dx * s, c.C[1] + dy * s, 3.5)
    else:
        for dx, dy, col in ((-2.0, 0.0, WHITE), (1.6, 1.0, RIME), (0.2, -1.2, FAIR)):
            r.dot(col, c.C[0] + dx * s, c.C[1] + dy * s, 3.6)


HOARD = dict(s=1.5, fur="s_gold", dark="s_gold_d", belly="s_goldb", chest=(4.4, 3.8), haunch=(4.4, 3.6), lr=1.7, bh=9.5, l1=4.2, l2=4.6, neck=(5.0, 3.0),
             head_side=dragon_side(pearl=True), head_front=dragon_front(pearl=True), back=dorsal("horn", 5, 4.6), tail=tail_curve(8.0, 1.8, 2.85, 0.3),
             post=gem_belly, x0=-3.0, tail_front=False)


def plate_back(r, c):
    s = c.s
    if c.side:
        for i in range(4):
            u = (i + 0.5) / 4
            x = lerp(c.C[0] + 1.0 * s, c.Hh[0] - 1.0 * s, u)
            y = lerp(c.C[1] - 2.6 * s, c.Hh[1] - 2.4 * s, u)
            r.ellipse("s_plate", x, y - 0.6 * s, 2.6 * s, 2.0 * s, 3.0 + i * 0.01, sep=True)
    else:
        for k, yy in enumerate((c.C[1] - 1.4 * s, c.Bd[1] - 0.8 * s, c.Hq[1] - 0.4 * s)):
            r.ellipse("s_plate", c.C[0], yy, 4.6 * s, 1.7 * s, 3.2 + k * 0.01, sep=True)


SLATE_H = dict(s=1.6, fur="s_slate", dark="s_slate_d", belly="s_slateb", chest=(5.0, 4.4), haunch=(4.8, 4.0), lr=2.0, bh=10.0, l1=4.2, l2=4.6, neck=(4.6, 1.8),
               head_side=dragon_side(horns=False, blunt=True), head_front=dragon_front(horns=False, blunt=True), back=plate_back,
               tail=tail_curve(8.0, 2.6, 2.9, 0.15), x0=-3.0, tail_front=False)


def hoard_attack(facing):
    # Claw/Gilded Breath: the breath is the signature, so the strip is the breath: rear up (held), breathe, hold
    if facing == "side":
        return [dict(x=-0.6, by=0.6, fh=-1.6, hy=-2.4, jaw=0.4, spine=1.3), dict(x=0.0, by=0.4, fh=-1.4, hy=-1.6, jaw=1.0),
                dict(x=0.4, by=0.2, fh=-1.0, hy=-1.0, hx=0.8, jaw=1.0), dict(by=0.6, fh=0.0, hy=0.0, jaw=0.4)]
    if facing == "down":
        return [dict(by=-1.0, fh=-1.0, jaw=0.4, spine=1.3), dict(by=-0.6, jaw=1.0), dict(by=0.4, jaw=1.0), dict(by=0.6, jaw=0.3)]
    return [dict(by=-1.0, fh=-1.0), dict(by=-1.0), dict(by=-0.6), dict(by=0.4)]


def slate_attack(facing):
    if facing == "side":
        return [dict(x=-1.0, by=-1.2, fh=-2.0, hy=-2.2, jaw=0.6, fl=(-1.0, -1.6), fr=(-0.6, -1.2)), dict(x=-0.2, by=-1.6, fh=-2.4, hy=-2.6, jaw=1.0, fl=(0.4, -2.0), fr=(1.0, -1.6)),
                dict(x=1.6, by=2.4, fh=2.0, hy=2.6, hx=0.8, jaw=0.5, fl=(2.6, 0), fr=(1.6, 0)), dict(x=1.0, by=1.4, fh=1.0, hy=1.6, jaw=0.2, fl=(1.8, 0), fr=(1.0, 0))]
    return slam(facing)


def scaled_biped(cid, S, attack):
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
            return [dict(p, jav=False) for p in biped_death()]
        raise KeyError(anim)
    return dict(id=cid, w=w, h=h, frame=biped_frame(S2), poses=poses, anims=("idle", "move", "attack", "death"), S=S2)


def build_all():
    return [scaled_biped("saurian_scout", SCOUT, scout_attack), drake_creature(),
            quad_creature("hoardscale", 48, 48, HOARD, hoard_attack), quad_creature("slatehide", 48, 48, SLATE_H, slate_attack)]


# ------------------------------------------------------------------ effects
def breath_fx(i, n=5, hot=(EMBER, FLAME, LANTERN, WHITE), seed=5, spark=None):
    """A 60 degree cone breathed to the right from the left-middle edge: 64 x 40."""
    img = fxc(64, 40)
    g = np.random.default_rng(seed + i)
    t = (i + 1) / n
    reach = 14 + 48 * t
    for k in range(46):
        u = g.random() ** 0.7
        x = 2 + u * reach
        spread = x * 0.50 * 0.9
        y = 20 + (g.random() - 0.5) * 2 * spread * 0.9
        rad = 1.4 + 3.4 * u * (1.0 - 0.3 * t)
        col = hot[min(3, int((1 - u) * 3.4))] if t < 0.9 else hot[min(2, int((1 - u) * 2.4))]
        fx_disc(img, x, y, rad, col)
    for k in range(10):
        x = 2 + g.random() * reach
        y = 20 + (g.random() - 0.5) * x * 0.9
        pixel.px(img, int(x), int(y), spark or hot[1])
    fx_disc(img, 4, 20, 3.0, hot[3])
    return fx_outline(img, MAROON)


def shed_fx(i, n=5):
    img = fxc(96, 64)
    t = (i + 1) / n
    g = np.random.default_rng(300 + i)
    for k in range(14):
        a = k * 0.449 + g.random() * 0.2
        d = (8 + 38 * t) * (0.8 + 0.3 * g.random())
        x, y = 48 + math.cos(a) * d, 32 + math.sin(a) * d * 0.66
        w = 3.0 - 1.4 * t
        pts = [(x - w, y - w * 0.8), (x + w, y - w * 0.4), (x + w * 0.6, y + w), (x - w * 0.8, y + w * 0.6)]
        m = pixel.polygon_mask(96, 64, pts)
        img[m] = (STEEL if k % 2 else IRON) + (0,) if False else (STEEL if k % 2 else IRON)
        img[pixel.shift(m, 1, 1) & ~m & (img[..., 3] == 0)] = SLATE
    fx_ellipse_ring(img, 48, 32, 10 + 36 * t, 6 + 24 * t, ICE if t < 0.8 else STEEL, 1.4)
    return fx_outline(img, DEEP)


def barbed_javelin_fx():
    img = fxc(28, 8)
    for x in range(2, 21):
        img[4, x] = TAN
        img[3, x] = FAIR if x < 17 else TAN
    for k in range(5):
        for dy in range(-(4 - k) + 1, (4 - k)):
            img[4 + dy, 20 + k] = RIME if dy <= 0 else IRON
    img[4, 25] = WHITE
    img[2, 18] = IRON
    img[6, 18] = IRON
    for x in (2, 3, 4):
        img[3, x] = GOBLIN
        img[5, x] = PINE
    return fx_outline(img)


def scaled_fx(fam, sheet):
    from sheet import BG_SNOW
    sheet.title("scaled effects: drake breath, gilded breath, slate shed, barbed javelin")
    db = style.strip([breath_fx(i) for i in range(5)])
    fam.sheet(db, "fx", "drake_breath", (64, 40), 5, fps=12, loop=False, pivot=(2, 20), extra={"note": "60 degree cone, 64 px, from the mouth"})
    gb = style.strip([breath_fx(i, hot=(FLAME, LANTERN, FAIR, WHITE), seed=15, spark=FAIR) for i in range(5)])
    fam.sheet(gb, "fx", "hoardscale_breath", (64, 40), 5, fps=12, loop=False, pivot=(2, 20), extra={"note": "gilded fire cone, 64 px"})
    sh = style.strip([shed_fx(i) for i in range(5)])
    fam.sheet(sh, "fx", "slatehide_shed", (96, 64), 5, fps=10, loop=False, pivot=(48, 32), extra={"note": "36-tick ring of 48 px"})
    bj = barbed_javelin_fx()
    fam.single(bj, "fx", "saurian_javelin", pivot=(27, 4), extra={"note": "projectile, flies right"})
    for img, name, k in ((db, "drake_breath", 2), (gb, "hoardscale_breath", 2), (sh, "slatehide_shed", 1), (bj, "saurian_javelin", 4)):
        sheet.add(img, name, k=k)
        sheet.add(img, "snow", k=k, bg=BG_SNOW)


def build(review_only=None) -> None:
    run_family("scaled", build_all(), review_only=review_only, extra=scaled_fx)
