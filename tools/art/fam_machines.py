"""Machines: Cogling, Ruin Sentry, Boiler Crawler and Brass Titan.

    python tools/art/build_all.py fam_machines

Ruin engines of the Blackshelf. One body language: riveted Brass plate over dark Iron frames, a
Flame glow where the fire burns (never Lantern), pistons, vents and gears; they run hot and a little
crooked. The Titan is the family's biped (famkit.biped); the Cogling is a toothed wheel; the Sentry
a turret on a pylon; the Crawler a boiler on six legs. Writes game/assets/sprites/monster/<id>_<anim>.png,
fx/<id>_<effect>.png, tools/art/manifests/fam_machines.json and tools/art/sheets/fam_machines.png.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from famkit import (Creature, M, Mat, Rig, bp_attack, bp_death, bp_move, biped, build_family, fit_len, ik, lerp,
                    polar)
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, ICE, INK, IRON, LEATHER, MAROON, RIME, SLATE, STEEL, TAN,
                   WHITE)

M.update({
    "mc_dark": Mat([INK, DEEP, SLATE, STEEL, IRON], 1, lit=0.6, mid=0.0, hi=0.95),
    "mc_iron": Mat([INK, DEEP, SLATE, STEEL, IRON], 2, lit=0.55, mid=0.0, hi=0.9),
    "mc_pipe": Mat([DEEP, SLATE, STEEL, IRON, RIME], 2, lit=0.5, mid=0.0, hi=0.9),
})


def box(r: Rig, m, cx, cy, w, h, z, **kw):
    r.poly(m, [(cx - w / 2, cy - h / 2), (cx + w / 2, cy - h / 2), (cx + w / 2, cy + h / 2), (cx - w / 2, cy + h / 2)],
           z, mode="dome", **kw)


def puff(r: Rig, x, y, z, k):
    """A bead of steam or smoke: Rime and White only, drawn as fixed pixels."""
    pts = [(0, 0, WHITE), (-1, 0, RIME), (1, 0, RIME), (0, -1, RIME), (0, 1, ICE)] if k else [(0, 0, RIME), (1, 0, ICE)]
    for dx, dy, c in pts:
        r.dot(c, x + dx, y + dy, 9.0, force=True)


# ================================================================ Brass Titan (48 x 48)
def titan_pad(C, sh, z, kind):
    u = C.u
    box(C.r, "brass", sh[0], sh[1] - 0.2 * u, 5.4 * u, 3.6 * u, z, sep=True)
    C.r.dot(IRON, sh[0] - 1.6 * u, sh[1] - 0.8 * u, z + 0.1)
    C.r.dot(IRON, sh[0] + 1.6 * u, sh[1] - 0.8 * u, z + 0.1)


def titan_torso(C):
    r, u, B = C.r, C.u, C.B
    w = 7.6 if not C.side else 5.2
    box(r, "brass", B[0], B[1] - 1.0 * u, w * u, 8.6 * u, 2.1, sep=True)
    if C.facing == "down":
        # the furnace: a dark grate with the fire behind it
        box(r, "mc_dark", B[0], B[1] + 0.6 * u, 4.4 * u, 3.6 * u, 2.4, sep=True)
        for k in range(3):
            r.line(FLAME if k != 1 else EMBER, B[0] - 1.6 * u, B[1] - 0.4 * u + k * 1.2 * u, B[0] + 1.6 * u, B[1] - 0.4 * u + k * 1.2 * u, 2.6)
        for dx in (-3.0, 3.0):
            for dy in (-4.6, 3.0):
                r.dot(IRON, B[0] + dx * u, B[1] + dy * u, 2.6)
    elif C.facing == "side":
        box(r, "mc_dark", B[0] + 1.6 * u, B[1] + 0.2 * u, 2.4 * u, 3.4 * u, 2.4)
        r.line(FLAME, B[0] + 1.2 * u, B[1] + 0.2 * u, B[0] + 2.4 * u, B[1] + 0.2 * u, 2.6)
        r.dot(IRON, B[0] - 1.4 * u, B[1] - 4.0 * u, 2.6)
    else:
        for k in range(2):
            box(r, "mc_pipe", B[0] + (-2.4 + 4.8 * k) * u, B[1] - 3.0 * u, 1.8 * u, 6.0 * u, 2.4, sep=True)
        r.line(IRON, B[0] - 3.4 * u, B[1] + 3.0 * u, B[0] + 3.4 * u, B[1] + 3.0 * u, 2.6)
    # a skirt of plate
    box(r, "mc_iron", B[0], B[1] + 5.6 * u, 8.6 * u, 2.6 * u, 2.2, sep=True)


def titan_head(C):
    r, u, H = C.r, C.u, C.H
    on = C.P.get("eyes", 1)
    # the chimney, with smoke
    cx_ = H[0] + (-1.6 * u if C.side else 2.0 * u)
    box(r, "mc_pipe", cx_, H[1] - 3.9 * u, 1.8 * u, 2.2 * u, 4.8, sep=True)
    if C.P.get("smoke") is not None:
        k = C.P["smoke"]
        puff(r, cx_ - 0.5 + k, H[1] - 5.4 * u, 9, 1)
        puff(r, cx_ + 1.0 - k, H[1] - 6.3 * u, 9, 0)
    box(r, "mc_iron", H[0], H[1], (6.6 if not C.side else 5.2) * u, 5.6 * u, 5.0, sep=True)
    box(r, "brass", H[0], H[1] - 2.4 * u, (6.6 if not C.side else 5.2) * u, 1.4 * u, 5.1)
    if C.facing == "down":
        r.line(FLAME if on else DEEP, H[0] - 2.4 * u, H[1] + 0.4 * u, H[0] + 2.4 * u, H[1] + 0.4 * u, 5.5)
        for k in range(3):
            r.dot(IRON, H[0] - 1.4 * u + k * 1.4 * u, H[1] + 2.0 * u, 5.4)
    elif C.facing == "side":
        r.line(FLAME if on else DEEP, H[0] + 0.6 * u, H[1] + 0.4 * u, H[0] + 2.6 * u, H[1] + 0.4 * u, 5.5)


def titan_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    box(r, "mc_iron", hand[0], hand[1] + 0.4 * u, 3.6 * u, 3.4 * u, z + 0.1, sep=True)
    box(r, "brass", hand[0], hand[1] - 1.2 * u, 3.8 * u, 1.0 * u, z + 0.2)
    r.dot(IRON, hand[0], hand[1] + 0.8 * u, z + 0.3)


TITAN = dict(W=48, H=48, base=45, u=1.62, skin="mc_iron", dark="mc_dark", arm="brass", legmat="mc_iron", ty=-12.0, trx=5.4,
             try_=5.0, hy0=-19.6, sw=6.4, sy0=-15.8, hip_y=-7.6, hw=2.6, stance=3.6, leg_r=2.0, arm_l1=4.0, arm_l2=4.8,
             arm_r=1.9, head_fwd=1.2, hand_ymin=9.0, torso=titan_torso, head=titan_head, hand=titan_hand, shoulder_pad=titan_pad,
             hgt=22.0)


def titan_frame(facing, P):
    return biped(TITAN, facing, P)


def titan_poses(anim, facing):
    u = TITAN["u"]
    if anim == "idle":
        return [dict(smoke=0.0), dict(smoke=1.0, by=0.5 * u, hy=0.2 * u)]
    if anim == "move":
        return [dict(P, smoke=(i % 2) * 1.0) for i, P in enumerate(bp_move(u, facing, 1.4, 1.0, 0.5, 0.6))]
    if anim == "attack":  # Piston Fist
        return [dict(P, smoke=1.0) for P in bp_attack(u, facing, "thrust")[:4]]
    if anim == "attack2":  # Rivet Volley: the plates thrown open, arms wide
        return [dict(P, smoke=1.0) for P in bp_attack(u, facing, "cast")[:4]]
    if anim == "death":
        return bp_death(TITAN, fall=-1.5, dx=18.5, lie=8.0)
    raise KeyError(anim)


# ================================================================ Cogling (24 x 24)
def cogling_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: by, bx (px), spin (0..1 tooth phase), lunge (px forward), sq (squash), legs (dx, dy)x2, eye (0/1)."""
    r = Rig(24, 24, pivot=(12.0, 22.0))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    r.sy = P.get("sy", 1.0)
    bx, by = P.get("bx", 0.0), P.get("by", 0.0)
    spin = P.get("spin", 0.0)
    lf, rf = P.get("lf", (0.0, 0.0)), P.get("rf", (0.0, 0.0))
    side = facing == "side"
    cx, cy = 12.0 + bx, 13.2 + by
    rx = 3.8 if side else 6.6
    ry = 6.6
    # two stubby legs
    for k, (sx, f) in enumerate(((-1, lf), (1, rf))):
        if side:
            foot = (12.0 + (-1.6 if k == 0 else 2.0) + f[0], 21.0 + f[1])
            hip = (cx + (-0.6 if k == 0 else 0.8), cy + 5.0)
        else:
            foot = (12.0 + sx * 3.2 + f[0], 21.0 + f[1])
            hip = (cx + sx * 2.6, cy + 5.0)
        g = r.group()
        m = "mc_dark" if (side and k == 0) else "mc_iron"
        r.capsule(m, *hip, foot[0], foot[1], 1.3, 1.1, 0.5 + 0.1 * k, grp=g)
        r.ellipse(m, foot[0] + 0.6, foot[1] + 0.4, 1.9, 0.9, 0.6 + 0.1 * k, grp=g)
    # the wheel: a toothed rim with a hub
    r.shaggy("brass", cx, cy, rx, ry, 2.0, tufts=10, depth=0.26, a0=0.0, a1=2 * math.pi - 1e-3, phase=spin)
    r.ellipse("mc_dark", cx + (1.0 if side else 0.0), cy, rx * 0.62, ry * 0.62, 2.3, sep=True)
    if facing == "up":
        for a in range(5):
            ang = a * 1.2566 + 0.3
            r.dot(IRON, cx + math.cos(ang) * rx * 0.5, cy + math.sin(ang) * ry * 0.5, 2.6)
        r.ellipse("brass_dark", cx, cy, rx * 0.3, ry * 0.3, 2.5)
    else:
        ex = cx + (2.0 if side else 0.0)
        r.ellipse("mc_iron", ex, cy, rx * 0.36 if not side else 1.5, ry * 0.36, 2.5)
        r.dot(FLAME if P.get("eye", 1) else DEEP, ex - (0.0 if side else 0.5), cy, 3.0)
        if not side:
            r.dot(FLAME if P.get("eye", 1) else DEEP, ex + 0.5, cy, 3.0)
    return r.render()


def cogling_poses(anim, facing):
    if anim == "idle":
        return [dict(spin=0.0), dict(spin=0.2, by=0.6)]
    if anim == "move":
        return [dict(spin=0.0, lf=(-1.0, 0), rf=(1.0, -1.0)), dict(spin=0.25, by=-0.8, lf=(0, -1.0)),
                dict(spin=0.5, lf=(1.0, -1.0), rf=(-1.0, 0)), dict(spin=0.75, by=-0.8, rf=(0, -1.0))]
    if anim == "attack":  # Grind: winds back, then flies in spinning
        s = 1.0 if facing == "side" else 0.0
        v = 1.0 if facing != "side" else 0.0
        return [dict(bx=-1.4 * s, by=1.0 * v + 0.8, spin=0.0, sy=0.88),
                dict(bx=-1.0 * s, by=0.6 * v + 0.2, spin=0.5, sy=0.92),
                dict(bx=2.0 * s, by=1.8 * v, spin=0.25),
                dict(bx=1.0 * s, by=0.6 * v, spin=0.75)]
    if anim == "death":
        return [dict(spin=0.2, bx=-0.6, by=-0.6), dict(spin=0.4, rot=-0.4, off=(1.0, -0.4), by=0.5),
                dict(spin=0.6, rot=-1.0, off=(4.0, -2.0)), dict(spin=0.9, rot=-1.5, off=(4.5, -4.0), sy=0.9)]
    raise KeyError(anim)


# ================================================================ Ruin Sentry (32 x 32)
def sentry_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: sw (head turn px), rec (recoil px), chg (0..1 the muzzle charging), by."""
    r = Rig(32, 32, pivot=(16.0, 29.0))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    r.sy = P.get("sy", 1.0)
    chg = P.get("chg", 0.0)
    rec = P.get("rec", 0.0)
    sw = P.get("sw", 0.0)
    by = P.get("by", 0.0)
    side = facing == "side"
    # the stone plinth and the pylon post
    r.poly("rock_dark", [(6.0, 29.0), (26.0, 29.0), (24.0, 24.0), (8.0, 24.0)], 0.5, mode="dome", sep=True)
    r.poly("rock", [(8.0, 24.4), (24.0, 24.4), (22.0, 20.5), (10.0, 20.5)], 0.8, mode="dome", sep=True)
    box(r, "mc_pipe", 16.0, 17.0, 5.0 if not side else 4.0, 8.0, 1.0, sep=True)
    for yy in (15.0, 19.0):
        box(r, "brass", 16.0, yy, 6.4 if not side else 5.0, 1.2, 1.3)
    hx_, hy_ = 16.0 + sw * (0.4 if not side else 0.0), 11.0 + by
    # the turret head: a squat brass drum
    if side:
        r.ellipse("brass", hx_ - 1.0 - rec * 0.5, hy_, 5.6, 4.6, 2.0, sep=True)
        # barrel to the right
        r.capsule("mc_iron", hx_ + 2.0 - rec, hy_ + 0.4, hx_ + 9.5 - rec, hy_ + 0.4, 2.0, 1.8, 2.2, sep=True)
        r.ellipse("mc_dark", hx_ + 9.8 - rec, hy_ + 0.4, 1.0, 1.8, 2.4)
        if chg > 0:
            r.dot(FLAME, hx_ + 9.8 - rec, hy_ + 0.4, 3.0)
            if chg > 0.6:
                r.dot(FLAME, hx_ + 8.4 - rec, hy_ - 1.0, 3.0)
        r.dot(FLAME if chg > 0 else IRON, hx_ - 0.6 - rec * 0.5, hy_ - 1.4, 3.0)
        box(r, "mc_pipe", hx_ - 3.8 - rec * 0.5, hy_ - 4.4, 1.6, 3.0, 2.1)
    elif facing == "down":
        r.ellipse("brass", hx_, hy_ + rec * 0.4, 6.6, 5.0, 2.0, sep=True)
        r.ellipse("mc_dark", hx_, hy_ + 0.6 + rec * 0.4, 3.0, 2.8, 2.3, sep=True)
        r.ellipse("mc_iron", hx_, hy_ + 0.6 + rec * 0.4, 1.8, 1.6, 2.5)
        if chg > 0:
            r.dot(FLAME, hx_, hy_ + 0.6 + rec * 0.4, 3.0)
            if chg > 0.6:
                r.dot(EMBER, hx_ - 1.0, hy_ + 0.6, 3.0)
                r.dot(EMBER, hx_ + 1.0, hy_ + 0.6, 3.0)
        for dx in (-4.4, 4.4):
            r.dot(IRON, hx_ + dx, hy_ - 2.4, 3.0)
        box(r, "mc_pipe", hx_ + 3.4, hy_ - 5.0, 1.8, 3.0, 2.1)
    else:
        r.ellipse("brass", hx_, hy_, 6.6, 5.0, 2.0, sep=True)
        r.ellipse("brass_dark", hx_, hy_, 3.4, 2.6, 2.3, sep=True)
        for dx in (-4.4, 4.4):
            r.dot(IRON, hx_ + dx, hy_ - 2.0, 3.0)
        box(r, "mc_pipe", hx_ - 3.4, hy_ - 5.0, 1.8, 3.0, 2.1)
        if chg > 0:
            r.dot(FLAME, hx_, hy_, 3.0)
    return r.render()


def sentry_poses(anim, facing):
    if anim == "idle":
        return [dict(), dict(by=0.4, chg=0.0)]
    if anim == "move":  # it never walks: the head sweeps left and right
        return [dict(sw=-2.0), dict(sw=0.0, by=-0.4), dict(sw=2.0), dict(sw=0.0, by=-0.4)]
    if anim == "attack":  # Rivet Bolt: charge, hold, fire, recoil
        return [dict(chg=0.4, by=0.4), dict(chg=1.0, by=0.6), dict(chg=0.0, rec=1.6, by=-0.2), dict(chg=0.0, rec=0.6)]
    if anim == "death":
        return [dict(chg=1.0, by=0.4), dict(rot=-0.2, off=(0.6, 0.0), by=1.0), dict(rot=-0.5, off=(1.6, -2.4), by=2.0),
                dict(rot=-0.9, off=(3.4, -5.0), by=3.0, sy=0.9)]
    raise KeyError(anim)


# ================================================================ Boiler Crawler (48 x 48)
def crawler_frame(facing: str, P: dict) -> np.ndarray:
    """Pose keys: by, bx, legs (six dx), lift (six dy), claw (0..1 reach), clawy (px), vent (0..1), steam (0..1),
    gauge (0/1), rot/off for the fall."""
    r = Rig(48, 48, pivot=(24.0, 44.0))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    r.sy = P.get("sy", 1.0)
    bx, by = P.get("bx", 0.0), P.get("by", 0.0)
    ld = P.get("legs", (0,) * 6)
    ll = P.get("lift", (0,) * 6)
    claw = P.get("claw", 0.0)
    cly = P.get("clawy", 0.0)
    vent = P.get("vent", 0.0)
    steam = P.get("steam", 0.0)
    side = facing == "side"
    front = facing == "down"
    if side:
        cx, cy = 22.0 + bx, 27.0 + by
        # far legs (darker), then near legs
        for near in (0, 1):
            for i in range(3):
                k = i + 3 * near
                hx0 = cx - 9.0 + i * 8.0 + (3.0 if near else 0.0)
                foot = (hx0 + (1.0 if near else -1.0) + ld[k], 43.0 + ll[k])
                hip = (hx0, cy + 6.0)
                knee = ik(hip, foot, 6.0, 6.2, 1.0 if i < 2 else -1.0)
                if knee[1] > foot[1] - 1.0:
                    knee = ik(hip, foot, 6.0, 6.2, -1.0)
                g = r.group()
                m = "mc_pipe" if near else "mc_iron"
                r.limb(m, [hip, knee, foot], [1.9, 1.5, 1.1], 3.5 if near else 0.5, grp=g, sep=bool(near))
                r.ellipse(m, foot[0] + 0.5, foot[1] + 0.5, 2.0, 1.0, 3.6 if near else 0.6, grp=g)
        # the claw arms, reaching forward
        for near in (0, 1):
            sh = (cx + 12.0, cy + 1.0 + near * 1.5)
            hand = (sh[0] + 4.0 + 7.0 * claw, 33.0 + cly - 6.0 * claw - near * 1.0 + 1.0 * (1 - claw))
            el = ik(sh, hand, 6.0, 6.0, 1.0)
            m = "mc_iron" if near else "mc_dark"
            g = r.group()
            r.limb(m, [sh, el, hand], [2.2, 1.8, 1.6], 5.0 if near else 0.8, grp=g, sep=bool(near))
            z = 5.2 if near else 0.9
            r.poly(m, [(hand[0] - 1.6, hand[1] - 2.4), (hand[0] + 4.0, hand[1] - 3.6), (hand[0] + 1.4, hand[1] - 0.6)], z, mode="edge", grp=g)
            r.poly(m, [(hand[0] - 1.6, hand[1] + 2.4), (hand[0] + 4.0, hand[1] + 3.4), (hand[0] + 1.4, hand[1] + 0.4)], z, mode="edge", grp=g)
        # the boiler
        r.ellipse("brass", cx, cy, 14.0, 9.4, 2.0, a=-0.04, sep=True)
        for xx in (-6.0, 1.0, 8.0):  # riveted bands
            r.poly("mc_iron", [(cx + xx - 1.0, cy - 9.0), (cx + xx + 1.0, cy - 9.0), (cx + xx + 1.0, cy + 9.0), (cx + xx - 1.0, cy + 9.0)], 2.2, mode="dome")
        for xx in (-6.0, 1.0, 8.0):
            for yy in (-5.0, 0.0, 5.0):
                r.dot(IRON, cx + xx, cy + yy, 2.6)
        # the head cab at the front, with a headlamp
        box(r, "mc_iron", cx + 11.0, cy - 5.2, 7.0, 6.0, 2.6, sep=True)
        r.dot(FLAME, cx + 13.2, cy - 5.6, 3.0)
        r.dot(FLAME, cx + 13.2, cy - 4.4, 3.0)
        # vent pipes on the back
        for k, xx in enumerate((-8.0, -2.0, 4.0)):
            top = cy - 9.0 - 3.0 - vent * 1.0
            box(r, "mc_pipe", cx + xx, cy - 10.0, 2.6, 5.0, 2.3, sep=True)
            box(r, "mc_dark", cx + xx, top + 0.6, 3.4, 1.2, 2.4)
            if steam > 0:
                for s_ in range(2):
                    puff(r, cx + xx - 0.5 + s_ * 1.0 + k * 0.2, top - 2.0 - steam * 3.0 - s_ * 3.0, 9, 1)
        # the gauge on the flank
        r.ellipse("mc_dark", cx - 3.0, cy + 1.0, 3.2, 3.2, 2.7, sep=True)
        r.ellipse("glass", cx - 3.0, cy + 1.0, 2.2, 2.2, 2.8)
        r.line(FLAME if vent > 0.3 else DEEP, cx - 3.0, cy + 1.0, cx - 3.0 + 1.6, cy - 0.4, 3.0)
    else:
        cx, cy = 24.0 + bx, 26.0 + by
        for sx in (-1, 1):
            for i in range(3):
                k = i + (3 if sx > 0 else 0)
                yoff = (-4.0, 0.0, 4.0)[i] if front else (-4.0, 0.0, 4.0)[i]
                hip = (cx + sx * 8.0, cy + 3.0 + yoff * 0.4)
                foot = (cx + sx * (14.0 + (1 - abs(i - 1)) * 1.5) + ld[k], 41.0 + i * 0.6 + ll[k])
                knee = (hip[0] + sx * 6.0, hip[1] + 1.0)
                g = r.group()
                r.limb("mc_pipe", [hip, knee, foot], [1.9, 1.5, 1.1], 0.5 + i * 0.1, grp=g)
                r.ellipse("mc_pipe", foot[0] + sx * 0.5, foot[1] + 0.6, 2.0, 1.0, 0.6 + i * 0.1, grp=g)
        r.ellipse("brass", cx, cy, 13.0, 10.0, 2.0, sep=True)
        for yy in (-5.0, 0.0, 5.0):
            r.poly("mc_iron", [(cx - 12.0, cy + yy - 0.5), (cx + 12.0, cy + yy - 0.5), (cx + 12.0, cy + yy + 0.5), (cx - 12.0, cy + yy + 0.5)], 2.2, mode="flat") if False else None
        if front:
            r.ellipse("mc_dark", cx, cy + 1.0, 4.6, 4.6, 2.7, sep=True)
            r.ellipse("glass", cx, cy + 1.0, 3.4, 3.4, 2.8)
            r.line(FLAME if vent > 0.3 else DEEP, cx, cy + 1.0, cx + 2.0, cy - 1.0, 3.0)
            box(r, "mc_iron", cx, cy - 8.0, 9.0, 5.0, 2.6, sep=True)
            r.dot(FLAME, cx - 2.4, cy - 8.0, 3.0)
            r.dot(FLAME, cx + 2.4, cy - 8.0, 3.0)
            for sx in (-1, 1):  # claws
                sh = (cx + sx * 12.0, cy + 2.0)
                hand = (cx + sx * (13.0 - 2.0 * claw), 37.0 + cly + (1 - claw) * 0.0 - 3.0 * claw)
                el = (sh[0] + sx * 4.0, (sh[1] + hand[1]) / 2.0)
                g = r.group()
                r.limb("mc_iron", [sh, el, hand], [2.4, 1.9, 1.6], 5.0, grp=g, sep=True)
                r.poly("mc_iron", [(hand[0] - 2.4, hand[1] - 0.4), (hand[0] - 0.8, hand[1] + 4.0), (hand[0] + 0.4, hand[1] + 0.4)], 5.2, mode="edge", grp=g)
                r.poly("mc_iron", [(hand[0] + 2.4, hand[1] - 0.4), (hand[0] + 0.8, hand[1] + 4.0), (hand[0] - 0.4, hand[1] + 0.4)], 5.2, mode="edge", grp=g)
        else:
            for k, xx in enumerate((-8.0, 0.0, 8.0)):
                top = cy - 10.0 - 3.0 - vent * 1.0
                box(r, "mc_pipe", cx + xx, cy - 8.0, 3.0, 8.0, 2.3, sep=True)
                box(r, "mc_dark", cx + xx, top + 0.6, 4.0, 1.4, 2.4)
                if steam > 0:
                    for s_ in range(2):
                        puff(r, cx + xx - 0.5 + s_, top - 2.0 - steam * 3.0 - s_ * 3.0, 9, 1)
            for yy in (-4.0, 1.0, 6.0):
                for xx in (-7.0, -2.0, 3.0, 8.0):
                    r.dot(IRON, cx + xx, cy + yy, 2.6)
        if front:
            for k, xx in enumerate((-8.0, 8.0)):
                top = cy - 10.5 - vent
                if steam > 0:
                    for s_ in range(2):
                        puff(r, cx + xx - 0.5 + s_, top - 1.0 - steam * 3.0 - s_ * 3.0, 9, 1)
                box(r, "mc_pipe", cx + xx, cy - 8.6, 2.6, 4.0, 2.3, sep=True)
    return r.render()


def crawler_poses(anim, facing):
    side = facing == "side"
    z = (0,) * 6
    if anim == "idle":
        return [dict(), dict(by=0.6, vent=0.5)]
    if anim == "move":
        a = [dict(lift=(-1.6, 0, -1.6, 0, -1.6, 0), legs=(2, 0, 2, 0, 2, 0)),
             dict(by=-0.8, lift=(0, 0, 0, 0, 0, 0)),
             dict(lift=(0, -1.6, 0, -1.6, 0, -1.6), legs=(0, 2, 0, 2, 0, 2)),
             dict(by=-0.8)]
        return a
    if anim == "attack":  # Claw: both claws rear back, then clamp
        return [dict(claw=-0.6, clawy=-2.0, by=-0.4, bx=-1.0 if side else 0),
                dict(claw=-0.3, clawy=-1.0, bx=-1.0 if side else 0),
                dict(claw=0.8, clawy=2.0, by=1.0, bx=0.0),
                dict(claw=0.6, clawy=1.0, by=0.6, bx=1.0 if side else 0)]
    if anim == "attack2":  # Scald Vent: it swells, the pipes spit steam
        return [dict(vent=1.0, by=-0.6, steam=0.0), dict(vent=1.0, by=-1.0, steam=0.6),
                dict(vent=1.0, by=-0.6, steam=1.0), dict(vent=0.5, steam=1.5)]
    if anim == "death":
        return [dict(vent=1.0, steam=0.6, by=-0.6), dict(by=1.0, steam=1.0, lift=(-1, -1, -1, -1, -1, -1)),
                dict(by=2.4, steam=1.5, rot=0.2 if False else -0.1, lift=(-2, -2, -2, -2, -2, -2)),
                dict(by=3.0, steam=2.0, lift=(-3, -3, -3, -3, -3, -3), legs=(-2, -2, -2, 2, 2, 2))]
    raise KeyError(anim)


# ================================================================ effects
def fx_rivet() -> tuple:
    """Rivet Bolt: a brass rivet with a Flame tail, pointing right, 4 frames of 20 x 8."""
    frames = []
    for i in range(4):
        im = pixel.canvas(20, 8)
        pixel.rect(im, 9, 3, 16, 5, STEEL)
        pixel.px(im, 16, 3, ICE), pixel.px(im, 17, 4, RIME), pixel.px(im, 16, 4, RIME)
        pixel.rect(im, 8, 2, 10, 6, TAN)  # the rivet head
        pixel.px(im, 8, 2, FAIR), pixel.px(im, 8, 3, FAIR)
        for k in range(4):
            x = 7 - k * 2 - (i % 2)
            if x >= 0:
                pixel.px(im, x, 3 + (k + i) % 2, FLAME if k < 2 else EMBER)
        frames.append(pixel.outline(im, INK))
    return style.strip(frames), (20, 8), 12, True, (10, 4)


def fx_steam() -> tuple:
    """Scald steam: a cloud 80 x 80 (a circle of 40 px radius), 4 frames; Rime, Ice and White only."""
    frames = []
    g = pixel.rng(404)
    centres = [(g.random() * math.tau, math.sqrt(g.random()) * 26.0, 8 + g.random() * 7) for _ in range(30)]
    for i in range(4):
        im = pixel.canvas(80, 80)
        yy, xx = np.mgrid[0:80, 0:80]
        mask = np.zeros((80, 80), bool)
        shade = np.zeros((80, 80), int)
        for k, (a, d, rad) in enumerate(centres):
            a2 = a + i * 0.12 * (1 if k % 2 else -1)
            cx, cy = 40 + math.cos(a2) * d, 40 + math.sin(a2) * d
            rr = rad + math.sin(i * 1.57 + k) * 1.5
            m = (xx + 0.5 - cx) ** 2 + (yy + 0.5 - cy) ** 2 <= rr * rr
            lit = (xx + 0.5 - (cx - rr * 0.3)) ** 2 + (yy + 0.5 - (cy - rr * 0.3)) ** 2 <= (rr * 0.65) ** 2
            mask |= m
            shade[m] = np.where(lit[m], 2, 1)
        mask &= ((xx + 0.5 - 40) ** 2 + (yy + 0.5 - 40) ** 2 <= 39.5 ** 2)
        for lvl, col in ((0, ICE), (1, RIME), (2, WHITE)):
            im[mask & (shade == lvl)] = col
        im[mask & (shade == 0)] = ICE
        # a ragged edge of Ice
        edge = mask & ~pixel.erode(mask)
        im[edge] = ICE
        frames.append(im)
    return style.strip(frames), (80, 80), 6, True, (40, 40)


def build() -> None:
    cs = [
        Creature("cogling", 24, 24, 21, cogling_frame, cogling_poses),
        Creature("ruin_sentry", 32, 32, 28, sentry_frame, sentry_poses),
        Creature("boiler_crawler", 48, 48, 43, crawler_frame, crawler_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("brass_titan", 48, 48, 44, titan_frame, titan_poses, ("idle", "move", "attack", "attack2", "death")),
    ]
    fx = {"ruin_sentry_rivet": fx_rivet(), "boiler_crawler_steam": fx_steam()}
    build_family("machines", cs, fx)


if __name__ == "__main__":
    build()
