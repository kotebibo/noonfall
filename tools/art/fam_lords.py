"""The floor lords: Morrowgrim, Old Hollowmaw, Vhal, the Curator, the Mute Sovereign, Leagueswallow,
Nightfather and the Dawnkeeper. 128 x 128 frames.

    python tools/art/build_all.py fam_lords
    python tools/art/fam_lords.py morrowgrim     # some lords only (merges the manifest fragment)

Writes game/assets/sprites/boss/<id>_<anim>.png, effects as fx/<id>_<effect>.png, the fragment
tools/art/manifests/fam_lords.json and one sheet per lord, tools/art/sheets/boss_<id>.png.

Built with bosskit like the wardens: every lord is posed once in 3D and projected into the down,
side and up rows. Lords are designed at warden scale and drawn at twice that (scale 2), so their
outline stays one pixel while their surfaces carry twice the detail. Rows are down, side (facing
right), up; one-row strips face down. Every attack starts on its held wind-up, and a death ends
lying down.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import pixel  # noqa: E402
import style  # noqa: E402
from bosskit import (B_ARM, B_HEAD, B_LEG, B_TORSO, B_WEAP, MAT, Boss, Fr, Spec, add, cross, ik3, idle_poses,  # noqa: E402
                     lerp3, mul, norm, perp_to, rot_t, run_group, show_face, sub, walk_poses)
from fam_wardens import _Mini, cape, dissolve, two_hand  # noqa: E402
from monsters import Mat  # noqa: E402
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE,  # noqa: E402
                   RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

TAU = 2 * math.pi


class Lord(Boss):
    W = H = 128
    cx = 64.0
    base = 118.0
    S = 2.0  # drawn at twice warden scale

    def frame(self, facing, P):
        P = dict(P)
        P["scale"] = P.get("scale", 1.0) * self.S
        img = Boss.frame(self, facing, P)
        k = P.get("dissolve", 0.0)
        return dissolve(img, k) if k else img


# ================================================================ Morrowgrim
GRIMFUR = Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.74, mid=0.14, hi=0.97, deep=-0.45)
GRIMFUR_D = Mat([INK, INK, DEEP, SLATE], 2, lit=0.8, mid=0.0)
SMOKE_A = Mat([DEEP, SOUL_DARK, SOUL_LIGHT], 1, lit=0.3, mid=-0.4)  # the lit violet tongues
SMOKE_B = Mat([INK, DEEP, SOUL_DARK], 1, lit=0.3, mid=-0.4)  # the deep ones behind them
SMOKE = SMOKE_A
MASK = Mat([SLATE, IRON, RIME, WHITE], 2, lit=0.58, mid=-0.05, hi=0.9)
CLAWS = Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.4, mid=-0.3)


def flame(F: Fr, pts3, width, mat, z, wavy=0.0, ph=0.0):
    """A tongue of smoke along a 3D centre line: projected, then given a width that tapers to a point,
    with its edges wavering. Drawn flat-banded like a blade, so it reads as flame, not as a lump."""
    p2 = [F.xy(q) for q in pts3]
    n = len(p2)
    left, right = [], []
    for i, (x, y) in enumerate(p2):
        x0, y0 = p2[max(0, i - 1)]
        x1, y1 = p2[min(n - 1, i + 1)]
        dx, dy = x1 - x0, y1 - y0
        L = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / L, dx / L
        t = i / (n - 1)
        w = width * F.s * (1.0 - t) ** 0.8 * (1.0 + wavy * math.sin(TAU * (ph + t * 1.3)))
        left.append((x + nx * w, y + ny * w))
        right.append((x - nx * w * 0.8, y - ny * w * 0.8))
    poly = left + [p2[-1]] + list(reversed(right))
    F.r.poly(mat, poly, z, mode="edge", cast=False)


class Morrowgrim(Lord):
    id = "morrowgrim"
    title = "Morrowgrim, lord of fear (floor 1)"
    home = DEEP
    home_name = "caves"
    spec = None
    S = 2.0
    base = 106.0  # the pivot sits between the four paws, so the fore and hind paws both fit
    anims = [("idle", 3, 5, True), ("walk", 3, 8, True), ("rake", 3, 10, False), ("lope", 3, 10, False),
             ("dread_howl", 3, 8, False), ("shroud", 3, 6, False), ("rise", 1, 8, False), ("stagger", 1, 6, True),
             ("death", 1, 8, False)]
    attacks = ["rake", "lope", "dread_howl", "shroud"]

    FP, BP = (10.0, 0.0, 13.0), (6.5, 0.0, -11.0)  # resting paws (right side; the left mirrors u)

    def draw(self, F: Fr):
        P = F.P
        pitch, drop, roll = P.get("pitch", 0.0), P.get("drop", 0.0), P.get("roll", 0.0)
        root = P.get("root", (0.0, 0.0))
        piv = (root[0], 17.5 - drop, -9.0 + root[1])

        def T(q):  # body frame -> body space: pitch (front up) about the haunch, then roll
            q = (q[0], q[1] - 17.5, q[2] + 9.0)
            return add(piv, rot_t(q, 0.0, -pitch, roll))

        def Tn(n):
            return rot_t(n, 0.0, -pitch, roll)

        ph = P.get("ph", 0.0)
        mane = P.get("mane", 0.0)
        R, U, Fw = Tn((1, 0, 0)), Tn((0, 1, 0)), Tn((0, 0, 1))
        # long forelegs (it stands high at the shoulder), short crooked hind legs
        legs = {"fr": ((7.5, 25.0, 8.5), (10.0, 0.0, 13.0), 13.8, 13.4, (0, 0, -1)),
                "fl": ((-7.5, 25.0, 8.5), (-10.0, 0.0, 13.0), 13.8, 13.4, (0, 0, -1)),
                "br": ((5.5, 17.0, -10.0), (6.5, 0.0, -11.0), 9.6, 10.0, (0, 0, 1)),
                "bl": ((-5.5, 17.0, -10.0), (-6.5, 0.0, -11.0), 9.6, 10.0, (0, 0, 1))}
        zc = F.z(T((0, 20, 0)))
        for key, (top, paw0, l1, l2, pole) in legs.items():
            top3 = T(top)
            paw = P.get(key, add(paw0, (root[0], 0.0, root[1])))
            knee, paw = ik3(top3, add(paw, (0.0, 1.8, 0.0)), l1, l2, Tn(pole) if key[0] == "f" else pole)
            g = F.r.group()
            lv = -1 if F.z(top3) < zc - 2.0 else 0
            F.cap(GRIMFUR, top3, knee, 3.6 if key[0] == "f" else 4.2, 2.2, B_LEG, grp=g, bias=lv)
            F.cap(GRIMFUR, knee, paw, 2.2, 1.7, B_LEG, grp=g, bias=lv)
            F.ell(GRIMFUR_D, add(paw, (0.0, -0.4, 1.0)), [((1, 0, 0), 2.4), ((0, 1, 0), 1.4), ((0, 0, 1), 3.0)],
                  B_LEG + 0.1, grp=g)
            if key[0] == "f":  # long pale claws on the forepaws: the Rake
                cl = P.get("claw_" + key, (0.0, -0.3, 1.0))
                for k in (-1, 0, 1):
                    F.blade(CLAWS, add(paw, (k * 1.2, 0.0, 2.0)), add(cl, (k * 0.25, 0.0, 0.0)), 4.8, 0.75, B_LEG + 0.2)
        # gaunt body sloping from a high, hunched shoulder down to a low haunch
        F.ell(GRIMFUR, T((0, 18.0, -9.0)), [(R, 6.0), (U, 6.2), (Fw, 6.4)], 0.0)
        F.ell(GRIMFUR, T((0, 20.0, -1.0)), [(R, 4.4), (U, 4.6), (Fw, 7.0)], 0.1)
        F.ell(GRIMFUR, T((0, 24.5, 7.5)), [(R, 9.4), (U, 8.2), (Fw, 6.8)], 0.2)
        F.ell(GRIMFUR, T((0, 30.0, 4.5)), [(R, 8.4), (U, 4.6), (Fw, 6.6)], 0.25)  # the hump
        for sx in (-1, 1):  # bony shoulder blades jutting either side of the hump
            F.ell(GRIMFUR, T((sx * 6.6, 28.6, 8.0)), [(R, 3.4), (U, 4.4), (Fw, 4.0)], 0.3)
        n_side = (lambda sx: Tn((sx * 0.8, -0.1, 0.5)))
        for (u, v, f) in ((-4.6, 22.0, 9.0), (4.6, 22.0, 9.0), (-4.2, 19.6, 7.0), (4.2, 19.6, 7.0),
                          (-3.6, 17.6, 5.0), (3.6, 17.6, 5.0)):  # ribs showing through the hide
            F.line(INK, T((u, v, f)), T((u * 1.45, v + 3.4, f - 1.2)), 0.6, n=n_side(math.copysign(1, u)))
        F.line(INK, T((0, 33.5, 6.0)), T((0, 21.0, -10.0)), 0.6, n=U)  # the spine ridge
        # smoke: tongues rising off the spine and blowing back, two violets and deep; wisps break free
        self.smoke(F, T, Tn, ph, mane)
        # a long neck hanging forward and low, and the skull
        hp_, hy = P.get("hpitch", 0.0), P.get("hyaw", 0.0)
        neck0 = T((0, 28.5, 10.0))
        hrot = (hy, -pitch + 0.35 + hp_, roll)
        Hc = add(neck0, rot_t((0.0, 2.5, 8.0), *hrot))
        F.cap(GRIMFUR, neck0, Hc, 5.0, 3.4, 1.4)
        self.skull(F, Hc, hrot, P.get("jaw", 0.0))

    def smoke(self, F, T, Tn, ph, mane):
        back = Tn((0, 0, -1))
        up = Tn((0, 1, 0))
        z0 = F.z(T((0, 30, 0)))
        spine = [(0.0, 34.0, 6.0), (0.0, 34.0, 2.0), (0.0, 31.5, -2.0), (0.0, 28.0, -6.0), (0.0, 25.0, -10.0),
                 (0.0, 23.0, -14.0), (0.0, 30.5, 10.0), (0.0, 27.0, 13.0)]
        for i, b in enumerate(spine):
            for sx in ((-1.0, 1.0) if i < 6 else (0.0,)):
                w = math.sin(TAU * (ph + i * 0.17 + (0.3 if sx > 0 else 0.0)))
                L = (6.0 + 2.4 * ((i * 5) % 3) + 1.4 * w) * (1.0 + 0.5 * mane)
                base = T((b[0] + sx * (3.2 + 4.0 * mane), b[1] - 1.0, b[2]))
                lat = Tn((sx * (0.55 + 0.8 * mane), 0.0, 0.0))
                pts = []
                for k in range(6):
                    t = k / 5
                    q = add(base, add(mul(up, L * t), add(mul(back, L * 0.75 * t * t * (1.0 - 0.5 * mane)),
                                                          mul(lat, L * t))))
                    q = add(q, mul(Tn((1, 0, 0)), 0.9 * math.sin(TAU * (ph + t * 0.8 + i * 0.3)) * t))
                    pts.append(q)
                mat = SMOKE_A if (i + (sx > 0)) % 2 else SMOKE_B
                flame(F, pts, 2.2 + 0.6 * ((i * 3) % 2), mat, z0 + (0.8 if mat is SMOKE_A else 0.5) + 0.01 * i,
                      wavy=0.25, ph=ph + i * 0.2)
                if (i + int(sx)) % 3 == 0:  # a wisp torn loose above the tongue
                    tip = pts[-1]
                    k2 = (ph * 2 + i * 0.37) % 1.0
                    wq = add(tip, add(mul(up, 1.0 + 2.0 * k2), mul(back, 3.0 + 3.0 * k2)))
                    F.sph(SMOKE_A if i % 2 else SMOKE_B, wq, 1.3 * (1.0 - 0.5 * k2), z=z0 + 0.9)
        # the tail: three long tongues trailing back from the rump
        r0 = T((0.0, 21.0, -14.5))
        for j in range(3):
            pts = []
            Lt = 15.0 - 2.0 * j
            for k in range(7):
                t = k / 6
                pts.append(add(r0, add(mul(back, Lt * t), add(mul(up, (2.0 + 4.0 * t) * t + j * 1.4),
                                                               mul(Tn((1, 0, 0)), 2.6 * math.sin(TAU * (ph + t * 0.9 + j * 0.33)) * t)))))
            flame(F, pts, 2.6 - 0.4 * j, SMOKE_B if j == 1 else SMOKE_A, F.z(r0) - 0.3 + j * 0.01, wavy=0.3, ph=ph + j)

    def skull(self, F, Hc, hrot, jaw):
        hp = lambda q: add(Hc, rot_t(q, *hrot))  # noqa: E731
        hn = lambda n: rot_t(n, *hrot)  # noqa: E731
        X, Y, Z = hn((1, 0, 0)), hn((0, 1, 0)), hn((0, 0, 1))
        # a long, narrow wolf's skull: cranium, muzzle, a dropped lower jaw
        F.ell(MASK, hp((0, 0.6, 0.0)), [(X, 3.6), (Y, 3.6), (Z, 4.4)], 3.0)
        F.ell(MASK, hp((0, -0.4, 6.0)), [(X, 2.4), (Y, 2.2), (Z, 5.6)], 3.1)
        F.ell(GRIMFUR_D, hp((0, -3.0 - 2.2 * jaw, 5.0)), [(X, 2.1), (Y, 1.1), (Z, 5.4)], 2.9)  # the lower jaw
        F.ell("mouth", hp((0, -2.0 - 1.0 * jaw, 6.0)), [(X, 1.7), (Y, 0.5 + 1.1 * jaw), (Z, 4.6)], 3.0)
        side = hn((0, 0, 1))
        for sx in (-1, 1):  # bared fangs along both jaws
            for k, f in enumerate((3.4, 6.0, 9.4)):
                F.blade(MASK, hp((sx * 1.6, -1.6, f)), hn((sx * 0.1, -1.0, 0.15)), 2.4 if k != 1 else 3.2, 0.8, 3.3)
                F.blade(MASK, hp((sx * 1.4, -3.2 - 2.2 * jaw, f + 0.6)), hn((sx * 0.1, 1.0, 0.2)), 1.8, 0.7, 3.25)
            F.line(MAROON, hp((sx * 1.8, -1.6, 2.4)), hp((sx * 1.5, -1.6, 10.0)), 3.28, n=hn((sx, -0.2, 0.3)), th=-0.6)
        # deep eye sockets, each holding two soul-light eyes; a dark nasal pit at the tip
        for sx in (-1, 1):
            F.ell(Mat([INK, INK, DEEP], 1, lit=0.9, mid=0.5), hp((sx * 1.9, 1.0, 3.6)), [(X, 1.5), (Y, 1.6), (Z, 1.4)],
                  3.35)
            F.dot(SOUL_LIGHT, hp((sx * 1.9, 1.6, 4.8)), 3.5, n=hn((sx * 0.5, 0.3, 1)), th=-0.4)
            F.dot(SOUL_LIGHT, hp((sx * 2.0, 0.4, 4.9)), 3.5, n=hn((sx * 0.5, 0.3, 1)), th=-0.4)
        F.ell(Mat([INK, INK, DEEP], 1, lit=0.9, mid=0.5), hp((0, 0.4, 10.8)), [(X, 0.9), (Y, 0.8), (Z, 0.8)], 3.4)
        F.line(SLATE, hp((0, 2.8, 1.0)), hp((0, 1.6, 9.0)), 3.36, n=hn((0, 1, 0.2)))  # the skull's ridge
        # tall, crooked antlers: three kinked beams with tines
        for sx in (-1, 1):
            p = hp((sx * 2.2, 3.2, -0.8))
            zb = 2.6 if F.sees(hn((sx, 0, 0)), -0.2) else 0.2  # the far antler goes behind the skull
            for seg, (du, dv, df, ln) in enumerate(((0.7, 0.75, -0.6, 5.0), (0.15, 1.0, 0.35, 4.4),
                                                    (0.55, 0.7, -0.75, 4.0))):
                d = hn((sx * du, dv, df))
                F.blade(MASK, p, d, ln + 1.0, 1.4 - 0.3 * seg, zb - 0.01 * seg)
                p = add(p, mul(norm(d), ln))
                tine = hn((sx * (0.9 - 0.4 * seg), 0.6, 0.7 - 0.5 * seg))
                F.blade(MASK, p, tine, 3.0 - 0.5 * seg, 0.9, zb + 0.05)

    # ---------------------------------------------------------- poses
    def poses(self, anim, facing):
        if anim == "idle":
            return [dict(drop=0.4 * math.sin(TAU * i / 4), ph=i / 4, hpitch=0.05 * math.sin(TAU * i / 4), jaw=0.25)
                    for i in range(4)]
        if anim == "walk":  # a loping gait: diagonal pairs
            out = []
            for i in range(6):
                a = TAU * i / 6
                s1, s2 = math.cos(a), math.cos(a + math.pi)
                l1, l2 = max(0.0, math.sin(a)) * 3.4, max(0.0, math.sin(a + math.pi)) * 3.4
                out.append(dict(ph=i / 6, drop=0.7 * math.cos(2 * a), pitch=0.04 * math.sin(a), jaw=0.2,
                                fr=(10.0, l1, 12.0 + 3.5 * s1), bl=(-6.5, l1, -10.0 + 3.5 * s1),
                                fl=(-10.0, l2, 12.0 + 3.5 * s2), br=(6.5, l2, -10.0 + 3.5 * s2)))
            return out
        if anim == "rake":  # rears onto its hind legs, the right forepaw high, then rakes down across
            up = dict(pitch=0.32, drop=1.0, br=(6.5, 0.0, -9.0), bl=(-6.5, 0.0, -10.0), jaw=1.0, hpitch=-0.15)
            f = [dict(up, fr=(10.0, 40.0, 13.0), fl=(-10.0, 16.0, 15.0), claw_fr=(0.3, 1.0, 0.3), ph=0.0),
                 dict(up, pitch=0.36, fr=(11.0, 41.0, 11.0), fl=(-10.0, 17.0, 15.0), claw_fr=(0.3, 1.0, 0.0), jaw=1.2,
                      ph=0.2),
                 dict(pitch=0.15, drop=2.0, jaw=1.3, br=(6.5, 0.0, -10.0), bl=(-6.5, 0.0, -11.0),
                      fr=(3.0, 16.0, 22.0), fl=(-10.0, 8.0, 16.0), claw_fr=(-0.4, -0.6, 0.7), ph=0.4),
                 dict(pitch=0.0, drop=3.0, jaw=0.9, fr=(-3.0, 1.0, 20.0), fl=(-8.0, 0.0, 15.0),
                      claw_fr=(-0.6, -0.4, 0.6), hpitch=0.15, ph=0.6),
                 dict(pitch=-0.05, drop=2.4, jaw=0.5, fr=(-2.0, 0.0, 18.0), fl=(-8.0, 0.0, 14.0), ph=0.8),
                 dict(drop=0.5, jaw=0.3)]
            for P in f:
                P["@down"] = {k: (v[0], v[1], min(v[2], 14.0)) for k, v in P.items() if k in ("fr", "fl")}
            return f
        if anim == "lope":  # coils low, head down between the forelegs, then bounds the line
            f = [dict(drop=7.0, pitch=-0.12, hpitch=0.4, jaw=0.5, fr=(10.0, 0.0, 15.0), fl=(-10.0, 0.0, 15.0),
                      br=(6.5, 0.0, -7.0), bl=(-6.5, 0.0, -7.0), mane=0.2),
                 dict(drop=4.0, pitch=0.15, jaw=0.8, root=(0.0, 3.0), fr=(10.0, 6.0, 22.0), fl=(-10.0, 4.0, 21.0),
                      br=(6.5, 0.0, -13.0), bl=(-6.5, 0.0, -14.0), ph=0.2),
                 dict(drop=1.0, pitch=0.0, jaw=1.0, root=(0.0, 5.0), fr=(10.0, 5.0, 24.0), fl=(-10.0, 3.0, 22.0),
                      br=(6.5, 4.0, -7.0), bl=(-6.5, 3.0, -8.0), ph=0.4),
                 dict(drop=-1.0, pitch=-0.1, jaw=0.8, root=(0.0, 6.0), fr=(10.0, 2.0, 19.0), fl=(-10.0, 4.0, 21.0),
                      br=(6.5, 7.0, 1.0), bl=(-6.5, 6.0, 0.0), ph=0.6),
                 dict(drop=1.5, pitch=-0.05, jaw=0.5, root=(0.0, 5.0), fr=(10.0, 0.0, 18.0), fl=(-10.0, 0.0, 17.0),
                      br=(6.5, 0.0, -5.0), bl=(-6.5, 0.0, -6.0), ph=0.8),
                 dict(drop=0.5, jaw=0.3)]
            for P in f:
                r0 = P.get("root", (0.0, 0.0))
                P["@down"] = dict(root=(0.0, min(r0[1], 0.0)))
                P["@side"] = dict(root=(0.0, min(r0[1], 2.0)))
                P["@up"] = dict(root=(0.0, min(r0[1], 2.0)))
            return f
        if anim == "dread_howl":
            f = [dict(pitch=0.2, drop=1.0, hpitch=-1.05, jaw=0.5, mane=0.4, fr=(10.0, 0.0, 11.0), fl=(-10.0, 0.0, 11.0))]
            f += [dict(f[0], jaw=1.4, mane=0.55 + 0.1 * (k % 2), ph=0.2 * k, hpitch=-1.15) for k in range(4)]
            f.append(dict(jaw=0.4, drop=0.5, mane=0.2))
            return f
        if anim == "shroud":  # hunched low, its smoke thrown wide like a cloak over the arena
            f = [dict(drop=5.0, pitch=-0.1, hpitch=0.45, jaw=0.3, mane=1.0, fr=(10.0, 0.0, 13.0), fl=(-10.0, 0.0, 13.0))]
            f += [dict(f[0], mane=1.0 + 0.1 * math.sin(TAU * k / 4), ph=k / 4, jaw=0.5 if k % 2 else 0.3)
                  for k in range(4)]
            f.append(dict(drop=1.0, mane=0.3, ph=0.9))
            return f
        if anim == "rise":  # comes up out of the dimmed floor at the party's centre
            return [dict(drop=15.0, pitch=0.1, mane=0.8, dissolve=0.75), dict(drop=11.0, pitch=0.1, mane=0.8,
                                                                              dissolve=0.5, ph=0.2),
                    dict(drop=7.0, pitch=0.15, mane=0.7, dissolve=0.25, ph=0.4), dict(drop=3.0, pitch=0.1, mane=0.5, ph=0.6),
                    dict(drop=0.0, pitch=0.15, hpitch=-0.6, jaw=1.3, mane=0.5, ph=0.8), dict(drop=0.0, jaw=0.4, mane=0.2)]
        if anim == "stagger":
            return [dict(drop=4.0, pitch=-0.15, roll=0.15, hpitch=0.5, jaw=0.7, fr=(9.0, 0.0, 11.0), ph=0.1),
                    dict(drop=4.5, pitch=-0.15, roll=0.2, hpitch=0.6, jaw=0.8, fr=(9.0, 0.0, 11.0), hyaw=0.3, ph=0.35),
                    dict(drop=4.0, pitch=-0.12, roll=-0.1, hpitch=0.5, jaw=0.6, fl=(-9.0, 0.0, 11.0), ph=0.6),
                    dict(drop=3.5, pitch=-0.1, roll=-0.15, hpitch=0.5, jaw=0.7, fl=(-9.0, 0.0, 11.0), hyaw=-0.3, ph=0.85)]
        if anim == "death":  # staggers, buckles and falls on its side, legs out, the smoke guttering out
            out = [dict(pitch=0.2, hpitch=-0.9, jaw=1.4, mane=0.6),
                   dict(drop=5.0, pitch=-0.1, hpitch=0.4, jaw=0.9, roll=0.2, ph=0.3),
                   dict(drop=10.0, pitch=-0.2, hpitch=0.6, jaw=0.7, roll=0.35, fr=(10.0, 0.0, 12.0), br=(9.0, 0.0, -10.0),
                        autofit=True, ph=0.6),
                   dict(drop=13.0, pitch=-0.1, jaw=0.6, roll=0.8, fr=(15.0, 2.0, 12.0), br=(14.0, 2.0, -10.0),
                        fl=(-2.0, 0.0, 12.0), bl=(-2.0, 0.0, -11.0), autofit=True, ph=0.9)]
            for k in range(6):
                t = min(1.0, k / 3)
                out.append(dict(drop=16.0, roll=1.2 + 0.3 * t, pitch=0.05, jaw=0.7 - 0.2 * t, hpitch=0.3, autofit=True,
                                mane=-0.5 * t, ph=0.1 * k, fr=(22.0, 7.0, 14.0 + t), fl=(20.0, 10.0, 11.0),
                                br=(19.0, 5.0, -12.0), bl=(17.0, 9.0, -9.0 - t)))
            return out
        raise KeyError(anim)

    def fx(self):
        out = []
        frames = []
        for i in range(4):  # the pale lantern it raises for each party slot
            F = Fr(_Mini(16, 24), "down", {})
            F.r.capsule(MASK, 8.0, 22.0, 8.0, 10.0, 0.8, 0.8, 0.0)
            F.r.ellipse(Mat([DEEP, SOUL_DARK, SOUL_LIGHT, WHITE], 2, lit=0.3, mid=-0.4), 8.0, 7.0, 3.6, 4.2 + 0.3 * (i % 2),
                        1.0)
            F.r.dot(WHITE, 8.0, 6.0 + (i % 2), 2.0)
            frames.append(F.r.render())
        out.append(("lantern", style.strip(frames), (16, 24), 4, 1, 6, True, (8, 22)))
        frames = []
        for i in range(4):  # a Doubt: a false shape of smoke that never telegraphs
            F = Fr(_Mini(40, 40), "down", {})
            for j in range(5):
                x0 = 8.0 + j * 6.0
                pts = [(x0, 36.0), (x0 + 3.0 * math.sin(i + j), 24.0), (x0 - 2.0 + 4.0 * math.sin(i * 0.7 + j), 10.0 + j)]
                F.r.poly(SMOKE_A if j % 2 else SMOKE_B, [(pts[0][0] - 3.0, 36.0), pts[1], pts[2], (pts[0][0] + 3.0, 36.0)],
                         float(j), mode="edge")
            F.r.dot(SOUL_LIGHT, 18.0, 18.0 + (i % 2), 9.0)
            F.r.dot(SOUL_LIGHT, 22.0, 18.0 + (i % 2), 9.0)
            frames.append(F.r.render())
        out.append(("doubt", style.strip(frames), (40, 40), 4, 1, 6, True, (20, 36)))
        return out


# ================================================================ Old Hollowmaw
ROCK = Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.7, mid=0.1, hi=0.95)
LIP = Mat([INK, MAROON, BRICK, EMBER], 1, lit=0.7, mid=-0.05)
GUM = Mat([MAROON, BRICK, EMBER, FAIR], 1, lit=0.65, mid=0.0)
FANGM = Mat([TAN, FAIR, RIME, WHITE], 2, lit=0.45, mid=-0.2)
THROAT = Mat([INK, INK, DEEP], 1, lit=0.95, mid=0.5)
DUST = Mat([SLATE, STEEL, ICE], 1, lit=0.6, mid=0.0)


class Hollowmaw(Lord):
    id = "hollowmaw"
    title = "Old Hollowmaw, lord of the abyss (floor 1)"
    home = DEEP
    home_name = "dark shelf"
    spec = None
    base = 70.0  # the pivot is the centre of the pit
    anims = [("idle", 3, 5, True), ("walk", 3, 8, True), ("tongue_lash", 3, 10, False), ("rim_snap", 1, 10, False),
             ("disgorge", 1, 8, False), ("inhale", 1, 8, False), ("shelf_break", 1, 6, False),
             ("stagger", 1, 6, True), ("death", 1, 6, False)]
    attacks = ["tongue_lash", "rim_snap", "disgorge", "inhale", "shelf_break"]

    PIT = 15.0  # inner radius in warden units (30 px drawn, the pit's 32 px at phase 1)

    def draw(self, F: Fr):
        P = F.P
        ph = P.get("ph", 0.0)
        flare = P.get("flare", 0.0)  # >0 lips thrown open (inhale), <0 pinched in (snap)
        slack = P.get("slack", 0.0)  # death: everything sags into the pit
        rot = P.get("spin", 0.0)  # the churn: the ring of teeth grinds round
        r_in = self.PIT * (1.0 + 0.18 * flare) * (1.0 - 0.45 * slack)
        crack = P.get("crack", 0.0)
        # the throat: a black well, ringed by gums
        F.ell(THROAT, (0.0, 0.2, 0.0), [((1, 0, 0), r_in + 1.0), ((0, 1, 0), 0.4), ((0, 0, 1), r_in + 1.0)], -6.0)
        n = 18
        for i in range(n):
            a = TAU * i / n + rot
            ca, sa = math.cos(a), math.sin(a)
            # outer rock lips: a ring of boulders, heaved up on the near side so the rim reads in 3/4
            ro = r_in + 8.5 + 1.2 * math.sin(i * 2.3)
            lift = crack * (2.0 + (i % 3)) * (1 if i % 2 else 0.4)
            c = (ca * (ro + crack * 2.0 * (i % 2)), 2.6 - lift * 0.3 - 1.5 * slack, sa * (ro + crack * 2.0 * (i % 2)))
            F.ell(ROCK, c, [((ca, 0, sa), 4.6), ((0, 1, 0), 3.4 + 0.6 * (i % 2)), ((-sa, 0, ca), 4.4)], -2.0,
                  sep=True)
            if crack and i % 3 == 0:
                F.line(INK, add(c, (-sa * 2.0, 3.0, ca * 2.0)), add(c, (sa * 1.0, 1.0, -ca * 1.0)), z=F.z(c) + 4.0)
            # the fleshy inner lip
            rl = r_in + 3.0
            F.ell(LIP, (ca * rl, 1.4 - slack, sa * rl), [((ca, 0, sa), 3.0), ((0, 1, 0), 2.0), ((-sa, 0, ca), 3.4)],
                  -1.0)
            # fangs leaning in over the pit; splayed out on an inhale, clenched on a snap
            if slack < 0.9 or i % 3:
                lean = 0.55 - 0.9 * flare + 0.6 * slack
                d = norm((-ca * lean, 1.0 - 0.6 * slack, -sa * lean))
                ln = (5.0 + 2.2 * ((i * 7) % 3)) * (1.0 - 0.5 * slack)
                F.blade(FANGM, (ca * (r_in + 1.4), 1.6 - slack, sa * (r_in + 1.4)), d, ln, 1.4, 1.0)
        # pale eyes in the dark beyond the far lip
        for k, (a, r) in enumerate(((-1.9, 0.6), (-1.45, 0.4), (-1.15, 0.7))):
            if slack < 0.5 and not P.get("blink"):
                F.dot(SOUL_LIGHT, (math.cos(a) * (r_in * r), 1.0, math.sin(a) * (r_in * r)), z=-5.0)
        tongue = P.get("tongue")
        if tongue:
            pts = [tuple(p) for p in tongue]
            rad = [4.2, 4.0, 3.6, 3.2, 2.8, 2.4, 2.0, 1.6, 1.2]
            g = F.r.group()
            for i in range(len(pts) - 1):
                F.cap(GUM, pts[i], pts[i + 1], rad[i], rad[i + 1], 2.0, grp=g)
            for i in range(1, len(pts) - 1):
                F.dot(MAROON, add(pts[i], (0.0, rad[i] * 0.8, 0.0)), 2.3)
            F.blade(FANGM, pts[-1], sub(pts[-1], pts[-2]), 3.0, 1.6, 2.4)  # a hooked bone at its tip
        for k, q in enumerate(P.get("rubble", ())):
            F.ell(ROCK, q, [((1, 0, 0), 2.8), ((0, 1, 0), 2.4), ((0, 0, 1), 2.6)], 6.0)
        if P.get("streaks"):
            for k in range(10):
                a = TAU * k / 10 + 0.3
                r0, r1 = r_in + 18.0, r_in + 12.0 - 2.0 * P["streaks"]
                F.line(DUST if k % 2 else STEEL, (math.cos(a) * r0, 1.0, math.sin(a) * r0),
                       (math.cos(a) * r1, 1.0, math.sin(a) * r1), z=6.0)

    def coiled(self, ph=0.0, rise=0.0):
        """The tongue at rest: a fat coil in the throat."""
        pts = []
        for i in range(9):
            a = i * 0.75 + ph * TAU * 0.3
            r = 7.0 - i * 0.55
            pts.append((math.cos(a) * r, 2.0 + rise * i * 0.9, math.sin(a) * r))
        return pts

    def lashed(self, t, back=False):
        """The tongue thrown forward (t = 0..1) along f, or reared back over the throat (back)."""
        pts = []
        for i in range(9):
            s = i / 8
            if back:
                pts.append((1.5 * math.sin(s * 3.0), 3.0 + 16.0 * math.sin(s * 2.2), -8.0 * s + 3.0 * math.sin(s * 5)))
            else:
                pts.append((1.2 * math.sin(s * 6.0) * (1 - t), 3.0 + 6.0 * math.sin(s * math.pi) * (1 - t * 0.6),
                            -2.0 + s * (10.0 + 26.0 * t)))
        return pts

    def poses(self, anim, facing):
        C = self.coiled
        if anim == "idle":
            return [dict(ph=i / 4, flare=0.06 * math.sin(TAU * i / 4), tongue=C(i / 4)) for i in range(4)]
        if anim == "walk":  # it never moves: the ring of teeth grinds round and the tongue writhes
            return [dict(ph=i / 6, spin=TAU * i / 6 / 18 * 2, flare=0.05 * math.sin(TAU * i / 3), tongue=C(i / 3, 0.2))
                    for i in range(6)]
        if anim == "tongue_lash":
            f = [dict(tongue=self.lashed(0.0, back=True), flare=0.1), dict(tongue=self.lashed(0.0, back=True), flare=0.15,
                                                                          blink=True),
                 dict(tongue=self.lashed(0.5), flare=0.05), dict(tongue=self.lashed(1.0), flare=0.0),
                 dict(tongue=self.lashed(0.6), flare=0.0), dict(tongue=C(0.2), flare=0.0)]
            for P in f[2:5]:
                t = {2: 0.5, 3: 1.0, 4: 0.6}[f.index(P)]
                P["@down"] = dict(tongue=[(x, y, z * 0.75) for (x, y, z) in self.lashed(t)])
            return f
        if anim == "rim_snap":
            return [dict(flare=-0.25, tongue=C(0.0)), dict(flare=-0.35, tongue=C(0.1)), dict(flare=-0.6, tongue=C(0.2)),
                    dict(flare=-0.55, tongue=C(0.3)), dict(flare=-0.2, tongue=C(0.4)), dict(flare=0.0, tongue=C(0.5))]
        if anim == "disgorge":
            return [dict(flare=0.2, tongue=C(0.0, 0.5)),
                    dict(flare=0.3, tongue=C(0.2, 0.7), rubble=[(0.0, 10.0, 0.0), (3.0, 8.0, 2.0)]),
                    dict(flare=0.3, rubble=[(-6.0, 18.0, 2.0), (5.0, 16.0, -3.0), (1.0, 22.0, 4.0)], tongue=C(0.4, 0.4)),
                    dict(flare=0.2, rubble=[(-12.0, 20.0, 5.0), (10.0, 18.0, -6.0), (2.0, 26.0, 9.0)], tongue=C(0.6)),
                    dict(flare=0.1, rubble=[(-18.0, 12.0, 8.0), (16.0, 10.0, -8.0), (3.0, 16.0, 14.0)], tongue=C(0.8)),
                    dict(flare=0.0, tongue=C(1.0))]
        if anim == "inhale":
            return [dict(flare=0.5, blink=True, tongue=C(0.0, -0.1))] + [
                dict(flare=0.6 + 0.05 * (k % 2), streaks=k % 3 + 1, tongue=C(0.1 * k, -0.1)) for k in range(6)] + [
                dict(flare=0.1, tongue=C(0.8))]
        if anim == "shelf_break":
            return [dict(crack=0.3, flare=0.1, tongue=C(0.0)), dict(crack=0.5, tongue=C(0.1)),
                    dict(crack=0.7, flare=0.15, tongue=C(0.2)), dict(crack=1.0, flare=0.2, tongue=C(0.3)),
                    dict(crack=1.0, flare=0.25, rubble=[(-8.0, 3.0, 14.0), (12.0, 3.0, 10.0)], tongue=C(0.4)),
                    dict(crack=0.6, flare=0.3, tongue=C(0.5))]
        if anim == "stagger":
            loll = [(1.0 * math.sin(i), 2.5 - 0.1 * i, -2.0 + i * 2.6) for i in range(9)]
            return [dict(flare=-0.1, slack=0.15, tongue=loll, blink=True), dict(flare=-0.05, slack=0.2, tongue=loll),
                    dict(flare=-0.1, slack=0.15, tongue=loll, blink=True), dict(flare=0.0, slack=0.1, tongue=loll)]
        if anim == "death":  # the lips go slack, the tongue flops out over the rim, the throat closes
            out = []
            for k in range(10):
                t = k / 9
                tongue = [(2.0 * math.sin(i * 0.8) * (1 - t) + 1.5 * t * math.sin(i), 2.0 + 4.0 * (1 - t) * math.sin(i / 2),
                           -1.0 + i * (1.6 + 1.6 * t)) for i in range(9)]
                out.append(dict(slack=min(1.0, t * 1.1), flare=0.2 * (1 - t), tongue=tongue, crack=0.4 * t,
                                blink=t > 0.2))
            return out
        raise KeyError(anim)

    def fx(self):
        out = []
        frames = []
        for i in range(4):  # one rim fang, for the game to ring a wider pit with in phases 2 and 3
            F = Fr(_Mini(24, 32), "down", {})
            lean = 0.55 - 0.3 * math.sin(TAU * i / 4)
            F.ell(ROCK, (0.0, 2.0, -3.0), [((1, 0, 0), 4.6), ((0, 1, 0), 3.4), ((0, 0, 1), 4.0)], -2.0)
            F.ell(LIP, (0.0, 1.4, 1.0), [((1, 0, 0), 3.4), ((0, 1, 0), 2.0), ((0, 0, 1), 2.6)], -1.0)
            F.blade(FANGM, (0.0, 1.6, 2.0), norm((0.0, 1.0, lean)), 8.0, 1.8, 1.0)
            frames.append(F.r.render())
        out.append(("tooth", style.strip(frames), (24, 32), 4, 1, 8, True, (12, 30)))
        frames = []
        for i in range(2):  # a tongue segment, tiled along the 200 px Tongue Lash
            F = Fr(_Mini(32, 16, base=9.0, cx=16.0), "down", {})
            F.r.capsule(GUM, -2.0, 8.0 + i, 34.0, 8.0 - i, 4.0, 4.0, 0.0)
            for k in range(4):
                F.r.dot(MAROON, 4.0 + k * 8.0, 5.0 + ((k + i) % 2), 1.0)
            frames.append(F.r.render(outline=None))
        img = style.strip(frames)
        m = img[..., 3] > 0
        ring = pixel.dilate(m) & ~m
        img[ring] = INK
        out.append(("tongue", img, (32, 16), 2, 1, 8, True, (0, 8)))
        frames = []
        for i in range(3):  # Disgorge rubble landing
            F = Fr(_Mini(24, 24), "down", {})
            for j, (x, y) in enumerate(((8.0, 10.0), (15.0, 13.0), (11.0, 17.0), (17.0, 7.0))[: 2 + i]):
                F.r.ellipse(ROCK, x, y, 3.0 - 0.3 * j, 2.4, 0.0, a=j)
            frames.append(F.r.render())
        out.append(("rubble", style.strip(frames), (24, 24), 3, 1, 8, False, (12, 20)))
        return out


LORDS = [Morrowgrim(), Hollowmaw()]


def build(only=None) -> None:
    run_group("fam_lords", LORDS, only=only, sheet_width=2200, k=2)


if __name__ == "__main__":
    build(sys.argv[1:] or None)
