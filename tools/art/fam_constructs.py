"""Constructs: Cairn Golem, Hollow Mail, Homunculus, Mimic, Blank Idol, Oathbinder, Marionettist and the Puppet.

    python tools/art/build_all.py fam_constructs

Made things that wake. One body plan (famkit.biped): jointed segments with dark gaps between them, a
Rime or Flame glint where the thing "is awake", and an inert, object-like idle. Writes
game/assets/sprites/monster/<id>_<anim>.png, fx/<id>_<effect>.png, tools/art/manifests/fam_constructs.json
and tools/art/sheets/fam_constructs.png.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from famkit import (fit_len, Creature, M, Rig, Mat, bp_attack, bp_death, bp_idle, bp_move, biped, build_family, ik,
                    lerp, lerp_pt, polar)
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RIME,
                   SLATE, STEEL, TAN, VENOM, WHITE)

M.update({
    "plate": Mat([DEEP, SLATE, STEEL, ICE, WHITE], 2, lit=0.5, mid=0.0, hi=0.9),
    "plate_dark": Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.5, mid=0.0, hi=0.9),
    "tabard": Mat([MAROON, BRICK, EMBER, FLAME], 1, lit=0.6, mid=0.05),
    "pale": Mat([BARK, LEATHER, TAN, FAIR, RIME], 3, lit=0.62, mid=0.12, hi=0.95),
    "glass": Mat([SLATE, STEEL, ICE, RIME, WHITE], 3, lit=0.5, mid=0.0, hi=0.9),
    "cloth_dk": Mat([INK, DEEP, SLATE, STEEL], 1, lit=0.62, mid=0.05),
    "idol": Mat([SLATE, STEEL, ICE, RIME, WHITE], 2, lit=0.55, mid=0.0, hi=0.9),
})


def box(r: Rig, m, cx, cy, w, h, z, **kw):
    r.poly(m, [(cx - w / 2, cy - h / 2), (cx + w / 2, cy - h / 2), (cx + w / 2, cy + h / 2), (cx - w / 2, cy + h / 2)],
           z, mode="dome", **kw)


def eyes(C, pair_dx, dy, colour, z, on=True):
    """Two eyes from the front, one from the side; none from behind."""
    r, H, u = C.r, C.H, C.u
    if C.facing == "up" or not on:
        return
    if C.front:
        r.dot(colour, H[0] - pair_dx * u, H[1] + dy * u, z)
        r.dot(colour, H[0] + pair_dx * u, H[1] + dy * u, z)
    else:
        r.dot(colour, H[0] + pair_dx * u * 1.1, H[1] + dy * u, z)


# ================================================================ Cairn Golem (48 x 48)
def golem_torso(C):
    r, u, B = C.r, C.u, C.B
    if C.side:
        spots = [(-2.6, -3.0, 3.2, 2.8, "rock_dark", 2.1), (1.4, -3.4, 3.0, 2.6, "rock", 2.2), (-1.2, 1.8, 3.8, 3.0, "rock", 2.3),
                 (2.8, 3.0, 2.4, 2.0, "rock_dark", 2.4)]
    else:
        spots = [(-3.0, -3.0, 3.4, 2.8, "rock_dark", 2.1), (2.8, -2.6, 3.2, 2.6, "rock", 2.2), (-0.6, 2.0, 4.2, 3.0, "rock", 2.3),
                 (3.8, 3.8, 2.4, 2.0, "rock_dark", 2.4)]
    for dx, dy, rx, ry, m, z in spots:
        r.ellipse(m, B[0] + dx * u, B[1] + dy * u, rx * u, ry * u, z, sep=True)
    if C.facing != "down":
        for dx, dy in ((-3.0, -5.0), (1.0, -5.6), (0.0, 0.0)):
            r.dot(GOBLIN, B[0] + dx * u, B[1] + dy * u, 2.6)
            r.dot(PINE, B[0] + dx * u + 1, B[1] + dy * u + 1, 2.6)
    else:
        for dx, dy in ((-3.0, -5.0), (2.0, -5.0), (3.6, 1.0)):
            r.dot(GOBLIN, B[0] + dx * u, B[1] + dy * u, 2.6)
            r.dot(PINE, B[0] + dx * u + 1, B[1] + dy * u, 2.6)


def golem_head(C):
    r, u, H = C.r, C.u, C.H
    awake = C.P.get("eyes", 1)
    if C.side:
        r.ellipse("rock", *H, 3.6 * u, 2.9 * u, 5.0, a=0.1, sep=True)
        r.ellipse("rock_dark", H[0] - 0.4 * u, H[1] - 2.4 * u, 2.6 * u, 1.2 * u, 5.1)
    else:
        r.ellipse("rock", *H, 3.8 * u, 3.0 * u, 5.0, sep=True)
        r.ellipse("rock_dark", H[0], H[1] - 2.4 * u, 3.0 * u, 1.2 * u, 5.1)
    r.dot(GOBLIN, H[0] - 1.6 * u, H[1] - 3.2 * u, 5.3)
    r.dot(PINE, H[0] - 0.4 * u, H[1] - 3.2 * u, 5.3)
    if C.facing != "up":
        col = FLAME if awake else DEEP
        eyes(C, 1.5, -0.6, col, 5.6)
        if C.front:
            r.line(INK, H[0] - 1.2 * u, H[1] + 1.8 * u, H[0] + 1.2 * u, H[1] + 1.8 * u, 5.5)
        else:
            r.line(INK, H[0] + 1.0 * u, H[1] + 1.6 * u, H[0] + 3.0 * u, H[1] + 1.6 * u, 5.5)


def golem_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("rock" if kind == "w" else "rock_dark", hand[0], hand[1] + 0.6 * u, 2.5 * u, 2.3 * u, z + 0.1, sep=True)
    r.ellipse("rock_dark", hand[0] + 0.4 * u, hand[1] + 2.0 * u, 1.6 * u, 1.2 * u, z + 0.05)


def golem_pad(C, sh, z, kind):
    C.r.ellipse("rock", sh[0], sh[1] - 0.6 * C.u, 3.0 * C.u, 2.5 * C.u, z, sep=True)


GOLEM = dict(W=48, H=48, base=45, u=1.5, skin="rock", dark="rock_dark", arm="rock_dark", legmat="rock_dark", ty=-12.5,
             trx=5.6, try_=5.4, hy0=-20.0, sw=6.4, sy0=-16.0, hw=2.4, stance=3.4, leg_r=2.0, arm_l1=4.0, arm_l2=4.6,
             arm_r=2.1, head_fwd=1.6, hooks=None, torso=golem_torso, head=golem_head, hand=golem_hand,
             shoulder_pad=golem_pad, hgt=22.0)


def golem_frame(facing, P):
    return biped(GOLEM, facing, P)


def golem_poses(anim, facing):
    u = GOLEM["u"]
    if anim == "idle":
        return [dict(eyes=0, by=1.0 * u, hy=1.5 * u, wh=(1.0, 7.0), oh=(1.0, 7.0)),
                dict(eyes=0, by=1.2 * u, hy=1.6 * u, wh=(1.0, 7.0), oh=(1.0, 7.0))]
    if anim == "move":
        return [dict(P, by=P.get("by", 0) + 0.3 * u) for P in bp_move(u, facing, swing=1.4, lift=1.0, bob=0.5, arms=0.6)]
    if anim == "attack":  # Pin: the reaching hand, fingers wide
        return bp_attack(u, facing, "thrust")[:4]
    if anim == "attack2":  # Crush
        return bp_attack(u, facing, "slam")[:4]
    if anim == "death":
        return bp_death(GOLEM, fall=-1.5, dx=0.5 * 20 * u)
    raise KeyError(anim)


# ================================================================ Hollow Mail (32 x 32)
def mail_pad(C, sh, z, kind):
    C.r.ellipse("plate", sh[0], sh[1] - 0.4 * C.u, 2.8 * C.u, 2.2 * C.u, z, sep=True)


def mail_torso(C):
    r, u, B = C.r, C.u, C.B
    # breastplate ridge and the tasset skirt; the neck is an empty dark gap
    if C.facing == "down":
        r.line("plate" and ICE, B[0], B[1] - 4.0 * u, B[0], B[1] + 2.0 * u, 2.1)
    r.poly("plate_dark", [(B[0] - 4.2 * u, B[1] + 3.8 * u), (B[0] + 4.2 * u, B[1] + 3.8 * u), (B[0] + 5.0 * u, B[1] + 7.0 * u),
                          (B[0] - 5.0 * u, B[1] + 7.0 * u)], 2.2, mode="edge")
    r.ellipse("cloth_dk", B[0], B[1] - 5.6 * u, 2.0 * u, 1.2 * u, 2.05)  # the hollow neck


def mail_head(C):
    r, u, H = C.r, C.u, C.H
    on = C.P.get("eyes", 1)
    if C.facing == "up":
        r.ellipse("plate", *H, 3.6 * u, 4.0 * u, 5.0, sep=True)
        r.line(STEEL, H[0], H[1] - 3.0 * u, H[0], H[1] + 3.0 * u, 5.1)
        r.poly("tabard", [(H[0], H[1] - 3.6 * u), (H[0] + 1.0 * u, H[1] - 5.0 * u), (H[0] - 1.2 * u, H[1] - 6.0 * u),
                          (H[0] - 0.6 * u, H[1] - 4.0 * u)], 4.9, mode="edge")
        return
    r.ellipse("plate", *H, 3.6 * u, 4.0 * u, 5.0, sep=True)
    # plume
    base = (H[0] - (1.2 * u if C.side else 0.0), H[1] - 3.4 * u)
    r.poly("tabard", [base, (base[0] + 1.4 * u, base[1] - 2.0 * u), (base[0] - 1.8 * u, base[1] - 3.0 * u),
                      (base[0] - 0.8 * u, base[1] - 0.6 * u)], 4.9, mode="edge")
    if C.front:
        r.poly("cloth_dk", [(H[0] - 2.6 * u, H[1] - 0.2 * u), (H[0] + 2.6 * u, H[1] - 0.2 * u), (H[0] + 2.2 * u, H[1] + 1.6 * u),
                            (H[0] - 2.2 * u, H[1] + 1.6 * u)], 5.2, mode="flat")
        if on:
            r.line(FLAME, H[0] - 2.0 * u, H[1] + 0.6 * u, H[0] + 2.0 * u, H[1] + 0.6 * u, 5.5)
        r.dot(DEEP, H[0] - 0.2 * u, H[1] + 2.8 * u, 5.3)
        r.dot(DEEP, H[0] + 0.6 * u, H[1] + 2.8 * u, 5.3)
    else:
        r.poly("cloth_dk", [(H[0] + 0.4 * u, H[1] - 0.2 * u), (H[0] + 3.6 * u, H[1] - 0.2 * u), (H[0] + 3.4 * u, H[1] + 1.6 * u),
                            (H[0] + 0.4 * u, H[1] + 1.6 * u)], 5.2, mode="flat")
        if on:
            r.line(FLAME, H[0] + 1.0 * u, H[1] + 0.6 * u, H[0] + 3.4 * u, H[1] + 0.6 * u, 5.5)


def sword(r, hand, ang, z, length, mat_="blade", width=1.2, guard=True):
    length = fit_len(r, hand, ang, length)
    nx, ny = -math.sin(ang), math.cos(ang)
    b0 = polar(hand, ang, 1.0)
    tip = polar(hand, ang, length)
    pts = [(b0[0] + nx * width, b0[1] + ny * width), (tip[0] + nx * 0.5, tip[1] + ny * 0.5), tip,
           (tip[0] - nx * 0.3, tip[1] - ny * 0.3), (b0[0] - nx * width * 0.5, b0[1] - ny * width * 0.5)]
    r.poly(mat_, pts, z, mode="edge", cast=False)
    if guard:
        g0 = polar(hand, ang, 1.2)
        r.line(BARK, g0[0] + nx * 2, g0[1] + ny * 2, g0[0] - nx * 2, g0[1] - ny * 2, z + 0.05)
    r.capsule("wood", *polar(hand, ang + math.pi, 1.6), *polar(hand, ang, 0.8), 0.6, 0.6, z - 0.1, cast=False)


def mail_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("plate", hand[0], hand[1], 1.7 * u, 1.6 * u, z + 0.1, sep=True)
    if kind == "w":
        sword(r, hand, C.hand_ang + C.S.get("wadj", 0.0), z + 0.2, 11.0 * u)


MAIL = dict(W=32, H=32, base=29, u=1.0, skin="plate", dark="plate_dark", arm="plate", legmat="plate_dark", ty=-13.0,
            trx=4.6, try_=5.2, hy0=-20.5, hrx=3.6, hry=4.0, sw=5.4, sy0=-16.0, leg_r=1.8, torso=mail_torso, head=mail_head,
            hand=mail_hand, shoulder_pad=mail_pad, hgt=24.0)


def mail_frame(facing, P):
    return biped(MAIL, facing, P)


def mail_poses(anim, facing):
    u = 1.0
    if anim == "idle":
        return [dict(eyes=0, wh=(0.0, 8.0), oh=(1.0, 8.0)), dict(eyes=0, by=0.4, wh=(0.0, 8.0), oh=(1.0, 8.0))]
    if anim == "move":
        return bp_move(u, facing, swing=1.6, lift=1.1)
    if anim == "attack":  # Portcullis Cut
        return bp_attack(u, facing, "swing")[:4]
    if anim == "attack2":  # Thrust
        return bp_attack(u, facing, "thrust")[:4]
    if anim == "death":
        return bp_death(MAIL)
    raise KeyError(anim)


# ================================================================ Homunculus (24 x 24)
def homun_head(C):
    r, u, H = C.r, C.u, C.H
    r.ellipse("pale", *H, 4.4 * u, 4.0 * u, 5.0, sep=True)
    if C.facing == "up":
        r.line(BARK, H[0] - 2.0 * u, H[1] - 1.0 * u, H[0] + 2.0 * u, H[1] - 1.0 * u, 5.1)
        return
    # stitched seam across the brow and huge dark eyes
    r.line(BARK, H[0] - 3.0 * u, H[1] - 2.0 * u, H[0] + 3.0 * u, H[1] - 2.4 * u, 5.1)
    if C.front:
        for sx in (-1, 1):
            r.ellipse("cloth_dk", H[0] + sx * 1.9 * u, H[1] + 0.4 * u, 1.3 * u, 1.5 * u, 5.2)
            r.dot(FLAME, H[0] + sx * 1.9 * u, H[1] + 0.8 * u, 5.4)
        r.line(BARK, H[0] - 1.4 * u, H[1] + 2.8 * u, H[0] + 1.4 * u, H[1] + 2.8 * u, 5.3)
    else:
        r.ellipse("cloth_dk", H[0] + 2.2 * u, H[1] + 0.2 * u, 1.3 * u, 1.5 * u, 5.2)
        r.dot(FLAME, H[0] + 2.6 * u, H[1] + 0.6 * u, 5.4)
        r.line(BARK, H[0] + 1.6 * u, H[1] + 2.8 * u, H[0] + 3.8 * u, H[1] + 2.8 * u, 5.3)


def homun_torso(C):
    r, u, B = C.r, C.u, C.B
    r.line(BARK, B[0], B[1] - 4.0 * u, B[0], B[1] + 2.0 * u, 2.1)  # a stitched seam
    for k in range(3):
        r.dot(BARK, B[0] - 1.0 * u, B[1] - 3.0 * u + k * 2.0 * u, 2.1)
        r.dot(BARK, B[0] + 1.0 * u, B[1] - 3.0 * u + k * 2.0 * u, 2.1)
    r.poly("leather", [(B[0] - 4.0 * u, B[1] - 0.4 * u), (B[0] + 4.0 * u, B[1] - 0.4 * u), (B[0] + 3.4 * u, B[1] + 5.0 * u),
                       (B[0] - 3.4 * u, B[1] + 5.0 * u)], 2.2, mode="dome")  # a little apron


def flask(r, pos, z, glow=True, tilt=0.0):
    r.ellipse("glass", pos[0], pos[1] + 0.8, 2.0, 1.9, z)
    r.poly("glass", [(pos[0] - 0.7, pos[1] - 3.0), (pos[0] + 0.7, pos[1] - 3.0), (pos[0] + 1.2, pos[1] - 0.8),
                     (pos[0] - 1.2, pos[1] - 0.8)], z, mode="flat")
    if glow:
        r.dot(FLAME, pos[0], pos[1] + 1.2, z + 0.2)
        r.dot(EMBER, pos[0] - 0.8, pos[1] + 1.6, z + 0.2)
        r.dot(EMBER, pos[0] + 0.8, pos[1] + 1.6, z + 0.2)


def homun_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("pale", hand[0], hand[1], 1.5 * u, 1.4 * u, z + 0.1)
    if kind == "w" and C.P.get("flask", 1):
        flask(r, (hand[0], hand[1] - 2.2), z + 0.3)


HOMUN = dict(W=24, H=24, base=22, u=0.85, skin="pale", dark="pale", arm="pale", legmat="pale", ty=-11.5, trx=4.2,
             try_=4.6, hy0=-19.0, hrx=4.4, hry=4.0, sw=4.6, sy0=-15.0, hip_y=-7.0, leg_r=1.6, arm_l1=4.0, arm_l2=4.0,
             arm_r=1.5, hand_ymin=8.0, torso=homun_torso, head=homun_head, hand=homun_hand, hgt=21.0)


def homun_frame(facing, P):
    return biped(HOMUN, facing, P)


def homun_poses(anim, facing):
    u = HOMUN["u"]
    if anim == "idle":
        return [dict(wh=(1.0, 4.0), oh=(1.0, 8.0)), dict(by=0.6, hy=0.5, wh=(1.0, 4.4), oh=(1.0, 8.0))]
    if anim == "move":
        return bp_move(u, facing, swing=1.6, lift=1.0, bob=0.5, arms=0.4)
    if anim == "attack":  # Alembic Flask: the lob
        ps = bp_attack(u, facing, "cast")
        out = []
        for i, P in enumerate(ps[:4]):
            out.append(dict(P, flask=1 if i < 2 else 0))
        return out
    if anim == "death":
        return bp_death(HOMUN)
    raise KeyError(anim)


# ================================================================ Puppet (24 x 24)
def puppet_head(C):
    r, u, H = C.r, C.u, C.H
    r.ellipse("wood", *H, 3.8 * u, 3.8 * u, 5.0, sep=True)
    # the control string rising from the crown, and a painted face
    r.line(ICE, H[0], H[1] - 3.6 * u, H[0] + C.P.get("sway", 0.0), H[1] - 5.5 * u, 5.2, force=True)
    if C.facing == "up":
        return
    if C.front:
        r.dot(INK, H[0] - 1.6 * u, H[1] - 0.2 * u, 5.3)
        r.dot(INK, H[0] + 1.6 * u, H[1] - 0.2 * u, 5.3)
        r.dot(BRICK, H[0] - 2.6 * u, H[1] + 1.2 * u, 5.3)
        r.dot(BRICK, H[0] + 2.6 * u, H[1] + 1.2 * u, 5.3)
        r.line(INK, H[0] - 1.4 * u, H[1] + 2.2 * u, H[0] + 1.4 * u, H[1] + 2.2 * u, 5.3)
    else:
        r.dot(INK, H[0] + 1.8 * u, H[1] - 0.2 * u, 5.3)
        r.dot(BRICK, H[0] + 1.4 * u, H[1] + 1.2 * u, 5.3)
        r.line(INK, H[0] + 1.2 * u, H[1] + 2.2 * u, H[0] + 3.2 * u, H[1] + 2.2 * u, 5.3)


def puppet_torso(C):
    r, u, B = C.r, C.u, C.B
    r.poly("tabard", [(B[0] - 3.6 * u, B[1] - 3.6 * u), (B[0] + 3.6 * u, B[1] - 3.6 * u), (B[0] + 3.0 * u, B[1] + 4.0 * u),
                      (B[0] - 3.0 * u, B[1] + 4.0 * u)], 2.2, mode="dome")
    for k in range(2):
        r.dot(LEATHER_, B[0] - 1.0 * u + k * 2.0 * u, B[1] - 0.4 * u, 2.4)


LEATHER_ = LEATHER


def puppet_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("wood", hand[0], hand[1], 1.5 * u, 1.4 * u, z + 0.1)
    if kind == "w":
        r.line(ICE, hand[0], hand[1] - 1.0, hand[0] + C.P.get("sway", 0.0), hand[1] - 5.0, z + 0.2, force=True)
    r.dot(INK, hand[0], hand[1] + 0.4 * u, z + 0.2)  # a knuckle hinge


PUPPET = dict(W=24, H=24, base=22, u=0.8, skin="wood", dark="wood_dark", arm="wood", legmat="wood_dark", ty=-11.5, trx=3.4,
              try_=4.4, hy0=-17.0, hrx=3.8, hry=3.8, sw=4.0, sy0=-14.0, hip_y=-7.0, leg_r=1.3, arm_l1=4.0, arm_l2=4.0, arm_r=1.2,
              torso=puppet_torso, head=puppet_head, hand=puppet_hand, hgt=21.0)


def puppet_frame(facing, P):
    return biped(PUPPET, facing, P)


def puppet_poses(anim, facing):
    u = PUPPET["u"]
    if anim == "idle":
        return [dict(sway=0.0, wh=(1.0, 6.0), oh=(1.0, 6.0)), dict(sway=1.0, by=-0.5, wh=(1.0, 5.0), oh=(1.0, 5.0), hy=-0.3)]
    if anim == "move":
        return [dict(P, sway=(-1.0 if i % 2 else 1.0)) for i, P in enumerate(bp_move(u, facing, swing=1.6, lift=1.2, arms=1.2))]
    if anim == "attack":  # Nip
        return [dict(P, sway=0.0) for P in bp_attack(u, facing, "thrust")[:4]]
    if anim == "death":
        return bp_death(PUPPET)
    raise KeyError(anim)


# ================================================================ Oathbinder (32 x 32)
def oath_pad(C, sh, z, kind):
    C.r.ellipse("plate_dark", sh[0], sh[1] - 0.4 * C.u, 2.9 * C.u, 2.3 * C.u, z, sep=True)


def oath_torso(C):
    r, u, B = C.r, C.u, C.B
    # a tabard hanging to the knee, and a chain wound twice across the chest
    r.poly("tabard", [(B[0] - 3.2 * u, B[1] + 1.0 * u), (B[0] + 3.2 * u, B[1] + 1.0 * u), (B[0] + 3.6 * u, B[1] + 7.6 * u),
                      (B[0] + 0.0, B[1] + 6.4 * u), (B[0] - 3.6 * u, B[1] + 7.6 * u)], 2.3, mode="dome")
    for k, (x0, y0, x1, y1) in enumerate(((-4.4, -4.4, 4.0, 1.6), (4.4, -4.0, -4.0, 2.4))):
        if C.side:
            x0, x1 = x0 * 0.7, x1 * 0.7
        r.line(IRON, B[0] + x0 * u, B[1] + y0 * u, B[0] + x1 * u, B[1] + y1 * u, 2.5)
    r.dot(FLAME, B[0], B[1] - 0.8 * u, 2.6) if C.facing == "down" else None  # the oath sigil


def oath_head(C):
    r, u, H = C.r, C.u, C.H
    on = C.P.get("eyes", 1)
    r.ellipse("plate_dark", *H, 3.7 * u, 4.0 * u, 5.0, sep=True)
    # a closed bucket helm with a single eye cross, bound by a chain
    if C.facing == "up":
        r.line(IRON, H[0] - 3.0 * u, H[1] + 0.6 * u, H[0] + 3.0 * u, H[1] + 0.6 * u, 5.2)
        return
    if C.front:
        r.line(INK, H[0], H[1] - 2.0 * u, H[0], H[1] + 3.0 * u, 5.2)
        r.line(INK, H[0] - 2.4 * u, H[1] + 0.2 * u, H[0] + 2.4 * u, H[1] + 0.2 * u, 5.2)
        if on:
            r.dot(FLAME, H[0] - 1.2 * u, H[1] + 0.2 * u, 5.5)
            r.dot(FLAME, H[0] + 1.2 * u, H[1] + 0.2 * u, 5.5)
    else:
        r.line(INK, H[0] + 0.6 * u, H[1] + 0.2 * u, H[0] + 3.6 * u, H[1] + 0.2 * u, 5.2)
        if on:
            r.dot(FLAME, H[0] + 2.4 * u, H[1] + 0.2 * u, 5.5)
    r.line(IRON, H[0] - 3.4 * u, H[1] + 2.4 * u, H[0] + 3.4 * u, H[1] + 2.4 * u, 5.15)


def oath_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("plate_dark", hand[0], hand[1], 1.7 * u, 1.6 * u, z + 0.1, sep=True)
    if kind == "w":
        sword(r, hand, C.hand_ang, z + 0.2, 10.0 * u, mat_="blade", width=1.5)
        if C.P.get("brand"):
            sword(r, hand, C.hand_ang, z + 0.25, 12.0 * u, mat_="glow", width=0.6, guard=False)
    else:  # the shield that keeps faith
        if C.facing == "up":
            return
        sx_ = hand[0] + (0.0 if C.front else 1.0)
        r.poly("plate", [(sx_ - 4.0 * u, hand[1] - 5.0 * u), (sx_ + 4.0 * u, hand[1] - 5.0 * u), (sx_ + 4.0 * u, hand[1] + 1.0 * u),
                         (sx_, hand[1] + 6.0 * u), (sx_ - 4.0 * u, hand[1] + 1.0 * u)] if C.front else
               [(sx_ - 1.6 * u, hand[1] - 5.0 * u), (sx_ + 1.6 * u, hand[1] - 5.0 * u), (sx_ + 1.6 * u, hand[1] + 5.0 * u),
                (sx_ - 1.6 * u, hand[1] + 5.0 * u)], z + 0.3, mode="dome", sep=True)
        if C.front:
            r.dot(FLAME, sx_, hand[1] - 1.0 * u, z + 0.5)
            r.line(BRICK, sx_, hand[1] - 3.4 * u, sx_, hand[1] + 2.0 * u, z + 0.45)


OATH = dict(W=32, H=32, base=29, u=1.0, skin="plate_dark", dark="cloth_dk", arm="plate_dark", legmat="plate_dark", ty=-13.0,
            trx=4.8, try_=5.2, hy0=-21.5, hrx=3.7, hry=4.0, sw=5.6, sy0=-16.8, leg_r=1.9, torso=oath_torso, head=oath_head,
            hand=oath_hand, shoulder_pad=oath_pad, hgt=24.0)


def oath_frame(facing, P):
    return biped(OATH, facing, P)


def oath_poses(anim, facing):
    u = 1.0
    if anim == "idle":
        return [dict(wh=(1.0, 8.0), oh=(0.0, 6.0)), dict(by=0.5, wh=(1.0, 8.0), oh=(0.0, 6.0))]
    if anim == "move":
        return bp_move(u, facing, swing=1.6, lift=1.1, arms=0.5)
    if anim == "attack":  # Strike
        return bp_attack(u, facing, "swing")[:4]
    if anim == "attack2":  # Oathbrand: a thrust with the brand lit
        return [dict(P, brand=1) for P in bp_attack(u, facing, "thrust")[:4]]
    if anim == "death":
        return bp_death(OATH)
    raise KeyError(anim)


# ================================================================ Marionettist (32 x 32)
def mari_back(C):
    r, u, B = C.r, C.u, C.B
    # a long coat behind the legs
    r.poly("cloth_dk", [(B[0] - 4.6 * u, B[1] + 1.0 * u), (B[0] + 4.6 * u, B[1] + 1.0 * u), (B[0] + 6.0 * u, C.base - 1.0 * u),
                        (B[0] + 2.0 * u, C.base - 3.0 * u), (B[0] - 2.0 * u, C.base - 0.4 * u), (B[0] - 6.0 * u, C.base - 1.0 * u)],
           0.4, mode="dome")


def mari_torso(C):
    r, u, B = C.r, C.u, C.B
    r.poly("tabard", [(B[0] - 4.6 * u, B[1] - 4.4 * u), (B[0] + 4.6 * u, B[1] - 4.4 * u), (B[0] + 4.0 * u, B[1] + 5.4 * u),
                      (B[0] - 4.0 * u, B[1] + 5.4 * u)], 2.2, mode="dome")
    if C.facing == "down":
        for k in range(3):
            r.dot(TAN, B[0], B[1] - 2.0 * u + k * 2.4 * u, 2.4)  # buttons


def mari_head(C):
    r, u, H = C.r, C.u, C.H
    on = C.P.get("eyes", 1)
    r.ellipse("wood", *H, 3.4 * u, 3.8 * u, 5.0, sep=True)
    # a tall crooked hat
    r.poly("cloth_dk", [(H[0] - 4.4 * u, H[1] - 2.2 * u), (H[0] + 4.4 * u, H[1] - 2.2 * u), (H[0] + 2.4 * u, H[1] - 6.0 * u),
                        (H[0] - 2.0 * u, H[1] - 6.6 * u)], 5.3, mode="dome", sep=True)
    r.line(BRICK, H[0] - 4.0 * u, H[1] - 2.6 * u, H[0] + 4.0 * u, H[1] - 2.6 * u, 5.4)
    if C.facing == "up":
        return
    if C.front:
        r.dot(FLAME if on else DEEP, H[0] - 1.4 * u, H[1] - 0.4 * u, 5.5)
        r.dot(FLAME if on else DEEP, H[0] + 1.4 * u, H[1] - 0.4 * u, 5.5)
        r.line(INK, H[0] - 1.8 * u, H[1] + 1.6 * u, H[0] + 1.8 * u, H[1] + 1.6 * u, 5.5)
        r.dot(INK, H[0] - 2.2 * u, H[1] + 1.2 * u, 5.5)
        r.dot(INK, H[0] + 2.2 * u, H[1] + 1.2 * u, 5.5)
    else:
        r.dot(FLAME if on else DEEP, H[0] + 1.8 * u, H[1] - 0.4 * u, 5.5)
        r.line(INK, H[0] + 1.0 * u, H[1] + 1.6 * u, H[0] + 3.2 * u, H[1] + 1.6 * u, 5.5)


def mari_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("wood", hand[0], hand[1], 1.5 * u, 1.4 * u, z + 0.1)
    if kind == "w":
        # the control bar: a wooden cross with strings falling from it
        a = C.P.get("bar", 0.0)
        ox, oy = math.cos(a) * 4.0, math.sin(a) * 4.0
        r.line(LEATHER, hand[0] - ox, hand[1] - 1.0 - oy, hand[0] + ox, hand[1] - 1.0 + oy, z + 0.3, force=True)
        r.line(LEATHER, hand[0], hand[1] - 3.0, hand[0], hand[1] + 1.0, z + 0.3, force=True)
        sway = C.P.get("sway", 0.0)
        for dx in (-ox, ox):
            r.line(STEEL, hand[0] + dx, hand[1] - 1.0 + (oy if dx > 0 else -oy), hand[0] + dx * 1.3 + sway,
                   hand[1] + 3.5, z + 0.2, force=True)


MARI = dict(W=32, H=32, base=29, u=1.0, skin="wood", dark="wood_dark", arm="wood", legmat="wood_dark", ty=-13.0, trx=4.6,
            try_=5.2, hy0=-19.5, hand_ymin=9.0, sw=5.4, sy0=-16.0, leg_r=1.4, back=mari_back, torso=mari_torso, head=mari_head,
            hand=mari_hand, hgt=24.0)


def mari_frame(facing, P):
    return biped(MARI, facing, P)


def mari_poses(anim, facing):
    u = 1.0
    if anim == "idle":
        return [dict(wh=(1.0, 5.0), oh=(1.0, 8.0), sway=0.0), dict(by=0.5, wh=(1.0, 5.4), oh=(1.0, 8.0), sway=1.0)]
    if anim == "move":
        return [dict(P, wh=(1.0, 5.0), sway=(1.0 if i % 2 else -1.0)) for i, P in enumerate(bp_move(u, facing, 1.5, 1.1, arms=0.3))]
    if anim == "attack":  # Raise Puppets: the bar held high, then shaken down
        ps = bp_attack(u, facing, "cast")[:4]
        return [dict(P, bar=0.5 * (i % 2), sway=(1.0 if i % 2 else -1.0)) for i, P in enumerate(ps)]
    if anim == "death":
        return bp_death(MARI)
    raise KeyError(anim)


# ================================================================ Mimic (32 x 32): a chest with teeth
MIM_W, MIM_H, MIM_BASE = 32, 32, 29


def mimic_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: lid (0..1 how far it is open), lift (px the whole chest hops), tongue (px), x (px),
    squash (px the body sinks), legs (four paw dy), tx, rot/off for the fall."""
    r = Rig(MIM_W, MIM_H, pivot=(16.0, MIM_BASE))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    lid = P.get("lid", 0.0)
    lift = P.get("lift", 0.0)
    x0 = P.get("x", 0.0)
    tongue = P.get("tongue", 0.0)
    sq = P.get("squash", 0.0)
    legs = P.get("legs", (0, 0, 0, 0))
    top = 17.0 + sq - lift
    bot = 25.5 - lift
    side = facing == "side"
    L, R = (7.0 + x0, 25.0 + x0) if side else (5.0 + x0, 27.0 + x0)
    lidh = 5.0
    # stubby legs
    pos = (L + 3.0, L + 7.0, R - 7.0, R - 3.0) if side else (L + 3.0, L + 3.0, R - 3.0, R - 3.0)
    for k, lx in enumerate(pos):
        if not side and k % 2:
            continue
        dy = legs[k]
        r.capsule("wood_dark", lx, bot - 1.0, lx + (0.5 if side else 0.0), 27.6 + dy, 1.6, 1.3, 0.5 + 0.05 * k, grp=900 + k)
        r.ellipse("wood_dark", lx + 0.5, 28.0 + dy, 2.0, 0.9, 0.6 + 0.05 * k, grp=900 + k)
    r.poly("wood", [(L, top), (R, top), (R, bot), (L, bot)], 2.0, mode="dome")
    bands = (L + 3.0, R - 3.0) if not side else (L + 2.5, R - 2.5)
    for xx in bands:
        r.poly("brass", [(xx - 1.0, top), (xx + 1.0, top), (xx + 1.0, bot), (xx - 1.0, bot)], 2.2, mode="dome", sep=True)
    if side:
        hx_, hy_ = L + 0.5, top
        ang = -lid * 0.85
        c, s_ = math.cos(ang), math.sin(ang)

        def rot(px_, py_):
            dx, dy = px_ - hx_, py_ - hy_
            return (hx_ + dx * c - dy * s_, hy_ + dx * s_ + dy * c)
        if lid > 0.05:
            r.poly("mouth", [(hx_, hy_), (R, top), rot(R, top)], 2.5, mode="flat", cast=False)
            for k in range(4):
                xx = R - 1.5 - k * 3.2
                r.line(WHITE, xx, top - 0.2, xx, top - 1.6, 3.5)
                tx, ty_ = rot(xx, top)
                r.line(WHITE, tx, ty_ + 0.4, tx, ty_ + 1.8, 3.5)
        else:
            r.line(INK, L + 1.0, top + 0.5, R, top + 0.5, 2.6)
        lp = [rot(L, top - lidh), rot(R, top - lidh), rot(R, top), rot(L, top)]
        r.poly("wood", lp, 3.0, mode="dome", sep=True)
        for xx in bands:
            r.poly("brass", [rot(xx - 1.0, top - lidh), rot(xx + 1.0, top - lidh), rot(xx + 1.0, top), rot(xx - 1.0, top)], 3.2,
                   mode="dome", sep=True)
        if lid > 0.1:
            e = rot(R - 4.5, top - 2.6)
            r.dot(FLAME, e[0], e[1], 3.7)
        if tongue > 0:
            t0 = (R - 3.0, top - 0.5)
            r.capsule("tongue", *t0, R + tongue, top + 2.0 + sq, 1.3, 1.0, 3.5, cast=False)
            r.ellipse("tongue", R + tongue, top + 2.0 + sq, 1.6, 1.4, 3.6)
        # the lock plate at the front
        r.poly("brass", [(R - 1.0, top + 1.8), (R, top + 1.8), (R, top + 4.2), (R - 1.0, top + 4.2)], 2.6, mode="flat")
    else:
        front = facing == "down"
        yb = top - 5.0 * lid  # the lid's underside, lifted
        if front:
            if lid > 0.05:
                r.poly("mouth", [(L, yb), (R, yb), (R, top), (L, top)], 2.5, mode="flat", cast=False)
                for k in range(6):
                    xx = L + 2.0 + k * 3.8
                    r.line(WHITE, xx, top - 0.2, xx, top - 2.0, 3.5)
                    r.line(WHITE, xx + 1.6, yb + 0.4, xx + 1.6, yb + 2.2, 3.5)
                if tongue > 0:
                    r.capsule("tongue", 16.0 + x0, top - 0.5, 16.0 + x0 + P.get("tx", 0.0), top + tongue * 0.45, 2.2, 1.5, 3.6, cast=False)
            else:
                r.line(INK, L, top + 0.4, R, top + 0.4, 2.6)
            r.poly("brass", [(14.0 + x0, top + 1.6), (18.0 + x0, top + 1.6), (18.0 + x0, top + 5.6), (14.0 + x0, top + 5.6)], 2.6,
                   mode="dome", sep=True)
            r.dot(INK, 16.0 + x0, top + 3.4, 2.9)
        ytop = yb - lidh
        if not front and lid > 0.05:
            r.poly("wood", [(L, yb), (R, yb), (R, top), (L, top)], 2.5, mode="dome")
        r.poly("wood", [(L - 0.4, yb), (L + 1.0, ytop + 1.4), (L + 3.0, ytop), (R - 3.0, ytop), (R - 1.0, ytop + 1.4), (R + 0.4, yb)],
               3.0, mode="dome", sep=True)
        for xx in bands:
            r.poly("brass", [(xx - 1.0, yb), (xx - 1.0, ytop + 0.4), (xx + 1.0, ytop + 0.4), (xx + 1.0, yb)], 3.2, mode="dome", sep=True)
        if front and lid > 0.1:
            r.dot(FLAME, L + 6.0, ytop + 2.4, 3.7)
            r.dot(FLAME, R - 6.0, ytop + 2.4, 3.7)
    return r.render()


M["tongue"] = Mat([MAROON, BRICK, EMBER, FLAME], 1, lit=0.62, mid=0.05)
M["mouth"] = M["mouth"]


def mimic_poses(anim, facing):
    if anim == "idle":
        return [dict(lid=0.0), dict(lid=0.0, lift=0.0, lid_px=1)]
    raise KeyError(anim)


def mimic_poses_all(anim, facing):
    side = facing == "side"
    if anim == "idle":  # the lid lifts 1 px every so often: the tell
        return [dict(lid=0.0, squash=0.0), dict(lid=0.1, squash=-0.3)]
    if anim == "move":  # a rocking hop on stubby legs
        return [dict(legs=(1, -1, 1, -1), lift=0.0, x=-0.5), dict(legs=(-1, 0, -1, 0), lift=1.6, lid=0.06),
                dict(legs=(-1, 1, -1, 1), lift=0.0, x=0.5), dict(legs=(0, -1, 0, -1), lift=1.6, lid=0.06)]
    if anim == "attack":  # Snapping Lid, the wind-up gaping
        return [dict(lid=0.7, squash=1.0, x=-1.0 if side else 0, legs=(0, 0, 0, 0)),
                dict(lid=0.85, lift=1.0, x=2.0 if side else 0, squash=-0.2),
                dict(lid=0.05, squash=1.0, x=2.0 if side else 0),
                dict(lid=0.3, x=0.8 if side else 0)]
    if anim == "attack2":  # Tongue
        xs = -2.5 if side else 0
        return [dict(lid=0.8, squash=0.6, tongue=0.0, x=xs),
                dict(lid=0.9, tongue=5.0, tx=0, x=xs),
                dict(lid=0.9, tongue=6.0 if side else 10.0, x=xs),
                dict(lid=0.5, tongue=3.0, x=xs)]
    if anim == "death":
        return [dict(lid=0.6, squash=1.0), dict(lid=1.0, off=(-0.5, 0.2), squash=0.5),
                dict(lid=1.0, off=(-1.0, 0.4), tongue=4.0, squash=1.0), dict(lid=1.0, off=(-1.5, 0.6), tongue=6.0, squash=2.0)]
    raise KeyError(anim)


# ================================================================ Blank Idol (32 x 32)
def idol_legs(C):
    r, u, B = C.r, C.u, C.B
    # a plinth and a robe falling to it
    r.poly("rock_dark", [(C.cx - 9.0, C.base - 3.0), (C.cx + 9.0, C.base - 3.0), (C.cx + 10.0, C.base + 0.0),
                         (C.cx - 10.0, C.base + 0.0)], 0.5, mode="dome")
    r.poly("rock", [(C.cx - 7.5, C.base - 6.0), (C.cx + 7.5, C.base - 6.0), (C.cx + 8.5, C.base - 3.0), (C.cx - 8.5, C.base - 3.0)],
           0.8, mode="dome")
    r.poly("idol", [(B[0] - 4.6 * u, B[1] + 2.0 * u), (B[0] + 4.6 * u, B[1] + 2.0 * u), (C.cx + 6.5, C.base - 6.0),
                    (C.cx - 6.5, C.base - 6.0)], 1.5, mode="dome")
    r.line(STEEL, B[0] - 1.0 * u, B[1] + 3.0 * u, B[0] - 1.6 * u, C.base - 6.0, 1.6)
    r.line(STEEL, B[0] + 1.6 * u, B[1] + 3.0 * u, B[0] + 2.4 * u, C.base - 6.0, 1.6)


def idol_head(C):
    r, u, H = C.r, C.u, C.H
    f = C.P.get("face", 0.0)
    r.ellipse("idol", *H, 3.5 * u, 4.1 * u, 5.0, sep=True)
    if C.facing == "up":
        return
    cxh = H[0] + (1.4 * u if C.side else 0.0)
    # blank: only the faintest brow; awake: a lit face, a ring of rays
    if f <= 0:
        r.line(ICE, cxh - 1.6 * u, H[1] - 1.8 * u, cxh + 1.6 * u, H[1] - 1.8 * u, 5.2)
    else:
        r.ellipse(M["glow"], cxh, H[1], 2.6 * u, 3.0 * u, 5.3, cast=False, recv=False)
        r.dot(WHITE, cxh, H[1] - 0.6 * u, 5.5)
        r.dot(WHITE, cxh, H[1] + 0.6 * u, 5.5)
        if f > 0.6:
            for a in range(6):
                ang = a * math.pi / 3 + 0.3
                p = polar((cxh, H[1]), ang, 4.4 * u)
                r.dot(FLAME, p[0], p[1], 6.0, force=True)


def idol_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("idol", hand[0], hand[1], 1.6 * u, 1.5 * u, z + 0.1, sep=True)


IDOL = dict(W=32, H=32, base=29, u=1.0, skin="idol", dark="rock_dark", arm="idol", hand_ymin=7.0, ty=-13.5, trx=4.6, try_=5.6, hy0=-22.0,
            hrx=3.5, hry=4.1, sw=5.4, sy0=-17.0, nolegs=True, legs=idol_legs, head=idol_head, hand=idol_hand, hgt=24.0)


def idol_frame(facing, P):
    return biped(IDOL, facing, P)


def idol_poses(anim, facing):
    u = 1.0
    arms = dict(wh=(-0.6, 7.0), oh=(-0.6, 7.0))
    if anim == "idle":
        return [dict(arms, face=0.0), dict(arms, face=0.0, hy=-0.4)]
    if anim == "move":  # a tower never walks: it stirs, turning its blank face
        return [dict(arms, hx=-0.6, face=0.3), dict(arms, hy=-0.6, face=0.5), dict(arms, hx=0.6, face=0.3), dict(arms, hy=-0.6, face=0.5)]
    if anim == "attack":  # Face Bolt
        ps = bp_attack(u, facing, "cast")[:4]
        return [dict(P, face=(0.5, 1.0, 1.0, 0.4)[i]) for i, P in enumerate(ps)]
    if anim == "death":  # it cracks, tips and shatters
        ps = bp_death(IDOL, fall=-1.45, dx=12.0, lie=11.0)
        return [dict(P, face=(0.6, 0.3, 0.0, 0.0)[i]) for i, P in enumerate(ps)]
    raise KeyError(anim)


# ================================================================ effects
def _strip(frames):
    return style.strip(frames)


def fx_rewind() -> tuple:
    """Hollow Mail's Rewind: a ring of arrows turning backwards round the suit, then settling."""
    frames = []
    for i in range(6):
        im = pixel.canvas(40, 40)
        for k in range(8):
            ang = -(i * 0.35) + k * math.pi / 4
            rad = 15 - i * 0.8
            cx, cy = 20 + math.cos(ang) * rad, 20 + math.sin(ang) * rad * 0.8
            tx, ty = -math.sin(ang), math.cos(ang) * 0.8
            for j in range(3):
                px_, py_ = int(round(cx - tx * j * 1.6)), int(round(cy - ty * j * 1.6))
                pixel.px(im, px_, py_, (WHITE if j == 0 else ICE if j == 1 else STEEL))
        frames.append(pixel.outline(im, INK))
    return _strip(frames), (40, 40), 12, False, (20, 30)


def fx_flask() -> tuple:
    frames = []
    for i in range(4):
        im = pixel.canvas(12, 12)
        a = i * math.pi / 2
        for dx, dy, c in ((0, 0, RIME), (1, 0, ICE), (0, 1, ICE), (-1, 0, WHITE), (0, -1, STEEL)):
            x, y = int(round(6 + dx * math.cos(a) - dy * math.sin(a))), int(round(6 + dx * math.sin(a) + dy * math.cos(a)))
            pixel.px(im, x, y, c)
        for k in range(2):
            pixel.px(im, 5 + k, 6, FLAME)
        pixel.px(im, 6 if i % 2 == 0 else 5, 7, EMBER)
        frames.append(pixel.outline(im, INK))
    return _strip(frames), (12, 12), 12, True, (6, 6)


def fx_alembic_fire() -> tuple:
    """The fire field of the Alembic Flask: a 24 px radius pool of low flames (48 x 48)."""
    frames = []
    g = pixel.rng(77)
    for i in range(4):
        im = pixel.canvas(48, 48)
        yy, xx = np.mgrid[0:48, 0:48]
        d = ((xx - 23.5) / 22.0) ** 2 + ((yy - 23.5) / 22.0) ** 2
        ring = (d <= 1.0)
        pixel.paint_mask(im, ring & (d > 0.82), BRICK)
        pixel.paint_mask(im, d <= 0.82, MAROON)
        for k in range(26):
            a = (k * 2.399 + i * 0.5)
            rad = math.sqrt((k + 0.5) / 26) * 19
            x, y = int(23.5 + math.cos(a) * rad), int(23.5 + math.sin(a) * rad)
            h = 2 + ((k + i) % 3)
            for t in range(h):
                col = EMBER if t < h - 1 else FLAME
                pixel.px(im, x, y - t, col)
        frames.append(pixel.outline(im, INK))
    return _strip(frames), (48, 48), 8, True, (24, 24)


def fx_mimic_tongue() -> tuple:
    """Tongue (line 64 x 12): lashes out to the right, 4 frames of 64 x 16."""
    frames = []
    for i, ln in enumerate((16, 40, 62, 40)):
        im = pixel.canvas(64, 16)
        for x in range(2, ln):
            y = 8 + int(round(math.sin(x * 0.35 + i) * 1.0))
            for t in (-1, 0, 1):
                pixel.px(im, x, y + t, EMBER if t else BRICK if x % 4 == 0 else EMBER)
            pixel.px(im, x, y - 1, FLAME)
        for t in (-2, -1, 0, 1, 2):
            pixel.px(im, ln, 8 + t, FLAME if t < 1 else EMBER)
        frames.append(pixel.outline(im, INK))
    return _strip(frames), (64, 16), 14, False, (0, 8)


ELEMENTS = {
    "fire": (EMBER, FLAME, style.LANTERN),
    "cold": (style.FROST, ICE, WHITE),
    "lightning": (ICE, WHITE, style.LANTERN),
    "earth": (LEATHER, TAN, FAIR),
    "holy": (FAIR, style.LANTERN, WHITE),
    "dark": (style.SOUL_DARK, style.SOUL_LIGHT, RIME),
}


def fx_idol_bolt(el: str) -> tuple:
    c0, c1, c2 = ELEMENTS[el]
    frames = []
    for i in range(4):
        im = pixel.canvas(16, 16)
        pixel.paint_mask(im, pixel.disc_mask(16, 16, 8, 8, 4.0), c0)
        pixel.paint_mask(im, pixel.disc_mask(16, 16, 8, 8, 2.6 - (i % 2) * 0.4), c1)
        pixel.paint_mask(im, pixel.disc_mask(16, 16, 7.5, 7.5, 1.3), c2)
        for k in range(3):
            a = i * 1.1 + k * 2.1
            pixel.px(im, int(8 + math.cos(a) * 5.5), int(8 + math.sin(a) * 5.5), c1)
        frames.append(pixel.outline(im, INK))
    return _strip(frames), (16, 16), 12, True, (8, 8)


# ================================================================ build
def build() -> None:
    cs = [
        Creature("cairn_golem", 48, 48, 44, golem_frame, golem_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("hollow_mail", 32, 32, 28, mail_frame, mail_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("homunculus", 24, 24, 21, homun_frame, homun_poses),
        Creature("mimic", 32, 32, 28, mimic_frame, mimic_poses_all, ("idle", "move", "attack", "attack2", "death")),
        Creature("blank_idol", 32, 32, 28, idol_frame, idol_poses),
        Creature("oathbinder", 32, 32, 28, oath_frame, oath_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("marionettist", 32, 32, 28, mari_frame, mari_poses),
        Creature("puppet", 24, 24, 21, puppet_frame, puppet_poses),
    ]
    fx = {"hollow_mail_rewind": fx_rewind(), "homunculus_flask": fx_flask(), "homunculus_fire_field": fx_alembic_fire(),
          "mimic_tongue": fx_mimic_tongue()}
    for el in ELEMENTS:
        fx[f"blank_idol_bolt_{el}"] = fx_idol_bolt(el)
    build_family("constructs", cs, fx)


if __name__ == "__main__":
    build()
