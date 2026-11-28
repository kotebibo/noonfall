"""Fey: Burrow Gnome, Sprite, Hag-lantern and Dryad.

    python tools/art/build_all.py fam_fey

Fey are the Hollow's small odd things, drawn in leaf and bark greens, earth browns and the Soul purples for their
glamour. The Gnome and the Dryad use monkit's biped, the Sprite its flier, the Hag-lantern is a lantern on a crook
whose false glow is Venom green (the true exit's light is Lantern yellow, which no monster may use). The Hag-lantern
never moves; its move strip is a sway so every type has the same strips. Also fx/hag_gaze_bolt,
fx/dryad_thornbind and fx/burrow_gnome_dust.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from monkit import *  # noqa: F401,F403
from monkit import (BIPED, FLIER, biped_attack, biped_death, biped_frame, biped_idle, biped_walk, flier_frame, fx_disc,
                    fx_ellipse_ring, fx_line, fx_outline, fx_puff, fxc, mat, run_family)
from fam_orcs import blade_poly, wa

mat("y_skin", [BARK, LEATHER, TAN, FAIR], 2, lit=0.62, mid=0.06)
mat("y_skin_d", [BARK, LEATHER, TAN, FAIR], 1, lit=0.8, mid=0.0)
mat("y_hat", [MAROON, BRICK, EMBER, FLAME], 1, lit=0.6, mid=0.05)
mat("y_beard", [STEEL, ICE, RIME, WHITE], 2, lit=0.6, mid=0.05)
mat("y_cloth", [DEEP, PINE, GOBLIN, VENOM], 1, lit=0.62, mid=0.05)
mat("y_bark", [DEEP, BARK, LEATHER, TAN], 1, lit=0.6, mid=0.05)
mat("y_bark_d", [DEEP, BARK, LEATHER, TAN], 0, lit=0.8, mid=-0.1)
mat("y_leaf", [PINE, GOBLIN, VENOM], 1, lit=0.6, mid=0.05)
mat("y_leaf_d", [DEEP, PINE, GOBLIN], 1, lit=0.7, mid=0.05)
mat("y_wing", [SOUL_DARK, SOUL_LIGHT, RIME, WHITE], 1, lit=0.55, mid=0.0)
mat("y_wing_d", [DEEP, SOUL_DARK, SOUL_LIGHT, RIME], 1, lit=0.6, mid=0.0)
mat("y_pale", [STEEL, ICE, RIME, WHITE], 1, lit=0.6, mid=0.05)
mat("y_pale_d", [SLATE, STEEL, ICE, RIME], 1, lit=0.7, mid=0.0)
mat("y_cage", [DEEP, SLATE, STEEL, IRON], 1, lit=0.55, mid=0.0)


# ------------------------------------------------------------------ the Burrow Gnome (24 x 24)
def gnome_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    z = c.zh
    sk = S["skin"]
    if c.side:
        r.ellipse(sk, *H, 3.6 * s, 3.4 * s, z)
        r.ellipse(sk, H[0] + 3.2 * s, H[1] + 0.8 * s, 1.8 * s, 1.5 * s, z + 0.1)  # a round nose
        r.poly("y_beard", [(H[0] - 1.0 * s, H[1] + 1.0 * s), (H[0] + 3.0 * s, H[1] + 2.4 * s), (H[0] + 2.4 * s, H[1] + 6.2 * s), (H[0] - 0.4 * s, H[1] + 7.0 * s), (H[0] - 2.4 * s, H[1] + 3.0 * s)], z + 0.2, mode="dome")
        r.dot(INK, H[0] + 1.6 * s, H[1] - 0.6 * s, z + 1.0)
        r.line(STEEL, H[0] + 0.6 * s, H[1] - 1.6 * s, H[0] + 2.6 * s, H[1] - 1.2 * s, z + 1.0)
    else:
        r.ellipse(sk, *H, 3.9 * s, 3.5 * s, z)
        if c.front:
            r.ellipse(sk, H[0] + 0.2 * s, H[1] + 1.2 * s, 1.7 * s, 1.5 * s, z + 0.1)
            r.poly("y_beard", [(H[0] - 3.6 * s, H[1] + 0.6 * s), (H[0] + 3.6 * s, H[1] + 0.6 * s), (H[0] + 3.0 * s, H[1] + 4.0 * s), (H[0] + 0.2 * s, H[1] + 7.4 * s), (H[0] - 2.8 * s, H[1] + 4.0 * s)], z + 0.2, mode="dome")
            r.dot(INK, H[0] - 1.8 * s, H[1] - 0.6 * s, z + 1.0)
            r.dot(INK, H[0] + 1.8 * s, H[1] - 0.6 * s, z + 1.0)
            r.line(STEEL, H[0] - 2.8 * s, H[1] - 1.6 * s, H[0] - 0.8 * s, H[1] - 1.2 * s, z + 1.0)
            r.line(STEEL, H[0] + 2.8 * s, H[1] - 1.6 * s, H[0] + 0.8 * s, H[1] - 1.2 * s, z + 1.0)
    # the tall pointed hat, flopped over
    if c.side:
        r.poly("y_hat", [(H[0] - 3.6 * s, H[1] - 1.6 * s), (H[0] + 3.0 * s, H[1] - 1.8 * s), (H[0] - 0.6 * s, H[1] - 7.4 * s), (H[0] - 4.8 * s, H[1] - 6.8 * s)], z + 0.5, mode="dome")
    else:
        r.poly("y_hat", [(H[0] - 3.8 * s, H[1] - 1.4 * s), (H[0] + 3.8 * s, H[1] - 1.4 * s), (H[0] + 1.0 * s, H[1] - 7.6 * s), (H[0] + 3.0 * s, H[1] - 8.2 * s)], z + 0.5, mode="dome")
        r.line(BRICK, H[0] - 3.8 * s, H[1] - 1.4 * s, H[0] + 3.8 * s, H[1] - 1.4 * s, z + 0.6)


def gnome_torso(r, c):
    s, T, S = c.s, c.T, c.S
    a = -0.5 if c.side else 0.0
    r.ellipse("y_cloth", *T, S["trx"] * s * (0.92 if c.side else 1.0), S["try_"] * s, c.zt, a=a)
    if c.front:
        r.line(LEATHER, T[0] - 4.0 * s, T[1] + 1.2 * s, T[0] + 4.0 * s, T[1] + 1.2 * s, c.zt + 0.1)
        r.dot(TAN, T[0], T[1] + 1.2 * s, c.zt + 0.2)


def dagger(r, c):
    s, h = c.s, c.wh
    a = wa(c)
    z = 7.0 if not c.up else 1.4
    r.capsule("y_bark", *polar(h, a + math.pi, 1.6 * s), *polar(h, a, 1.0 * s), 0.7 * s, 0.7 * s, z - 0.1, cast=False)
    blade_poly(r, polar(h, a, 1.2 * s), a, 5.6 * s, 1.2 * s, "blade", z)


GNOME = {**BIPED, "w": 24, "h": 24, "s": 1.0, "skin": "y_skin", "dark": "y_skin_d", "hip": 4.6, "tor": 7.6, "trx": 4.6, "try_": 3.8, "head_h": 12.6, "hfwd": 2.2,
         "lr": 1.4, "arm": (3.4, 3.6), "head": gnome_head, "torso": gnome_torso, "weapon": dagger, "foot_r": 2.0, "hip_w": 1.8, "stance": 2.6}


def gnome_attack(facing):
    out = biped_attack("thrust", facing, 6.0)
    return out


# ------------------------------------------------------------------ the Sprite (24 x 24): a pale flier on dragonfly wings
def sprite_head(r, c):
    s, H, P = c.s, c.H, c.P
    z = 5.0
    if c.side:
        r.ellipse("y_pale", *H, 2.6 * s, 2.4 * s, z)
        r.shaggy("y_leaf", H[0] - 0.8 * s, H[1] - 1.2 * s, 2.8 * s, 1.8 * s, z + 0.2, tufts=3, depth=0.4, a0=3.2, a1=6.2)
        r.dot(SOUL_LIGHT, H[0] + 1.0 * s, H[1] - 0.2 * s, z + 1)
    else:
        r.ellipse("y_pale", *H, 2.8 * s, 2.5 * s, z)
        r.shaggy("y_leaf", H[0], H[1] - 1.4 * s, 3.2 * s, 1.8 * s, z + 0.2, tufts=4, depth=0.4, a0=3.2, a1=6.2)
        if c.front:
            r.dot(SOUL_LIGHT, H[0] - 1.2 * s, H[1] + 0.2 * s, z + 1)
            r.dot(SOUL_LIGHT, H[0] + 0.8 * s, H[1] + 0.2 * s, z + 1)


def sprite_needle(r, c):
    s, P = c.s, c.P
    if P.get("lying"):
        return
    ln = P.get("needle", 0.0)
    if c.side:
        a = lerp(0.9, -0.1, ln)
        base = (c.B[0] + 1.2 * s, c.B[1] + 2.2 * s)
    elif c.front:
        a = 1.57
        base = (c.B[0] + 1.6 * s, c.B[1] + 2.4 * s)
    else:
        a = -1.57
        base = (c.B[0] + 1.6 * s, c.B[1] - 1.0 * s)
    tip = polar(base, a, (3.6 + 4.0 * ln) * s)
    r.line(RIME, *base, *tip, 6.5, force=True)
    r.dot(WHITE, *tip, 6.6, force=True)


SPRITE = dict(w=24, h=24, s=1.0, hover=4.0, body=(2.4, 3.0), body_y=11.0, neck=(2.6, 2.6), head_r=(2.6, 2.4), wing_len=9.0, wing_chord=4.4, wing_n=4,
              mat="y_pale", dark="y_pale_d", wmat="y_wing", wdark="y_wing_d", tail_len=3.0, head=sprite_head, post=sprite_needle, legs=False)


def sprite_poses(anim, facing):
    if anim == "idle":
        return [dict(wing=0.2), dict(wing=0.8, by=0.6)]
    if anim == "move":
        return [dict(wing=0.0, by=-0.4), dict(wing=0.5, by=0.4), dict(wing=1.0, by=0.8), dict(wing=0.5)]
    if anim == "attack":  # Needle Dive: rear up, needle out, plunge
        return [dict(wing=0.0, by=-1.4, needle=0.0), dict(wing=0.1, by=-2.2, needle=0.4), dict(wing=0.8, by=2.2, hy=1.0, needle=1.0), dict(wing=0.5, by=0.6, needle=0.3)]
    if anim == "death":
        return [dict(wing=0.2, hy=-0.8, by=-0.6), dict(wing=0.9, by=2.0, hy=1.0), dict(wing=0.6, by=5.0, rot=-0.6, off=(1.0, -1.0)), dict(dead=True)]
    raise KeyError(anim)


def sprite_creature():
    S2 = {**FLIER, **SPRITE}
    return dict(id="sprite", w=24, h=24, frame=flier_frame(S2), poses=sprite_poses, anims=("idle", "move", "attack", "death"), S=S2)


# ------------------------------------------------------------------ the Hag-lantern (24 x 24): a lantern on a crook, hag face in the glass
def lantern_frame(facing, P):
    """Pose keys: sway (px), flare (0..1 brighter, eye wide), crack (0..3), lit (0 or 1), fall (0..1), shards."""
    r = Rig(24, 24, pivot=(12.0, 22.0))
    cx, base = 12.0, 21.5
    sway = P.get("sway", 0.0)
    flare = P.get("flare", 0.0)
    lit = P.get("lit", 1.0)
    crack = P.get("crack", 0)
    side, front = facing == "side", facing == "down"
    if P.get("dead"):
        return lantern_dead()
    fall = P.get("fall", 0.0)
    # the crook post and its hook
    r.capsule("y_bark", cx - 4.0, base, cx - 4.0, base - 15.0 + fall * 5, 1.2, 1.0, 1.0)
    r.limb("y_bark", [(cx - 4.0, base - 15.0 + fall * 5), (cx - 3.0, base - 18.4 + fall * 5), (cx + 0.5, base - 19.0 + fall * 5)], [1.0, 0.9, 0.8], 1.0)
    r.ellipse("y_bark_d", cx - 4.0, base + 0.2, 2.2, 0.9, 0.9)
    hx = cx + 0.5 + sway
    top = base - 17.0 + fall * 6 + (abs(sway) * 0.1)
    # chain
    r.line(IRON, cx + 0.5, base - 19.0 + fall * 5, hx, top + 1.0, 2.0)
    r.line(STEEL, cx + 0.5 + (hx - cx) * 0.5, base - 18.0 + fall * 5, hx, top + 1.6, 2.0)
    ly = top + 8.0
    wid = 4.6
    # the glass glows false green
    r.ellipse("f_glow", hx, ly, wid, 5.6, 3.0)
    r.ellipse("f_glow2", hx - 0.4, ly - 0.6, wid * 0.7, 4.0, 3.1)
    # roof and base of the cage
    r.poly("y_cage", [(hx - wid - 0.4, top + 3.6), (hx + wid + 0.4, top + 3.6), (hx + 1.4, top + 0.6), (hx - 1.4, top + 0.6)], 5.0, mode="dome")
    r.ellipse("y_cage", hx, top + 13.4, wid + 0.2, 1.2, 5.0)
    # the hag's face in the glow
    if not side:
        fy = ly - 0.2
        r.ellipse("y_pale", hx, fy, 2.6, 3.2, 4.0)
        r.dot(INK if lit else STEEL, hx - 1.2, fy - 0.8, 4.5)
        r.dot(VENOM if flare < 0.5 else WHITE, hx - 1.2, fy - 0.8, 4.6) if lit and front else None
        r.dot(VENOM if flare < 0.5 else WHITE, hx + 1.0, fy - 0.8, 4.6) if lit and front else None
        if front:
            r.line(INK, hx - 0.6, fy + 0.2, hx + 0.2, fy + 1.4, 4.5)  # hooked nose
            r.line(INK, hx - 1.4, fy + 2.0, hx + 1.2, fy + 2.0, 4.5)
            if flare > 0.5:
                r.line(WHITE, hx - 1.0, fy + 2.0, hx + 1.0, fy + 2.0, 4.6)
        else:
            r.ellipse("y_pale_d", hx, fy, 2.6, 3.2, 4.0)
    else:
        r.ellipse("y_pale", hx + 1.0, ly - 0.2, 1.8, 3.2, 4.0)
        r.dot(VENOM if lit else STEEL, hx + 1.6, ly - 0.8, 4.6)
        r.poly("y_pale", [(hx + 2.4, ly), (hx + 4.4, ly + 1.6), (hx + 2.2, ly + 1.8)], 4.1, mode="edge")
    # cage bars
    for k in (-1, 0, 1):
        r.line(IRON, hx + k * wid * 0.9, top + 3.8, hx + k * wid * 0.8, top + 13.2, 6.0)
    # hair strands hanging from the base
    for k in range(4):
        r.line(RIME if k % 2 else ICE, hx - 2.6 + k * 1.8, top + 14.0, hx - 2.8 + k * 1.8 + sway * 0.2, top + 17.2 - (k % 2), 6.0)
    if crack:
        r.line(DEEP, hx - 3.0, top + 5.0, hx + 1.0, top + 9.0, 7.0, force=True)
        r.line(DEEP, hx + 1.0, top + 9.0, hx + 3.0, top + 7.0, 7.0, force=True)
    img = r.render()
    return img


mat("f_glow", [PINE, GOBLIN, VENOM, WHITE], 2, lit=0.62, mid=0.05)
mat("f_glow2", [GOBLIN, VENOM, WHITE], 1, lit=0.5, mid=0.0)


def lantern_dead():
    r = Rig(24, 24, pivot=(12.0, 22.0))
    r.capsule("y_bark", 6.0, 21.0, 6.0, 12.0, 1.2, 1.0, 1.0)
    r.ellipse("y_cage", 12.0, 20.0, 5.0, 1.6, 2.0)
    for k in range(3):
        r.line(IRON, 8.0 + k * 3.0, 20.0, 9.0 + k * 3.0, 17.4, 3.0)
    r.ellipse("y_pale_d", 15.0, 19.6, 2.4, 1.6, 4.0)
    r.dot(DEEP, 14.6, 19.4, 4.5)
    for k in range(4):
        r.dot(GOBLIN if k % 2 else VENOM, 9.0 + k * 3.4, 21.0 - (k % 2), 5.0)
    return r.render()


def lantern_poses(anim, facing):
    if anim in ("idle", "move"):
        n = 2 if anim == "idle" else 4
        sw = [0.0, 0.8, 0.0, -0.8][:n] if anim == "move" else [0.0, 0.7]
        return [dict(sway=v, flare=0.0) for v in sw]
    if anim == "attack":  # Hag's Gaze: the flame swells, the eye opens, the bolt leaves
        return [dict(sway=0.0, flare=0.3), dict(sway=-0.6, flare=0.8), dict(sway=0.8, flare=1.0), dict(sway=0.2, flare=0.4)]
    if anim == "death":
        return [dict(flare=1.0, sway=1.0), dict(lit=0, fall=0.3, sway=-1.0), dict(lit=0, fall=0.7, crack=1, sway=1.0), dict(dead=True)]
    raise KeyError(anim)


def lantern_creature():
    return dict(id="hag_lantern", w=24, h=24, frame=lantern_frame, poses=lantern_poses, anims=("idle", "move", "attack", "death"), S={})


# ------------------------------------------------------------------ the Dryad (32 x 32)
def dryad_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    z = c.zh
    if c.side:
        r.shaggy("y_leaf_d", H[0] - 3.0 * s, H[1] + 1.0 * s, 3.4 * s, 4.6 * s, z - 0.5, tufts=5, depth=0.3, a0=0.0, a1=6.28)
        r.ellipse("y_skin", *H, 3.6 * s, 3.5 * s, z)
        r.poly("y_skin", [(H[0] + 2.8 * s, H[1] - 0.4 * s), (H[0] + 4.2 * s, H[1] + 1.4 * s), (H[0] + 2.6 * s, H[1] + 1.6 * s)], z + 0.1, mode="edge")
        r.dot(VENOM, H[0] + 1.8 * s, H[1] - 0.4 * s, z + 1)
    else:
        if c.up:
            r.shaggy("y_leaf_d", H[0], H[1] + 1.4 * s, 4.8 * s, 4.8 * s, z + 0.5, tufts=7, depth=0.25, a0=0.0, a1=6.28)
        else:
            r.shaggy("y_leaf_d", H[0], H[1] + 1.0 * s, 5.0 * s, 4.8 * s, z - 0.5, tufts=7, depth=0.25, a0=0.0, a1=6.28)
        r.ellipse("y_skin", *H, 3.8 * s, 3.6 * s, z)
        if c.front:
            r.dot(VENOM, H[0] - 1.6 * s, H[1] - 0.2 * s, z + 1)
            r.dot(VENOM, H[0] + 1.2 * s, H[1] - 0.2 * s, z + 1)
            r.line(BARK, H[0] - 0.6 * s, H[1] + 0.8 * s, H[0] + 0.2 * s, H[1] + 1.6 * s, z + 1)
            r.line(MAROON, H[0] - 1.2 * s, H[1] + 2.2 * s, H[0] + 0.8 * s, H[1] + 2.2 * s, z + 1)
    # a crown of leaves and a bud
    for k in range(5):
        a = -2.6 + k * 0.5
        tip = polar((H[0], H[1] - 2.6 * s), a, 4.0 * s)
        r.tri("y_leaf", (H[0] + (k - 2) * 1.2 * s - 0.8, H[1] - 2.4 * s), (H[0] + (k - 2) * 1.2 * s + 0.8, H[1] - 2.4 * s), tip, z + 0.5)
    r.dot(FLAME, H[0] + (0.0 if not c.side else 0.6 * s), H[1] - 5.6 * s, z + 0.8)


def dryad_torso(r, c):
    s, T, S = c.s, c.T, c.S
    a = -0.5 if c.side else 0.0
    r.ellipse("y_bark", *T, S["trx"] * s * (0.92 if c.side else 1.0), S["try_"] * s, c.zt, a=a)
    for k in (-1, 0, 1):
        r.line(DEEP, T[0] - 2.4 * s + k * 1.6 * s, T[1] - 3.0 * s, T[0] - 2.8 * s + k * 1.6 * s, T[1] + 2.0 * s, c.zt + 0.1)
    # a skirt of leaves
    lo = T[1] + 2.6 * s
    pts = [(T[0] - c.trx, lo)]
    for k in range(7):
        x = T[0] - c.trx + (2 * c.trx) * k / 6
        pts.append((x, lo + (4.6 if k % 2 else 3.0) * s))
    pts.append((T[0] + c.trx, lo))
    if c.side:
        pts = [(x * 0.8 + T[0] * 0.2, y) for x, y in pts]
    r.poly("y_leaf", pts, 3.0)
    if not c.up:
        r.line(VENOM, pts[1][0], pts[1][1], pts[-2][0], pts[-2][1], 3.1)


def thorn_staff(r, c):
    s, h = c.s, c.wh
    a = wa(c)
    z = 7.0 if not c.up else 1.4
    r.limb("y_bark", [polar(h, a + math.pi, 5.0 * s), h, polar(h, a + 0.12, 5.0 * s), polar(h, a - 0.06, 9.0 * s)], [0.9 * s, 0.9 * s, 0.8 * s, 0.6 * s], z - 0.1, cast=False)
    tp = polar(h, a, 9.6 * s)
    r.ellipse("y_leaf", tp[0], tp[1], 1.8 * s, 1.5 * s, z)
    g = c.P.get("glow", 0.0)
    r.dot(FLAME if g < 0.5 else WHITE, tp[0], tp[1] - 1.0 * s, z + 0.1)
    if g > 0:
        r.dot(VENOM, tp[0] - 2.0 * s, tp[1] + 0.6 * s, z + 0.1)
        r.dot(VENOM, tp[0] + 2.0 * s, tp[1] + 0.6 * s, z + 0.1)


DRYAD = {**BIPED, "w": 32, "h": 32, "s": 1.0, "skin": "y_bark", "dark": "y_bark_d", "hip": 9.6, "tor": 15.4, "trx": 4.4, "try_": 4.6, "head_h": 22.4, "lr": 1.2,
         "arm": (4.8, 5.0), "head": dryad_head, "torso": dryad_torso, "weapon": thorn_staff, "foot_r": 2.0}


def dryad_attack(facing):
    out = biped_attack("cast", facing)
    for P in out:
        P["glow"] = 1.0
    out[0]["glow"] = 0.3
    for k in (0, 1, 3):
        out[k]["wa"] = -1.35
    return out


def fey_creature(cid, S, attack):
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
    return [fey_creature("burrow_gnome", GNOME, gnome_attack), sprite_creature(), lantern_creature(), fey_creature("dryad", DRYAD, dryad_attack)]


# ------------------------------------------------------------------ effects
def gaze_fx(i):
    img = fxc(20, 16)
    t = i / 3
    fx_disc(img, 10, 8, 6.2 - t, SOUL_DARK)
    fx_disc(img, 10, 8, 4.4 - t * 0.6, SOUL_LIGHT)
    fx_disc(img, 9.5, 7.5, 2.0, WHITE if i % 2 == 0 else RIME)
    g = np.random.default_rng(90 + i)
    for k in range(5):
        a = g.random() * 6.283
        pixel.px(img, int(10 + math.cos(a) * 8.2), int(8 + math.sin(a) * 6.4), SOUL_LIGHT if k % 2 else VENOM)
    return fx_outline(img, DEEP)


def thorn_fx(i):
    img = fxc(32, 32)
    t = (i + 1) / 5
    g = np.random.default_rng(120 + i)
    for k in range(7):
        x = 16 + (k - 3) * 3.2 + (g.random() - 0.5) * 1.5
        h = (6 + 12 * t) * (0.6 + 0.5 * g.random())
        lean = (k - 3) * 0.12
        fx_line(img, x, 26, x + lean * h, 26 - h, GOBLIN)
        fx_line(img, x + 1, 26, x + 1 + lean * h, 26 - h, PINE)
        tip = (int(x + lean * h), int(26 - h))
        pixel.px(img, tip[0], tip[1] - 1, VENOM)
        if h > 8:
            pixel.px(img, tip[0] - 1, tip[1] + 3, VENOM)
            pixel.px(img, tip[0] + 2, tip[1] + 5, VENOM)
    fx_ellipse_ring(img, 16, 27, 5 + 10 * t, 1.5 + 3 * t, LEATHER, 1.2)
    return fx_outline(img, DEEP)


def dust_fx(w=24, h=16):
    return style.strip([fx_puff(w, h, t, 21, cols=(FAIR, TAN, LEATHER, BARK)) for t in (0.2, 0.5, 0.8, 1.0)])


def fey_fx(fam, sheet):
    from sheet import BG_SNOW
    sheet.title("fey effects: hag gaze bolt, thornbind, burrow dust")
    gz = style.strip([gaze_fx(i) for i in range(4)])
    fam.sheet(gz, "fx", "hag_gaze_bolt", (20, 16), 4, fps=12, loop=True, pivot=(10, 8), extra={"note": "bolt, 6 px per tick, curse"})
    th = style.strip([thorn_fx(i) for i in range(5)])
    fam.sheet(th, "fx", "dryad_thornbind", (32, 32), 5, fps=10, loop=False, pivot=(16, 26), extra={"note": "roots a delver, circle of 24 px"})
    du = dust_fx()
    fam.sheet(du, "fx", "burrow_gnome_dust", (24, 16), 4, fps=12, loop=False, pivot=(12, 12))
    for img, name in ((gz, "hag_gaze_bolt"), (th, "dryad_thornbind"), (du, "burrow_gnome_dust")):
        sheet.add(img, name, k=4)
        sheet.add(img, "snow", k=4, bg=BG_SNOW)


def build(review_only=None) -> None:
    run_family("fey", build_all(), review_only=review_only, extra=fey_fx)
