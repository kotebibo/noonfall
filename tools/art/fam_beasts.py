"""Beasts: the eleven types the slice does not draw (the Razorhound and the Yeti are in monsters.py).

    python tools/art/build_all.py fam_beasts

Sabre Cat, Werewolf, Strigbear, Ridge Stalker, Shale Wyrm, Rimefox, Ramhorn, Omen Crow, Stormcoil,
Manticore and Redbellow, written to game/assets/sprites/monster/<id>_<anim>.png, plus a few
signature effects in fx/. One body plan family-wide: the quadruped of monkit (the Razorhound's
frame, rescaled) with per-creature heads, tails, back marks and colours; the Strigbear and the
Werewolf use the biped; the fliers and the coil have their own small rigs below.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from monkit import *  # noqa: F401,F403
from monkit import QUAD, Rig, mat, quad, quad_frame, quad_idle, quad_walk, quad_death, biped, biped_frame, run_family, wing

# ------------------------------------------------------------------ materials
mat("f_cat", [MAROON, BRICK, EMBER, FLAME], 2, lit=0.66, mid=0.10)
mat("f_cat_d", [MAROON, BRICK, EMBER, FLAME], 1, lit=0.8, mid=0.0)
mat("f_cat_b", [LEATHER, TAN, FAIR, RIME], 2, lit=0.66, mid=0.10)
mat("f_fox", [SLATE, STEEL, ICE, RIME, WHITE], 2, lit=0.62, mid=0.05)
mat("f_fox_d", [SLATE, STEEL, ICE, RIME, WHITE], 1, lit=0.75, mid=0.0)
mat("f_fox_b", [STEEL, ICE, RIME, WHITE], 2, lit=0.7, mid=0.05)
mat("f_stalk", [DEEP, SLATE, STEEL, ICE], 2, lit=0.66, mid=0.08)
mat("f_stalk_d", [DEEP, SLATE, STEEL, ICE], 1, lit=0.8, mid=0.0)
mat("f_stalk_b", [SLATE, STEEL, ICE, RIME], 1, lit=0.7, mid=0.05)
mat("f_bear", [MAROON, BARK, LEATHER, TAN], 1, lit=0.62, mid=0.08)
mat("f_bear_d", [DEEP, MAROON, BARK, LEATHER], 1, lit=0.78, mid=0.0)
mat("f_owl", [BARK, LEATHER, TAN, FAIR, RIME], 2, lit=0.62, mid=0.1)
mat("f_beak", [BRICK, EMBER, FLAME, FAIR], 1, lit=0.5, mid=0.0)
mat("f_ram", [BARK, LEATHER, TAN, FAIR], 2, lit=0.66, mid=0.10)
mat("f_ram_d", [BARK, LEATHER, TAN, FAIR], 1, lit=0.8, mid=0.0)
mat("f_ram_b", [LEATHER, TAN, FAIR, RIME], 2, lit=0.66, mid=0.10)
mat("f_bull", [DEEP, MAROON, BRICK, EMBER], 2, lit=0.66, mid=0.10)
mat("f_bull_d", [DEEP, MAROON, BRICK, EMBER], 1, lit=0.8, mid=0.0)
mat("f_bull_b", [MAROON, BRICK, EMBER, FLAME], 1, lit=0.66, mid=0.10)
mat("f_wolf", [DEEP, SLATE, STEEL, ICE], 2, lit=0.62, mid=0.06)
mat("f_wolf_d", [DEEP, SLATE, STEEL, ICE], 1, lit=0.78, mid=0.0)
mat("f_wolf_b", [SLATE, STEEL, ICE, RIME], 2, lit=0.7, mid=0.05)
mat("f_rag", [MAROON, BARK, LEATHER, TAN], 1, lit=0.62, mid=0.05)

SIZES = {}


# ------------------------------------------------------------------ canid heads, shared by the cat, the fox, the stalker
def canid_side(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    hp = S["hp"]
    fur, belly = S["fur"], S["belly"]
    jaw = P.get("jaw", 0.0)
    lying = P.get("lying", False)
    r.tri(fur, (H[0] - 2.2 * s, H[1] - 1.4 * s), (H[0] - 0.2 * s, H[1] - 2.2 * s), (H[0] - 2.8 * s, H[1] - hp["ear"] * s), 3.5)
    r.ellipse(fur, *H, hp["rx"] * s, hp["ry"] * s, 3.6)
    sn0 = (H[0] + 1.4 * s, H[1] - 0.2 * s)
    tip = (H[0] + hp["snout"] * s, H[1] + 0.4 * s)
    r.capsule(fur, *sn0, *tip, hp["snr"] * s, 0.9 * s, 3.7)
    if jaw > 0:
        r.capsule("mouth", H[0] + 1.6 * s, H[1] + 1.0 * s, H[0] + (hp["snout"] - 0.6) * s, H[1] + (1.0 + 1.6 * jaw) * s, 1.2 * s, 0.8 * s, 3.65)
        for k in (0, 1):
            r.dot(WHITE, H[0] + (2.6 + k * 1.4) * s, H[1] + (1.6 + jaw * 0.6 * k) * s, 4.6)
    ja = 0.25 + jaw * 0.55
    r.capsule(belly, H[0] + 1.0 * s, H[1] + 1.4 * s, *polar((H[0] + 1.0 * s, H[1] + 1.4 * s), ja, (hp["snout"] - 1.2) * s), 1.0 * s, 0.6 * s, 3.62)
    r.dot(INK, tip[0], tip[1] - 0.4 * s, 4.5)
    if lying:
        r.line(INK, H[0] + 0.2 * s, H[1] - 0.8 * s, H[0] + 1.6 * s, H[1] - 0.6 * s, 4.5)
    else:
        r.dot(hp.get("eye", FLAME), H[0] + 0.8 * s, H[1] - 0.8 * s, 4.5)
        r.dot(hp.get("brow", MAROON), H[0] + 1.2 * s, H[1] - 1.4 * s, 4.5)
    if hp.get("fang"):
        fx, fy = H[0] + hp["fang_x"] * s, H[1] + 1.2 * s
        r.line(WHITE, fx, fy, fx + 0.3, fy + hp["fang"] * s, 4.7)
        r.line(WHITE, fx + 1.6 * s, fy, fx + 1.6 * s + 0.3, fy + (hp["fang"] - 0.6) * s, 4.7)


def canid_front(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    hp = S["hp"]
    fur, belly = S["fur"], S["belly"]
    jaw = P.get("jaw", 0.0)
    for sx in (-1, 1):
        r.tri(fur, (H[0] + sx * 0.8 * s, H[1] - 1.8 * s), (H[0] + sx * 3.4 * s, H[1] - 0.6 * s), (H[0] + sx * hp["ear_x"] * s, H[1] - hp["ear"] * s - 0.4 * s), 4.4)
        r.line(MAROON, H[0] + sx * 2.2 * s, H[1] - 1.6 * s, H[0] + sx * 3.2 * s, H[1] - (hp["ear"] - 1.6) * s, 4.41)
    w = hp["face_w"]
    r.poly(fur, [(H[0] - w * s, H[1] - 1.0 * s), (H[0] - (w - 1.2) * s, H[1] - 2.6 * s), (H[0] + (w - 1.2) * s, H[1] - 2.6 * s),
                 (H[0] + w * s, H[1] - 1.0 * s), (H[0] + (w - 0.8) * s, H[1] + 1.6 * s), (H[0] + 1.6 * s, H[1] + 4.4 * s),
                 (H[0] - 1.6 * s, H[1] + 4.4 * s), (H[0] - (w - 0.8) * s, H[1] + 1.6 * s)], 4.5, sep=True)
    r.ellipse(belly, H[0], H[1] + 3.2 * s + jaw * 0.4, 1.9 * s, 1.7 * s, 4.6)
    if jaw > 0:
        r.ellipse("mouth", H[0], H[1] + 4.6 * s + jaw * 0.8, 1.4 * s, 0.6 + jaw * 0.8, 4.65)
        r.dot(WHITE, H[0] - 1.1 * s, H[1] + 4.2 * s + jaw * 0.6, 5.0)
        r.dot(WHITE, H[0] + 0.6 * s, H[1] + 4.2 * s + jaw * 0.6, 5.0)
    r.line(INK, H[0] - 0.6 * s, H[1] + 2.4 * s, H[0] + 0.2 * s, H[1] + 2.4 * s, 5.0)
    r.dot(hp.get("eye", FLAME), H[0] - 2.0 * s, H[1] - 0.4 * s, 5.0)
    r.dot(hp.get("eye", FLAME), H[0] + 1.4 * s, H[1] - 0.4 * s, 5.0)
    r.line(hp.get("brow", MAROON), H[0] - 2.8 * s, H[1] - 1.4 * s, H[0] - 1.2 * s, H[1] - 0.9 * s, 5.0)
    r.line(hp.get("brow", MAROON), H[0] + 2.2 * s, H[1] - 1.4 * s, H[0] + 0.6 * s, H[1] - 0.9 * s, 5.0)
    if hp.get("fang"):
        for sx in (-1, 1):
            r.line(WHITE, H[0] + sx * 1.4 * s - 0.3, H[1] + 4.2 * s, H[0] + sx * 1.4 * s - 0.3, H[1] + (4.2 + hp["fang"]) * s, 5.1)


def tail_curve(length=7.0, rad=1.3, ang0=2.75, bend=0.35, mat_=None, tuft=False):
    def fn(r, c):
        s, S, P = c.s, c.S, c.P
        m = mat_ or S["fur"]
        if c.side:
            t0 = (c.Hh[0] - 3.0 * s, c.Hh[1] - 1.2 * s)
            ta = P.get("tail", ang0)
            t1 = polar(t0, ta, length * 0.5 * s)
            t2 = polar(t1, ta + bend, length * 0.5 * s)
            r.limb(m, [t0, t1, t2], [rad * s, rad * 0.8 * s, rad * 0.5 * s], 1.0)
            if tuft:
                r.ellipse(m, *t2, 1.8 * s, 1.5 * s, 1.1)
        elif c.front:
            t0 = (c.Hq[0], c.Hq[1] - 1.8 * s)
            tx = P.get("tail_x", 0.25)
            t1 = polar(t0, -math.pi / 2 + tx, length * 0.35 * s)
            r.limb(m, [t0, t1, polar(t1, -math.pi / 2 + tx + 0.6, length * 0.25 * s)], [rad * s, rad * 0.8 * s, rad * 0.5 * s], 1.0)
        else:
            t0 = (c.Hq[0], c.Hq[1] + 0.4 * s)
            ta = math.pi / 2 + 0.7 + P.get("tail_x", 0.25)
            t1 = polar(t0, ta, length * 0.4 * s)
            t2 = polar(t1, ta - 0.9, length * 0.35 * s)
            r.limb(m, [t0, t1, t2], [rad * s, rad * 0.8 * s, rad * 0.55 * s], 4.5)
            if tuft:
                r.ellipse(m, *t2, 1.6 * s, 1.5 * s, 4.6)
    return fn


def stripes(col, n=5, flank=True):
    """Dark bars across the back and flank, drawn as short fixed lines."""
    def fn(r, c):
        s = c.s
        if c.side:
            for i in range(n):
                u = (i + 0.6) / (n + 0.2)
                x = lerp(c.Hh[0] - 1.0 * s, c.C[0] + 1.6 * s, u)
                y = lerp(c.Hh[1] - 2.6 * s, c.C[1] - 3.0 * s, u)
                r.line(col, x, y, x - 0.6 * s, y + (3.6 if flank else 2.0) * s, 2.5)
        else:
            for i in range(3):
                yy = (c.C[1] + c.Hq[1]) / 2 + (i - 1) * 2.4 * s
                for sx in (-1, 1):
                    r.line(col, c.C[0] + sx * 1.0 * s, yy, c.C[0] + sx * 3.2 * s, yy + 0.6, 3.2)
    return fn


def ridge(mat_="blade", n=4, ln=5.0, rake=-0.55):
    def fn(r, c):
        s, P = c.s, c.P
        sp = P.get("spine", 1.0)
        if c.side:
            for i in range(n):
                u = (i + 0.4) / n
                bx_ = lerp(c.C[0] + 1.0 * s, c.Hh[0] - 1.0 * s, u)
                by_ = lerp(c.C[1] - 2.6 * s, c.Hh[1] - 2.4 * s, u) - 0.4
                spine_blade(r, (bx_, by_), -math.pi * 0.5 + rake + 0.3 * (sp - 1.0), ln * s * (1 + 0.6 * (sp - 1.0)) * (0.8 + 0.3 * math.sin(u * 3)), 1.3 * s, mat=mat_, sep=True)
        else:
            rows_ = [(c.Hq[1] - 0.8 * s, 3.8, 0.0), (c.Bd[1] - 0.8 * s, 5.0, 0.58), (c.C[1] - 1.4 * s, 5.0, 1.0)]
            for yy, l, splay in rows_:
                for sx in ((0,) if splay == 0 else (-1, 1)):
                    spine_blade(r, (c.C[0] + sx * 0.8 * s, yy), -math.pi / 2 + sx * splay * (0.9 + 0.3 * (sp - 1.0)), l * s * (1 + 0.4 * (sp - 1.0)), 3.3, width=1.2 * s, mat=mat_, sep=True)
    return fn


# ------------------------------------------------------------------ attack poses for quads
def pounce(facing, big=1.0):
    if facing == "side":
        return [dict(x=-0.6, by=2.2, fh=1.0, bh=-0.6, hx=-0.4, hy=2.0, jaw=0.4, fl=(-0.6, 0), fr=(-1.2, 0), bl=(-1.0, 0), br=(-1.6, 0), tail=2.5),
                dict(x=0.8, by=-1.6, fh=-0.8, hy=-0.8, jaw=1.0, fl=(4.0, -2.6), fr=(3.0, -1.6), bl=(-3.8, -0.8), br=(-3.0, 0), tail=2.6),
                dict(x=1.4, by=0.4, fh=0.6, hy=1.0, jaw=0.5, fl=(2.4, 0), fr=(1.2, 0), bl=(-1.6, 0), br=(-2.4, 0), tail=2.8),
                dict(x=0.8, by=0.6, fh=0.6, hy=1.0, jaw=0.15, fl=(1.4, 0), fr=(0.2, 0), bl=(-1.4, 0), br=(-2.0, 0), tail=2.8)]
    if facing == "down":
        return [dict(by=-1.0, fh=1.4, jaw=0.4, fl=(-0.6, 0), fr=(0.6, 0)),
                dict(by=1.6, fh=0.6, jaw=1.0, fl=(-1.4, 1.0), fr=(1.4, 1.0), bl=(0, 1.0), br=(0, 1.0)),
                dict(by=2.4, fh=1.0, jaw=0.5, fl=(-1.6, 0.6), fr=(1.6, 0.6)),
                dict(by=0.8, jaw=0.2)]
    return [dict(by=1.0, fh=1.0, bl=(-0.6, 0), br=(0.6, 0)),
            dict(by=-1.6, fh=-0.8, hy=-0.6, fl=(0, -1.6), fr=(0, -1.6)),
            dict(by=-2.2, fh=-1.0, hy=-0.6),
            dict(by=-0.6)]


def charge(facing):
    if facing == "side":
        return [dict(x=-1.2, by=1.6, fh=1.4, bh=-0.4, hy=3.0, hx=0.4, fl=(-0.8, 0), fr=(-1.6, 0), bl=(-1.6, 0), br=(-2.4, 0)),
                dict(x=0.6, by=0.4, fh=0.8, hy=2.6, fl=(2.6, -1.0), fr=(1.6, -0.4), bl=(-2.6, 0), br=(-1.8, -0.6)),
                dict(x=2.2, by=-0.6, fh=-0.2, hy=2.2, fl=(4.0, -1.8), fr=(2.8, -0.8), bl=(-3.8, 0), br=(-2.4, -0.8)),
                dict(x=1.0, by=0.4, fh=0.4, hy=1.6, fl=(1.6, 0), fr=(0.8, 0), bl=(-1.6, 0), br=(-1.0, 0))]
    if facing == "down":
        return [dict(by=-1.2, fh=1.6, hy=1.4, fl=(-0.6, 0), fr=(0.6, 0)),
                dict(by=0.6, fh=0.6, hy=1.0, fl=(-1.0, 0.6), fr=(1.0, 0.6)),
                dict(by=2.2, fh=0.4, hy=1.6, fl=(-1.4, 1.0), fr=(1.4, 1.0), bl=(0, 1.0), br=(0, 1.0)),
                dict(by=1.0, hy=0.8)]
    return [dict(by=1.2, fh=1.0, bl=(-0.6, 0), br=(0.6, 0)),
            dict(by=-0.6, fh=-0.4, bl=(0, -1.0), br=(0, -1.0)),
            dict(by=-2.4, fh=-1.0, hy=-0.6, bl=(0, -1.6), br=(0, -1.6)),
            dict(by=-0.8)]


def slam(facing):
    """The head or front end goes up (held), then crashes down."""
    if facing == "side":
        return [dict(x=-0.8, by=-1.4, fh=-2.6, bh=1.4, hy=-2.6, hx=-0.6, jaw=0.6, fl=(-0.6, -2.4), fr=(0.2, -2.0), bl=(-1.0, 0), br=(-1.6, 0)),
                dict(x=0.2, by=0.4, fh=-1.2, hy=-1.4, jaw=1.0, fl=(1.6, -1.6), fr=(0.8, -1.2)),
                dict(x=1.4, by=2.2, fh=1.6, hy=2.6, hx=0.8, jaw=0.5, fl=(2.6, 0), fr=(1.6, 0), bl=(-1.6, 0), br=(-2.4, 0)),
                dict(x=1.0, by=1.6, fh=1.2, hy=2.0, jaw=0.2, fl=(2.0, 0), fr=(1.0, 0), bl=(-1.4, 0), br=(-2.0, 0))]
    return charge(facing)


# ------------------------------------------------------------------ creature definitions (quads)
def quad_creature(cid, w, h, S, attack, extra_anims=()):
    S = dict(S, w=w, h=h)
    poses_attack = attack

    def poses(anim, facing):
        if anim == "idle":
            return quad_idle()
        if anim == "move":
            return quad_walk(facing, S.get("stride", 2.2 * S["s"]))
        if anim == "attack":
            return poses_attack(facing)
        if anim == "death":
            return quad_death()
        raise KeyError(anim)
    return dict(id=cid, w=w, h=h, frame=quad_frame(S), poses=poses, anims=("idle", "move", "attack", "death"), S=S)


SABRE = dict(s=1.0, fur="f_cat", dark="f_cat_d", belly="f_cat_b", chest=(4.2, 3.7), haunch=(4.0, 3.3), lr=1.7,
             hp=dict(ear=4.4, ear_x=3.4, rx=2.9, ry=2.5, snout=4.0, snr=1.7, face_w=4.2, fang=3.0, fang_x=3.2, eye=FLAME),
             head_side=canid_side, head_front=canid_front, tail=tail_curve(6.0, 1.3, 2.9, -0.5),
             back=stripes(MAROON, 5), tail_front=False)
RIMEFOX = dict(s=0.92, fur="f_fox", dark="f_fox_d", belly="f_fox_b", chest=(3.6, 3.2), haunch=(3.6, 3.0), lr=1.35,
               hp=dict(ear=6.0, ear_x=3.5, rx=2.6, ry=2.3, snout=4.6, snr=1.3, face_w=3.8, eye=WHITE, brow=STEEL),
               head_side=canid_side, head_front=canid_front, tail=tail_curve(8.0, 2.0, 2.95, 0.25, tuft=True))
STALKER = dict(s=0.9, fur="f_stalk", dark="f_stalk_d", belly="f_stalk_b", chest=(3.8, 3.3), haunch=(3.8, 3.0), lr=1.35, l1=4.6, l2=5.0,
               bh=10.0, neck=(5.8, 4.6),
               hp=dict(ear=3.6, ear_x=3.0, rx=2.7, ry=2.2, snout=6.0, snr=1.4, face_w=3.8, eye=FLAME, brow=DEEP, fang=1.6, fang_x=4.0),
               head_side=canid_side, head_front=canid_front, tail=tail_curve(6.0, 1.0, 2.8, 0.3),
               back=ridge("stone", 4, 5.4, -0.5), tail_front=False, x0=-3.5)




# ------------------------------------------------------------------ horned heads (ram, bull)
def horn_curl(r, base, kind, s, side_sign=1.0, z=4.0):
    """A horn grown from base: a ram's tight curl, or a bull's forward-up hook."""
    bx_, by_ = base
    if kind == "ram":
        pts = [(bx_, by_), (bx_ - 2.6 * s * side_sign, by_ - 1.6 * s), (bx_ - 4.8 * s * side_sign, by_ + 0.6 * s),
               (bx_ - 4.2 * s * side_sign, by_ + 3.6 * s), (bx_ - 1.6 * s * side_sign, by_ + 3.8 * s), (bx_ - 1.0 * s * side_sign, by_ + 2.2 * s)]
        rad = [1.7 * s, 1.6 * s, 1.5 * s, 1.2 * s, 0.9 * s, 0.5 * s]
    else:
        pts = [(bx_, by_), (bx_ + 1.4 * s * side_sign, by_ - 1.4 * s), (bx_ + 3.0 * s * side_sign, by_ - 2.2 * s),
               (bx_ + 4.4 * s * side_sign, by_ - 4.4 * s)]
        rad = [1.3 * s, 1.1 * s, 0.8 * s, 0.4 * s]
    r.limb("horn", pts, rad, z, sep=True)


def horned_side(kind, snout=3.4, blunt=2.0):
    def fn(r, c):
        s, H, S, P = c.s, c.H, c.S, c.P
        fur, belly = S["fur"], S["belly"]
        jaw = P.get("jaw", 0.0)
        r.ellipse(fur, H[0] - 2.0 * s, H[1] - 1.6 * s, 1.4 * s, 0.9 * s, 3.4, a=-0.5)  # ear
        r.ellipse(fur, *H, 3.4 * s, 3.0 * s, 3.6)
        r.capsule(fur, H[0] + 1.0 * s, H[1] + 0.4 * s, H[0] + (snout + 1.0) * s, H[1] + 1.4 * s, blunt * s, blunt * 0.85 * s, 3.7)
        r.ellipse(belly, H[0] + (snout + 0.6) * s, H[1] + 2.0 * s, 1.5 * s, 1.0 * s, 3.8)
        if jaw > 0.5:
            r.capsule("mouth", H[0] + 1.4 * s, H[1] + 2.4 * s, H[0] + snout * s, H[1] + 2.4 * s + jaw * 1.4 * s, 1.0 * s, 0.7 * s, 3.65)
        r.dot(INK, H[0] + (snout + 1.8) * s, H[1] + 0.8 * s, 4.5)
        if P.get("lying"):
            r.line(INK, H[0] + 0.6 * s, H[1] - 0.6 * s, H[0] + 1.8 * s, H[1] - 0.4 * s, 4.5)
        else:
            r.dot(FLAME, H[0] + 1.2 * s, H[1] - 0.6 * s, 4.5)
            r.dot(MAROON, H[0] + 1.6 * s, H[1] - 1.4 * s, 4.5)
        horn_curl(r, (H[0] - 0.2 * s, H[1] - 2.4 * s), kind, s, 1.0, 4.2)
    return fn


def horned_front(kind):
    def fn(r, c):
        s, H, S, P = c.s, c.H, c.S, c.P
        fur, belly = S["fur"], S["belly"]
        jaw = P.get("jaw", 0.0)
        for sx in (-1, 1):
            horn_curl(r, (H[0] + sx * 2.8 * s, H[1] - 1.6 * s), kind, s, -sx if kind == "ram" else sx, 4.2)
            r.ellipse(fur, H[0] + sx * 4.0 * s, H[1] - 0.2 * s, 1.5 * s, 0.9 * s, 4.3, a=sx * 0.4)
        r.ellipse(fur, *H, 3.6 * s, 3.5 * s, 4.5)
        r.ellipse(belly, H[0], H[1] + 2.4 * s, 2.3 * s, 1.8 * s, 4.6)
        if jaw > 0.5:
            r.ellipse("mouth", H[0], H[1] + 3.4 * s, 1.4 * s, 0.6 + jaw * 0.6, 4.65)
        r.dot(INK, H[0] - 0.9 * s, H[1] + 2.4 * s, 5.0)
        r.dot(INK, H[0] + 0.7 * s, H[1] + 2.4 * s, 5.0)
        r.dot(FLAME, H[0] - 2.0 * s, H[1] - 0.6 * s, 5.0)
        r.dot(FLAME, H[0] + 1.6 * s, H[1] - 0.6 * s, 5.0)
        r.line(MAROON, H[0] - 2.8 * s, H[1] - 1.4 * s, H[0] - 1.2 * s, H[1] - 1.0 * s, 5.0)
        r.line(MAROON, H[0] + 2.4 * s, H[1] - 1.4 * s, H[0] + 0.8 * s, H[1] - 1.0 * s, 5.0)
    return fn


def horned_back(kind):
    def fn(r, c):
        s, H, S = c.s, c.H, c.S
        fur = S["fur"]
        for sx in (-1, 1):
            horn_curl(r, (H[0] + sx * 3.0 * s, H[1] - 0.6 * s), kind, s, -sx if kind == "ram" else sx, 1.7)
            r.ellipse(fur, H[0] + sx * 3.6 * s, H[1] + 0.6 * s, 1.4 * s, 0.9 * s, 1.65, a=sx * 0.4)
        r.ellipse(fur, *H, 3.6 * s, 3.2 * s, 1.6)
        r.ellipse(S["belly"], H[0], H[1] - 2.8 * s, 1.8 * s, 1.2 * s, 1.62)  # the muzzle just showing past the crown
    return fn


def wool_back(r, c):
    s = c.s
    if c.side:
        for i in range(4):
            u = (i + 0.5) / 4
            x = lerp(c.C[0] + 1.0 * s, c.Hh[0] - 1.0 * s, u)
            y = lerp(c.C[1] - 2.6 * s, c.Hh[1] - 2.4 * s, u)
            r.ellipse("f_ram_b", x, y, 2.4 * s, 1.6 * s, 3.0)
    else:
        for dx, yy in ((-1.6, c.Bd[1] - 0.6 * s), (1.6, c.Bd[1] + 0.6 * s), (0.0, c.Hq[1] - 1.4 * s)):
            r.ellipse("f_ram_b", c.C[0] + dx * s, yy, 2.2 * s, 1.5 * s, 3.2)


def hump_back(r, c):
    s = c.s
    if c.side:
        r.ellipse(c.S["fur"], c.C[0] - 1.6 * s, c.C[1] - 2.6 * s, 3.8 * s, 3.2 * s, 3.0)


def tail_short(r, c):
    s, S = c.s, c.S
    if c.side:
        t0 = (c.Hh[0] - 3.2 * s, c.Hh[1] - 1.0 * s)
        r.limb(S["dark"], [t0, (t0[0] - 2.6 * s, t0[1] + 1.4 * s), (t0[0] - 3.4 * s, t0[1] + 4.0 * s)], [1.1 * s, 0.9 * s, 0.7 * s], 1.0)
        r.ellipse(S["dark"], t0[0] - 3.4 * s, t0[1] + 4.4 * s, 1.0 * s, 1.2 * s, 1.1)
    elif not c.front:
        r.ellipse(S["dark"], c.Hq[0], c.Hq[1] + 2.4 * s, 1.0 * s, 2.0 * s, 4.5)


RAM = dict(s=1.5, fur="f_ram", dark="f_ram_d", belly="f_ram_b", chest=(4.2, 3.9), haunch=(4.0, 3.6), lr=1.5, bh=10.0,
           l1=4.6, l2=5.0, neck=(4.8, 3.2), head_side=horned_side("ram"), head_front=horned_front("ram"), head_back=horned_back("ram"),
           back=wool_back, tail=tail_short, x0=-3.0, tail_front=False)
BULL = dict(s=1.5, fur="f_bull", dark="f_bull_d", belly="f_bull_b", chest=(5.0, 4.4), haunch=(4.0, 3.6), lr=1.7, bh=11.0,
            l1=5.0, l2=5.4, neck=(5.0, 2.6), head_side=horned_side("bull", 3.6, 2.2), head_front=horned_front("bull"), head_back=horned_back("bull"),
            back=hump_back, tail=tail_short, x0=-3.0, tail_front=False)


# ------------------------------------------------------------------ biped beasts: werewolf and strigbear
def wolf_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    sk = S["skin"]
    jaw = P.get("jaw", 0.0)
    if c.side:
        r.tri(sk, (H[0] - 2.4 * s, H[1] - 1.6 * s), (H[0] - 0.4 * s, H[1] - 2.4 * s), (H[0] - 3.2 * s, H[1] - 6.0 * s), 4.0)
        r.ellipse(sk, *H, 3.5 * s, 3.2 * s, 5.0)
        r.capsule(sk, H[0] + 1.4 * s, H[1] + 0.2 * s, H[0] + 5.0 * s, H[1] + 0.8 * s, 1.7 * s, 1.0 * s, 5.2)
        if jaw > 0:
            r.capsule("mouth", H[0] + 1.6 * s, H[1] + 1.4 * s, H[0] + 4.6 * s, H[1] + (1.4 + 1.8 * jaw) * s, 1.2 * s, 0.8 * s, 5.1)
            r.dot(WHITE, H[0] + 2.8 * s, H[1] + 1.8 * s, 5.5)
            r.dot(WHITE, H[0] + 4.2 * s, H[1] + 1.8 * s, 5.5)
        r.dot(INK, H[0] + 5.0 * s, H[1] + 0.2 * s, 5.5)
        r.dot(FLAME, H[0] + 1.4 * s, H[1] - 0.6 * s, 5.5)
        r.dot(MAROON, H[0] + 1.8 * s, H[1] - 1.2 * s, 5.5)
        r.shaggy(sk, H[0] - 1.6 * s, H[1] + 2.6 * s, 2.6 * s, 2.2 * s, 4.8, tufts=4, depth=0.3, a0=0.4, a1=2.8)
    else:
        front = c.front
        for sx in (-1, 1):
            r.tri(sk, (H[0] + sx * 0.8 * s, H[1] - 1.8 * s), (H[0] + sx * 3.4 * s, H[1] - 0.8 * s), (H[0] + sx * 3.8 * s, H[1] - 6.2 * s), 4.4)
            if front:
                r.line(MAROON, H[0] + sx * 2.4 * s, H[1] - 1.8 * s, H[0] + sx * 3.2 * s, H[1] - 4.6 * s, 4.41)
        r.ellipse(sk, *H, 4.2 * s, 3.8 * s, 5.0)
        if front:
            r.ellipse("f_wolf_b", H[0], H[1] + 2.0 * s, 2.0 * s, 1.8 * s, 5.2)
            if jaw > 0:
                r.ellipse("mouth", H[0], H[1] + 3.4 * s, 1.5 * s, 0.6 + jaw * 0.9, 5.3)
                r.dot(WHITE, H[0] - 1.1 * s, H[1] + 3.0 * s, 5.6)
                r.dot(WHITE, H[0] + 0.7 * s, H[1] + 3.0 * s, 5.6)
            r.line(INK, H[0] - 0.7 * s, H[1] + 1.4 * s, H[0] + 0.3 * s, H[1] + 1.4 * s, 5.6)
            r.dot(FLAME, H[0] - 2.0 * s, H[1] - 0.6 * s, 5.6)
            r.dot(FLAME, H[0] + 1.6 * s, H[1] - 0.6 * s, 5.6)
            r.line(MAROON, H[0] - 3.0 * s, H[1] - 1.6 * s, H[0] - 1.2 * s, H[1] - 1.0 * s, 5.6)
            r.line(MAROON, H[0] + 2.6 * s, H[1] - 1.6 * s, H[0] + 0.8 * s, H[1] - 1.0 * s, 5.6)


def wolf_torso_deco(r, c):
    s, T = c.s, c.T
    lo = T[1] + 3.0 * s
    if c.side:
        pts = [(T[0] - 3.6 * s, lo), (T[0] + 3.4 * s, lo + 0.4), (T[0] + 3.0 * s, lo + 3.6 * s), (T[0] + 1.4 * s, lo + 4.8 * s),
               (T[0] - 0.6 * s, lo + 3.8 * s), (T[0] - 2.4 * s, lo + 4.6 * s), (T[0] - 3.6 * s, lo + 3.4 * s)]
    else:
        pts = [(T[0] - 4.0 * s, lo), (T[0] + 4.0 * s, lo), (T[0] + 3.6 * s, lo + 3.8 * s), (T[0] + 1.8 * s, lo + 5.0 * s),
               (T[0] + 0.2 * s, lo + 3.8 * s), (T[0] - 1.6 * s, lo + 5.0 * s), (T[0] - 3.6 * s, lo + 3.6 * s)]
    r.poly("f_rag", pts, 3.0)
    if c.front or c.side:
        for k in range(2):
            r.line(DEEP, T[0] - 1.6 * s + k * 2.4 * s, T[1] - 2.8 * s, T[0] - 2.0 * s + k * 2.4 * s, T[1] - 0.8 * s, 3.1)


def claws(n=3, col=RIME, down=1.8):
    def fn(r, c):
        s = c.s
        for h_ in (c.wh, c.oh):
            for k in range(n):
                r.dot(col, h_[0] + (k - (n - 1) / 2) * 1.1 * s, h_[1] + down * s, 7.0)
    return fn


def bear_torso_w(r, c):
    s, T, S = c.s, c.T, c.S
    a = -0.5 if c.side else 0.0
    r.shaggy(S["skin"], *T, S["trx"] * s, S["try_"] * s, 2.0, a=a, tufts=6, depth=0.16, a0=0.3, a1=2.8)
    if c.front:
        r.ellipse("f_wolf_b", T[0], T[1] + 1.4 * s, 2.6 * s, 3.0 * s, 2.1)


WEREWOLF = dict(w=32, h=32, s=1.0, skin="f_wolf", dark="f_wolf_d", hip=9.5, tor=15.0, trx=5.4, try_=5.0, head_h=22.0, hfwd=3.6,
                lr=1.7, arm=(5.0, 5.2), head=wolf_head, torso=bear_torso_w, torso_deco=wolf_torso_deco, post=claws(3), foot_r=2.1)


def bear_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    sk = S["skin"]
    jaw = P.get("jaw", 0.0)
    if c.side:
        r.ellipse(sk, H[0] - 2.2 * s, H[1] - 3.0 * s, 1.7 * s, 1.5 * s, 4.0)
        r.ellipse(sk, *H, 4.2 * s, 3.9 * s, 5.0)
        r.ellipse("f_owl", H[0] + 1.8 * s, H[1] - 0.2 * s, 2.3 * s, 2.4 * s, 5.1)
        r.poly("f_beak", [(H[0] + 3.0 * s, H[1] - 0.2 * s), (H[0] + 6.6 * s, H[1] + 1.8 * s), (H[0] + 3.2 * s, H[1] + 2.6 * s)], 5.3, mode="edge")
        if jaw > 0:
            r.poly("mouth", [(H[0] + 3.0 * s, H[1] + 2.4 * s), (H[0] + 6.0 * s, H[1] + (2.6 + 1.8 * jaw) * s), (H[0] + 3.0 * s, H[1] + 3.4 * s)], 5.25, mode="flat")
        r.dot(FLAME, H[0] + 2.4 * s, H[1] - 1.0 * s, 5.5)
        r.dot(INK, H[0] + 3.0 * s, H[1] - 1.0 * s, 5.6)
        r.shaggy(sk, H[0] - 1.4 * s, H[1] + 3.2 * s, 3.0 * s, 2.4 * s, 4.8, tufts=4, depth=0.3, a0=0.4, a1=2.8)
    else:
        front = c.front
        for sx in (-1, 1):
            r.ellipse(sk, H[0] + sx * 3.4 * s, H[1] - 3.0 * s, 1.8 * s, 1.6 * s, 4.4)
            r.tri(sk, (H[0] + sx * 2.2 * s, H[1] - 2.8 * s), (H[0] + sx * 3.8 * s, H[1] - 2.4 * s), (H[0] + sx * 4.4 * s, H[1] - 5.6 * s), 4.5)
        r.ellipse(sk, *H, 4.8 * s, 4.2 * s, 5.0)
        if front:
            for sx in (-1, 1):
                r.ellipse("f_owl", H[0] + sx * 2.2 * s, H[1] - 0.4 * s, 1.9 * s, 1.9 * s, 5.1)
                r.dot(FLAME, H[0] + sx * 2.2 * s - (0.4 if sx < 0 else 0.0), H[1] - 0.6 * s, 5.5)
            r.poly("f_beak", [(H[0] - 1.2 * s, H[1] + 0.4 * s), (H[0] + 1.2 * s, H[1] + 0.4 * s), (H[0], H[1] + 3.6 * s)], 5.3, mode="edge")
            if jaw > 0:
                r.ellipse("mouth", H[0], H[1] + 3.8 * s, 1.8 * s, 0.6 + jaw * 0.9, 5.2)


def bear_torso(r, c):
    s, T, S = c.s, c.T, c.S
    a = -0.5 if c.side else 0.0
    r.shaggy(S["skin"], *T, S["trx"] * s, S["try_"] * s, 2.0, a=a, tufts=7, depth=0.14, a0=0.3, a1=2.8)
    if c.front:
        r.ellipse(S["dark"], T[0], T[1] + 1.6 * s, 3.4 * s, 3.4 * s, 2.1)
        r.ellipse("f_owl", T[0], T[1] + 1.2 * s, 2.2 * s, 2.6 * s, 2.2)


STRIGBEAR = dict(w=48, h=48, s=1.5, skin="f_bear", dark="f_bear_d", hip=9.0, tor=15.0, trx=5.6, try_=5.4, head_h=23.0, hfwd=3.6,
                 lr=1.9, arm=(5.2, 5.6), head=bear_head, torso=bear_torso, post=claws(3, RIME, 2.4), foot_r=2.6, hip_w=2.6, stance=3.6)


def hug_poses(facing):
    if facing == "side":
        return [dict(bx=-1.2, by=0.4, hx=-0.8, wh=(8.0, -3.0), oh=(7.0, -4.0), lf=(1.4, 0), rf=(-1.2, 0)),
                dict(bx=-0.4, wh=(9.0, 0.0), oh=(8.0, -1.0)),
                dict(bx=1.4, by=1.0, hx=1.0, wh=(5.0, 3.0), oh=(4.0, 2.0), lf=(2.0, 0), rf=(-1.6, 0)),
                dict(bx=1.0, by=0.8, wh=(4.0, 3.6), oh=(3.4, 3.0), lf=(1.6, 0), rf=(-1.2, 0))]
    if facing == "down":
        return [dict(by=-0.6, hy=-0.6, wh=(-10.5, -1.0), oh=(10.5, -1.0), lf=(-0.8, 0), rf=(0.8, 0)),
                dict(by=0.0, wh=(-11.0, 2.0), oh=(11.0, 2.0)),
                dict(by=1.4, hy=1.2, wh=(-2.5, 3.0), oh=(2.5, 3.0), lf=(-1.0, 0), rf=(1.0, 0)),
                dict(by=1.0, hy=1.0, wh=(-3.5, 4.0), oh=(3.5, 4.0))]
    return [dict(by=-0.6, wh=(10.5, -1.0), oh=(-10.5, -1.0), lf=(-0.8, 0), rf=(0.8, 0)),
            dict(by=0.0, wh=(11.0, 2.0), oh=(-11.0, 2.0)),
            dict(by=1.0, wh=(2.5, 3.0), oh=(-2.5, 3.0)),
            dict(by=0.8, wh=(3.5, 4.0), oh=(-3.5, 4.0))]


from monkit import BIPED, biped_idle, biped_walk, biped_death, biped_attack, flier_frame, FLIER  # noqa: E402


def biped_creature(cid, S, attack):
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


def wolf_attack(facing):
    out = biped_attack("overhead", facing, 9.0)
    for P in out[:2]:
        P["jaw"] = 0.8
    out[2]["jaw"] = 0.5
    return out


# ------------------------------------------------------------------ the Omen Crow (flier)
mat("f_crow", [DEEP, SLATE, STEEL, ICE], 1, lit=0.62, mid=0.05)
mat("f_crow_d", [DEEP, SLATE, STEEL, ICE], 0, lit=0.75, mid=-0.2)
mat("f_crow_w", [DEEP, SLATE, STEEL, ICE], 1, lit=0.5, mid=0.0, hi=0.85)
mat("f_beakb", [SLATE, IRON, RIME, WHITE], 1, lit=0.5, mid=0.0)


def crow_head(r, c):
    s, H, P = c.s, c.H, c.P
    jaw = P.get("jaw", 0.0)
    if c.side:
        r.ellipse("f_crow", *H, 2.9 * s, 2.6 * s, 4.0)
        r.poly("f_beakb", [(H[0] + 2.0 * s, H[1] - 1.0 * s), (H[0] + 5.8 * s, H[1] + 0.8 * s), (H[0] + 2.2 * s, H[1] + 1.6 * s)], 4.2, mode="edge")
        if jaw > 0:
            r.poly("f_beakb", [(H[0] + 2.0 * s, H[1] + 1.4 * s), (H[0] + 5.0 * s, H[1] + (1.8 + jaw * 1.6) * s), (H[0] + 2.2 * s, H[1] + 2.2 * s)], 4.1, mode="edge")
        r.dot(SOUL_LIGHT, H[0] + 1.0 * s, H[1] - 0.6 * s, 4.6)
        r.dot(INK, H[0] + 1.4 * s, H[1] - 0.6 * s, 4.7)
    elif c.front:
        r.ellipse("f_crow", *H, 3.0 * s, 2.8 * s, 5.0)
        r.poly("f_beakb", [(H[0] - 1.8 * s, H[1] + 0.0 * s), (H[0] + 1.8 * s, H[1] + 0.0 * s), (H[0], H[1] + 5.0 * s)], 5.2, mode="edge")
        r.dot(SOUL_LIGHT, H[0] - 2.0 * s, H[1] - 0.6 * s, 5.5)
        r.dot(SOUL_LIGHT, H[0] + 1.6 * s, H[1] - 0.6 * s, 5.5)
    else:
        r.ellipse("f_crow", *H, 3.0 * s, 2.8 * s, 5.0)
        r.poly("f_beakb", [(H[0] - 1.2 * s, H[1] - 2.2 * s), (H[0] + 1.2 * s, H[1] - 2.2 * s), (H[0], H[1] - 4.6 * s)], 4.9, mode="edge")


CROW = dict(w=32, h=32, s=1.0, hover=4.0, body=(4.6, 3.8), body_y=11.0, neck=(4.0, 2.4), head_r=(3.2, 2.9), wing_len=11.0, wing_chord=5.6, wing_n=5,
            mat="f_crow", dark="f_crow_d", wmat="f_crow_w", wdark="f_crow_d", tail_len=6.5, head=crow_head, legs=True)


def flier_poses(anim, facing, dive=None):
    if anim == "idle":
        return [dict(wing=0.15), dict(wing=0.7, by=0.6)]
    if anim == "move":
        return [dict(wing=0.0, by=-0.4), dict(wing=0.45, by=0.4), dict(wing=1.0, by=0.8), dict(wing=0.45, by=0.0)]
    if anim == "death":
        return [dict(wing=0.2, hy=-1.0, hx=-0.6, jaw=1.0), dict(wing=0.9, by=3.0, hy=1.0), dict(wing=0.6, by=6.0, rot=-0.6, off=(1.0, -1.0)), dict(dead=True)]
    raise KeyError(anim)


def crow_attack(facing):
    if facing == "side":
        return [dict(wing=0.0, by=-2.0, hx=-1.0, hy=-1.0, jaw=0.6), dict(wing=0.1, by=-3.0, hx=-0.6, jaw=1.0),
                dict(wing=0.7, by=3.0, hx=2.4, hy=1.4, jaw=0.7, bx=1.5), dict(wing=0.4, by=1.0, hx=0.6)]
    return [dict(wing=0.0, by=-2.0, jaw=0.6), dict(wing=0.0, by=-3.0, jaw=1.0),
            dict(wing=0.7, by=3.4, jaw=0.7), dict(wing=0.4, by=1.0)]


def flier_creature(cid, S, attack, extra=None):
    S2 = {**FLIER, **S}

    def poses(anim, facing):
        if anim == "attack":
            return attack(facing)
        return flier_poses(anim, facing)
    return dict(id=cid, w=S2["w"], h=S2["h"], frame=flier_frame(S2), poses=poses, anims=("idle", "move", "attack", "death"), S=S2)


# ------------------------------------------------------------------ the Manticore: a winged lion (a quad with wings and a stinger)
mat("f_lion", [BARK, LEATHER, TAN, FAIR], 2, lit=0.66, mid=0.10)
mat("f_lion_d", [BARK, LEATHER, TAN, FAIR], 1, lit=0.8, mid=0.0)
mat("f_lion_b", [LEATHER, TAN, FAIR, RIME], 2, lit=0.66, mid=0.10)
mat("f_mane", [MAROON, BRICK, EMBER, FLAME], 1, lit=0.62, mid=0.05)
mat("f_bat", [MAROON, BARK, LEATHER, TAN], 1, lit=0.55, mid=0.05)
mat("f_bat_d", [MAROON, BARK, LEATHER, TAN], 0, lit=0.8, mid=-0.2)


def lion_head_side(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    jaw = P.get("jaw", 0.0)
    r.shaggy("f_mane", H[0] - 1.0 * s, H[1] + 0.2 * s, 4.6 * s, 4.4 * s, 3.5, tufts=8, depth=0.22, a0=0.5, a1=5.6)
    r.ellipse("f_lion", H[0] + 0.6 * s, H[1], 3.0 * s, 2.8 * s, 3.7)
    r.capsule("f_lion", H[0] + 1.6 * s, H[1] + 0.6 * s, H[0] + 4.4 * s, H[1] + 1.2 * s, 1.7 * s, 1.3 * s, 3.8)
    if jaw > 0:
        r.capsule("mouth", H[0] + 1.8 * s, H[1] + 2.0 * s, H[0] + 4.2 * s, H[1] + (2.0 + 1.8 * jaw) * s, 1.0 * s, 0.7 * s, 3.75)
        r.dot(WHITE, H[0] + 3.0 * s, H[1] + 2.0 * s, 4.6)
    r.dot(INK, H[0] + 5.2 * s, H[1] + 0.4 * s, 4.5)
    r.dot(FLAME, H[0] + 1.6 * s, H[1] - 0.8 * s, 4.5)
    r.dot(MAROON, H[0] + 2.0 * s, H[1] - 1.6 * s, 4.5)


def lion_head_front(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    jaw = P.get("jaw", 0.0)
    r.shaggy("f_mane", *H, 5.8 * s, 5.2 * s, 4.4, tufts=10, depth=0.18, a0=0.0, a1=6.28)
    r.ellipse("f_lion", H[0], H[1] + 0.6 * s, 3.4 * s, 3.2 * s, 4.6)
    r.ellipse("f_lion_b", H[0], H[1] + 2.2 * s, 2.0 * s, 1.6 * s, 4.7)
    if jaw > 0:
        r.ellipse("mouth", H[0], H[1] + 3.6 * s, 1.4 * s, 0.6 + jaw * 0.8, 4.8)
    r.line(INK, H[0] - 0.7 * s, H[1] + 1.4 * s, H[0] + 0.5 * s, H[1] + 1.4 * s, 5.0)
    r.dot(FLAME, H[0] - 2.0 * s, H[1] - 0.4 * s, 5.0)
    r.dot(FLAME, H[0] + 1.6 * s, H[1] - 0.4 * s, 5.0)


def man_wings(r, c):
    s, P = c.s, c.P
    t = min(1.0, max(0.0, P.get("wing", 0.5)))
    if c.side:
        sh = (lerp(c.C[0], c.Hh[0], 0.35), c.C[1] - 3.2 * s)
        ang = -2.0 - 1.6 * t
        wing(r, (sh[0] + 0.6 * s, sh[1]), ang + 0.3, 11.0 * s, 6.5 * s, "f_bat_d", 0.45, n=4)
        wing(r, sh, ang, 11.5 * s, 7.0 * s, "f_bat", 3.3, n=4, sep=True)
    else:
        e = lerp(1.0, -0.5, t)
        front = c.front
        for sx in (-1, 1):
            root = (c.C[0] + sx * 3.4 * s, (c.Bd[1] + c.C[1]) / 2 - 1.0 * s)
            ang = (math.pi + e) if sx < 0 else -e
            fl = (1 if front else -1) * (1 if sx > 0 else -1) * -1
            wing(r, root, ang, 11.5 * s, 6.5 * s, "f_bat", 0.8 if front else 6.0, n=4, flip=fl, sep=True)


def scorpion_tail(r, c):
    s, P = c.s, c.P
    arc = P.get("arc", 0.0)  # 0 raised over the back, 1 aimed forward
    if c.side:
        t0 = (c.Hh[0] - 3.0 * s, c.Hh[1] - 1.0 * s)
        pts = [t0]
        ang = -2.5 + arc * 1.7
        p = t0
        for i, (ln, da) in enumerate(((4.4, 0.0), (4.2, 0.55), (4.0, 0.55), (3.6, 0.5), (3.0, 0.4))):
            ang += da * (1.0 - 0.4 * arc)
            p = polar(p, ang, ln * s)
            pts.append(p)
        r.limb("f_lion_d", pts, [1.4 * s, 1.3 * s, 1.2 * s, 1.1 * s, 1.0 * s, 0.9 * s], 1.0)
        for q in pts[1:-1]:
            r.dot(BARK, q[0], q[1], 1.5)
        tip = pts[-1]
        r.ellipse("iron", *tip, 1.5 * s, 1.5 * s, 1.2)
        a2 = ang + 0.6
        spine_blade(r, tip, a2, 3.6 * s, 1.3, width=1.1 * s)
        if P.get("venom", True):
            r.dot(VENOM, *polar(tip, a2, 3.4 * s), 1.4)
    elif not c.front:
        t0 = (c.Hq[0], c.Hq[1] - 0.6 * s)
        r.limb("f_lion_d", [t0, (t0[0] + 1.0 * s, t0[1] - 4.0 * s), (t0[0] - 0.6 * s, t0[1] - 8.0 * s)], [1.4 * s, 1.2 * s, 0.9 * s], 4.6)
        r.ellipse("iron", t0[0] - 0.6 * s, t0[1] - 8.6 * s, 1.4 * s, 1.4 * s, 4.7)
        r.dot(VENOM, t0[0] - 0.6 * s, t0[1] - 10.4 * s, 4.8)
    else:
        t0 = (c.Hq[0] + 3.0 * s, c.Hq[1] - 1.6 * s)
        r.limb("f_lion_d", [t0, (t0[0] + 2.0 * s, t0[1] - 3.0 * s), (t0[0] + 0.6 * s, t0[1] - 6.0 * s)], [1.2 * s, 1.0 * s, 0.8 * s], 0.9)
        r.ellipse("iron", t0[0] + 0.6 * s, t0[1] - 6.4 * s, 1.3 * s, 1.3 * s, 1.0)


MANTI = dict(s=1.5, fur="f_lion", dark="f_lion_d", belly="f_lion_b", chest=(4.2, 3.7), haunch=(4.0, 3.4), lr=1.7, bh=9.5, hover=3.0,
             l1=4.0, l2=4.4, neck=(5.0, 2.8), head_side=lion_head_side, head_front=lion_head_front, back=man_wings,
             tail=scorpion_tail, x0=-3.0, tail_front=True)


def manti_poses(anim, facing):
    if anim == "idle":
        return [dict(wing=0.1, tail_arc=0.0), dict(wing=0.8, by=0.6, hy=0.4)]
    if anim == "move":
        return [dict(wing=0.0, by=-0.6), dict(wing=0.5, by=0.4), dict(wing=1.0, by=0.8), dict(wing=0.5, by=0.0)]
    if anim == "attack":
        if facing == "side":
            return [dict(wing=0.1, by=-1.0, arc=0.0, hy=-0.6, jaw=0.4), dict(wing=0.2, by=-1.4, arc=0.5, hy=-0.6, jaw=0.6),
                    dict(wing=0.7, by=0.4, arc=1.0, x=0.6, hy=0.4, jaw=0.8), dict(wing=0.5, by=0.0, arc=0.6)]
        return [dict(wing=0.1, by=-1.0, jaw=0.4), dict(wing=0.2, by=-1.4, jaw=0.6), dict(wing=0.7, by=0.6, jaw=0.8), dict(wing=0.5)]
    if anim == "death":
        return [dict(wing=0.2, hy=-1.0, hx=-0.6, jaw=1.0), dict(wing=0.9, by=3.0, hy=1.0, jaw=0.6),
                dict(wing=0.6, by=6.0, rot=0.5, off=(1.0, -1.0), fl=(2, 0), fr=(1, 0)), dict(dead=True)]
    raise KeyError(anim)


def manti_creature():
    S = dict(MANTI, w=48, h=48)
    frame = quad_frame(S)

    def fr(facing, P):
        if P.get("dead"):
            return manti_dead(S)
        P = dict(P)
        return frame(facing, P)
    return dict(id="manticore", w=48, h=48, frame=fr, poses=manti_poses, anims=("idle", "move", "attack", "death"), S=S)


def manti_dead(S):
    S2 = {**QUAD, **S}
    r = Rig(48, 48, pivot=(24, 46.0))
    s = S2["s"]
    r.rot = 3.1416 - 0.12
    r.off = (-0.5 * s, -(S2["bh"] + 3.4) * s)
    P = dict(fl=(2.0, -1.0), fr=(3.0, -0.4), bl=(-1.5, -1.0), br=(-3.0, -0.4), jaw=0.5, hy=0.5, lying=True, wing=0.9, venom=False)
    quad(r, {**S2, "hover": 0.0}, P, "side")
    return r.render()


# ------------------------------------------------------------------ the Shale Wyrm (48 x 48): a plated worm out of the ground
mat("f_shale", [DEEP, SLATE, STEEL, IRON, ICE], 2, lit=0.6, mid=0.1)
mat("f_shale_d", [DEEP, SLATE, STEEL, IRON], 1, lit=0.7, mid=0.0)
mat("f_wbelly", [SLATE, STEEL, ICE, RIME], 1, lit=0.6, mid=0.05)
mat("f_rubble", [DEEP, SLATE, STEEL, IRON], 2, lit=0.55, mid=0.0)

WY_W, WY_H = 48, 48


def wyrm_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: rise (0 buried .. 1.2 reared), sway, hx, hy (head), jaw, mound (rubble height), lie (dead)."""
    r = Rig(WY_W, WY_H, pivot=(24.0, 46.0))
    r.rot = P.get("rot", 0.0)
    cx, base = 24.0, 43.5
    rise = P.get("rise", 1.0)
    sway = P.get("sway", 0.0)
    jaw = P.get("jaw", 0.0)
    hx, hy = P.get("hx", 0.0), P.get("hy", 0.0)
    lie = P.get("lie", False)
    segs = []
    if lie:
        n = 8
        for i in range(n):
            u = i / (n - 1)
            segs.append((cx - 17 + u * 27, base - 4.5 + math.sin(u * 5) * 0.8, 5.6 - 1.0 * u, u))
        H = (cx + 13.0, base - 4.6)
    elif facing == "side":
        n = 8
        h_top = 6.0 + 22.0 * rise
        P0 = (cx - 15.0, base - 1.0)
        P2 = (cx + 8.0 + hx + sway, base - h_top + hy)
        P1 = (cx - 14.0 - sway * 0.5, base - h_top * 0.9)
        for i in range(n):
            u = i / (n - 1) * 0.92
            x = (1 - u) ** 2 * P0[0] + 2 * (1 - u) * u * P1[0] + u * u * P2[0]
            y = (1 - u) ** 2 * P0[1] + 2 * (1 - u) * u * P1[1] + u * u * P2[1]
            segs.append((x, y, 6.2 - 1.4 * (i / (n - 1)), i / (n - 1)))
        H = P2
    elif facing == "down":
        n = 8
        for i in range(n):
            u = i / (n - 1)  # 0 at the ground in front, 1 far behind
            segs.append((cx + math.sin(u * 4 + sway) * 2.6 * u, base - 5.0 - u * (6.0 + 18.0 * rise), 6.4 - 2.0 * u, 1 - u))
        H = (cx + hx, base - 8.0 - 6.0 * rise + hy)
        segs = segs[::-1]
    else:
        n = 8
        for i in range(n):
            u = i / (n - 1)  # 0 near the camera
            segs.append((cx + math.sin(u * 4 + sway) * 2.4 * u, base - 3.0 - u * (8.0 + 18.0 * rise), 6.6 - 2.4 * u, u))
        H = (cx + hx, base - 11.0 - 18.0 * rise + hy)
    # body, far end first so the head end sits on top
    order = sorted(range(len(segs)), key=lambda i: segs[i][3])
    for k, i in enumerate(order):
        x, y, rad, u = segs[i]
        g = r.group()
        r.ellipse("f_shale_d" if u < 0.3 else "f_shale", x, y, rad * 1.05, rad * 0.9, 1.0 + k * 0.1, grp=g, sep=True)
        if facing != "up" or lie:
            r.ellipse("f_wbelly", x + 0.6, y + rad * 0.5, rad * 0.62, rad * 0.4, 1.05 + k * 0.1, grp=g)
        r.line(IRON, x - rad * 0.4, y - rad * 0.7, x + rad * 0.6, y - rad * 0.7, 1.08 + k * 0.1)
    # head
    zh = 4.0
    if lie:
        r.ellipse("f_shale", *H, 5.6, 4.0, zh)
        r.line(INK, H[0] + 1.5, H[1] - 0.6, H[0] + 3.4, H[1] - 0.6, zh + 1)
        r.limb("horn", [(H[0] + 3.0, H[1] + 1.8), (H[0] + 5.6, H[1] + 3.0)], [1.1, 0.6], zh + 0.2)
    elif facing == "side":
        r.ellipse("f_shale", *H, 5.6, 4.4, zh, a=0.2)
        r.limb("horn", [(H[0] + 2.0, H[1] - 2.4), (H[0] + 6.4, H[1] - 1.0), (H[0] + 9.0, H[1] + 2.0 + jaw * 1.0)], [1.4, 1.1, 0.5], zh + 0.2, sep=True)
        r.limb("horn", [(H[0] + 2.0, H[1] + 2.6), (H[0] + 6.0, H[1] + 4.0 + jaw * 2.4), (H[0] + 8.4, H[1] + 3.4 + jaw * 4.4)], [1.4, 1.1, 0.5], zh + 0.15, sep=True)
        if jaw > 0.2:
            r.ellipse("mouth", H[0] + 4.4, H[1] + 2.4 + jaw * 0.6, 2.6, 0.8 + jaw * 1.8, zh + 0.1)
        r.dot(FLAME, H[0] + 1.2, H[1] - 1.4, zh + 1)
        r.dot(FLAME, H[0] - 0.4, H[1] - 2.2, zh + 1)
        for k in range(3):
            r.line(IRON, H[0] - 4.0 + k * 1.6, H[1] - 3.4, H[0] - 3.4 + k * 1.6, H[1] - 1.6, zh + 0.3)
    elif facing == "down":
        r.ellipse("f_shale", *H, 6.6, 5.4, zh)
        r.ellipse("mouth", H[0], H[1] + 1.4, 3.6 + jaw * 1.2, 2.2 + jaw * 2.0, zh + 0.2)
        for k in range(-2, 3):
            r.dot(WHITE, H[0] + k * 1.4, H[1] - 0.6 + abs(k) * 0.3, zh + 0.4)
            r.dot(WHITE, H[0] + k * 1.4, H[1] + 3.0 + jaw * 1.8 - abs(k) * 0.3, zh + 0.4)
        for sx in (-1, 1):
            r.limb("horn", [(H[0] + sx * 5.0, H[1] - 2.6), (H[0] + sx * 7.4, H[1] + 0.6), (H[0] + sx * 5.4, H[1] + 4.6 + jaw)], [1.5, 1.2, 0.5], zh + 0.3, sep=True)
            r.dot(FLAME, H[0] + sx * 3.4, H[1] - 3.0, zh + 1)
    else:
        r.ellipse("f_shale", *H, 6.2, 4.6, zh)
        for k in range(4):
            r.line(IRON, H[0] - 4.0 + k * 2.6, H[1] - 3.4, H[0] - 4.0 + k * 2.6, H[1] + 1.4, zh + 0.3)
    # rubble where it enters the ground
    mh = P.get("mound", 1.0)
    pts = ([(cx - 16, base), (cx - 10, base + 0.5), (cx - 4, base - 0.5), (cx + 1, base + 0.5)] if facing == "side" else
           [(cx - 9, base + 0.5), (cx - 4, base - 0.5), (cx + 2, base + 0.5), (cx + 8, base - 0.5)])
    if not lie:
        for i, (x, y) in enumerate(pts):
            r.ellipse("f_rubble", x, y - 0.5, (3.4 - 0.3 * i) * mh + 0.6, (2.6 - 0.2 * i) * mh + 0.4, 6.0 + i * 0.1, a=0.2 * (i - 1))
    else:
        for i, (x, y) in enumerate(((cx - 22, base), (cx + 2, base + 0.2))):
            r.ellipse("f_rubble", x, y - 0.4, 3.0, 1.8, 6.0 + i * 0.1)
    return r.render()


def wyrm_poses(anim, facing):
    if anim == "idle":
        return [dict(rise=1.0, sway=0.0), dict(rise=1.0, sway=1.2, hy=0.8)]
    if anim == "move":
        return [dict(rise=0.55, sway=0.0, hx=0.0, mound=1.2), dict(rise=0.45, sway=1.6, hx=0.6, mound=1.2),
                dict(rise=0.55, sway=0.0, hx=1.0, mound=1.2), dict(rise=0.45, sway=-1.6, hx=0.4, mound=1.2)]
    if anim == "attack":
        if facing == "side":
            return [dict(rise=1.1, sway=-2.0, hx=-3.0, hy=-1.0, jaw=1.0), dict(rise=1.1, sway=1.0, hx=1.0, jaw=1.0),
                    dict(rise=0.6, sway=2.0, hx=3.0, hy=6.0, jaw=0.2), dict(rise=0.9, sway=2.0, hx=3.0, hy=2.0, jaw=1.0),
                    dict(rise=0.5, sway=2.0, hx=3.0, hy=7.0, jaw=0.2)]
        return [dict(rise=1.1, sway=-2.0, hy=-2.0, jaw=1.0), dict(rise=1.1, hy=-1.0, jaw=1.0), dict(rise=0.6, hy=5.0, jaw=0.2),
                dict(rise=0.9, hy=1.0, jaw=1.0), dict(rise=0.5, hy=6.0, jaw=0.2)]
    if anim == "burrow":
        return [dict(rise=1.0, mound=1.0, sway=0.0), dict(rise=0.7, mound=1.3, hy=2.0), dict(rise=0.3, mound=1.6, hy=3.0), dict(rise=0.0, mound=1.8, hy=3.0)]
    if anim == "death":
        return [dict(rise=1.0, hx=-2.0, hy=-1.0, jaw=1.0), dict(rise=0.8, hx=-1.0, hy=2.0, jaw=0.6, sway=2.0),
                dict(rise=0.4, hx=2.0, hy=4.0, jaw=0.3, sway=3.0, rot=-0.15), dict(lie=True)]
    raise KeyError(anim)


def wyrm_creature():
    return dict(id="shale_wyrm", w=WY_W, h=WY_H, frame=wyrm_frame, poses=wyrm_poses,
                anims=("idle", "move", "attack", "burrow", "death"), S={})


# ------------------------------------------------------------------ the Stormcoil (32 x 32): a coiled thunder serpent
mat("f_coil", [DEEP, SLATE, STEEL, ICE], 2, lit=0.6, mid=0.08)
mat("f_coil_d", [DEEP, SLATE, STEEL, ICE], 1, lit=0.75, mid=0.0)
mat("f_coil_b", [SLATE, STEEL, ICE, RIME], 2, lit=0.6, mid=0.05)

SC_W, SC_H = 32, 32


def coil_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: neck (0 low .. 1.4 reared), hx, hy, jaw, spark (0..1), squash, lie."""
    r = Rig(SC_W, SC_H, pivot=(16.0, 30.0))
    cx, base = 16.0, 29.0
    neck = P.get("neck", 1.0)
    jaw = P.get("jaw", 0.0)
    hx, hy = P.get("hx", 0.0), P.get("hy", 0.0)
    sq = P.get("squash", 0.0)
    spark = P.get("spark", 0.0)
    rings = [(base - 3.0, 10.0 - sq * 1.5, 4.0 - sq), (base - 7.0, 8.4 - sq, 3.5 - sq * 0.8), (base - 10.6, 6.6, 3.0 - sq * 0.6)]
    if P.get("lie"):
        rings = [(base - 2.0, 11.5, 2.6), (base - 3.6, 8.6, 2.2)]
    side = facing == "side"
    ox = -1.5 if side else 0.0
    for i, (y, rx, ry) in enumerate(rings):
        g = r.group()
        r.ellipse("f_coil" if i % 2 == 0 else "f_coil_d", cx + ox, y, rx, ry, 1.0 + i * 0.3, grp=g, sep=True)
        # scale bands and the lightning mark
        for k in range(-2, 3):
            r.dot(IRON if facing != "up" else STEEL, cx + ox + k * rx * 0.36, y + ry * 0.55, 1.1 + i * 0.3)
        r.line(RIME, cx + ox - rx * 0.5, y - ry * 0.3, cx + ox - rx * 0.3, y + ry * 0.2, 1.15 + i * 0.3)
        r.line(RIME, cx + ox - rx * 0.3, y + ry * 0.2, cx + ox - rx * 0.1, y - ry * 0.1, 1.15 + i * 0.3)
    if P.get("lie"):
        H = (cx + 8.0, base - 4.4)
        r.ellipse("f_coil", *H, 4.2, 2.8, 3.0)
        r.line(INK, H[0] + 1.0, H[1] - 0.6, H[0] + 2.6, H[1] - 0.6, 3.5)
        return r.render()
    top = rings[2][0]
    nk = 5.0 + 9.0 * neck
    if side:
        H = (cx + 4.0 + hx, top - nk + hy)
        pts = [(cx - 2.0, top - 1.0), (cx - 3.4, top - nk * 0.5), (cx + 0.6 + hx * 0.4, top - nk * 0.85), (H[0] - 1.0, H[1] + 1.0)]
        r.limb("f_coil", pts, [3.0, 2.6, 2.4, 2.2], 2.5, sep=True)
        r.ellipse("f_coil", *H, 3.4, 2.6, 4.0, a=0.2)
        r.capsule("f_coil", H[0] + 1.6, H[1] + 0.4, H[0] + 5.2, H[1] + 0.8, 1.5, 1.0, 4.1)
        if jaw > 0.2:
            r.capsule("mouth", H[0] + 1.6, H[1] + 1.4, H[0] + 5.0, H[1] + 1.4 + jaw * 2.0, 1.0, 0.7, 4.05)
            r.dot(WHITE, H[0] + 3.4, H[1] + 1.4, 4.5)
        r.dot(WHITE, H[0] + 1.0, H[1] - 0.8, 4.6)
        for k in range(3):
            spine_blade(r, (H[0] - 1.8 - k * 1.4, H[1] - 2.0 + k * 0.6), -2.5 - k * 0.2, 4.0 - k * 0.6, 4.2, width=1.0, mat="blade")
    elif facing == "down":
        H = (cx + hx, top - nk * 0.55 + hy)
        r.limb("f_coil", [(cx, top - 1.0), (cx, H[1] + 1.0)], [3.4, 3.0], 2.5, sep=True)
        r.ellipse("f_coil", *H, 4.0, 3.2, 4.0)
        r.ellipse("f_coil_b", H[0], H[1] + 1.4, 2.4, 1.6, 4.1)
        if jaw > 0.2:
            r.ellipse("mouth", H[0], H[1] + 2.6, 1.8, 0.6 + jaw * 1.2, 4.2)
        r.dot(WHITE, H[0] - 2.0, H[1] - 0.6, 4.6)
        r.dot(WHITE, H[0] + 1.6, H[1] - 0.6, 4.6)
        for sx in (-1, 1):
            spine_blade(r, (H[0] + sx * 2.6, H[1] - 2.2), -math.pi / 2 + sx * 0.7, 4.4, 4.2, width=1.0, mat="blade")
        spine_blade(r, (H[0], H[1] - 2.6), -math.pi / 2, 4.6, 4.3, width=1.0, mat="blade")
    else:
        H = (cx + hx, top - nk * 0.6 + hy)
        r.limb("f_coil", [(cx, top - 1.0), (cx, H[1] + 1.0)], [3.4, 3.0], 2.5, sep=True)
        r.ellipse("f_coil", *H, 4.0, 3.2, 4.0)
        for sx in (-1, 0, 1):
            spine_blade(r, (H[0] + sx * 2.0, H[1] - 1.6), -math.pi / 2 + sx * 0.5, 5.0 - abs(sx), 4.2, width=1.0, mat="blade")
    if spark > 0:
        pts = [(-5, -5), (6, -4), (-7, 0), (7, 1), (-3, -8), (4, -8), (0, -6)]
        for k, (dx, dy) in enumerate(pts[: 3 + int(4 * spark)]):
            sx_, sy_ = H[0] + dx, H[1] + dy
            r.dot(WHITE if k % 2 == 0 else RIME, sx_, sy_, 8.0, force=True)
            r.dot(RIME, sx_ + (1 if dx > 0 else -1), sy_ + 1, 8.0, force=True)
    return r.render()


def coil_poses(anim, facing):
    if anim == "idle":
        return [dict(neck=1.0, spark=0.2), dict(neck=1.1, hy=-0.6, hx=0.6, spark=0.0)]
    if anim == "move":
        return [dict(neck=0.8, squash=0.0, hx=0.0), dict(neck=0.7, squash=0.8, hx=1.0), dict(neck=0.8, squash=0.0, hx=2.0), dict(neck=0.7, squash=0.8, hx=1.0)]
    if anim == "attack":
        return [dict(neck=1.5, hy=-1.0, hx=-1.0, jaw=0.6, spark=0.6), dict(neck=1.5, hy=-1.0, jaw=1.0, spark=1.0),
                dict(neck=0.7, hx=3.0, hy=3.0, jaw=1.0, spark=1.0), dict(neck=0.9, hx=1.0, jaw=0.3, spark=0.3)]
    if anim == "death":
        return [dict(neck=1.3, hy=-1.0, jaw=1.0, spark=0.8), dict(neck=0.6, hy=2.0, squash=1.0, spark=0.4),
                dict(neck=0.2, hy=3.0, squash=1.2), dict(lie=True)]
    raise KeyError(anim)


def coil_creature():
    return dict(id="stormcoil", w=SC_W, h=SC_H, frame=coil_frame, poses=coil_poses, anims=("idle", "move", "attack", "death"), S={})


def build_quads():
    out = []
    out.append(quad_creature("sabre_cat", 32, 24, SABRE, pounce))
    out.append(biped_creature("werewolf", WEREWOLF, wolf_attack))
    out.append(biped_creature("strigbear", STRIGBEAR, hug_poses))
    out.append(quad_creature("ridge_stalker", 32, 24, STALKER, slam))
    out.append(wyrm_creature())
    out.append(quad_creature("rimefox", 32, 24, RIMEFOX, pounce))
    out.append(quad_creature("ramhorn", 48, 48, RAM, charge))
    out.append(flier_creature("omen_crow", CROW, crow_attack))
    out.append(coil_creature())
    out.append(manti_creature())
    out.append(quad_creature("redbellow", 48, 48, BULL, slam))
    return out


CREATURES = []


def fx_spike(length, body, tip, tail, outline=INK):
    img = fxc(length, 7)
    y = 3
    for x in range(2, length - 4):
        img[y, x] = body
        img[y - 1, x] = tail if x < 8 else body
        if x < 8:
            img[y + 1, x] = tail
    for k in range(4):
        for dy in range(-(3 - k) // 1 if False else -(3 - k) + 1, (3 - k)):
            img[y + dy, length - 5 + k] = tip
    img[y, length - 2] = tip
    img[y - 1, 3:length - 5] = body
    img[y + 1, 9:length - 5] = SLATE
    return fx_outline(img)


def beast_fx(fam, sheet):
    from sheet import BG_SNOW
    sheet.title("beast effects: skewer, tail spike, snowveil, arc, ripple")
    items = []
    # Ridge Stalker's skewer: a bone-white spike, 20 x 7
    sk = fx_spike(22, RIME, WHITE, IRON)
    fam.single(sk, "fx", "ridge_stalker_skewer", pivot=(21, 3), extra={"note": "projectile, flies right"})
    items.append((sk, "ridge_stalker_skewer"))
    ts = fx_spike(20, IRON, VENOM, GOBLIN)
    fam.single(ts, "fx", "manticore_tail_spike", pivot=(19, 3), extra={"note": "projectile, flies right, light poison"})
    items.append((ts, "manticore_tail_spike"))
    sv = style.strip([fx_puff(24, 16, t, 11) for t in (0.2, 0.5, 0.8, 1.0)])
    fam.sheet(sv, "fx", "rimefox_snowveil", (24, 16), 4, fps=12, loop=False, pivot=(12, 12))
    items.append((sv, "rimefox_snowveil"))
    arc = style.strip([fx_bolt(48, 16, 100 + i) for i in range(4)])
    fam.sheet(arc, "fx", "stormcoil_arc", (48, 16), 4, fps=16, loop=False, pivot=(0, 8), extra={"note": "line 160 x 16 px, scale in x at run time"})
    items.append((arc, "stormcoil_arc"))
    rp = []
    for i in range(4):
        f = fxc(32, 14)
        t = (i + 1) / 4
        fx_ellipse_ring(f, 16, 8, 3 + 12 * t, 1.5 + 4.5 * t, STEEL, 1.4)
        fx_ellipse_ring(f, 16, 8, 1 + 8 * t, 1 + 3 * t, ICE, 1.0)
        for k in range(3):
            pixel.px(f, int(16 + (k - 1) * 9 * t), int(4 + 2 * t), SLATE)
        rp.append(fx_outline(f))
    rp = style.strip(rp)
    fam.sheet(rp, "fx", "shale_wyrm_ripple", (32, 14), 4, fps=8, loop=False, pivot=(16, 8))
    items.append((rp, "shale_wyrm_ripple"))
    for img, name in items:
        sheet.add(img, name, k=4)
        sheet.add(img, "snow", k=4, bg=BG_SNOW)
        sheet.add(img, name + " 1x", k=1)


def build(review_only=None) -> None:
    global CREATURES
    CREATURES = build_quads()
    run_family("beasts", CREATURES, review_only=review_only, extra=beast_fx)
