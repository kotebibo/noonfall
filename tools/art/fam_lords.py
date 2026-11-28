"""The floor lords: Morrowgrim, Old Hollowmaw, Vhal, the Curator, the Mute Sovereign, Leagueswallow,
Nightfather and the Dawnkeeper. 192 x 192 frames (designed on a 128 px stage, drawn at K = 1.5).

    python tools/art/build_all.py fam_lords
    python tools/art/fam_lords.py morrowgrim     # some lords only (merges the manifest fragment)

Writes game/assets/sprites/boss/<id>_<anim>.png, effects as fx/<id>_<effect>.png, the fragment
tools/art/manifests/fam_lords.json and one sheet per lord, tools/art/sheets/boss_<id>.png.

Built with bosskit like the wardens: every lord is posed once in 3D and projected into the down,
side and up rows. Lords are designed at warden scale and posed at twice that (scale 2) on a 128 px
stage, then drawn at K = 1.5 into 192 px frames, so their outline stays one pixel (the delvers'
density) while their surfaces carry three times a warden design's detail. Rows are down, side (facing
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
    SHRINK = (0.97, 0.94, 0.92)
    W = H = 128
    cx = 64.0
    base = 114.0
    S = 2.0  # posed at twice warden scale on a 128 px design stage
    K = 1.5  # and drawn at 1.5 times that: 192 px frames, the outline still one pixel

    def fitted(self, facing, P):
        """As Boss.fitted, then: slide up to 5 px, then shrink by up to 8% (a lord's antlers or smoke may brush
        the cell in a few poses; this keeps the pivot within a few pixels of the feet)."""
        from bosskit import edge_ok
        img = Boss.fitted(self, facing, P)
        if edge_ok(img):
            return img
        for k in self.SHRINK:
            for dy in (0, 2, -2, 4, -4):
                Q = dict(P, scale=P.get("scale", 1.0) * k, off=(0.0, float(dy)))
                img2 = self.frame(facing, Q)
                if edge_ok(img2):
                    return img2
        return img

    def frame(self, facing, P):
        P = dict(P)
        P["scale"] = P.get("scale", 1.0) * self.S
        img = Boss.frame(self, facing, P)
        k = P.get("dissolve", 0.0)
        return dissolve(img, k) if k else img


# ================================================================ Morrowgrim
GRIMFUR = Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.74, mid=0.14, hi=0.97, deep=-0.45, tex="fur")
GRIMFUR_D = Mat([INK, INK, DEEP, SLATE], 2, lit=0.8, mid=0.0, tex="fur")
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
                L = (5.4 + 2.2 * ((i * 5) % 3) + 1.3 * w) * (1.0 + 0.45 * mane)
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
            for seg, (du, dv, df, ln) in enumerate(((0.7, 0.75, -0.6, 4.4), (0.15, 1.0, 0.35, 3.8),
                                                    (0.55, 0.7, -0.75, 3.4))):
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
            F = Fr(_Mini(16, 24, world=True), "down", {})
            F.r.capsule(MASK, 8.0, 22.0, 8.0, 10.0, 0.8, 0.8, 0.0)
            F.r.ellipse(Mat([DEEP, SOUL_DARK, SOUL_LIGHT, WHITE], 2, lit=0.3, mid=-0.4), 8.0, 7.0, 3.6, 4.2 + 0.3 * (i % 2),
                        1.0)
            F.r.dot(WHITE, 8.0, 6.0 + (i % 2), 2.0)
            frames.append(F.r.render())
        out.append(("lantern", style.strip(frames), (16, 24), 4, 1, 6, True, (8, 22)))
        frames = []
        for i in range(4):  # a Doubt: a false shape of smoke that never telegraphs
            F = Fr(_Mini(40, 40, world=True), "down", {})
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
ROCK = Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.7, mid=0.1, hi=0.95, tex="stone")
LIP = Mat([INK, MAROON, BRICK, EMBER], 1, lit=0.7, mid=-0.05, tex="hide")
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
        F.ell(THROAT, (0.0, 0.2, 0.0), [((1, 0, 0), r_in + 1.5), ((0, 1, 0), 0.4), ((0, 0, 1), r_in + 1.5)], -6.0)
        for k, rr in enumerate((0.8, 0.55, 0.3)):
            F.line(DEEP, (-r_in * rr, 0.3, 0.0), (r_in * rr, 0.3, 0.0), z=-5.5) if False else None
            ring = [(math.cos(TAU * q / 20) * r_in * rr, 0.3, math.sin(TAU * q / 20) * r_in * rr) for q in range(21)]
            for q in range(20):
                if q % 2 == 0:
                    F.line(DEEP if k < 2 else MAROON, ring[q], ring[q + 1], z=-5.5)
        # gullet rings going down into the dark, and a second row of teeth down there
        for k, rr in enumerate((0.72, 0.48)):
            for i in range(12):
                a = TAU * (i + 0.5 * k) / 12 + rot * 0.5
                if slack < 0.6:
                    F.blade(FANGM, (math.cos(a) * r_in * rr, -0.5 - k, math.sin(a) * r_in * rr),
                            norm((-math.cos(a) * 0.4, 1.0, -math.sin(a) * 0.4)), 3.2 - k, 1.0, -5.0 + k * 0.2)
        n = 15
        for i in range(n):
            a = TAU * i / n + rot
            ca, sa = math.cos(a), math.sin(a)
            # outer rock lips: a heaped crater wall of boulders
            ro = r_in + 10.0 + 1.4 * math.sin(i * 2.3)
            lift = crack * (2.0 + (i % 3)) * (1 if i % 2 else 0.4)
            c = (ca * (ro + crack * 2.4 * (i % 2)), 4.0 - lift * 0.4 - 2.5 * slack, sa * (ro + crack * 2.4 * (i % 2)))
            # a broken slab of the shelf standing up round the hole, jagged on top, leaning out
            d = TAU / n * 0.62
            h = 7.0 + 2.5 * ((i * 7) % 3) / 2 - 3.0 * slack - lift * 0.5
            out = 1.0 + 0.25 * flare
            pts = [(math.cos(a - d) * ro, 0.0, math.sin(a - d) * ro), (math.cos(a + d) * ro, 0.0, math.sin(a + d) * ro),
                   (math.cos(a + d * 0.8) * (ro + 1.6 * out), h * 0.75, math.sin(a + d * 0.8) * (ro + 1.6 * out)),
                   (math.cos(a + d * 0.1) * (ro + 2.2 * out), h, math.sin(a + d * 0.1) * (ro + 2.2 * out)),
                   (math.cos(a - d * 0.5) * (ro + 1.8 * out), h * 0.82, math.sin(a - d * 0.5) * (ro + 1.8 * out)),
                   (math.cos(a - d * 0.9) * (ro + 1.4 * out), h * 0.6, math.sin(a - d * 0.9) * (ro + 1.4 * out))]
            F.poly(ROCK, pts, z=F.z(c) - 2.0, mode="edge", sep=True)
            F.line(DEEP, (math.cos(a) * ro, 0.5, math.sin(a) * ro), (math.cos(a + d * 0.2) * (ro + 1.6), h * 0.7,
                                                                   math.sin(a + d * 0.2) * (ro + 1.6)), z=F.z(c) - 1.9)
            F.ell(ROCK, (ca * (ro - 4.6), 1.6 - slack, sa * (ro - 4.6)), [((ca, 0, sa), 3.6), ((0, 1, 0), 2.0),
                                                                          ((-sa, 0, ca), 4.6)], -1.6)
            if crack and i % 3 == 0:
                F.line(INK, add(c, (-sa * 3.0, 4.0, ca * 3.0)), add(c, (sa * 1.6, 1.0, -ca * 1.6)), z=F.z(c) + 6.0)
            # the fleshy inner lip, thick and wet
            rl = r_in + 3.4
            F.ell(LIP, (ca * rl, 1.6 - slack, sa * rl), [((ca, 0, sa), 3.6), ((0, 1, 0), 2.6), ((-sa, 0, ca), 3.6)],
                  -1.0)
            # great fangs curling in over the pit; splayed on an inhale, clenched on a snap
            if slack < 0.9 or i % 3:
                lean = 0.6 - 0.95 * flare + 0.6 * slack
                big = (i % 2 == 0)
                ln = (11.0 if big else 7.0) * (1.0 - 0.5 * slack)
                b0 = (ca * (r_in + 1.6), 2.0 - slack, sa * (r_in + 1.6))
                d0 = norm((-ca * lean * 0.6, 1.0 - 0.6 * slack, -sa * lean * 0.6))
                F.blade(FANGM, b0, d0, ln * 0.6, 2.2 if big else 1.6, 1.0)
                tip0 = add(b0, mul(d0, ln * 0.55))
                F.blade(FANGM, tip0, norm((-ca * (lean + 0.4), 0.7, -sa * (lean + 0.4))), ln * 0.5, 1.3 if big else 1.0,
                        1.05)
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
                F.line(ICE if k % 2 else STEEL, (math.cos(a) * r0, 1.0, math.sin(a) * r0),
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
                P["@side"] = dict(tongue=[(x, y, z * 0.85) for (x, y, z) in self.lashed(t)])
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
            F = Fr(_Mini(24, 32, world=True), "down", {})
            lean = 0.55 - 0.3 * math.sin(TAU * i / 4)
            F.ell(ROCK, (0.0, 2.0, -3.0), [((1, 0, 0), 4.6), ((0, 1, 0), 3.4), ((0, 0, 1), 4.0)], -2.0)
            F.ell(LIP, (0.0, 1.4, 1.0), [((1, 0, 0), 3.4), ((0, 1, 0), 2.0), ((0, 0, 1), 2.6)], -1.0)
            F.blade(FANGM, (0.0, 1.6, 2.0), norm((0.0, 1.0, lean)), 8.0, 1.8, 1.0)
            frames.append(F.r.render())
        out.append(("tooth", style.strip(frames), (24, 32), 4, 1, 8, True, (12, 30)))
        frames = []
        for i in range(2):  # a tongue segment, tiled along the 200 px Tongue Lash
            F = Fr(_Mini(32, 16, base=9.0, cx=16.0, world=True), "down", {})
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
            F = Fr(_Mini(24, 24, world=True), "down", {})
            for j, (x, y) in enumerate(((8.0, 10.0), (15.0, 13.0), (11.0, 17.0), (17.0, 7.0))[: 2 + i]):
                F.r.ellipse(ROCK, x, y, 3.0 - 0.3 * j, 2.4, 0.0, a=j)
            frames.append(F.r.render())
        out.append(("rubble", style.strip(frames), (24, 24), 3, 1, 8, False, (12, 20)))
        return out


# ================================================================ shared parts for robed lords
def plate(F: Fr, c, n, up, s=1.6, mat=None, z=None, rivet=True):
    """One sealed plate: a small square of iron laid on a surface (normal n), with a rivet."""
    n, up = norm(n), perp_to(up, n) if False else norm(sub(up, mul(norm(n), dot_(up, norm(n)))))
    sd = cross(n, up)
    pts = [add(c, add(mul(sd, -s), mul(up, s))), add(c, add(mul(sd, s), mul(up, s))),
           add(c, add(mul(sd, s), mul(up, -s))), add(c, add(mul(sd, -s), mul(up, -s)))]
    if not F.sees(n, -0.05):
        return
    zz = (F.z(c) + 0.6) if z is None else z
    F.poly(mat or PLATE, pts, z=zz, mode="edge")
    if rivet:
        F.dot(RIME, c, z=zz + 0.05)


def dot_(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def robe(F: Fr, mat, top_v=4.0, top_r=(7.4, 6.4), hem_r=(10.0, 8.6), hem_v=None, ph=0.0, split=False):
    """A long robe from the waist to the ground, hem swaying; the legs only show at the hem."""
    sp = F.sp
    hem_v = -sp.hip + 1.2 if hem_v is None else hem_v
    F.frustum(mat, F.pp((0, top_v, 0)), top_r, F.pp((0, hem_v, -0.4)), hem_r, B_TORSO - 0.05,
              hem=lambda t: 0.06 * math.sin(4 * t + ph * TAU))


def hood(F: Fr, mat, face_mat=None, eyes=None, deep=True):
    nf = F.hn((0, 0, 1))
    F.ell(mat, F.hp((0, 0.8, -1.0)), F.axes("h", 6.0, 6.6, 6.4), B_HEAD)
    F.blade(mat, F.hp((0, 5.0, -3.4)), F.hn((0, 0.4, -1.0)), 5.0, 2.4, B_HEAD - 0.2)
    if F.sees(nf, -0.2):
        F.ell(face_mat or Mat([INK, INK, DEEP], 1, lit=0.9, mid=0.5), F.hp((0, -0.4, 3.8)), F.axes("h", 3.8, 4.4, 1.8),
              B_HEAD + 0.15)
        for sx, col in ((-1, eyes), (1, eyes)):
            if col is not None:
                F.dot(col, F.hp((sx * 1.6, 0.6, 5.4)), B_HEAD + 0.3, n=nf, th=-0.2)


# ================================================================ Vhal the Blighted Pilgrim
PILGRIM = Mat([INK, MAROON, BARK, LEATHER, TAN], 2, lit=0.74, mid=0.14, hi=0.97, tex="cloth")
SACK = Mat([INK, BARK, LEATHER, TAN], 2, lit=0.72, mid=0.12, tex="cloth")
PLATE = Mat([DEEP, SLATE, IRON, RIME], 1, lit=0.55, mid=-0.4, tex="plate")
BLIGHT = Mat([PINE, GOBLIN, VENOM], 1, lit=0.5, mid=-0.2)
RELIQ = Mat([INK, DEEP, SLATE, IRON, RIME], 2, lit=0.72, mid=0.14, hi=0.96)


def censer(F: Fr, hand, swing, ph=0.0, smoke=1.0):
    """A censer on a short chain from the fist, at `swing` (a 3D offset), trailing green blight smoke."""
    c = add(hand, swing)
    F.line(IRON, hand, c, z=F.z(c) + B_WEAP)
    F.ell(RELIQ, c, [((1, 0, 0), 2.6), ((0, 1, 0), 3.0), ((0, 0, 1), 2.6)], B_WEAP + 0.1)
    F.blade(RELIQ, add(c, (0, 2.6, 0)), (0, 1, 0), 1.8, 1.0, B_WEAP + 0.15)
    F.dot(VENOM, add(c, (0, -0.4, 2.6)), z=F.z(c) + B_WEAP + 0.2)
    for k in range(int(3 * smoke)):
        q = add(c, (0.8 * math.sin(ph * TAU + k), 2.0 + 2.6 * k, -1.6 * k))
        F.sph(BLIGHT, q, 1.4 + 0.5 * k, z=F.z(c) + B_WEAP + 0.3 - 0.05 * k)


def staff(F: Fr, grip, d, L=26.0, below=7.0, bias=B_WEAP, top_v=52.0):
    d = norm(d)
    if d[1] > 0.05 and grip[1] + d[1] * L > top_v:  # never taller than the cell allows
        L = max(8.0, (top_v - grip[1]) / d[1])
    F.cap("haft", sub(grip, mul(d, below * F.fit)), add(grip, mul(d, L * F.fit)), 1.2, 1.0, bias - 0.05, cast=False)
    top = add(grip, mul(d, L * F.fit))
    F.ell(RELIQ, top, [(d, 2.4), (perp_to(d, (1, 0, 0)), 2.0), (cross(d, perp_to(d, (1, 0, 0))), 2.0)], bias + 0.05)
    F.blade(RELIQ, top, d, 3.4, 1.2, bias + 0.06)
    F.dot(VENOM, add(top, mul(d, -1.0)), z=F.z(top) + bias + 0.1)


class Vhal(Lord):
    id = "vhal"
    title = "Vhal the Blighted Pilgrim (floor 3)"
    home = BARK
    home_name = "crossing"
    spec = Spec(hip=19.0, hip_u=5.2, thigh=10.0, shin=9.6, foot_u=6.0, chest_v=12.0, sh_v=16.6, sh_u=11.4,
                neck_v=18.6, head_v=4.6, upper=10.4, fore=10.0, r_thigh=4.6, r_knee=3.6, r_ankle=3.0,
                r_upper=4.2, r_elbow=3.6, r_wrist=3.0, r_hand=3.2, foot=(3.4, 1.8, 4.6), hoff=(0.0, -1.6, 4.4))
    anims = [("idle", 3, 4, True), ("walk", 3, 6, True), ("censer_swing", 3, 10, False), ("staff_fall", 3, 8, False),
             ("litany", 3, 6, False), ("procession", 3, 6, False), ("last_rite", 1, 6, False),
             ("stagger", 1, 6, True), ("death", 1, 6, False)]
    attacks = ["censer_swing", "staff_fall", "litany", "procession", "last_rite"]

    REST = dict(rh=(10.0, 26.0, 7.0), wd=(0.05, 1.0, 0.1), lh=(-11.0, 18.0, 5.0), cs=(0.0, -6.0, 0.6), lean=0.22)

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        for side in ("r", "l"):
            F.leg(side, SACK, boot=Mat([INK, DEEP, BARK, LEATHER], 2, lit=0.7, mid=0.1))
        robe(F, PILGRIM, ph=ph, hem_v=-sp.hip + 3.0)
        F.ell(PILGRIM, F.tp((0, 6.6, 0.8)), F.axes("t", 9.0, 6.6, 7.4), B_TORSO - 0.1)
        F.ell(PILGRIM, F.tp((0, 12.6, 0.4)), F.axes("t", 11.6, 7.2, 7.6), B_TORSO)
        # sealed plates: legs (at the hem), arms, chest (the cowl's section) and blight stains
        n = F.tn((0, 0, 1))
        up = F.tn((0, 1, 0))
        for (u, v) in ((-4.6, 14.0), (3.4, 14.8), (-1.0, 10.6), (5.0, 9.4), (-4.4, 6.6)):
            plate(F, F.tp((u, v, 7.6 - abs(u) * 0.12)), n, up, s=1.4)
        for sx in (-1, 1):
            for k, v in enumerate((-9.0, -13.0)):
                plate(F, F.pp((sx * 6.0, v, 8.4)), F.pn((sx * 0.3, -0.1, 1)), F.pn((0, 1, 0)))
        F.ell(BLIGHT, F.tp((-5.0, 4.0, 8.0)), F.axes("t", 2.4, 3.0, 1.0), B_TORSO + 0.3)
        F.ell(BLIGHT, F.pp((4.0, -7.0, 9.6)), F.axes("p", 2.0, 3.6, 0.8), B_TORSO + 0.3)
        # the reliquary on his back: a tall iron-bound shrine with a peaked roof, sealed all over
        bk = F.tn((0, 0, -1))
        rc = F.tp((0, 15.0, -11.0))
        R, U, Fw = F.basis("t")
        F.ell(RELIQ, rc, [(R, 9.0), (U, 11.0), (Fw, 4.6)], -1.5 if F.sees(bk, 0.0) is False else -1.5)
        F.poly(RELIQ, [F.tp((-9.6, 24.0, -11.0)), F.tp((0.0, 31.0, -11.0)), F.tp((9.6, 24.0, -11.0))], z=F.z(rc) - 1.4,
               mode="edge")
        for (u, v) in ((-5.0, 20.0), (0.0, 21.0), (5.0, 20.0), (-5.0, 14.0), (0.0, 14.5), (5.0, 14.0), (-5.0, 8.0),
                       (0.0, 7.5), (5.0, 8.0), (0.0, 26.0)):
            plate(F, F.tp((u, v, -15.6)), bk, up, s=1.9, z=F.z(F.tp((u, v, -15.6))) - 1.0)
        for (u, v) in ((-3.0, 17.0), (4.0, 11.0)):
            F.dot(VENOM, F.tp((u, v, -15.8)), -0.9, n=bk)
        for sx in (-1, 1):
            F.cap("leather", F.tp((sx * 6.0, 17.6, 4.0)), F.tp((sx * 6.0, 6.0, -10.0)), 1.0, 1.0, B_TORSO + 0.35)
        for side in ("r", "l"):
            g = F.arm(side, PILGRIM, hand_mat=Mat([BARK, LEATHER, TAN, FAIR], 2, lit=0.6, mid=0.0))
            el, ha = sk["el_" + side], sk["hand_" + side]
            mid = lerp3(el, ha, 0.45)
            plate(F, add(mid, F.tn((0, 0, 3.0))), F.tn((0, 0.2, 1)), F.tn((0, 1, 0)), s=1.5)
        # the cowl, deep, its rim hung with plates, two pale lights within
        hood(F, PILGRIM, eyes=VENOM)
        for k, u in enumerate((-3.6, 0.0, 3.6)):
            plate(F, F.hp((u, 4.6 - abs(u) * 0.3, 4.4)), F.hn((u * 0.1, 0.4, 1)), F.hn((0, 1, 0)), s=1.4)
        # staff in the right hand, censer from the left
        if P.get("staff") == "ground":
            staff(F, P["staff_at"], P["wd"], below=0.0, bias=B_LEG)
        else:
            staff(F, sk["hand_r"], P.get("wd", self.REST["wd"]))
        if P.get("cs") is not None:
            censer(F, sk["hand_l"], P["cs"], ph, smoke=P.get("smoke", 1.0))

    def poses(self, anim, facing):
        sp, R = self.spec, self.REST
        if anim == "idle":
            return idle_poses(4, bob=0.6, extra=lambda i, n: dict(R, cs=(0.6 * math.sin(TAU * i / 4), -6.0, 0.6)))
        if anim == "walk":  # a trudge: leaning on the staff, the censer swinging
            def ex(i, n):
                a = TAU * i / n
                return dict(R, rh=(10.0, 26.0 + 0.6 * math.cos(2 * a), 7.0 + 2.0 * math.cos(a)),
                            cs=(1.6 * math.sin(a), -6.0, 1.6 * math.cos(a)), lean=0.26)
            out = walk_poses(sp, 8, stride=4.0, lift=1.6, bob=1.0, arms=False, extra=ex)
            return out
        if anim == "censer_swing":  # drawn back behind his left side, then swung round the 180 degrees in front
            f = [dict(R, twist=-0.8, lean=0.15, drop=2.0, lh=(-12.0, 26.0, -9.0), cs=(-3.0, -2.0, -5.0),
                      rf=(6.0, 0, 4.0), lf=(-6.0, 0, -3.0)),
                 dict(R, twist=-0.4, lean=0.2, drop=2.0, lh=(-14.0, 25.0, 2.0), cs=(-6.0, -1.0, 1.0), ph=0.2),
                 dict(R, twist=0.1, lean=0.25, drop=2.5, lh=(-6.0, 25.0, 12.0), cs=(-1.0, -1.0, 7.0), ph=0.4),
                 dict(R, twist=0.5, lean=0.25, drop=2.5, lh=(6.0, 25.0, 10.0), cs=(6.0, -1.0, 4.0), ph=0.6),
                 dict(R, twist=0.6, lean=0.2, drop=2.0, lh=(10.0, 24.0, 2.0), cs=(5.0, -3.0, -2.0), ph=0.8),
                 dict(R, ph=1.0)]
            return f
        if anim == "staff_fall":  # the staff raised upright overhead in both hands, then toppled forward
            f = [dict(lean=-0.05, drop=0.5, rh=(1.5, 30.0, 6.0), lh=(-1.5, 24.0, 6.0), wd=(0.0, 1.0, 0.0), cs=None,
                      hpitch=-0.2),
                 dict(lean=0.0, drop=0.5, rh=(1.5, 29.0, 7.0), lh=(-1.5, 23.0, 7.0), wd=(0.0, 1.0, 0.3), cs=None),
                 dict(lean=0.3, drop=3.0, rh=(1.5, 30.0, 11.0), lh=(-1.5, 26.0, 9.0), wd=(0.0, 0.5, 0.86), cs=None),
                 dict(lean=0.5, drop=5.0, rh=(1.5, 20.0, 12.0), lh=(-1.5, 18.0, 9.0), wd=(0.0, -0.2, 1.0), cs=None,
                      **{"@down": dict(wd=(0.0, -0.55, 0.84)), "@side": dict(rh=(1.5, 20.0, 8.0), wd=(0.0, -0.45, 0.9))}),
                 dict(lean=0.45, drop=4.6, rh=(1.5, 20.0, 12.0), lh=(-1.5, 18.0, 9.0), wd=(0.0, -0.25, 1.0), cs=None,
                      **{"@down": dict(wd=(0.0, -0.55, 0.84)), "@side": dict(rh=(1.5, 20.0, 8.0), wd=(0.0, -0.45, 0.9))}),
                 dict(R, drop=1.0)]
            return f
        if anim == "litany":  # hands pressed together before the bowed cowl, censer hanging from them
            pray = dict(lean=0.1, hpitch=0.35, rh=(1.4, 33.0, 9.0), lh=(-1.4, 33.0, 9.0), wd=(0.0, 1.0, 0.15),
                        cs=(0.0, -8.0, 1.0))
            return [dict(pray, ph=k / 5, cs=(0.6 * math.sin(TAU * k / 5), -8.0, 1.0), drop=0.4 * (k % 2))
                    for k in range(5)] + [dict(R)]
        if anim == "procession":  # upright, staff carried high before him, censer raised: the march
            f = []
            for k in range(6):
                a = TAU * k / 6
                f.append(dict(lean=-0.05, hpitch=-0.1, rh=(5.0, 29.0, 9.0), wd=(0.0, 1.0, 0.1), lh=(-9.0, 32.0, 6.0),
                              cs=(0.0, -5.0, 1.0), ph=k / 6, rf=(5.4, max(0.0, math.sin(a)) * 1.6, 3.0 * math.cos(a)),
                              lf=(-5.4, max(0.0, -math.sin(a)) * 1.6, -3.0 * math.cos(a))))
            return f
        if anim == "last_rite":  # kneels and lifts the censer high in both hands
            kneel = dict(drop=8.6, rf=(5.0, 0.0, -9.0), lf=(-5.0, 0.0, 3.0), lean=-0.05, hpitch=-0.35, autofit=True,
                         staff="ground", staff_at=(14.0, 1.4, 4.0), wd=(0.15, 0.0, -1.0))
            f = []
            for k in range(8):
                f.append(dict(kneel, rh=(1.0, 40.0, 3.0), lh=(-1.0, 40.0, 3.0), cs=(0.0, -3.0, 2.0), ph=k / 8,
                              smoke=1.0 + (k % 2) * 0.4))
            return f
        if anim == "stagger":
            return [dict(R, lean=0.45, drop=3.5, roll=0.1, hpitch=0.4, hroll=0.2, ph=k / 4) if k % 2 == 0 else
                    dict(R, lean=0.4, drop=3.0, roll=-0.06, hpitch=0.35, hroll=-0.1, ph=k / 4) for k in range(4)]
        if anim == "death":  # sinks to his knees under the reliquary, then falls forward, crushed beneath it
            ground = dict(staff="ground", staff_at=(15.0, 1.4, 8.0), wd=(0.1, 0.0, -1.0), cs=None)
            out = [dict(R, lean=-0.2, hpitch=-0.4),
                   dict(R, lean=0.3, drop=4.0, hpitch=0.3),
                   dict(ground, lean=0.3, drop=8.6, rf=(5.0, 0.0, -9.0), lf=(-5.0, 0.0, 4.0), hpitch=0.4,
                        rh=(8.0, 10.0, 8.0), lh=(-8.0, 10.0, 8.0), autofit=True),
                   dict(ground, lean=0.6, drop=10.0, rf=(5.0, 0.0, -9.0), lf=(-5.0, 0.0, -6.0), hpitch=0.4,
                        rh=(9.0, 5.0, 12.0), lh=(-9.0, 5.0, 12.0), autofit=True),
                   dict(ground, lean=1.0, drop=12.5, rf=(5.0, 0.0, -12.0), lf=(-5.0, 0.0, -11.0), yaw=-0.3,
                        rh=(10.0, 3.0, 16.0), lh=(-10.0, 3.0, 16.0), autofit=True)]
            for k in range(5):
                out.append(dict(ground, lean=1.45, drop=14.6, rf=(5.0, 0.6, -17.0), lf=(-5.0, 0.6, -16.0 + 0.5 * k),
                                rh=(12.0, 1.8, 14.0), lh=(-11.0, 1.8, 18.0), yaw=-0.6, autofit=True,
                                staff_at=(15.0, 1.4, 6.0)))
            return out
        raise KeyError(anim)

    def fx(self):
        frames = []
        for i in range(4):  # a blight pool's surface, bubbling
            F = Fr(_Mini(32, 20, world=True), "down", {})
            F.r.ellipse(Mat([PINE, GOBLIN, VENOM], 1, lit=0.7, mid=0.0), 16.0, 10.0, 14.0, 7.0, 0.0)
            for j in range(3):
                x = 8.0 + j * 8.0 + 2.0 * math.sin(i + j)
                F.r.dot(VENOM if (i + j) % 2 else WHITE, x, 9.0 + (j % 2) * 2, 1.0)
            frames.append(F.r.render(outline=PINE))
        out = [("blight_pool", style.strip(frames), (32, 20), 4, 1, 4, True, (16, 10))]
        F = Fr(_Mini(10, 10, world=True), "down", {})
        F.r.poly(Mat([PINE, GOBLIN, VENOM], 1, lit=0.6, mid=-0.2), [(1.5, 1.5), (8.5, 1.5), (8.5, 8.5), (1.5, 8.5)], 0.0,
                 mode="edge")
        F.r.dot(VENOM, 5.0, 5.0, 1.0)
        out.append(("plate_turned", F.r.render(), (10, 10), 1, 1, 1, False, (5, 5)))
        return out


# ================================================================ The Curator
COAT = Mat([INK, DEEP, SLATE, STEEL, ICE], 1, lit=0.72, mid=0.0, hi=0.96, tex="cloth")
VEST = Mat([INK, MAROON, BRICK, EMBER], 1, lit=0.72, mid=0.0, tex="cloth")
GAUNT = Mat([SLATE, IRON, RIME, WHITE], 1, lit=0.6, mid=-0.1)  # its long bone-pale face and hands
BRASS = Mat([BARK, LEATHER, TAN, FAIR], 2, lit=0.5, mid=-0.1)
FURSPL = Mat([MAROON, BARK, LEATHER, TAN], 2, lit=0.66, mid=0.1, tex="fur")  # a spliced beast's arm
BOOK = Mat([INK, MAROON, BRICK, EMBER], 1, lit=0.6, mid=-0.1)


class Curator(Lord):
    id = "curator"
    title = "The Curator (floor B1)"
    home = SLATE
    home_name = "reading hall"
    spec = Spec(hip=23.0, hip_u=4.4, thigh=12.4, shin=11.8, foot_u=5.0, chest_v=12.6, sh_v=17.4, sh_u=9.4,
                neck_v=20.4, head_v=5.0, upper=11.4, fore=11.0, r_thigh=3.4, r_knee=2.6, r_ankle=2.2,
                r_upper=2.9, r_elbow=2.4, r_wrist=2.1, r_hand=2.4, foot=(2.6, 1.6, 4.2), hoff=(0.0, -1.0, 3.6))
    anims = [("idle", 3, 4, True), ("walk", 3, 7, True), ("index", 3, 10, False), ("shelve", 3, 8, False),
             ("snare_trap", 3, 8, False), ("lunge", 3, 12, False), ("frost_slam", 3, 8, False),
             ("winter_howl", 3, 6, False), ("stagger", 1, 6, True), ("death", 1, 6, False)]
    attacks = ["index", "shelve", "snare_trap", "lunge", "frost_slam", "winter_howl"]

    REST = dict(rh=(9.0, 30.0, 7.0), wd=(0.15, 0.95, 0.2), lh=(-8.0, 28.0, 8.0), lean=0.18)

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        for side in ("r", "l"):
            F.leg(side, COAT, boot=Mat([INK, INK, DEEP, SLATE], 2, lit=0.6, mid=0.0))
        # a long split coat to the ankles over a wine waistcoat
        F.frustum(COAT, F.pp((0, 3.0, 0)), (6.2, 5.0), F.pp((0, -19.0, -1.0)), (9.0, 7.6), B_TORSO - 0.05,
                  hem=lambda t: 0.05 * math.sin(5 * t + ph * TAU))
        F.ell(VEST, F.tp((0, 6.4, 0.6)), F.axes("t", 5.4, 5.2, 4.8), B_TORSO - 0.1)
        F.ell(COAT, F.tp((0, 12.8, 0.0)), F.axes("t", 8.6, 6.4, 5.2), B_TORSO)
        n = F.tn((0, 0, 1))
        F.poly(VEST, [F.tp((-2.4, 15.0, 5.2)), F.tp((2.4, 15.0, 5.2)), F.tp((0.0, 6.0, 5.6))], B_TORSO + 0.2)
        for k in range(4):
            F.dot(FAIR, F.tp((-3.4, 13.4 - 2.4 * k, 5.4)), 0.3, n=n)  # brass buttons down the lapel
        F.line(FAIR, F.tp((1.0, 9.0, 5.6)), F.tp((4.6, 8.0, 5.0)), 0.3, n=n)  # a watch chain
        # spliced arms from behind its shoulders: a beast's furred arm and an iron one with a blade
        for sx, mat in ((1, FURSPL), (-1, Mat([DEEP, SLATE, IRON, RIME], 2, lit=0.55, mid=0.0))):
            s0 = F.tp((sx * 6.0, 15.0, -4.0))
            hand = add(s0, P.get("x" + ("r" if sx > 0 else "l"), (sx * 7.0, -12.0, 4.0)))
            el = add(lerp3(s0, hand, 0.5), F.tn((sx * 3.0, 0.0, -3.0)))
            g = F.r.group()
            F.cap(mat, s0, el, 2.6, 2.0, -0.4, grp=g, sep=True)
            F.cap(mat, el, hand, 2.0, 1.6, -0.4, grp=g, sep=True)
            if sx > 0:
                for k in (-1, 0, 1):
                    F.blade(CLAWS, add(hand, (k * 0.9, 0.0, 0.0)), sub(hand, el), 2.6, 0.6, -0.3)
            else:
                F.blade("blade", hand, sub(hand, el), 6.0, 1.2, -0.3)
        for side in ("r", "l"):
            F.arm(side, COAT, hand_mat=GAUNT)
        # a high collar and the long pale face with its monocle
        F.ell(COAT, F.tp((0, sp.neck_v - 1.0, -1.6)), F.axes("t", 5.4, 2.6, 4.2), B_TORSO + 0.5)
        nf = F.hn((0, 0, 1))
        jaw = P.get("jaw", 0.0)
        F.ell(GAUNT, F.hp((0, 0, 0)), F.axes("h", 3.6, 5.6, 4.2), B_HEAD)
        F.ell(GAUNT, F.hp((0, -3.6 - jaw, 1.6)), F.axes("h", 2.4, 2.2, 3.0), B_HEAD + 0.05)
        F.ell("hair_dark", F.hp((0, 3.0, -1.0)), F.axes("h", 3.8, 2.8, 3.8), B_HEAD + 0.08)  # oiled hair, a high brow
        if F.sees(nf, -0.2):
            F.ell(BRASS, F.hp((1.6, 0.8, 3.9)), F.axes("h", 1.5, 1.5, 0.6), B_HEAD + 0.2)
            F.dot(WHITE, F.hp((1.2, 1.2, 4.6)), B_HEAD + 0.3, n=nf, th=-0.2)
            F.dot(INK, F.hp((-1.6, 0.8, 4.0)), B_HEAD + 0.3, n=nf, th=-0.2)
            if jaw > 0.2:
                F.ell("mouth", F.hp((0, -2.8, 3.6)), F.axes("h", 1.4, 0.5 + jaw, 0.8), B_HEAD + 0.25)
            else:
                F.line(SLATE, F.hp((-1.0, -2.6, 4.0)), F.hp((1.0, -2.6, 4.0)), B_HEAD + 0.25, n=nf, th=-0.2)
        # the index rod in its right hand; a ledger under its left arm
        if P.get("rod", True):
            d = norm(P.get("wd", self.REST["wd"]))
            a, b = sub(sk["hand_r"], mul(d, 3.0)), add(sk["hand_r"], mul(d, 22.0 * F.fit))
            if d[1] > 0.05 and b[1] > 52.0:
                b = add(sk["hand_r"], mul(d, max(6.0, (52.0 - sk["hand_r"][1]) / d[1])))
            F.cap(BRASS, a, b, 0.9, 0.7, B_WEAP, cast=False)
            F.sph(BRASS, b, 1.4, B_WEAP + 0.05)
        if P.get("book", True):
            bc = add(sk["hand_l"], F.tn((0.0, 1.6, 0.4)))
            R, U, Fw = F.basis("t")
            F.ell(BOOK, bc, [(R, 1.6), (U, 4.4), (Fw, 3.6)], B_ARM - 0.2)
        if P.get("frost"):
            for k in range(8):
                a = TAU * k / 8
                c = (math.cos(a) * 13.0 * P["frost"], 0.8, math.sin(a) * 13.0 * P["frost"])
                F.blade(ICE_SH, c, (math.cos(a) * 0.4, 1.0, math.sin(a) * 0.4), 4.0, 1.4, 5.0)
        if P.get("traps"):
            for (u, f) in ((-10.0, 8.0), (8.0, 9.0), (0.0, 12.0))[: P["traps"]]:
                F.ell(BRASS, (u, 0.8, f), [((1, 0, 0), 2.6), ((0, 1, 0), 0.8), ((0, 0, 1), 2.6)], 4.0)
                F.dot(INK, (u, 1.6, f), z=4.1)

    def poses(self, anim, facing):
        sp, R = self.spec, self.REST
        if anim == "idle":
            return idle_poses(4, bob=0.5, extra=lambda i, n: dict(R, ph=i / n, xr=(7.0, -12.0 + 0.6 * math.sin(TAU * i / n), 4.0)))
        if anim == "walk":
            def ex(i, n):
                a = TAU * i / n
                return dict(R, rh=(9.0, 30.0, 7.0 + 2.0 * math.cos(a)), lean=0.2, ph=i / n,
                            xr=(7.0, -12.0, 4.0 + 2.0 * math.sin(a)), xl=(-7.0, -12.0, 4.0 - 2.0 * math.sin(a)))
            return walk_poses(sp, 6, stride=5.6, lift=2.4, bob=0.6, arms=False, extra=ex)
        if anim == "index":  # the rod drawn back past its ear, then a stab across the cone
            return [dict(R, twist=0.7, lean=0.1, rh=(11.0, 40.0, -4.0), wd=(0.3, 0.3, -0.9), drop=1.0),
                    dict(R, twist=0.3, lean=0.2, rh=(9.0, 36.0, 6.0), wd=(0.1, 0.1, 1.0), drop=1.5),
                    dict(R, twist=-0.3, lean=0.35, rh=(2.0, 30.0, 13.0), wd=(-0.3, -0.2, 0.95), drop=2.5, jaw=0.4),
                    dict(R, twist=-0.6, lean=0.3, rh=(-6.0, 28.0, 10.0), wd=(-0.8, -0.2, 0.5), drop=2.5),
                    dict(R, twist=-0.3, lean=0.2, rh=(-2.0, 28.0, 8.0), wd=(-0.4, 0.3, 0.8), drop=1.5),
                    dict(R)]
        if anim == "shelve":  # both palms thrust out: the bookcase falls away from it
            f = [dict(R, rod=False, book=False, lean=-0.1, drop=1.5, rh=(5.0, 34.0, 4.0), lh=(-5.0, 34.0, 4.0),
                      xr=(6.0, -2.0, 6.0), xl=(-6.0, -2.0, 6.0))]
            f += [dict(f[0], lean=0.3 + 0.05 * k, drop=2.5, rh=(5.0, 33.0, 15.0), lh=(-5.0, 33.0, 15.0),
                       xr=(6.0, -4.0, 12.0), xl=(-6.0, -4.0, 12.0), ph=k / 4) for k in range(4)]
            f.append(dict(R))
            return f
        if anim == "snare_trap":  # an underhand toss from a crouch, traps falling on the floor
            return [dict(R, lean=0.4, drop=6.0, rh=(9.0, 30.0, 7.0), lh=(-6.0, 10.0, -6.0), book=False),
                    dict(R, lean=0.3, drop=5.0, lh=(-6.0, 16.0, 12.0), book=False, traps=1),
                    dict(R, lean=0.15, drop=3.0, lh=(-7.0, 20.0, 10.0), book=False, traps=2),
                    dict(R, traps=3)]
        if anim == "lunge":  # the Razorhound's Lunge, quoted: crouched, then three dashes
            low = dict(R, lean=0.6, drop=8.0, rf=(5.0, 0, -9.0), lf=(-5.0, 0, 6.0), rh=(8.0, 24.0, -8.0),
                       wd=(0.1, -0.3, -0.95), lh=(-8.0, 22.0, -8.0), xr=(6.0, -6.0, -8.0), xl=(-6.0, -6.0, -8.0))
            dash = dict(low, lean=0.7, drop=6.0, root=(0.0, 3.0), rh=(5.0, 26.0, 14.0), wd=(0.0, 0.0, 1.0),
                        lh=(-6.0, 26.0, 12.0), xr=(5.0, -6.0, 12.0), xl=(-5.0, -6.0, 12.0), jaw=0.8,
                        **{"@down": dict(root=(0.0, 0.0), rh=(5.0, 26.0, 9.0))})
            return [low, dash, dict(low, drop=7.0), dict(dash), dict(low, drop=7.0), dict(R)]
        if anim == "frost_slam":  # the Yeti's Frost Slam, quoted: all four fists high, then down
            hi = dict(R, rod=False, book=False, lean=-0.1, hpitch=-0.25, jaw=0.7, rh=(6.0, 46.0, 1.0),
                      lh=(-6.0, 46.0, 1.0), xr=(5.0, 14.0, 2.0), xl=(-5.0, 14.0, 2.0))
            down = dict(hi, lean=0.5, drop=7.0, hpitch=0.2, rh=(6.0, 6.0, 10.0), lh=(-6.0, 6.0, 10.0),
                        xr=(6.0, -14.0, 10.0), xl=(-6.0, -14.0, 10.0))
            return [hi, dict(hi, drop=1.0), down, dict(down, frost=0.7), dict(down, frost=1.0, drop=6.5), dict(R)]
        if anim == "winter_howl":  # Hoarfang's roar, quoted: every arm flung wide, head back
            wide = dict(R, rod=False, book=False, lean=-0.2, hpitch=-0.5, jaw=1.2, rh=(17.0, 38.0, 2.0),
                        lh=(-17.0, 38.0, 2.0), xr=(14.0, 0.0, 2.0), xl=(-14.0, 0.0, 2.0))
            return [dict(wide, jaw=0.6, lean=-0.1)] + [dict(wide, ph=k / 4, jaw=1.2 + 0.1 * (k % 2)) for k in range(4)] + [
                dict(R)]
        if anim == "stagger":
            return [dict(R, lean=0.45, drop=3.0, roll=0.12 * (1 if k % 2 else -1), hpitch=0.4, hroll=0.2, ph=k / 4)
                    for k in range(4)]
        if anim == "death":  # folds over its ledger, kneels, and topples back with its arms all askew
            out = [dict(R, lean=-0.3, hpitch=-0.5, jaw=1.0),
                   dict(R, lean=0.45, drop=5.0, hpitch=0.4, rh=(2.0, 26.0, 8.0), lh=(-2.0, 26.0, 8.0)),
                   dict(R, lean=0.3, drop=11.0, rf=(4.0, 0, -10.0), lf=(-4.0, 0, 4.0), autofit=True, rod=False),
                   dict(lean=-0.5, drop=14.0, rf=(4.0, 0, 6.0), lf=(-4.0, 0, 7.0), yaw=0.5, rh=(12.0, 8.0, -4.0),
                        lh=(-12.0, 8.0, -4.0), autofit=True, rod=False, xr=(9.0, 0.0, -6.0), xl=(-9.0, 0.0, -6.0))]
            for k in range(6):
                t = min(1.0, k / 2)
                out.append(dict(lean=-1.0 - 0.52 * t, drop=17.0 + 3.0 * t, yaw=1.0 + 0.57 * t, autofit=True, rod=False,
                                rf=(4.0, 0.6, 18.0), lf=(-4.0, 5.0, 10.0), rh=(13.0, 1.6, -8.0),
                                lh=(-13.0, 1.6, -6.0), xr=(12.0, -2.0, -4.0), xl=(-12.0, -2.0, 2.0), jaw=0.6,
                                hyaw=0.6))
            return out
        raise KeyError(anim)

    def fx(self):
        frames = []
        for i in range(4):  # the plinth display: a glass dome over a specimen, glinting
            F = Fr(_Mini(24, 32, world=True), "down", {})
            F.r.capsule(BRASS, 12.0, 30.0, 12.0, 22.0, 6.0, 6.0, 0.0)
            F.r.ellipse(Mat([SLATE, ICE, RIME], 1, lit=0.5, mid=-0.3), 12.0, 13.0, 8.0, 10.0, 1.0)
            F.r.dot(WHITE, 8.0 + i, 8.0 + i, 2.0)
            F.r.dot(WHITE, 9.0 + i, 8.0 + i, 2.0)
            frames.append(F.r.render())
        return [("plinth", style.strip(frames), (24, 32), 4, 1, 4, True, (12, 30))]


ICE_SH = Mat([SLATE, STEEL, ICE, RIME, WHITE], 2, lit=0.55, mid=0.0, hi=0.9, tex="ice")


# ================================================================ The Mute Sovereign
ASH = Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.74, mid=0.16, hi=0.97, tex="cloth")
EMBERTRIM = Mat([MAROON, BRICK, EMBER, FLAME], 2, lit=0.55, mid=0.0)
PORCELAIN = Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.55, mid=-0.05)
CROWN = Mat([DEEP, SLATE, IRON, RIME, WHITE], 2, lit=0.5, mid=-0.05, hi=0.88)
SCROLL = Mat([BARK, TAN, FAIR, WHITE], 2, lit=0.45, mid=-0.2)


class Sovereign(Lord):
    id = "mute_sovereign"
    title = "The Mute Sovereign (floor 5)"
    home = MAROON
    home_name = "sunken court"
    spec = Spec(hip=21.0, hip_u=4.8, thigh=11.4, shin=10.9, foot_u=5.2, chest_v=12.4, sh_v=17.2, sh_u=10.4,
                neck_v=19.4, head_v=4.6, upper=11.0, fore=10.6, r_thigh=3.8, r_knee=3.0, r_ankle=2.5,
                r_upper=3.6, r_elbow=3.0, r_wrist=2.6, r_hand=2.6, foot=(2.8, 1.6, 4.2))
    anims = [("idle", 3, 4, True), ("walk", 3, 6, True), ("sceptre_arc", 3, 10, False), ("edict", 3, 8, False),
             ("court_of_ash", 3, 6, False), ("breath", 3, 6, False), ("decree", 3, 5, False),
             ("stagger", 1, 6, True), ("death", 1, 6, False)]
    attacks = ["sceptre_arc", "edict", "court_of_ash", "breath", "decree"]

    REST = dict(rh=(9.0, 26.0, 8.0), wd=(0.05, 1.0, 0.1), lh=(-8.0, 22.0, 6.0))

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        wrap = P.get("wrap", 0.0)
        for side in ("r", "l"):
            F.leg(side, ASH)
        cape(F, Mat([INK, MAROON, BRICK, EMBER], 1, lit=0.75, mid=0.05), ph, top_w=10.0, hem_w=13.0 - 4.0 * wrap,
             back=5.0, flare=5.0 - 3.0 * wrap, length=sp.hip + sp.sh_v - 2.0)
        F.frustum(ASH, F.pp((0, 3.0, 0)), (6.6, 5.6), F.pp((0, -sp.hip + 1.6, -0.4)), (10.4 - 3.0 * wrap, 8.8 - 2.0 * wrap),
                  B_TORSO - 0.05, hem=lambda t: 0.05 * math.sin(5 * t + ph * TAU))
        F.frustum(EMBERTRIM, F.pp((0, -sp.hip + 3.4, -0.4)), (9.9 - 2.8 * wrap, 8.4 - 1.9 * wrap),
                  F.pp((0, -sp.hip + 1.6, -0.4)), (10.4 - 3.0 * wrap, 8.8 - 2.0 * wrap), B_TORSO - 0.02)
        F.ell(ASH, F.tp((0, 6.4, 0.4)), F.axes("t", 6.6, 5.6, 5.4), B_TORSO - 0.1)
        F.ell(ASH, F.tp((0, 12.8, 0.0)), F.axes("t", 9.4, 6.6, 6.0), B_TORSO)
        n = F.tn((0, 0, 1))
        F.line(EMBER, F.tp((0, 17.0, 6.0)), F.pp((0, -sp.hip + 3.0, 9.4)), 0.4, n=n)  # an ember seam down the robe
        for side in ("r", "l"):
            F.arm(side, ASH, hand_mat=PORCELAIN)
        # a mantle of ash-grey fur edged in ember over the shoulders
        F.shag(ASH, F.tp((0, sp.sh_v + 0.6, -0.6)), F.axes("t", 12.4, 3.6, 7.4), B_ARM + 0.7, tufts=12, depth=0.15,
               a0=0.2, a1=math.pi - 0.2, phase=ph)
        # the face: a smooth porcelain mask with no mouth; a tall crown of iron spikes
        nf = F.hn((0, 0, 1))
        F.ell(PORCELAIN, F.hp((0, 0, 0)), F.axes("h", 4.2, 5.4, 4.6), B_HEAD)
        if F.sees(nf, -0.2):
            for sx in (-1, 1):
                F.line(INK, F.hp((sx * 1.0, 0.8, 4.4)), F.hp((sx * 2.6, 1.0, 4.0)), B_HEAD + 0.3, n=nf, th=-0.2)
            F.line(STEEL, F.hp((0, -0.4, 4.6)), F.hp((0, -2.6, 4.4)), B_HEAD + 0.25, n=nf, th=-0.2)  # the seam
        F.ell(CROWN, F.hp((0, 3.4, 0)), F.axes("h", 4.6, 1.4, 4.8), B_HEAD + 0.1)
        for k in range(7):
            a = TAU * k / 7
            ln = (5.8 if k == 0 else 4.4 if k in (1, 6) else 3.4)
            F.blade(CROWN, F.hp((math.sin(a) * 4.0, 4.0, math.cos(a) * 4.2)), F.hn((math.sin(a) * 0.2, 1.0, math.cos(a) * 0.2)),
                    ln, 1.2, B_HEAD + 0.12 + 0.01 * math.cos(a))
        F.dot(EMBER, F.hp((0, 4.0, 4.8)), B_HEAD + 0.3, n=nf, th=-0.3)
        # the sceptre; the decree scroll
        if P.get("sceptre", True):
            d = norm(P.get("wd", self.REST["wd"]))
            g = sk["hand_r"]
            L = 18.0 * F.fit
            if d[1] > 0.05 and g[1] + d[1] * L > 52.0:
                L = max(6.0, (52.0 - g[1]) / d[1])
            top = add(g, mul(d, L))
            F.cap(CROWN, sub(g, mul(d, 4.0)), top, 1.1, 1.0, B_WEAP, cast=False)
            F.ell(EMBERTRIM, top, [((1, 0, 0), 2.4), ((0, 1, 0), 2.4), ((0, 0, 1), 2.4)], B_WEAP + 0.1)
            F.dot(WHITE, add(top, (-0.8, 0.8, 2.0)), z=F.z(top) + B_WEAP + 0.2)
        if P.get("scroll"):
            a, b = sk["hand_r"], sk["hand_l"]
            F.cap(SCROLL, a, b, 1.6, 1.6, B_WEAP + 0.2)
            mid = lerp3(a, b, 0.5)
            low = add(mid, (0.0, -9.0, 0.6))
            F.poly(SCROLL, [add(a, (0, -0.6, 0.4)), add(b, (0, -0.6, 0.4)), add(b, (0.0, -8.0, 0.8)),
                            add(a, (0.0, -8.0, 0.8))], B_WEAP + 0.15, mode="edge")
            for k in range(3):
                F.line(BARK, lerp3(add(a, (0, -2.6 - 2 * k, 0.9)), add(b, (0, -2.6 - 2 * k, 0.9)), 0.15),
                       lerp3(add(a, (0, -2.6 - 2 * k, 0.9)), add(b, (0, -2.6 - 2 * k, 0.9)), 0.85), B_WEAP + 0.2)
        if P.get("ash"):
            for k in range(6):
                q = add(sk["hand_l"], (math.sin(k * 2.1) * 4.0, 3.0 + ((k * 3 + P.get("ph", 0) * 10) % 8), math.cos(k * 1.3) * 3.0))
                F.dot(STEEL if k % 2 else EMBER, q, z=F.z(q) + 6.0)

    def poses(self, anim, facing):
        sp, R = self.spec, self.REST
        if anim == "idle":
            return idle_poses(4, bob=0.3, extra=lambda i, n: dict(R, ph=i / n))
        if anim == "walk":  # a slow processional glide: robe sways, feet barely show
            def ex(i, n):
                return dict(R, ph=i / n, rh=(9.0, 26.0, 8.0 + 1.0 * math.cos(TAU * i / n)))
            return walk_poses(sp, 6, stride=4.0, lift=1.2, bob=0.3, arms=False, extra=ex)
        if anim == "sceptre_arc":
            return [dict(R, twist=0.75, rh=(11.0, 40.0, -4.0), wd=(0.35, 0.5, -0.8), lh=(-10.0, 30.0, 8.0), drop=1.0),
                    dict(R, twist=0.3, lean=0.15, rh=(10.0, 34.0, 8.0), wd=(0.4, 0.3, 0.86), drop=1.5),
                    dict(R, twist=-0.3, lean=0.3, rh=(0.0, 28.0, 13.0), wd=(-0.4, -0.1, 0.9), drop=2.5),
                    dict(R, twist=-0.7, lean=0.25, rh=(-9.0, 26.0, 8.0), wd=(-0.9, -0.2, 0.4), drop=2.5),
                    dict(R, twist=-0.4, lean=0.15, rh=(-5.0, 26.0, 8.0), wd=(-0.5, 0.4, 0.7), drop=1.5), dict(R)]
        if anim == "edict":  # side-on, the sceptre levelled at arm's length like a pronouncement
            aim = dict(R, twist=-0.7, rf=(5.0, 0, -4.0), lf=(-5.0, 0, 4.0), lh=(-6.0, 22.0, -6.0))
            return [dict(aim, rh=(4.0, 34.0, 15.0), wd=(0.0, 0.05, 1.0))] + [
                dict(aim, rh=(4.0, 34.0, 16.0), wd=(0.0, 0.0, 1.0), ph=k / 4) for k in range(4)] + [dict(R)]
        if anim == "court_of_ash":  # the left hand raised high, palm up: ash falls where it points
            up = dict(R, lean=-0.1, hpitch=-0.3, lh=(-7.0, 46.0, 4.0))
            return [dict(up)] + [dict(up, ash=True, ph=k / 4, lh=(-7.0, 46.0 - k * 0.5, 4.0 + k)) for k in range(4)] + [
                dict(R)]
        if anim == "breath":  # draws everything in: arms folded, the robe pulled close, the ring shrinks
            fold = dict(R, sceptre=False, wrap=1.0, hpitch=0.25, rh=(-4.0, 30.0, 6.0), lh=(4.0, 29.0, 6.0))
            return [dict(fold, wrap=0.6)] + [dict(fold, ph=k / 4, drop=0.4 * (k % 2)) for k in range(4)] + [dict(R)]
        if anim == "decree":  # a scroll unrolled wide between both hands: the ruin is read
            dec = dict(sceptre=False, scroll=True, hpitch=0.15, rh=(13.0, 36.0, 7.0), lh=(-13.0, 36.0, 7.0))
            return [dict(dec, rh=(5.0, 34.0, 8.0), lh=(-5.0, 34.0, 8.0))] + [dict(dec, ph=k / 4) for k in range(4)] + [
                dict(dec, hpitch=-0.3, lean=-0.1)]
        if anim == "stagger":
            return [dict(R, lean=0.4, drop=3.0, roll=0.1 * (1 if k % 2 else -1), hpitch=0.4, hroll=0.25, ph=k / 4)
                    for k in range(4)]
        if anim == "death":  # the crown falls first; he kneels, then lies on his back in his robes
            out = [dict(R, lean=-0.25, hpitch=-0.5),
                   dict(R, lean=0.3, drop=6.0, hpitch=0.4, rh=(-2.0, 28.0, 8.0), lh=(2.0, 28.0, 8.0)),
                   dict(lean=0.2, drop=11.0, rf=(4.0, 0, -10.0), lf=(-4.0, 0, 4.0), autofit=True, sceptre=False,
                        rh=(8.0, 10.0, 8.0), lh=(-8.0, 10.0, 8.0)),
                   dict(lean=-0.6, drop=14.0, rf=(4.0, 0, 6.0), lf=(-4.0, 0, 7.0), yaw=-0.5, autofit=True,
                        sceptre=False, rh=(12.0, 8.0, -4.0), lh=(-12.0, 8.0, -4.0))]
            for k in range(6):
                t = min(1.0, k / 2)
                out.append(dict(lean=-1.0 - 0.52 * t, drop=17.0 + 2.6 * t, yaw=-1.0 - 0.57 * t, autofit=True,
                                sceptre=False, rf=(4.0, 0.6, 18.0), lf=(-4.0, 0.6, 17.0), rh=(13.0, 1.6, -6.0),
                                lh=(-13.0, 1.6, -6.0), hyaw=-0.6))
            return out
        raise KeyError(anim)

    def fx(self):
        frames = []
        for i in range(4):  # Court of Ash: burning ground
            F = Fr(_Mini(32, 20, world=True), "down", {})
            F.r.ellipse(Mat([INK, DEEP, SLATE], 1, lit=0.7, mid=0.0), 16.0, 10.0, 14.0, 7.0, 0.0)
            for j in range(4):
                F.r.dot(EMBER if (i + j) % 2 else FLAME, 7.0 + j * 6.0, 8.0 + ((i + j) % 3), 1.0)
            frames.append(F.r.render(outline=MAROON))
        return [("ash_ground", style.strip(frames), (32, 20), 4, 1, 6, True, (16, 10))]


# ================================================================ Leagueswallow
SEAHIDE = Mat([INK, DEEP, PINE, SLATE, STEEL], 2, lit=0.76, mid=0.12, hi=0.97, tex="scale")
SEABELLY = Mat([INK, DEEP, SLATE, STEEL], 2, lit=0.7, mid=0.1, tex="hide")
FOAM = Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.45, mid=-0.2)
GULLET = Mat([INK, MAROON, BRICK, EMBER], 1, lit=0.7, mid=0.0)
NEEDLE = Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.4, mid=-0.4)
LURE = Mat([PINE, GOBLIN, VENOM, WHITE], 2, lit=0.3, mid=-0.5)


class Leagueswallow(Lord):
    id = "leagueswallow"
    title = "Leagueswallow (floor 6)"
    home = DEEP
    home_name = "open water"
    spec = None
    base = 84.0  # the waterline where the neck leaves the sea
    S = 1.85
    SHRINK = (0.96, 0.92, 0.88, 0.84)
    anims = [("idle", 3, 4, True), ("walk", 3, 6, True), ("tail_sweep", 3, 8, False), ("spout", 3, 8, False),
             ("boarding_coil", 3, 8, False), ("ram", 3, 10, False), ("undertow", 1, 6, False),
             ("swallow", 3, 6, False), ("stagger", 1, 6, True), ("death", 1, 6, False)]
    attacks = ["tail_sweep", "spout", "boarding_coil", "ram", "undertow", "swallow"]

    def coil(self, F, cu, cf, r, ang, lift, ph, rad=6.0, sink=0.0):
        """An arch of the body breaking the surface: a half loop of radius r turned by ang about up."""
        pts = []
        for i in range(9):
            t = math.pi * i / 8
            a, h = r * math.cos(t), r * math.sin(t) * lift
            pts.append((cu + a * math.cos(ang), max(-2.0, h - sink + 0.6 * math.sin(TAU * ph + i * 0.7)),
                        cf + a * math.sin(ang)))
        g = F.r.group()
        for i in range(8):
            F.cap(SEAHIDE, pts[i], pts[i + 1], rad, rad, -2.0 + F.z(pts[i]) * 0.0, grp=g)
        for i in (2, 4, 6):  # dorsal spines and barnacle crusts along the arch
            F.blade(SEAHIDE, add(pts[i], (0.0, rad * 0.9, 0.0)), (0.0, 1.0, -0.2), 4.0, 1.6, -1.9)
            F.dot(IRON, add(pts[i], (rad * 0.4, rad * 0.6, rad * 0.5)), -1.5)
            F.dot(RIME, add(pts[i], (rad * 0.2, rad * 0.8, rad * 0.4)), -1.5)
        for e in (pts[0], pts[-1]):
            F.ell(FOAM, (e[0], 0.3, e[2]), [((1, 0, 0), rad * 1.1), ((0, 1, 0), 0.8), ((0, 0, 1), rad * 0.7)], -1.0)

    def draw(self, F: Fr):
        P = F.P
        ph = P.get("ph", 0.0)
        sink = P.get("sink", 0.0)
        reach = P.get("reach", 0.0)  # the head thrust forward
        hp_ = P.get("hpitch", 0.0)
        jaw = P.get("jaw", 0.08)
        roll = P.get("roll", 0.0)
        # the body coiling through the foam on either side, and the fluke
        self.coil(F, -19.0, -4.0, 8.0 + 3.0 * P.get("rise_l", 0.0), 0.5, 1.0 + 0.6 * P.get("rise_l", 0.0), ph,
                  sink=sink)
        self.coil(F, 18.0 + 2.0 * P.get("slam", 0.0), 4.0 + 6.0 * P.get("slam", 0.0), 7.0 + 5.0 * P.get("rise_r", 0.0),
                  -0.6, 1.0 + 0.9 * P.get("rise_r", 0.0), ph + 0.3, sink=sink)
        tail = P.get("tail", 0.0)
        t0 = (6.0, 0.0, -16.0)
        tp = (8.0 + 6.0 * tail * math.sin(TAU * ph), 3.0 + 16.0 * tail - sink, -20.0 + 4.0 * tail)
        F.cap(SEAHIDE, t0, tp, 4.4, 2.6, -3.0)
        for sx in (-1, 1):
            F.blade(SEAHIDE, tp, (sx * 1.0, 0.5 + 0.5 * tail, -0.4), 11.0, 3.4, -2.9)
        F.ell(FOAM, (6.0, 0.3, -16.0), [((1, 0, 0), 5.0), ((0, 1, 0), 0.8), ((0, 0, 1), 3.0)], -2.5)
        # the neck: low and massive, leaving the water and reaching forward
        n0 = (0.0, -1.0 - sink, -6.0)
        n1 = (0.0, 9.0 - sink, 2.0 + 3.0 * reach)
        F.cap(SEAHIDE, n0, n1, 12.0, 10.0, 0.0)
        F.cap(SEABELLY, add(n0, (0.0, 0.0, 6.0)), add(n1, (0.0, -3.0, 6.0)), 6.0, 5.0, 0.3)
        nn = (0.0, 0.3, 1.0)
        for sx in (-1, 1):  # glowing gill slits down the neck
            for k in range(3):
                F.line(VENOM, (sx * 9.6, 1.0 + 2.6 * k - sink, -2.0 + 2.0 * k), (sx * 10.0, 3.0 + 2.6 * k - sink, -0.6 + 2.0 * k),
                       0.6, n=(sx, 0.2, 0.3))
        # the skull: long, low and wide like a gulper's, the jaw line running back past the eye
        Hc = add(n1, (0.0, 2.0, 8.0 + 2.0 * reach))
        hrot = (roll * 0.5, hp_, roll)
        hp = lambda q: add(Hc, rot_t(q, *hrot))  # noqa: E731
        hn = lambda n: rot_t(n, *hrot)  # noqa: E731
        X, Y, Z = hn((1, 0, 0)), hn((0, 1, 0)), hn((0, 0, 1))
        ja = 0.06 + 1.25 * jaw
        hinge = hp((0, -1.0, -9.0))
        jp = lambda q: add(hinge, rot_t(q, hrot[0], hrot[1] + ja, hrot[2]))  # noqa: E731
        # the lower jaw: a huge scoop, then the gullet showing when it gapes
        F.ell(SEABELLY, jp((0, -1.6, 10.0)), [(X, 11.4), (hn((0, 1, 0)), 3.0), (Z, 13.0)], 0.9)
        if jaw > 0.12:
            F.ell(GULLET, lerp3(hp((0, -1.0, 6.0)), jp((0, 0.0, 9.0)), 0.5), [(X, 9.6), (Y, 1.0 + 7.0 * jaw), (Z, 9.0)],
                  1.0)
            F.ell(Mat([INK, INK, MAROON], 1, lit=0.9, mid=0.5), lerp3(hp((0, -1.0, 2.0)), jp((0, 0.0, 4.0)), 0.5),
                  [(X, 4.0), (Y, 1.0 + 3.0 * jaw), (Z, 3.0)], 1.02)  # the throat
        F.ell(SEAHIDE, hp((0, 1.4, 2.0)), [(X, 12.0), (Y, 5.4), (Z, 15.0)], 1.1)  # the long low skull
        F.ell(SEAHIDE, hp((0, 4.6, -4.0)), [(X, 8.0), (Y, 3.0), (Z, 8.0)], 1.12)  # the brow ridge
        # needle teeth along the whole jaw line, showing even with the mouth shut
        for k in range(9):
            f = -6.0 + k * 2.6
            w = 11.0 * math.sqrt(max(0.05, 1.0 - ((f - 2.0) / 15.5) ** 2))
            for sx in (-1, 1):
                F.blade(NEEDLE, hp((sx * w, -2.6, f)), hn((sx * 0.1, -1.0, 0.25)), 2.4 + 1.6 * jaw + (k % 2) * 0.8,
                        0.6, 1.3)
                wl = 10.4 * math.sqrt(max(0.05, 1.0 - ((f - 3.0) / 15.0) ** 2))
                F.blade(NEEDLE, jp((sx * wl, 0.2, f + 9.0)), hn((0, 1, 0.2)), 2.0 + 1.6 * jaw + (k % 2) * 0.6, 0.55, 1.25)
        if jaw <= 0.12:
            F.line(INK, hp((-11.0, -2.4, -2.0)), hp((-4.0, -2.4, 16.0)), 1.32, n=hn((-1, 0, 0.4)), th=-0.5)
            F.line(INK, hp((11.0, -2.4, -2.0)), hp((4.0, -2.4, 16.0)), 1.32, n=hn((1, 0, 0.4)), th=-0.5)
            F.line(INK, hp((-4.0, -2.4, 16.0)), hp((4.0, -2.4, 16.0)), 1.32, n=Z, th=-0.5)
        # small cold eyes set far back; barnacled plates and old scars on the skull
        for sx in (-1, 1):
            F.ell(Mat([INK, INK, DEEP], 1, lit=0.9, mid=0.5), hp((sx * 10.0, 3.4, -6.0)), [(X, 1.2), (Y, 1.0), (Z, 1.4)],
                  1.3)
            F.dot(RIME if P.get("eyes", "open") == "open" else SLATE, hp((sx * 10.6, 3.4, -5.6)), 1.4,
                  n=hn((sx, 0.3, 0.2)), th=-0.5)
            for k, (u, v, f) in enumerate(((6.0, 4.6, 4.0), (8.0, 3.4, 8.0), (4.0, 5.2, -1.0), (9.0, 2.4, 11.0))):
                F.dot(IRON if k % 2 else RIME, hp((sx * u, v, f)), 1.4, n=hn((sx * 0.4, 1.0, 0.2)))
            F.line(DEEP, hp((sx * 3.0, 6.0, 2.0)), hp((sx * 7.0, 4.6, 10.0)), 1.38, n=hn((sx * 0.3, 1.0, 0.1)))  # a scar
        for k in range(4):
            F.blade(SEAHIDE, hp((0.0, 6.8, -6.0 + k * 3.0)), hn((0, 1.0, -0.4)), 4.0 - k * 0.6, 1.6, 1.15)
        # the lure: a stalk from the brow arching forward to a glowing bulb
        st = [hp((0.0, 7.0, -1.0)), hp((0.0, 13.0, 4.0)), hp((0.0, 14.0, 11.0)), hp((0.0, 11.0 - 2.0 * jaw, 16.0))]
        for i in range(3):
            F.cap(SEAHIDE, st[i], st[i + 1], 0.9, 0.7, 1.4)
        F.sph(LURE, st[-1], 1.9, 1.5)
        if P.get("spout"):
            top = hp((0, 6.0, -8.0))
            for k in range(5):
                q = add(top, (math.sin(k * 1.9) * (1.0 + k), 2.0 + 2.6 * k * P["spout"], -0.6 * k))
                F.sph(FOAM, q, 1.6 + 0.5 * k, z=F.z(top) + 3.0)
        # foam round the neck, and a bow wave when it charges
        for k in range(12):
            a = TAU * k / 12 + ph
            F.ell(FOAM, (math.cos(a) * 14.0, 0.4, -5.0 + math.sin(a) * 9.0), [((1, 0, 0), 3.4), ((0, 1, 0), 1.0),
                                                                            ((0, 0, 1), 2.0)], 3.0 + math.sin(a) * 3.0)
        if P.get("wave"):
            for k in range(7):
                a = -0.9 + 1.8 * k / 6
                F.blade(FOAM, (math.sin(a) * 14.0, 0.0, 12.0 + math.cos(a) * 6.0), (math.sin(a) * 0.5, 1.0, 0.6),
                        4.0 + 2.0 * P["wave"], 1.8, 6.0)

    def poses(self, anim, facing):
        out = self._poses(anim, facing)
        # in the water its pivot is only the waterline, so every frame may slide a little to fit the cell
        return [dict(P, autofit=True) for P in out]

    def _poses(self, anim, facing):
        if anim == "idle":
            return [dict(ph=i / 4, jaw=0.08 + 0.03 * (i % 2)) for i in range(4)]
        if anim == "walk":  # swimming: the coils roll through the swell, the head sways
            return [dict(ph=i / 6, rise_l=0.2 + 0.2 * math.sin(TAU * i / 6), rise_r=0.2 + 0.2 * math.cos(TAU * i / 6),
                         tail=0.1 + 0.1 * math.cos(TAU * i / 6), roll=0.04 * math.sin(TAU * i / 6)) for i in range(6)]
        if anim == "tail_sweep":
            return [dict(tail=1.0, rise_l=0.3, hpitch=-0.1, jaw=0.2), dict(tail=1.1, rise_l=0.3, ph=0.2, jaw=0.2),
                    dict(tail=0.7, roll=0.25, ph=0.4), dict(tail=0.4, roll=0.3, ph=0.6), dict(tail=0.2, roll=0.15, ph=0.8),
                    dict(ph=1.0)]
        if anim == "spout":
            return [dict(hpitch=-0.3, jaw=0.1), dict(hpitch=-0.35, spout=0.4), dict(hpitch=-0.35, spout=0.8),
                    dict(hpitch=-0.3, spout=1.0), dict(hpitch=-0.15, spout=0.6), dict()]
        if anim == "boarding_coil":  # the right-hand coil heaves high, then slams forward across the deck
            return [dict(rise_r=1.0, hpitch=0.1), dict(rise_r=1.3, ph=0.2), dict(rise_r=1.0, slam=0.5, ph=0.4),
                    dict(rise_r=0.5, slam=1.0, ph=0.6, wave=1.0), dict(rise_r=0.3, slam=1.0, ph=0.8, wave=0.6), dict()]
        if anim == "ram":  # head low and drawn back, then the charge with a bow wave
            return [dict(reach=-1.0, hpitch=0.3, sink=4.0, jaw=0.1), dict(reach=-1.2, hpitch=0.3, sink=5.0, wave=0.4),
                    dict(reach=1.2, hpitch=0.2, sink=3.0, wave=1.0, jaw=0.3), dict(reach=1.6, hpitch=0.15, sink=2.0, wave=1.0),
                    dict(reach=1.0, sink=1.0, wave=0.5), dict()]
        if anim == "undertow":
            return [dict(hpitch=0.4, sink=3.0 * k, rise_l=0.3 - 0.1 * k, tail=0.2 * k) for k in range(5)] + [dict()]
        if anim == "swallow":  # the jaw thrown open to a gape that takes ship and crew
            f = [dict(hpitch=-0.25, jaw=0.5, reach=-0.5)]
            f += [dict(hpitch=-0.35 + 0.05 * k, jaw=1.0 + 0.04 * (k % 2), reach=0.2 * k, ph=k / 6) for k in range(6)]
            f.append(dict(jaw=0.15))
            return f
        if anim == "stagger":
            return [dict(roll=0.15 * (1 if k % 2 else -1), hpitch=0.3, jaw=0.4, eyes="daze", ph=k / 4) for k in range(4)]
        if anim == "death":  # rolls, the coils sink, and it floats on its side with the jaw hanging open
            out = [dict(hpitch=-0.4, jaw=0.9), dict(roll=0.3, hpitch=0.2, jaw=0.6)]
            for k in range(10):
                t = min(1.0, k / 5)
                out.append(dict(roll=0.4 + 1.0 * t, sink=3.0 + 4.0 * t, hpitch=0.2 + 0.3 * t, jaw=0.6, eyes="shut",
                                ph=k / 10, rise_l=-0.5 * t, rise_r=-0.4 * t))
            return out
        raise KeyError(anim)

    def fx(self):
        frames = []
        for i in range(4):  # a Boarding Coil lying across the deck
            F = Fr(_Mini(64, 32, base=20.0, cx=32.0, world=True), "down", {})
            F.cap(SEAHIDE, (-28.0, 3.0, 0.0), (28.0, 3.0, 0.0), 6.0, 6.0, 0.0)
            F.cap(SEABELLY, (-26.0, 2.0, 3.6), (26.0, 2.0, 3.6), 3.0, 3.0, 0.5)
            for k in range(6):
                F.blade(SEAHIDE, (-22.0 + k * 9.0, 7.0, -1.0), (0.2 * math.sin(i + k), 1.0, -0.5), 4.0, 1.4, 1.0)
                F.dot(RIME, (-20.0 + k * 9.0, 7.0, 3.0), 2.0)
            frames.append(F.r.render())
        return [("coil", style.strip(frames), (64, 32), 4, 1, 6, True, (32, 20))]


# ================================================================ Nightfather
NIGHT = Mat([INK, INK, DEEP, SOUL_DARK, SLATE], 2, lit=0.78, mid=0.1, hi=0.97, tex="cloth")
NIGHT_T = Mat([INK, DEEP, SOUL_DARK], 1, lit=0.4, mid=-0.4)
BONEPALE = Mat([SLATE, IRON, RIME, WHITE], 2, lit=0.58, mid=0.0)


class Nightfather(Lord):
    id = "nightfather"
    title = "Nightfather, lord of darkness (floor 7)"
    home = INK
    home_name = "basalt bowl"
    spec = Spec(hip=22.0, hip_u=4.4, thigh=12.0, shin=11.4, foot_u=5.0, chest_v=12.6, sh_v=17.4, sh_u=10.0,
                neck_v=19.6, head_v=4.6, upper=12.0, fore=11.6, r_thigh=3.4, r_knee=2.6, r_ankle=2.2,
                r_upper=3.0, r_elbow=2.5, r_wrist=2.1, r_hand=2.4, foot=(2.6, 1.6, 4.0), hoff=(0.0, -1.2, 3.0))
    anims = [("idle", 3, 4, True), ("walk", 3, 6, True), ("reaping_arm", 3, 10, False), ("grasp", 3, 8, False),
             ("snuff", 3, 8, False), ("long_dark", 3, 6, False), ("discord", 3, 6, False), ("total_night", 3, 5, False),
             ("stagger", 1, 6, True), ("death", 1, 6, False)]
    attacks = ["reaping_arm", "grasp", "snuff", "long_dark", "discord", "total_night"]

    REST = dict(rh=(11.0, 22.0, 6.0), lh=(-9.0, 26.0, 7.0), sd=(0.15, -0.55, 0.8), lean=0.15)

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        wing = P.get("wing", 0.0)
        # a robe of night falling to tatters that lick like black flame
        F.frustum(NIGHT, F.pp((0, 3.0, 0)), (6.6, 5.6), F.pp((0, -sp.hip + 4.0, -0.6)), (10.6, 9.0), B_TORSO - 0.05)
        zr = F.z(F.pp((0, -10, 0))) - 0.2
        for k in range(11):
            a = math.pi * (k / 10.0)
            for sgn in (1, -1):
                base = F.pp((math.cos(a) * 10.4, -sp.hip + 4.6, sgn * math.sin(a) * 8.6 - 0.6))
                L = 5.0 + 2.0 * math.sin(TAU * ph + k * 1.7 + sgn)
                pts = [base, add(base, (math.cos(a) * 1.2, -L * 0.5, sgn * math.sin(a) * 1.4)),
                       add(base, (math.cos(a) * 2.0 + math.sin(TAU * ph + k), -L * 0.8, sgn * math.sin(a) * 2.6))]
                pts = [(q[0], max(0.3, q[1]), q[2]) for q in pts]
                flame(F, pts, 2.0, NIGHT_T if (k + (sgn > 0)) % 2 else NIGHT, zr + 0.01 * k + (0.3 if sgn > 0 else -0.3))
        F.ell(NIGHT, F.tp((0, 6.6, 0.4)), F.axes("t", 6.4, 5.6, 5.2), B_TORSO - 0.1)
        F.ell(NIGHT, F.tp((0, 13.0, 0.0)), F.axes("t", 9.6, 6.6, 5.8), B_TORSO)
        # the cloak behind, opening into wings of dark for the Long Dark
        if wing > 0.05:
            for sx in (-1, 1):
                tip = F.tp((sx * (14.0 + 12.0 * wing), sp.sh_v + 10.0 * wing, -6.0))
                F.poly(NIGHT, [F.tp((sx * 4.0, sp.sh_v + 1.0, -4.0)), tip, F.tp((sx * (12.0 + 8.0 * wing), sp.sh_v - 10.0, -7.0)),
                               F.pp((sx * 9.0, -sp.hip + 6.0, -6.0)), F.pp((sx * 2.0, -sp.hip + 6.0, -5.0))],
                       z=F.z(F.tp((0, 10, -5))) - 1.0)
        for side in ("r", "l"):
            F.arm(side, NIGHT, hand_mat=BONEPALE)
        # the Reaping Arm: his right forearm ends in a long sickle of bone
        el, ha = sk["el_r"], sk["hand_r"]
        d = norm(P.get("sd", self.REST["sd"]))
        b = show_face(F.V, d, perp_to(d, (1.0, 0.0, 0.0)), lim=0.8)
        L = 18.0 * F.fit
        tip = add(add(ha, mul(d, L)), mul(b, -5.0))
        pts = [add(ha, mul(b, 1.6)), add(add(ha, mul(d, L * 0.55)), mul(b, 2.6)), tip,
               add(add(ha, mul(d, L * 0.6)), mul(b, 0.2)), add(ha, mul(b, -1.2))]
        F.poly(BONEPALE, pts, z=F.z(ha) + B_WEAP + 0.2, mode="edge", cast=False)
        # long pale fingers on the left hand
        for k in (-1, 0, 1):
            F.blade(BONEPALE, sk["hand_l"], add(sub(sk["hand_l"], sk["el_l"]), (k * 3.0, 0.0, 0.0)), 4.6, 0.6, B_ARM + 0.3)
        # hood of night, a pale long face, a crown of black thorns
        nf = F.hn((0, 0, 1))
        F.ell(NIGHT, F.hp((0, 0.8, -1.0)), F.axes("h", 6.0, 6.8, 6.4), B_HEAD)
        if F.sees(nf, -0.2):
            F.ell(BONEPALE, F.hp((0, -0.8, 3.6)), F.axes("h", 2.8, 4.4, 1.6), B_HEAD + 0.15)
            for sx in (-1, 1):
                F.ell(Mat([INK, INK, DEEP], 1, lit=0.9, mid=0.5), F.hp((sx * 1.2, 0.4, 4.6)), F.axes("h", 0.9, 1.1, 0.6),
                      B_HEAD + 0.2)
                F.dot(WHITE, F.hp((sx * 1.2, 0.4, 5.2)), B_HEAD + 0.3, n=nf, th=-0.2)
        for k in range(5):
            a = -0.9 + 1.8 * k / 4
            F.blade(NIGHT, F.hp((math.sin(a) * 4.6, 5.4, math.cos(a) * 2.0 - 1.0)), F.hn((math.sin(a) * 0.5, 1.0, -0.2)),
                    5.0 - abs(k - 2) * 0.8, 1.2, B_HEAD + 0.1)
        if P.get("thread"):
            a, b2 = sk["hand_l"], sk["hand_r"]
            F.line(SOUL_LIGHT, a, b2, z=F.z(a) + B_WEAP + 1.0)
        if P.get("pinch"):
            F.dot(SOUL_LIGHT, add(sk["hand_l"], (0.0, 1.0, 3.0)), z=F.z(sk["hand_l"]) + B_WEAP + 1.0)
        if P.get("surge"):
            for k in range(8):
                a = TAU * k / 8 + ph
                base = (math.cos(a) * 13.0, 0.4, math.sin(a) * 11.0)
                flame(F, [base, add(base, (0.0, 6.0 * P["surge"], -1.0)), add(base, (math.sin(a + ph), 11.0 * P["surge"], -2.0))],
                      2.4, NIGHT_T, F.z(base) + 0.5)

    def poses(self, anim, facing):
        sp, R = self.spec, self.REST
        if anim == "idle":
            return idle_poses(4, bob=0.3, extra=lambda i, n: dict(R, ph=i / n))
        if anim == "walk":  # he does not stride: the robe glides and its tatters stream
            return [dict(R, ph=i / 6, lean=0.2, drop=0.4 * math.sin(TAU * i / 6)) for i in range(6)]
        if anim == "reaping_arm":  # the sickle arm drawn high and back, then a 140 degree reap
            return [dict(R, twist=0.8, lean=0.0, rh=(12.0, 40.0, -6.0), sd=(0.2, 0.6, -0.8), drop=1.0),
                    dict(R, twist=0.3, lean=0.15, rh=(13.0, 32.0, 8.0), sd=(0.6, 0.1, 0.8), drop=1.5),
                    dict(R, twist=-0.3, lean=0.3, rh=(2.0, 26.0, 14.0), sd=(-0.5, -0.2, 0.85), drop=2.5),
                    dict(R, twist=-0.8, lean=0.25, rh=(-10.0, 24.0, 8.0), sd=(-0.95, -0.2, 0.2), drop=2.5),
                    dict(R, twist=-0.5, lean=0.2, rh=(-6.0, 22.0, 6.0), sd=(-0.6, -0.5, 0.6), drop=1.5), dict(R)]
        if anim == "grasp":  # stoops and drives his left hand into the floor: shadow hands rise elsewhere
            return [dict(R, lean=0.45, drop=6.0, lh=(-8.0, 12.0, 10.0), hpitch=0.4)] + [
                dict(R, lean=0.5, drop=8.0, lh=(-7.0, 1.0, 9.0), hpitch=0.5, ph=k / 4, autofit=True) for k in range(4)] + [
                dict(R)]
        if anim == "snuff":  # reaches out and pinches a light out between two fingers
            return [dict(R, twist=-0.4, lh=(-6.0, 36.0, 15.0), pinch=True),
                    dict(R, twist=-0.4, lh=(-6.0, 37.0, 16.0), pinch=True, ph=0.3),
                    dict(R, twist=-0.4, lh=(-5.0, 35.0, 14.0), ph=0.6), dict(R)]
        if anim == "long_dark":  # the cloak thrown open like wings of night
            return [dict(R, wing=0.5, lean=-0.1, hpitch=-0.2, rh=(14.0, 34.0, 0.0), lh=(-14.0, 34.0, 0.0))] + [
                dict(R, wing=1.0, lean=-0.15, hpitch=-0.3, rh=(16.0, 38.0, -2.0), lh=(-16.0, 38.0, -2.0), ph=k / 4)
                for k in range(4)] + [dict(R)]
        if anim == "discord":  # a thread drawn taut between his hands, twisted
            return [dict(R, rh=(8.0, 32.0, 10.0), lh=(-8.0, 32.0, 10.0), sd=(0.3, -0.8, 0.4), thread=True),
                    dict(R, rh=(10.0, 30.0, 8.0), lh=(-6.0, 34.0, 12.0), sd=(0.3, -0.8, 0.4), thread=True, ph=0.3),
                    dict(R, rh=(6.0, 34.0, 12.0), lh=(-10.0, 30.0, 8.0), sd=(0.3, -0.8, 0.4), thread=True, ph=0.6),
                    dict(R)]
        if anim == "total_night":  # both arms raised high, the dark surging up from the floor
            up = dict(R, lean=-0.15, hpitch=-0.35, rh=(7.0, 44.0, 1.0), lh=(-7.0, 44.0, 1.0), sd=(0.1, 1.0, 0.1))
            return [dict(up)] + [dict(up, surge=0.4 + 0.15 * k, ph=k / 4, wing=0.3) for k in range(4)] + [dict(R)]
        if anim == "stagger":
            return [dict(R, lean=0.45, drop=3.0, roll=0.1 * (1 if k % 2 else -1), hpitch=0.4, hroll=0.2, ph=k / 4)
                    for k in range(4)]
        if anim == "death":  # folds to his knees, then lies face down, his robe a pool of night
            out = [dict(R, lean=-0.3, hpitch=-0.5),
                   dict(R, lean=0.4, drop=6.0, hpitch=0.4, ph=0.2),
                   dict(R, lean=0.4, drop=11.0, rf=(4.0, 0, -10.0), lf=(-4.0, 0, 4.0), autofit=True, ph=0.4),
                   dict(R, lean=0.9, drop=14.0, rf=(4.0, 0, -12.0), lf=(-4.0, 0, -10.0), yaw=-0.4, autofit=True,
                        rh=(10.0, 3.0, 14.0), lh=(-10.0, 3.0, 14.0), ph=0.6)]
            for k in range(8):
                t = min(1.0, k / 3)
                out.append(dict(R, lean=1.0 + 0.5 * t, drop=15.0 + 4.0 * t, yaw=-0.8 - 0.7 * t, autofit=True,
                                rf=(4.0, 0.6, -18.0), lf=(-4.0, 0.6, -17.0), rh=(12.0, 1.8, 14.0), lh=(-10.0, 1.8, 18.0),
                                sd=(0.4, 0.0, 1.0), ph=0.1 * k))
            return out
        raise KeyError(anim)

    def fx(self):
        frames = []
        for i in range(4):  # a Grasp: a shadow hand rising out of the floor
            F = Fr(_Mini(32, 32, world=True), "down", {})
            h = (0.3, 0.7, 1.0, 0.8)[i]
            base = (0.0, 0.0, 0.0)
            F.ell(NIGHT_T, (0.0, 0.3, 0.0), [((1, 0, 0), 9.0), ((0, 1, 0), 0.5), ((0, 0, 1), 6.0)], 0.0)
            for k in range(5):
                a = -0.8 + 1.6 * k / 4
                flame(F, [(math.sin(a) * 4.0, 0.5, 0.0), (math.sin(a) * 6.0, 6.0 * h, 0.0),
                          (math.sin(a) * 7.0 - 1.0, 10.0 * h - abs(k - 2), 0.0)], 1.6, NIGHT if k % 2 else NIGHT_T,
                      1.0 + k * 0.01)
            frames.append(F.r.render(outline=SOUL_DARK))
        return [("grasp", style.strip(frames), (32, 32), 4, 1, 8, False, (16, 30))]


# ================================================================ The Dawnkeeper
DAWN = Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.62, mid=0.05, tex="cloth")  # the robe: rime and white
DAWN_D = Mat([TAN, FAIR, RIME, WHITE], 1, lit=0.66, mid=0.0, tex="cloth")  # the over-robe and sleeves: fair
RAYS = Mat([TAN, FAIR, WHITE], 1, lit=0.4, mid=-0.3)
RAYTIP = Mat([EMBER, FLAME, FAIR], 1, lit=0.4, mid=-0.3)
SUNGOLD = Mat([BRICK, EMBER, FLAME, FAIR, WHITE], 2, lit=0.55, mid=-0.05, hi=0.9)
GNOMON = Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.66, mid=0.1, tex="stone")


class Dawnkeeper(Lord):
    id = "dawnkeeper"
    title = "The Dawnkeeper, lord of hope (floor 8)"
    home = SLATE
    home_name = "the dial"
    spec = Spec(hip=21.0, hip_u=4.4, thigh=11.0, shin=10.6, foot_u=4.6, chest_v=12.0, sh_v=16.6, sh_u=9.6,
                neck_v=18.6, head_v=4.4, upper=11.0, fore=10.6, r_thigh=3.2, r_knee=2.5, r_ankle=2.1,
                r_upper=3.0, r_elbow=2.5, r_wrist=2.2, r_hand=2.4, foot=(2.4, 1.5, 3.8))
    anims = [("idle", 3, 4, True), ("walk", 3, 6, True), ("lance_of_morning", 3, 10, False), ("gloria", 3, 6, False),
             ("mercy", 3, 6, False), ("second_sun", 3, 6, False), ("noonfall", 3, 5, False), ("stagger", 1, 6, True),
             ("death", 1, 6, False)]
    attacks = ["lance_of_morning", "gloria", "mercy", "second_sun", "noonfall"]

    REST = dict(rh=(9.0, 24.0, 7.0), wd=(0.0, 1.0, 0.05), lh=(-8.0, 24.0, 7.0), lift=3.0)

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        blaze = P.get("blaze", 0.0)
        dim = P.get("dim", False)
        # the gnomon's capstone it stands on (part of the sprite; the dial itself is the floor)
        if not P.get("fallen"):
            F.ell(GNOMON, (0.0, 1.4, 0.0), [((1, 0, 0), 9.0), ((0, 1, 0), 2.0), ((0, 0, 1), 7.6)], -3.0)
            F.ell(GNOMON, (0.0, 3.2, 0.0), [((1, 0, 0), 7.4), ((0, 1, 0), 1.4), ((0, 0, 1), 6.2)], -2.8)
        # the sun-disc halo behind its head: rays of fair and flame, turning
        hc = F.tp((0, sp.neck_v + 3.6, -4.6))
        R, U, Fw = F.basis("t")
        ray = RAYS if not dim else Mat([DEEP, SLATE, STEEL, IRON], 2, lit=0.6, mid=0.0)
        tipm = RAYTIP if not dim else Mat([DEEP, SLATE, STEEL], 1, lit=0.6, mid=0.0)
        n = 12
        for k in range(n):  # long separate spikes, alternating long and short, Fair with Flame tips
            a = TAU * k / n + ph * TAU / n
            if dim and k % 2:
                continue
            ln = (9.4 if k % 2 == 0 else 5.4) * (1.0 + 0.12 * blaze) * (0.6 if dim else 1.0)
            dvec = add(mul(R, math.cos(a)), mul(U, math.sin(a)))
            b0 = add(hc, mul(dvec, 3.4))
            F.blade(ray, b0, dvec, ln, 1.3, z=F.z(hc) - 2.0)
            F.blade(tipm, add(b0, mul(dvec, ln * 0.62)), dvec, ln * 0.4, 0.8, z=F.z(hc) - 1.98)
        F.ell(RAYTIP if not dim else GNOMON, hc, [(R, 3.6), (U, 3.6), (Fw, 0.8)], z=F.z(hc) - 1.9)
        for side in ("r", "l"):
            F.leg(side, DAWN_D)
        F.frustum(DAWN, F.pp((0, 3.0, 0)), (6.4, 5.4), F.pp((0, -sp.hip + 2.0, -0.4)), (10.0, 8.6), B_TORSO - 0.05,
                  hem=lambda t: 0.06 * math.sin(5 * t + ph * TAU))
        F.frustum(RAYTIP, F.pp((0, -sp.hip + 4.4, -0.4)), (9.5, 8.2), F.pp((0, -sp.hip + 2.0, -0.4)), (10.0, 8.6),
                  B_TORSO - 0.02)  # the flame hem
        F.ell(DAWN_D, F.tp((0, 6.4, 0.4)), F.axes("t", 6.2, 5.6, 5.0), B_TORSO - 0.1)
        F.ell(DAWN_D, F.tp((0, 12.8, 0.0)), F.axes("t", 9.0, 6.4, 5.6), B_TORSO)
        F.poly(DAWN_D, [F.tp((-6.0, 4.0, 5.4)), F.tp((6.0, 4.0, 5.4)), F.pp((4.6, -11.0, 8.4)), F.pp((0.0, -13.0, 8.8)),
                        F.pp((-4.6, -11.0, 8.4))], B_TORSO + 0.2)  # a fair tabard over the rime robe
        nn = F.tn((0, 0, 1))
        F.line(FLAME, F.tp((0, 17.0, 5.6)), F.pp((0, -sp.hip + 3.6, 9.0)), 0.4, n=nn)
        for side in ("r", "l"):
            F.arm(side, DAWN_D, hand_mat=SUNGOLD)
        F.shag(DAWN, F.tp((0, sp.sh_v + 0.4, -0.6)), F.axes("t", 11.6, 3.0, 7.0), B_ARM + 0.7, tufts=10, depth=0.12,
               a0=0.3, a1=math.pi - 0.3, phase=ph)
        F.line(FLAME, F.tp((-10.0, sp.sh_v - 1.6, 3.0)), F.tp((10.0, sp.sh_v - 1.6, 3.0)), B_ARM + 0.8, n=nn)
        # a gilt sun-mask with a rayed brow
        nf = F.hn((0, 0, 1))
        F.ell(SUNGOLD, F.hp((0, 0, 0)), F.axes("h", 4.2, 5.2, 4.4), B_HEAD)
        if F.sees(nf, -0.2):
            for sx in (-1, 1):
                F.line(INK if not dim else SLATE, F.hp((sx * 1.0, 0.8, 4.2)), F.hp((sx * 2.4, 0.6, 3.8)), B_HEAD + 0.3,
                       n=nf, th=-0.2)
            F.line(EMBER, F.hp((-1.0, -2.4, 4.0)), F.hp((1.0, -2.4, 4.0)), B_HEAD + 0.25, n=nf, th=-0.2)
        for k in range(5):
            a = -0.9 + 1.8 * k / 4
            F.blade(SUNGOLD, F.hp((math.sin(a) * 3.6, 3.8, math.cos(a) * 2.4)), F.hn((math.sin(a) * 0.6, 1.0, 0.2)),
                    3.6 - abs(k - 2) * 0.5, 1.0, B_HEAD + 0.1)
        # the Lance of Morning; the Second Sun; the Mercy circles of light
        if P.get("lance", True):
            d = norm(P.get("wd", self.REST["wd"]))
            g = sk["hand_r"]
            L = 24.0 * F.fit
            if d[1] > 0.05 and g[1] + d[1] * L > 53.0:
                L = max(6.0, (53.0 - g[1]) / d[1])
            F.cap(SUNGOLD, sub(g, mul(d, 6.0)), add(g, mul(d, L)), 1.0, 0.9, B_WEAP, cast=False)
            tip = add(g, mul(d, L))
            b = show_face(F.V, d, perp_to(d, (1.0, 0.0, 0.0)))
            F.poly(DAWN, [add(tip, mul(b, 1.8)), add(tip, mul(d, 5.0)), add(tip, mul(b, -1.8)), sub(tip, mul(d, 1.6))],
                   z=F.z(tip) + B_WEAP + 0.1, mode="edge", cast=False)
        if P.get("orb"):
            c = lerp3(sk["hand_r"], sk["hand_l"], 0.5)
            c = add(c, (0.0, 4.0, 0.0))
            F.sph(Mat([EMBER, FLAME, FAIR, WHITE], 2, lit=0.3, mid=-0.4), c, 4.2 * P["orb"], z=F.z(c) + 8.0)
        if P.get("gift"):
            c = lerp3(sk["hand_r"], sk["hand_l"], 0.5)
            for k in range(3):
                F.dot(WHITE if k % 2 else FAIR, add(c, (k - 1.0, 2.0 + k * 1.6, 1.0)), z=F.z(c) + 8.0)

    def poses(self, anim, facing):
        sp, R = self.spec, self.REST
        if anim == "idle":
            return idle_poses(4, bob=0.0, extra=lambda i, n: dict(R, ph=i / n, lift=3.0 + 0.8 * math.sin(TAU * i / n),
                                                                     rf=(4.0, 5.0, 0.0), lf=(-4.0, 5.0, 0.0)))
        if anim == "walk":  # it does not leave the gnomon: it turns there, robe and rays swinging
            return [dict(R, ph=i / 6, lift=3.0 + 0.6 * math.sin(TAU * i / 6), hyaw=0.15 * math.sin(TAU * i / 6),
                         rf=(4.0, 5.0, 0.0), lf=(-4.0, 5.0, 0.0), roll=0.03 * math.sin(TAU * i / 6)) for i in range(6)]
        stand = dict(rf=(4.0, 5.0, 0.0), lf=(-4.0, 5.0, 0.0), lift=3.0)
        if anim == "lance_of_morning":
            f = [dict(R, **stand, twist=0.6, rh=(10.0, 36.0, -6.0), wd=(0.0, 0.1, 1.0), lh=(-10.0, 34.0, 10.0), drop=1.0),
                 dict(R, **stand, twist=0.4, rh=(10.0, 36.0, -4.0), wd=(0.0, 0.1, 1.0), lh=(-10.0, 34.0, 10.0), blaze=0.4),
                 dict(R, **stand, twist=-0.3, lean=0.3, rh=(3.0, 33.0, 14.0), wd=(0.0, 0.0, 1.0), lh=(-10.0, 28.0, -4.0),
                      blaze=0.8),
                 dict(R, **stand, twist=-0.3, lean=0.3, rh=(3.0, 33.0, 15.0), wd=(0.0, 0.0, 1.0), lh=(-10.0, 28.0, -4.0),
                      blaze=1.0),
                 dict(R, **stand, twist=0.0, lean=0.1, rh=(6.0, 28.0, 7.0), wd=(0.0, 0.75, 0.66)), dict(R, **stand)]
            for P in f:
                if P["wd"][2] > 0.9:
                    P["@down"] = dict(wd=(0.0, -0.45, 0.9), rh=(P["rh"][0], P["rh"][1], min(P["rh"][2], 8.0)))
                    P["@side"] = dict(rh=(P["rh"][0], P["rh"][1], min(P["rh"][2], 4.0)), wd=(0.0, -0.62, 0.78))
            return f
        if anim == "gloria":  # arms flung up and wide, the halo flaring
            up = dict(R, **stand, lance=False, lean=-0.1, hpitch=-0.3, rh=(16.0, 40.0, 2.0), lh=(-16.0, 40.0, 2.0))
            return [dict(up, blaze=0.4)] + [dict(up, blaze=0.8 + 0.2 * (k % 2), ph=k / 4) for k in range(4)] + [dict(R, **stand)]
        if anim == "mercy":  # cupped hands held out low, a gift of light in them
            cup = dict(R, **stand, lance=False, lean=0.2, hpitch=0.3, rh=(3.0, 26.0, 12.0), lh=(-3.0, 26.0, 12.0))
            return [dict(cup)] + [dict(cup, gift=True, ph=k / 4) for k in range(4)] + [dict(R, **stand)]
        if anim == "second_sun":  # a second sun raised overhead in both hands
            hold = dict(R, **stand, lance=False, lean=-0.1, hpitch=-0.35, rh=(5.0, 44.0, 2.0), lh=(-5.0, 44.0, 2.0))
            return [dict(hold, orb=0.4)] + [dict(hold, orb=0.7 + 0.1 * k, ph=k / 4, blaze=0.6) for k in range(4)] + [
                dict(R, **stand)]
        if anim == "noonfall":  # hands joined above its head pointing at the zenith, the halo blazing
            peak = dict(R, **stand, lance=False, lean=-0.05, hpitch=-0.5, rh=(1.4, 45.0, 2.0), lh=(-1.4, 45.0, 2.0))
            return [dict(peak, blaze=0.5)] + [dict(peak, blaze=1.0, ph=k / 6) for k in range(6)] + [dict(R, **stand)]
        if anim == "stagger":
            return [dict(R, **stand, lean=0.35, drop=2.0, roll=0.1 * (1 if k % 2 else -1), hpitch=0.4, hroll=0.2,
                         ph=k / 4) for k in range(4)]
        if anim == "death":  # the halo dims; it topples from the gnomon and lies on its back on the dial
            out = [dict(R, **stand, lean=-0.3, hpitch=-0.5, blaze=1.0),
                   dict(R, **stand, lean=0.35, drop=5.0, hpitch=0.4),
                   dict(dict(R, **stand), lean=0.2, drop=10.0, rf=(4.0, 5.0, -10.0), lf=(-4.0, 5.0, 4.0), autofit=True,
                        dim=True)]
            for k in range(9):
                t = min(1.0, k / 3)
                out.append(dict(lean=-1.0 - 0.52 * t, drop=sp.hip - 4.0, yaw=1.0 + 0.57 * t, autofit=True, dim=True,
                                fallen=True, lance=False, rf=(4.0, 0.6, 20.0), lf=(-4.0, 0.6, 19.0), rh=(14.0, 1.6, -8.0),
                                lh=(-14.0, 1.6, -8.0), hyaw=0.6, ph=0.1 * k))
            return out
        raise KeyError(anim)

    def fx(self):
        frames = []
        for i in range(4):  # a Mercy circle: a ring of dawn light on the dial
            F = Fr(_Mini(32, 20, world=True), "down", {})
            F.r.ellipse(Mat([FLAME, FAIR, WHITE], 1, lit=0.5, mid=-0.3), 16.0, 10.0, 13.0 + i * 0.3, 6.5, 0.0)
            F.r.ellipse(Mat([TAN, FAIR], 1, lit=0.9, mid=0.5), 16.0, 10.0, 10.0, 4.6, 1.0)
            frames.append(F.r.render(outline=style.LANTERN))
        return [("mercy", style.strip(frames), (32, 20), 4, 1, 6, True, (16, 10))]


LORDS = [Morrowgrim(), Hollowmaw(), Vhal(), Curator(), Sovereign(), Leagueswallow(), Nightfather(), Dawnkeeper()]


def build(only=None) -> None:
    run_group("fam_lords", LORDS, only=only, sheet_width=3200, k=2)


if __name__ == "__main__":
    build(sys.argv[1:] or None)
