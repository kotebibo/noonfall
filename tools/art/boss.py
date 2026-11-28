"""Hoarfang the Tyrant, the band I warden of the Rimehollow: 128 x 128 frames
(posed on a 64 px design stage and drawn at K = 2).

    python tools/art/build_all.py boss

Writes game/assets/sprites/boss/hoarfang_<anim>.png through style.Family("boss"),
tools/art/manifests/boss.json and the contact sheet tools/art/sheets/boss.png.

A huge hunched frost tyrant: dark Steel and Slate fur, a pale shaggy mantle of Rime over
the shoulders, a cracked crown of ice, two long white fangs, heavy clawed arms with ice
grown over the forearms. Built with the puppet renderer of monsters.py, so the light,
outline and palette rules are the same. Each attack has its own silhouette:

- cleave: the right arm cocked high and back, body twisted (the held wind-up), then one
  sweep across the front (the 90-degree cone);
- charge: head down, crown levelled like a ram, knuckles planted (the held wind-up), then
  a low bounding dash (the line);
- icefall: both fists raised to the ceiling, then slammed down (circles fall);
- howl: arms flung wide, head thrown back, jaws open (the roar).
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from monsters import M, Mat, Rig, ik, lerp, polar, spine_blade
from style import DEEP, ICE, INK, MAROON, RIME, SLATE, STEEL, WHITE

W, H_ = 64, 64  # the design stage; every pose below is in these pixels
BASE = 62.0  # bottom edge of the feet; the pivot row is 61 (123 in the output)
CX = 32.0
K = 2.0  # drawn at twice the design resolution: 128 x 128 frames, about three delvers tall
OW, OH = int(W * K), int(H_ * K)

FUR = Mat([DEEP, SLATE, STEEL, ICE], 1, lit=0.52, mid=-0.02, hi=0.88, tex="fur")
FUR_FAR = Mat([DEEP, SLATE, STEEL, ICE], 1, lit=0.85, mid=0.2, tex="fur")
MANE = Mat([SLATE, STEEL, ICE, RIME, WHITE], 2, lit=0.58, mid=0.08, hi=0.86, deep=-0.45, tex="fur_fine")
FACE = Mat([INK, DEEP, SLATE, STEEL], 1, lit=0.62, mid=-0.05, tex="hide")
MUZZLE = Mat([DEEP, SLATE, STEEL, ICE], 2, lit=0.62, mid=0.05)
ICE_M = M["ice"].textured("ice")
FANG = Mat([ICE, RIME, WHITE], 2, lit=0.4, mid=-0.4)
CLAW = Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.4, mid=-0.3)
MOUTH = M["mouth"]


def crown(r: Rig, Hc, z, facing, P):
    """A circlet of ice on the brow and five spikes, the fourth broken off (cracked)."""
    tilt = P.get("crown", 0.0)  # >0 levels the crown forward (charge)
    scale = 1.0 - 0.3 * tilt if facing != "side" else 1.0
    broken = P.get("crown_broken", False)
    if facing == "side":
        r.capsule(ICE_M, Hc[0] - 4.0, Hc[1] - 3.6, Hc[0] + 3.2, Hc[1] - 4.4, 1.2, 1.2, z - 0.1, cast=False)
        spikes = [(-3.4, 6.0, -2.3), (-1.2, 9.0, -2.0), (1.0, 11.0, -1.75), (3.0, 7.0, -1.45)]
        for i, (u, ln, a) in enumerate(spikes):
            if broken and i in (1, 3):
                ln *= 0.45
            if i == 2 and not broken:
                ln *= 1.0
            base = (Hc[0] + u, Hc[1] - 4.4 - 0.15 * u)
            a2 = a + tilt * 0.9
            spine_blade(r, base, a2, ln * (0.75 if i == 3 else 1.0), z + i * 0.01, width=1.6, mat=ICE_M)
        return
    front = facing == "down"
    yb = Hc[1] - (4.6 if front else 3.4) + 2.6 * tilt
    if front:
        r.capsule(ICE_M, Hc[0] - 5.4, yb + 0.6, Hc[0] + 5.4, yb + 0.6, 1.25, 1.25, z - 0.1, cast=False)
    spikes = [(-5.0, 6.0, -0.75), (-2.6, 9.0, -0.35), (0.0, 12.0, 0.0), (2.6, 9.0, 0.35), (5.0, 6.0, 0.75)]
    for i, (u, ln, a) in enumerate(spikes):
        if i == 3:
            ln = 4.4  # the cracked one
        if broken and i in (0, 2):
            ln *= 0.4
        base = (Hc[0] + u, yb + abs(u) * 0.22)
        spine_blade(r, base, -math.pi / 2 + a, ln * scale, z + (0.02 * (2 - abs(i - 2))), width=1.7, mat=ICE_M)
    if front:
        r.dot(STEEL, Hc[0] + 3.4, yb - 2.6 * scale, z + 0.1)  # the crack in the broken spike


def claws(r: Rig, hand, ang, z, n=4, spread=0.42, length=3.4):
    for k in range(n):
        a = ang + (k - (n - 1) / 2) * spread
        base = polar(hand, a, 2.6)
        spine_blade(r, base, a, length, z, width=0.75, mat=CLAW)


def arm(r: Rig, shoulder, hand, bend, z, far=False, ice=True, claw_ang=None):
    # keep the fist and its claws (reaching 6 px) inside the 64 px frame
    hand = (min(max(hand[0], 9.5), W - 9.5), min(max(hand[1], 9.0), BASE - 6.5))
    mat = FUR_FAR if far else FUR
    el = ik(shoulder, hand, 11.0, 11.0, bend)
    g = r.group()
    r.limb(mat, [shoulder, el, hand], [5.6, 4.6, 4.0], z, grp=g, sep=not far)
    if ice:
        # ice grown over the forearm, spikes pointing back along it
        fa = math.atan2(el[1] - hand[1], el[0] - hand[0])
        for t, ln in ((0.35, 4.6), (0.62, 5.6)):
            p = (lerp(hand[0], el[0], t), lerp(hand[1], el[1], t))
            side = fa + (math.pi / 2 if bend > 0 else -math.pi / 2)
            base = polar(p, side, 3.2)
            spine_blade(r, base, (fa + side) / 2 if abs(fa - side) < math.pi else side, ln, z + 0.05, width=1.3,
                        mat=ICE_M)
    hm = FACE
    r.ellipse(hm, hand[0], hand[1], 4.0, 3.5, z + 0.1, grp=g, bias=-1 if far else 0)
    ca = claw_ang if claw_ang is not None else math.atan2(hand[1] - el[1], hand[0] - el[0])
    if not far:
        claws(r, hand, ca, z + 0.15)
    else:
        claws(r, hand, ca, z + 0.15, n=3)


def face_front(r: Rig, Hc, z, P):
    """Dark face, a paler muzzle, eyes glowing under a frost brow, two long fangs over the lip."""
    jaw = P.get("jaw", 0.0)
    r.ellipse(FACE, Hc[0], Hc[1] + 1.6, 6.2, 5.0, z)
    my = Hc[1] + 6.0  # the mouth line
    if jaw > 0:
        r.ellipse(FACE, Hc[0], my + 2.4 + 3.6 * jaw, 4.0, 1.8, z + 0.14)  # the lower jaw, dropped
        r.ellipse(MOUTH, Hc[0], my + 0.8 + 1.6 * jaw, 3.4, 1.0 + 2.4 * jaw, z + 0.15)
        for sx in (-1, 1):
            r.dot(WHITE, Hc[0] + sx * 1.4 - 0.5, my + 0.6 + 3.4 * jaw, z + 1.0)  # lower teeth
    r.ellipse(MUZZLE, Hc[0], Hc[1] + 4.2, 4.0, 2.8, z + 0.2)
    r.shaggy(MANE, Hc[0], Hc[1] - 2.0, 7.0, 2.2, z + 0.3, tufts=6, depth=0.35, a0=0.2, a1=2.94, phase=0.5)
    eyes = P.get("eyes", "open")
    ey = Hc[1] + 1.2
    zd = z + 1.0
    for sx in (-1, 1):
        ex = Hc[0] + sx * 3.0 - (1.0 if sx < 0 else 0.0)
        inner = ex + 1.25 if sx < 0 else ex - 0.25  # the end nearer the nose
        outer = ex - 0.25 if sx < 0 else ex + 1.25
        # a deep socket under a frost brow that slants down to the nose (half pixels are output pixels)
        r.line(INK, ex - 0.5, ey + 0.75, ex + 1.5, ey + 0.75, zd - 0.01)
        r.line(INK, outer, ey - 0.5, inner, ey - 0.25, zd - 0.01)
        r.line(RIME, outer - 0.5 * sx, ey - 1.0, inner, ey - 0.6, zd)
        if eyes == "open":
            r.line(WHITE, ex, ey, ex + 1.0, ey, zd)
            r.line(WHITE, ex, ey + 0.4, ex + 1.0, ey + 0.4, zd)
            r.dot(ICE, outer, ey + 0.4, zd + 0.01, size=1)
        elif eyes == "daze":
            r.dot(ICE, ex + 0.5, ey + 0.2, zd)
        else:
            r.line(INK, ex - 0.4, ey + 0.4, ex + 1.4, ey + 0.4, zd)
    r.dot(INK, Hc[0] - 1.0, Hc[1] + 3.0, zd, size=1)  # nostrils
    r.dot(INK, Hc[0] + 0.5, Hc[1] + 3.0, zd, size=1)
    r.line(RIME, Hc[0] - 1.0, Hc[1] + 2.5, Hc[0] + 0.5, Hc[1] + 2.5, zd)  # the lit ridge of the nose
    if jaw <= 0:
        r.line(INK, Hc[0] - 3.0, my + 0.4, Hc[0] - 1.5, my, zd)
        r.line(INK, Hc[0] - 1.5, my, Hc[0] + 1.5, my, zd)
        r.line(INK, Hc[0] + 1.5, my, Hc[0] + 3.0, my + 0.4, zd)
    for sx in (-1, 1):
        f0 = (Hc[0] + sx * 2.6, my - 1.0)
        spine_blade(r, f0, math.pi / 2 - sx * 0.05, 7.4 + jaw * 1.4, zd - 0.2, width=1.2, mat=FANG)


def hoarfang_frame(facing: str, P: dict) -> np.ndarray:
    r = Rig(W, H_, pivot=(CX, BASE), k=K)
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    r.sy = P.get("sy", 1.0)
    r.psy = P.get("psy", 1.0)
    bx, by = P.get("bx", 0.0), P.get("by", 0.0)
    hx, hy = P.get("hx", 0.0), P.get("hy", 0.0)
    lf, rf = P.get("lf", (0.0, 0.0)), P.get("rf", (0.0, 0.0))
    ph = P.get("mane", 0.0)
    if facing in ("down", "up"):
        front = facing == "down"
        B = (CX + bx, 42.0 + by)
        Hc = (CX + bx + hx, (24.6 if front else 23.6) + by + hy)
        # feet and legs
        for sx, f in ((-1, lf), (1, rf)):
            hip = (CX + bx * 0.6 + sx * 7.0, 51.0 + by * 0.8)
            foot = (CX + sx * 8.4 + f[0], BASE - 2.6 + f[1])
            g = r.group()
            r.capsule(FUR, *hip, foot[0], foot[1] - 2.0, 5.0, 4.3, 1.0, grp=g)
            r.ellipse(FACE, foot[0] + sx * 0.6, foot[1] + 0.6, 5.0, 2.2, 1.1, grp=g)
            if front:
                for k in (-1, 0, 1):
                    r.dot(WHITE, foot[0] + sx * 0.6 + k * 2.2, foot[1] + 2.4, 1.2)
        # torso and chest
        r.shaggy(FUR, *B, 12.6, 12.0, 2.0, tufts=10, depth=0.12, a0=0.25, a1=2.9, phase=0.3 + ph)
        marks = (((-5.0, -2.0), (4.6, -1.2), (-1.6, 4.0), (2.4, 3.2), (-7.6, 3.4), (7.8, 4.2), (0.2, 8.4))
                 if front else ((-6.0, -2.0), (5.6, -1.6), (-2.6, 3.0), (2.8, 2.4), (-8.0, 3.6), (8.2, 4.6), (0.0, 7.6)))
        for x, y in marks:
            r.line(SLATE, B[0] + x, B[1] + y, B[0] + x - 0.6, B[1] + y + 2.0, 2.1)
        if not front:
            for x, a, ln in ((-2.6, -1.85, 6.0), (2.6, -1.29, 6.0), (0.0, -1.57, 7.0)):
                spine_blade(r, (B[0] + x, B[1] - 2.0 + abs(x) * 0.6 + (4.0 if x == 0 else 0)), a, ln, 2.2,
                            width=1.6, mat=ICE_M)
        # arms: "ra" is his right (the cleave arm): viewer's left facing down, viewer's right facing up
        rs = -1 if front else 1
        ra = P.get("ra", (CX + bx + rs * 19.0, 53.0 + by * 0.5))
        la = P.get("la", (CX + bx - rs * 19.0, 53.0 + by * 0.5))
        sh_r = (CX + bx + rs * 13.0, 34.0 + by)
        sh_l = (CX + bx - rs * 13.0, 34.0 + by)
        bend = -1 if front else 1
        arm(r, sh_r, ra, rs * bend, P.get("rz", 3.0), claw_ang=P.get("rca"))
        arm(r, sh_l, la, -rs * bend, P.get("lz", 3.0), claw_ang=P.get("lca"))
        # massive shoulders under a mantle of frost fur
        for sx in (-1, 1):
            r.ellipse(FUR, B[0] + sx * 12.6, 33.4 + by, 6.2, 5.6, 3.5, grp=60)
        r.shaggy(MANE, CX + bx, 31.0 + by, 16.0, 5.0, 3.6, tufts=12, depth=0.28, a0=0.1, a1=3.04,
                 phase=0.5 + ph, sep=True)
        if front:
            # a lion's mane of frost around the head
            r.shaggy(MANE, Hc[0], Hc[1] + 3.0, 11.0, 9.6, 4.0, tufts=14, depth=0.16, a0=-0.2, a1=6.1,
                     phase=ph, sep=True)
            r.ellipse(FUR, Hc[0], Hc[1], 6.6, 6.0, 4.3)
            face_front(r, Hc, 4.6, P)
            crown(r, Hc, 5.8, facing, P)
        else:
            r.shaggy(MANE, Hc[0], Hc[1] + 2.6, 10.6, 10.4, 4.0, tufts=14, depth=0.18, a0=-0.2, a1=6.1,
                     phase=ph, sep=True)
            r.ellipse(MANE, Hc[0], Hc[1] - 0.4, 6.4, 5.6, 4.2)
            crown(r, Hc, 4.4, facing, P)
    else:  # side, facing right
        lean = P.get("lean", 0.0)
        B = (27.0 + bx, 42.0 + by)
        Hc = (45.0 + bx + hx, 28.6 + by + hy)
        for k, (f, z, mat) in enumerate(((lf, 0.5, FUR_FAR), (rf, 6.5, FUR))):
            hip = (B[0] + (-3.4 if k == 0 else 3.4), 51.0 + by * 0.8)
            foot = ((23.0 if k == 0 else 33.0) + f[0], BASE - 2.6 + f[1])
            g = r.group()
            r.capsule(mat, *hip, foot[0], foot[1] - 2.0, 5.2, 4.4, z, grp=g)
            r.ellipse(FACE, foot[0] + 1.8, foot[1] + 0.6, 5.4, 2.2, z + 0.1, grp=g, bias=-1 if k == 0 else 0)
            if k:
                r.dot(WHITE, foot[0] + 7.0, foot[1] + 1.6, z + 0.2)
                r.dot(WHITE, foot[0] + 6.4, foot[1] + 2.4, z + 0.2)
        la = P.get("la", (37.0 + bx, 57.0 + by * 0.5))
        arm(r, (B[0] + 4.0, 34.0 + by), la, 1, 0.8, far=True, ice=False, claw_ang=P.get("lca"))
        r.shaggy(FUR, *B, 12.4, 11.6, 2.0, a=-0.25 + lean, tufts=10, depth=0.12, a0=0.3, a1=2.7, phase=0.2 + ph)
        for x, y in ((-6.0, -1.0), (-1.6, 3.6), (-8.0, 4.4), (3.0, 6.4), (-3.8, 8.0)):
            r.line(SLATE, B[0] + x, B[1] + y, B[0] + x - 0.6, B[1] + y + 2.0, 2.1)
        # the hump: shoulder mass under the mane, ice along the spine
        r.ellipse(FUR, B[0] + 7.0, 33.6 + by, 8.4, 7.0, 2.2, a=-0.2 + lean)
        r.shaggy(MANE, B[0] + 6.0, 30.0 + by, 9.4, 5.6, 3.6, a=-0.35 + lean, tufts=8, depth=0.3, a0=0.2, a1=2.6,
                 phase=0.4 + ph, sep=True)
        for x, y, a, ln in ((-4.0, 28.6, -2.45, 5.6), (0.4, 26.2, -2.2, 7.0), (4.8, 24.8, -1.95, 6.2)):
            spine_blade(r, (B[0] + x + 6.0, y + by + 1.0), a, ln, 3.65, width=1.6, mat=ICE_M)
        # head: mane behind, skull, long muzzle, jaw
        jaw = P.get("jaw", 0.0)
        r.shaggy(MANE, Hc[0] - 2.4, Hc[1] + 2.4, 8.2, 9.4, 4.0, tufts=10, depth=0.2, a0=1.2, a1=5.4, phase=ph,
                 sep=True)
        r.ellipse(FUR, *Hc, 5.6, 5.4, 4.3)
        jw0 = (Hc[0] + 1.0, Hc[1] + 5.4)
        jw1 = polar(jw0, 0.2 + 0.55 * jaw, 7.4)
        r.capsule(FACE, *jw0, *jw1, 2.6, 1.8, 4.45)  # lower jaw
        if jaw > 0:
            r.capsule(MOUTH, Hc[0] + 2.4, Hc[1] + 4.4, jw1[0] - 0.6, (jw1[1] + Hc[1] + 3.6) / 2, 1.8, 1.2, 4.44)
        r.capsule(FACE, Hc[0] + 1.6, Hc[1] + 1.8, Hc[0] + 8.6, Hc[1] + 3.0, 4.0, 3.0, 4.5)  # muzzle
        r.capsule(MUZZLE, Hc[0] + 3.4, Hc[1] + 0.6, Hc[0] + 8.4, Hc[1] + 1.8, 1.6, 1.2, 4.55)  # its lit ridge
        r.shaggy(MANE, Hc[0] + 0.4, Hc[1] - 2.2, 5.0, 2.2, 4.6, tufts=4, depth=0.35, a0=0.1, a1=1.9, phase=0.3)
        eyes = P.get("eyes", "open")
        r.line(INK, Hc[0] + 2.2, Hc[1] + 0.55, Hc[0] + 4.0, Hc[1] + 0.55, 5.99)  # the socket
        r.line(RIME, Hc[0] + 1.8, Hc[1] - 1.2, Hc[0] + 4.2, Hc[1] - 0.8, 6.0)  # the frost brow
        r.line(INK, Hc[0] + 2.0, Hc[1] - 0.7, Hc[0] + 4.0, Hc[1] - 0.4, 5.99)
        if eyes == "open":
            r.line(WHITE, Hc[0] + 2.6, Hc[1] - 0.2, Hc[0] + 3.6, Hc[1] - 0.2, 6.0)
            r.line(WHITE, Hc[0] + 2.6, Hc[1] + 0.2, Hc[0] + 3.6, Hc[1] + 0.2, 6.0)
            r.dot(ICE, Hc[0] + 2.2, Hc[1] + 0.2, 6.01, size=1)
        elif eyes == "daze":
            r.dot(ICE, Hc[0] + 3.0, Hc[1] - 0.2, 6.0)
        else:
            r.line(INK, Hc[0] + 2.2, Hc[1] + 0.2, Hc[0] + 4.0, Hc[1] + 0.2, 6.0)
        r.dot(INK, Hc[0] + 10.2, Hc[1] + 1.4, 6.0)  # nose
        r.line(RIME, Hc[0] + 9.0, Hc[1] + 0.4, Hc[0] + 10.4, Hc[1] + 0.6, 6.0)  # its wet glint
        spine_blade(r, (Hc[0] + 7.0, Hc[1] + 4.4), math.pi / 2 - 0.1, 7.4 + jaw * 1.2, 5.0, width=1.25, mat=FANG)
        crown(r, Hc, 5.2, "side", P)
        ra = P.get("ra", (48.0 + bx, 56.0 + by * 0.5))
        arm(r, (B[0] + 9.0, 35.0 + by), ra, 1, P.get("rz", 7.0), claw_ang=P.get("rca"))
        r.ellipse(FUR, B[0] + 9.6, 34.6 + by, 5.6, 5.2, P.get("rz", 7.0) + 0.2, a=0.3)  # near shoulder cap
    return r.render()


# ---------------------------------------------------------------- the fallen body (built with bosskit)
_FALLEN = None


def hoarfang_fallen(P: dict) -> np.ndarray:
    """Hoarfang lying face down across the frame, posed as a real skeleton with bosskit: legs out
    behind, arms sprawled ahead, the ice spines of his back standing up, the crown cracked."""
    global _FALLEN
    if _FALLEN is None:
        from bosskit import B_ARM, B_HEAD, B_LEG, B_TORSO, Boss, Spec

        class _Fallen(Boss):
            W, H, base, cx = W, H_, BASE, CX
            K = K
            spec = Spec(hip=14.0, hip_u=7.0, thigh=8.0, shin=7.6, foot_u=8.0, chest_v=12.0, sh_v=17.0, sh_u=13.0,
                        neck_v=19.0, head_v=4.2, upper=11.0, fore=11.0, r_thigh=5.0, r_knee=4.4, r_ankle=4.0,
                        r_upper=5.6, r_elbow=4.6, r_wrist=4.0, r_hand=4.0, foot=(5.0, 2.2, 5.4))

            def draw(self, F):
                P_ = F.P
                for side in ("r", "l"):
                    F.leg(side, FUR, boot=FACE)
                F.shag(FUR, F.tp((0, 7.0, 1.0)), F.axes("t", 11.6, 8.0, 10.0), B_TORSO, tufts=10, depth=0.12)
                F.shag(FUR, F.tp((0, 13.0, 0.0)), F.axes("t", 13.0, 7.0, 9.6), B_TORSO + 0.1, tufts=10, depth=0.12)
                for u, ln in ((-3.0, 6.0), (0.0, 7.0), (3.0, 6.0), (-1.5, 5.0), (1.5, 5.0)):
                    v = 16.0 if abs(u) > 2 else (12.0 if abs(u) > 1 else 17.0)
                    F.blade(ICE_M, F.tp((u, v, -8.0)), F.tn((u * 0.1, 0.4, -1.0)), ln, 1.6, B_TORSO + 0.3)
                for side in ("r", "l"):
                    F.arm(side, FUR, hand_mat=FACE)
                    h = F.sk["hand_" + side]
                    d = norm3(sub3(h, F.sk["el_" + side]))
                    for k in (-1, 0, 1):
                        F.blade(CLAW, add3(h, (k * 1.6, 0.0, 0.0)), add3(d, (k * 0.3, 0.0, 0.0)), 3.4, 0.75, B_ARM + 0.2)
                F.shag(MANE, F.tp((0, 17.0, -1.0)), F.axes("t", 14.0, 5.0, 8.4), B_ARM + 0.6, tufts=12, depth=0.25)
                nf = F.hn((0, 0, 1))
                F.shag(MANE, F.hp((0, 0.4, -1.0)), F.axes("h", 8.0, 7.0, 7.0), B_HEAD - 0.2, tufts=12, depth=0.2)
                F.ell(FUR, F.hp((0, 0, 0)), F.axes("h", 6.0, 5.6, 6.0), B_HEAD)
                F.ell(FACE, F.hp((0, -1.0, 4.6)), F.axes("h", 4.2, 3.2, 4.0), B_HEAD + 0.1)
                F.ell(MUZZLE, F.hp((0, 0.4, 5.6)), F.axes("h", 2.8, 1.6, 2.6), B_HEAD + 0.15)
                for sx in (-1, 1):
                    F.blade(FANG, F.hp((sx * 2.4, -2.6, 6.2)), F.hn((sx * 0.05, -1.0, 0.25)), 6.6, 1.2, B_HEAD + 0.3)
                    F.line(INK, F.hp((sx * 2.0, 1.6, 5.0)), F.hp((sx * 3.4, 1.4, 4.6)), B_HEAD + 0.35, n=nf, th=-0.3)
                for k, (u, ln) in enumerate(((-4.6, 5.0), (-2.4, 7.0), (0.0, 9.0), (2.4, 3.6), (4.6, 4.0))):
                    if P_.get("crown_broken") and k in (0, 2):
                        ln *= 0.45
                    F.blade(ICE_M, F.hp((u, 4.6, -0.5)), F.hn((u * 0.1, 1.0, -0.2)), ln, 1.6, B_HEAD + 0.2)
                if P_.get("settle"):  # the broken crown spike lying on the floor beside him
                    hd = F.sk["head"]
                    F.blade(ICE_M, (hd[0] + 7.0, 1.0, hd[2] + 3.0), (0.8, 0.0, 0.6), 4.0, 1.4, B_LEG)

        _FALLEN = _Fallen()
    return _FALLEN.fitted("down", P)


def add3(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub3(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def norm3(a):
    n = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]) or 1.0
    return (a[0] / n, a[1] / n, a[2] / n)


# ---------------------------------------------------------------- poses
def _walk_down():
    lifts = [(-2.2, 0), (-1.0, 0), (0, 0), (0, -2.2), (0, -1.0), (0, 0)]
    out = []
    for i, (l, rr) in enumerate(lifts):
        sway = [-1.0, -0.6, 0.0, 1.0, 0.6, 0.0][i]
        bob = [0.8, 0.0, 0.6, 0.8, 0.0, 0.6][i]
        swing = [2.0, 1.0, 0.0, -2.0, -1.0, 0.0][i]
        out.append(dict(lf=(0, l), rf=(0, rr), bx=sway, by=bob, mane=i / 6,
                        ra=(CX + sway - 19.0, 52.0 + swing), la=(CX + sway + 19.0, 52.0 - swing)))
    return out


def _walk_side():
    near = [(4.0, 0), (2.0, -2.2), (-1.0, -2.2), (-4.0, 0), (-2.0, 0), (1.0, 0)]
    far = [(-4.0, 0), (-2.0, 0), (1.0, 0), (4.0, 0), (2.0, -2.2), (-1.0, -2.2)]
    out = []
    for i in range(6):
        bob = [0.8, 0.0, -0.4, 0.8, 0.0, -0.4][i]
        sw = [-3.0, -1.6, 0.6, 3.0, 1.6, -0.6][i]
        out.append(dict(rf=near[i], lf=far[i], by=bob, mane=i / 6, ra=(46.0 + sw, 56.0), la=(35.0 - sw, 56.0)))
    return out


def poses(anim: str, facing: str):
    d, s = facing == "down", facing == "side"
    if anim == "idle":
        return [dict(by=b, mane=m, ra=None, la=None) for b, m in ((0.0, 0.0), (0.6, 0.25), (1.0, 0.5), (0.6, 0.75))]
    if anim == "walk":
        if s:
            return _walk_side()
        out = _walk_down()
        if not d:  # from behind the right arm is on the viewer's right
            for P in out:
                P["ra"], P["la"] = P["la"], P["ra"]
        return out
    if anim == "cleave":
        if d:
            return [dict(bx=-2.0, by=0.6, hx=-1.2, jaw=0.5, ra=(10.0, 8.0), la=(50.0, 46.0), lf=(-1.0, 0), rf=(1.0, 0),
                         rca=-2.2),
                    dict(bx=-1.0, by=0.4, jaw=0.8, ra=(15.0, 15.0), la=(50.0, 48.0), rca=-1.4),
                    dict(bx=1.0, by=1.4, hy=1.0, jaw=1.0, ra=(24.0, 58.0), rz=8.0, la=(52.0, 50.0), rca=1.2),
                    dict(bx=2.0, by=1.6, hy=1.0, jaw=0.6, ra=(45.0, 58.0), rz=8.0, la=(54.0, 46.0), rca=0.2),
                    dict(bx=1.6, by=1.2, hy=0.6, jaw=0.3, ra=(48.0, 55.0), rz=8.0, la=(54.0, 48.0), rca=0.4),
                    dict(bx=0.6, by=0.4, ra=(18.0, 50.0), la=(50.0, 52.0))]
        if s:
            return [dict(bx=-2.6, by=0.6, hx=-1.4, hy=-1.0, lean=-0.12, jaw=0.5, ra=(22.0, 8.0), la=(44.0, 54.0),
                         rf=(2.0, 0), lf=(-2.0, 0), rca=-2.4),
                    dict(bx=-1.2, by=0.4, jaw=0.8, ra=(36.0, 9.0), la=(42.0, 54.0), rca=-0.8),
                    dict(bx=2.0, by=1.4, hx=1.0, hy=1.0, lean=0.1, jaw=1.0, ra=(60.0, 42.0), la=(38.0, 54.0),
                         rf=(3.0, 0), lf=(-2.0, 0), rca=0.4),
                    dict(bx=2.4, by=1.8, hx=1.0, hy=1.4, lean=0.12, jaw=0.6, ra=(56.0, 58.0), la=(38.0, 55.0),
                         rf=(3.0, 0), lf=(-2.0, 0), rca=1.0),
                    dict(bx=2.0, by=1.4, hx=0.8, hy=1.0, lean=0.1, jaw=0.3, ra=(54.0, 58.0), la=(38.0, 55.0),
                         rf=(3.0, 0), lf=(-2.0, 0), rca=1.0),
                    dict(bx=0.6, by=0.4, ra=(48.0, 55.0), la=(36.0, 56.0))]
        return [dict(bx=2.0, by=0.6, ra=(55.0, 8.0), la=(14.0, 46.0), lf=(-1.0, 0), rf=(1.0, 0), rca=-1.0),
                dict(bx=1.0, by=0.4, ra=(50.0, 12.0), la=(14.0, 48.0), rca=-1.4),
                dict(bx=-1.0, by=1.2, hy=-0.6, ra=(38.0, 8.0), rz=1.5, la=(12.0, 50.0), rca=-1.8),
                dict(bx=-2.0, by=1.4, hy=-0.6, ra=(14.0, 16.0), rz=1.5, la=(10.0, 46.0), rca=-2.6),
                dict(bx=-1.6, by=1.2, ra=(13.0, 20.0), rz=1.5, la=(10.0, 48.0), rca=-2.6),
                dict(bx=-0.6, by=0.4, ra=(48.0, 50.0), la=(14.0, 52.0))]
    if anim == "charge":
        if d:
            return [dict(by=4.0, hy=5.0, crown=1.0, jaw=0.4, ra=(18.0, 58.0), la=(46.0, 58.0), lf=(-1.0, 0),
                         rf=(1.0, -1.6), rca=1.6, lca=1.6),
                    dict(by=3.0, hy=4.4, crown=1.0, jaw=0.6, ra=(16.0, 54.0), la=(48.0, 49.0), lf=(0, -2.4), mane=0.3),
                    dict(by=2.4, hy=4.0, crown=1.0, jaw=0.6, ra=(18.0, 49.0), la=(46.0, 55.0), rf=(0, -2.4), mane=0.6),
                    dict(by=3.2, hy=4.6, crown=1.0, jaw=0.6, ra=(15.0, 55.0), la=(49.0, 53.0), lf=(0, -1.4),
                         mane=0.9)]
        if s:
            return [dict(bx=1.0, by=4.4, hx=3.0, hy=6.0, lean=0.18, crown=1.0, jaw=0.4, ra=(50.0, 59.0),
                         la=(42.0, 59.0), rf=(2.0, 0), lf=(-4.0, 0), rca=0.6),
                    dict(bx=3.0, by=3.0, hx=3.4, hy=5.0, lean=0.22, crown=1.0, jaw=0.6, ra=(60.0, 50.0),
                         la=(52.0, 54.0), rf=(-2.0, -3.0), lf=(-7.0, -1.0), mane=0.3, rca=0.2),
                    dict(bx=3.4, by=2.4, hx=3.4, hy=4.6, lean=0.22, crown=1.0, jaw=0.6, ra=(52.0, 58.0),
                         la=(58.0, 56.0), rf=(4.0, 0), lf=(-2.0, -2.4), mane=0.6, rca=0.6),
                    dict(bx=3.0, by=3.2, hx=3.6, hy=5.2, lean=0.22, crown=1.0, jaw=0.6, ra=(58.0, 54.0),
                         la=(48.0, 58.0), rf=(1.0, -2.6), lf=(-6.0, 0), mane=0.9, rca=0.3)]
        # from behind: crouched on its knuckles, hands planted ahead of it (hidden behind the bulk)
        return [dict(by=3.6, hy=4.0, crown=1.0, ra=(46.0, 47.0), la=(18.0, 47.0), lf=(-1.0, -1.6), rf=(1.0, 0),
                     rz=1.5, lz=1.5, rca=-1.2, lca=-1.9),
                dict(by=2.6, hy=3.2, crown=1.0, ra=(47.0, 44.0), la=(18.0, 49.0), lf=(0, -3.0), rz=1.5, lz=1.5,
                     mane=0.3, rca=-1.2, lca=-1.9),
                dict(by=2.0, hy=3.0, crown=1.0, ra=(46.0, 49.0), la=(17.0, 44.0), rf=(0, -3.0), rz=1.5, lz=1.5,
                     mane=0.6, rca=-1.2, lca=-1.9),
                dict(by=2.8, hy=3.6, crown=1.0, ra=(48.0, 46.0), la=(16.0, 47.0), lf=(0, -2.0), rz=1.5, lz=1.5,
                     mane=0.9, rca=-1.2, lca=-1.9)]
    if anim == "icefall":
        return [dict(by=-1.6, hy=-1.4, jaw=0.6, ra=(27.0, 9.5), la=(37.0, 9.5), rca=-1.57, lca=-1.57),
                dict(by=-2.2, hy=-1.8, jaw=0.8, ra=(28.0, 9.5), la=(36.0, 9.5), rca=-1.57, lca=-1.57, mane=0.3),
                dict(by=4.0, hy=3.0, jaw=0.6, ra=(22.0, 59.0), la=(42.0, 59.0), rz=8.0, lz=8.0, lf=(-1.4, 0),
                     rf=(1.4, 0), rca=1.57, lca=1.57),
                dict(by=3.4, hy=2.4, jaw=0.2, ra=(22.0, 59.0), la=(42.0, 59.0), rz=8.0, lz=8.0, lf=(-1.4, 0),
                     rf=(1.4, 0), rca=1.57, lca=1.57)]
    if anim == "howl":
        return [dict(by=4.0, hy=-1.0, jaw=0.8, ra=(9.5, 56.0), la=(54.5, 56.0), rca=2.6, lca=0.5, lf=(-1.6, 0),
                     rf=(1.6, 0)),
                dict(by=0.0, hy=-2.0, jaw=0.5, ra=(5.0, 35.0), la=(59.0, 35.0), rca=-2.8, lca=-0.3),
                dict(by=-0.4, hy=-2.6, jaw=1.0, ra=(6.0, 46.0), la=(58.0, 46.0), rca=2.8, lca=0.3),
                dict(bx=1.0, by=-0.4, hy=-2.6, jaw=1.0, ra=(7.0, 46.0), la=(59.0, 46.0), rca=2.8, lca=0.3, mane=0.3),
                dict(bx=-1.0, by=-0.4, hy=-2.6, jaw=1.0, ra=(5.0, 46.0), la=(57.0, 46.0), rca=2.8, lca=0.3,
                     mane=0.6),
                dict(by=0.4, jaw=0.3, ra=(12.0, 52.0), la=(52.0, 52.0))]
    if anim == "stagger":
        return [dict(rot=0.08, bx=1.6, by=4.2, hx=3.0, hy=5.0, eyes="daze", jaw=0.3, ra=(17.0, 61.0),
                     la=(49.0, 58.0), lf=(-1.0, 0), rf=(1.6, 0)),
                dict(rot=-0.06, bx=-1.0, by=3.6, hx=-2.4, hy=4.4, eyes="daze", jaw=0.2, ra=(15.0, 58.0),
                     la=(47.0, 61.0), lf=(-1.6, 0), rf=(1.0, 0), mane=0.4)]
    if anim == "death":
        return [dict(bx=-1.0, hy=-2.0, jaw=1.0, ra=(6.0, 34.0), la=(58.0, 34.0), rca=3.0, lca=0.0),
                dict(by=2.4, hy=1.0, jaw=0.6, ra=(10.0, 50.0), la=(54.0, 50.0)),
                dict(by=5.0, hy=2.0, jaw=0.4, ra=(14.0, 60.0), la=(50.0, 59.0), lf=(0, -1.0)),
                dict(by=8.0, hy=3.4, jaw=0.2, eyes="daze", ra=(16.0, 61.0), la=(48.0, 61.0), off=(0.0, -1.0)),
                dict(fallen=dict(lean=0.95, drop=9.0, yaw=-0.5, rf=(8.0, 0.0, -8.0), lf=(-8.0, 0.0, -7.0),
                                 rh=(14.0, 4.0, 15.0), lh=(-13.0, 4.0, 15.0), autofit=True)),
                dict(fallen=dict(lean=1.3, drop=10.6, yaw=-1.0, rf=(8.0, 0.6, -13.0), lf=(-8.0, 0.6, -12.0),
                                 rh=(16.0, 2.0, 14.0), lh=(-12.0, 2.0, 19.0), autofit=True)),
                dict(fallen=dict(lean=1.5, drop=11.0, yaw=-1.35, rf=(8.0, 0.8, -14.0), lf=(-8.0, 0.8, -13.0),
                                 rh=(17.0, 2.0, 10.0), lh=(-11.0, 2.0, 21.0), hyaw=-0.7, autofit=True,
                                 crown_broken=True)),
                dict(fallen=dict(lean=1.52, drop=11.2, yaw=-1.35, rf=(8.0, 0.8, -14.5), lf=(-8.0, 0.8, -13.0),
                                 rh=(17.5, 1.8, 10.0), lh=(-11.0, 1.8, 21.5), hyaw=-0.8, autofit=True,
                                 crown_broken=True, settle=True))]
    raise KeyError(anim)


ANIMS = [  # name, rows, fps, loop
    ("idle", 3, 6, True), ("walk", 3, 8, True), ("cleave", 3, 10, False), ("charge", 3, 10, False),
    ("icefall", 1, 8, False), ("howl", 1, 8, False), ("stagger", 1, 6, True), ("death", 1, 8, False),
]
ROWS3 = ("down", "side", "up")


def strip_for(anim: str, nrows: int) -> np.ndarray:
    facings = ROWS3 if nrows == 3 else ("down",)
    out = []
    for f in facings:
        frames = []
        for P in poses(anim, f):
            P = {k: v for k, v in P.items() if v is not None}
            frames.append(hoarfang_fallen(P["fallen"]) if "fallen" in P else hoarfang_frame(f, P))
        out.append(style.strip(frames))
    return style.rows(out)


def review_strips(creature="hoarfang"):
    return [(a, strip_for(a, n)) for a, n, _, _ in ANIMS]


def build() -> None:
    import monsters
    from sheet import BG_SNOW, Sheet

    fam = style.Family("boss")
    sheet = Sheet("boss", width=2200)
    built = {}
    sheet.title(f"Hoarfang the Tyrant  {OW}x{OH}")
    for anim, nrows, fps, loop in ANIMS:
        img = strip_for(anim, nrows)
        n = img.shape[1] // OW
        monsters.check_reserved(img, f"hoarfang_{anim}")
        monsters.check_edges(img, OW, OH, f"hoarfang_{anim}")
        fam.sheet(img, "boss", f"hoarfang_{anim}", (OW, OH), n, rows=nrows, fps=fps, loop=loop,
                  pivot=(OW // 2, int(BASE * K) - 1))
        built[anim] = img
        sheet.add(img, f"hoarfang_{anim}", k=2)
        sheet.add(img, "on snow", k=2, bg=BG_SNOW)
    sheet.title("every strip at 1x")
    for anim, _, _, _ in ANIMS:
        sheet.add(built[anim], anim, k=1, gap=8)
        sheet.add(built[anim], "snow", k=1, bg=BG_SNOW, gap=16)
    # attacks told apart: the held first frame of each, side by side
    sheet.title("the four attacks, held first frame (down, side, up): cleave, charge, icefall, howl")
    held = []
    for anim in ("cleave", "charge"):
        for r_ in range(3):
            held.append(built[anim][r_ * OH:(r_ + 1) * OH, 0:OW])
    held.append(built["icefall"][:, 0:OW])
    held.append(built["howl"][:, 2 * OW:3 * OW])
    row = style.strip(held)
    sheet.add(row, None, k=1)
    sheet.add(monsters.silhouette(row), None, k=1, bg=BG_SNOW)
    # size line-up with a delver-sized figure and the monsters
    sheet.title("size line-up: a delver (human vanguard), goblin, slinger, razorhound, yeti, Hoarfang (pivots aligned)")
    from bosskit import lineup_refs
    items = lineup_refs()[:1]
    for cid in monsters.CREATURES:
        fn, ps, _ = monsters.CREATURES[cid]
        w, h, py = monsters.SIZES[cid]
        items.append((fn("down", {k: v for k, v in ps("idle", "down")[0].items() if v is not None}), py))
    for f in ("down", "side", "up"):
        items.append((built["idle"][ROWS3.index(f) * OH:(ROWS3.index(f) + 1) * OH, 0:OW], int(BASE * K) - 1))
    for bg in (style.DEEP, BG_SNOW):
        sheet.add(monsters.lineup(items, bg, k=2), None, k=1)
    sheet.newline()
    for bg in (style.DEEP, BG_SNOW):
        sheet.add(monsters.lineup(items, bg, k=1), None, k=1)
    fam.write()
    print(sheet.save())
    sheet.name = "boss_hoarfang"  # the per-creature sheet: Hoarfang is the family's only creature
    print(sheet.save())
