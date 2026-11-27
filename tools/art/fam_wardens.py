"""The wardens: every rift warden and the floor 2 hidden boss, except Hoarfang (boss.py). 64 x 64 frames.

    python tools/art/build_all.py fam_wardens
    python tools/art/fam_wardens.py orc_warchief grusk     # some bosses only (merges the manifest fragment)

Writes game/assets/sprites/boss/<id>_<anim>.png, their effects as fx/<id>_<effect>.png, the
fragment tools/art/manifests/fam_wardens.json and one sheet per boss, tools/art/sheets/boss_<id>.png.

Every boss is posed in 3D with bosskit, so each pose is written once and gives the down, side
and up rows. Rows are down, side (facing right), up; a one-row strip is drawn facing down unless
its boss says otherwise. The first frame of every attack is the wind-up held through the
telegraph, and no two attacks of one boss share its silhouette. Death is one row and ends in a
lying body.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import pixel  # noqa: E402
import style  # noqa: E402
from bosskit import (B_ARM, B_HEAD, B_LEG, B_TORSO, B_WEAP, MAT, Boss, Fr, Spec, add, blend, idle_poses,  # noqa: E402
                     lerp3, mul, norm, perp_to, run_group, show_face, sub, walk_poses)
from monsters import Mat  # noqa: E402
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE,  # noqa: E402
                   RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

TAU = 2 * math.pi


# ---------------------------------------------------------------- shared weapon parts
def two_hand(P, sep=4.5):
    """Put the left hand on the haft above the right."""
    d = norm(P["wd"])
    P["lh"] = add(P["rh"], mul(d, sep))
    return P


def axe(F: Fr, grip, d, L=21.0, pommel=3.5, ab=None, bias=B_WEAP, big=1.12):
    d = norm(d)
    L *= F.fit
    b = show_face(F.V, d, perp_to(d, ab or (1.0, 0.0, 0.0)))
    bot = sub(grip, mul(d, pommel))
    mid = add(grip, mul(d, L * 0.5))
    top = add(grip, mul(d, L))
    hz = F.z(grip) + bias
    F.cap("haft", bot, grip, 1.35, 1.35, z=hz - 0.06, cast=False)
    F.cap("haft", grip, mid, 1.35, 1.3, bias - 0.06, cast=False)
    F.cap("haft", mid, top, 1.3, 1.2, bias - 0.06, cast=False)
    hc = add(grip, mul(d, L - 3.0))
    s = big * (0.5 + 0.5 * F.fit)

    def P_(a, c):
        return add(hc, add(mul(d, a * s), mul(b, c * s)))

    pts = [P_(4.0, 0.6), P_(7.2, 6.0), P_(5.4, 8.6), P_(1.0, 9.8), P_(-3.4, 8.6), P_(-5.4, 6.0), P_(-2.4, 0.6)]
    F.poly("blade", pts, bias, mode="edge", cast=False)
    F.line(SLATE, P_(3.2, 1.6), P_(-1.8, 1.6), bias + 0.01)  # the bit's socket
    F.blade("iron", P_(0.6, -0.4), mul(b, -1.0), 4.4 * s, 1.3, bias - 0.02)  # back spike
    F.blade("iron", top, d, 3.0 * s, 1.0, bias - 0.03)  # top spike
    return b


# ================================================================ The Orc Warchief
SKIN_O = Mat([DEEP, PINE, GOBLIN, VENOM], 2, lit=0.74, mid=0.16)
SKIN_O_D = Mat([DEEP, PINE, GOBLIN, VENOM], 1, lit=0.8, mid=0.0)


class OrcWarchief(Boss):
    id = "orc_warchief"
    title = "The Orc Warchief (floor 2, hidden)"
    base = 58.0
    home = STEEL
    home_name = "shale"
    spec = Spec(hip=16.5, hip_u=5.4, thigh=9.4, shin=8.4, foot_u=6.4, chest_v=12.0, sh_v=17.0, sh_u=11.5,
                neck_v=19.0, head_v=4.0, upper=10.0, fore=9.6, r_thigh=5.0, r_knee=4.0, r_ankle=3.3,
                r_upper=4.9, r_elbow=4.2, r_wrist=3.4, r_hand=3.6, foot=(3.6, 1.8, 4.8),
                hoff=(0.0, -1.4, 4.2))
    anims = [("idle", 3, 6, True), ("walk", 3, 8, True), ("cleave", 3, 10, False),
             ("skull_splitter", 3, 10, False), ("war_cry", 1, 8, False), ("war_banner", 1, 8, False),
             ("loom", 1, 8, False), ("stagger", 1, 6, True), ("death", 1, 8, False)]
    attacks = ["cleave", "skull_splitter", "war_cry", "war_banner", "loom"]

    CARRY = dict(rh=(7.5, 24.0, 6.0), wd=(0.25, 0.8, -0.55), ab=(1.0, 0.2, 0.0))

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        # legs: dark trousers, iron-shod boots
        for side in ("r", "l"):
            F.leg(side, "bark", boot="dark")
        # torso: a barrel chest over a heavy gut
        F.ell(SKIN_O, F.pp((0, 1.0, 0)), F.axes("p", 7.6, 5.0, 6.4), B_TORSO - 0.2)
        F.ell(SKIN_O, F.tp((0, 6.4, 1.8)), F.axes("t", 9.4, 6.6, 8.8), B_TORSO - 0.1)
        F.ell(SKIN_O, F.tp((0, 12.6, 0.4)), F.axes("t", 12.2, 7.4, 8.6), B_TORSO)
        F.ell(SKIN_O, F.tp((0, 16.4, -3.6)), F.axes("t", 9.6, 4.6, 5.0), B_TORSO - 0.3)  # the hunched upper back
        n = F.tn((0, 0, 1))
        for sx in (-1, 1):  # the pectorals' lower edge and one war-paint slash each side
            F.line(PINE, F.tp((sx * 1.0, 10.4, 7.6)), F.tp((sx * 7.6, 11.4, 6.2)), 0.25, n=n)
            F.line(BRICK, F.tp((sx * 3.0, 17.4, 6.4)), F.tp((sx * 7.0, 13.8, 6.6)), 0.3, n=n)
        F.line(PINE, F.tp((0, 9.6, 8.6)), F.tp((0, 4.4, 8.8)), 0.25, n=n)  # the belly furrow
        bk = F.tn((0, 0, -1))
        F.line(PINE, F.tp((0, 17.0, -7.4)), F.tp((0, 5.0, -7.6)), 0.25, n=bk)  # the spine furrow
        # belt, skull buckle and the red kilt flaps
        F.ell("leather", F.pp((0, 3.0, 0.4)), F.axes("p", 8.4, 1.8, 7.0), B_TORSO + 0.1)
        pf = F.pn((0, 0, 1))
        if F.sees(pf, -0.1):
            F.sph("bone", F.pp((0, 3.0, 7.2)), 2.1, B_TORSO + 0.2)
            F.dot(INK, F.pp((-0.8, 3.2, 9.2)), B_TORSO + 0.3, n=pf)
            F.dot(INK, F.pp((0.8, 3.2, 9.2)), B_TORSO + 0.3, n=pf)
        for fsign in (1, -1):
            f0 = 6.6 * fsign
            sw = 0.6 * math.sin(TAU * ph) * fsign
            F.poly("cloth_red", [F.pp((-4.0, 2.4, f0)), F.pp((4.0, 2.4, f0)), F.pp((4.4 + sw, -7.6, f0 * 0.9)),
                                 F.pp((1.4 + sw, -6.2, f0 * 0.9)), F.pp((0.0 + sw, -8.8, f0 * 0.9)),
                                 F.pp((-1.6 + sw, -6.4, f0 * 0.9)), F.pp((-4.4 + sw, -7.6, f0 * 0.9))],
                   B_TORSO + 0.15)
        # arms with leather bracers
        for side in ("r", "l"):
            g = F.arm(side, SKIN_O)
            el, ha = sk["el_" + side], sk["hand_" + side]
            F.cap("leather", lerp3(el, ha, 0.3), lerp3(el, ha, 0.8), sp.r_elbow * 1.06, sp.r_wrist * 1.1,
                  B_ARM + 0.05, grp=g)
        # a fur mantle on the shoulders and the spiked pauldrons
        F.shag("leather", F.tp((0, 17.6, -3.6)), F.axes("t", 9.0, 2.6, 3.4), B_TORSO + 0.4, tufts=8, depth=0.22,
               a0=0.3, a1=2.84, phase=ph)
        for side, sx in (("r", 1), ("l", -1)):
            c = add(sk["sh_" + side], F.tn((sx * 2.0, 0.8, -1.0)))
            F.ell("steel", c, F.axes("t", 5.0, 3.0, 4.4), B_ARM + 0.6, sep=True)
            F.line(IRON, add(c, F.tn((sx * -2.0, 2.2, 3.0))), add(c, F.tn((sx * 3.0, 1.2, 3.6))), B_ARM + 0.62,
                   n=F.tn((0, 0.6, 1)))
            for k, (du, df) in enumerate(((1.0, 1.6), (2.4, -1.8))):
                F.blade("iron", add(c, F.tn((sx * du, 2.0, df))), F.tn((sx * 0.5, 1.0, 0.0)), 5.4 - k * 1.2, 1.5,
                        B_ARM + 0.65)
        self.head(F)
        self.weapon(F)

    def head(self, F: Fr):
        P = F.P
        jaw, eyes = P.get("jaw", 0.0), P.get("eyes", "open")
        nf = F.hn((0, 0, 1))
        F.ell(SKIN_O, F.hp((0, 0, 0)), F.axes("h", 5.4, 5.0, 5.0), B_HEAD)
        F.ell(SKIN_O, F.hp((0, -3.2 - jaw * 1.6, 1.8)), F.axes("h", 5.4, 3.0, 4.2), B_HEAD + 0.05)  # the jaw
        F.ell(SKIN_O_D, F.hp((0, 1.6, 3.8)), F.axes("h", 4.8, 1.4, 1.8), B_HEAD + 0.1)  # heavy brow
        for sx in (-1, 1):  # ears
            F.blade(SKIN_O, F.hp((sx * 4.8, 0.8, -0.6)), F.hn((sx * 1.0, 0.5, -0.35)), 5.0, 1.5, B_HEAD - 0.05)
        if jaw > 0.05:
            F.ell("mouth", F.hp((0, -2.0 - jaw * 0.9, 4.4)), F.axes("h", 3.0, 0.7 + jaw * 1.3, 1.2), B_HEAD + 0.12)
        if F.sees(nf, -0.25):
            F.line(BRICK, F.hp((-4.8, 0.5, 3.2)), F.hp((4.8, 0.5, 3.2)), B_HEAD + 0.15, n=nf, th=-0.25)  # paint band
            for sx in (-1, 1):
                e = F.hp((sx * 2.0, 0.6, 4.8))
                col = {"open": FLAME, "daze": TAN}.get(eyes, PINE)
                F.dot(col, e, B_HEAD + 0.3, n=nf, th=-0.25)
            F.dot(PINE, F.hp((0, -0.8, 5.2)), B_HEAD + 0.3, n=nf)  # nose
        for sx in (-1, 1):  # tusks over the upper lip
            F.blade("ivory", F.hp((sx * 2.6, -3.0 - jaw * 1.6, 4.0)), F.hn((sx * 0.25, 1.0, 0.3)), 4.6, 1.1,
                    B_HEAD + 0.2)
        # shaved scalp, black topknot and its tail
        F.ell("hair_dark", F.hp((0, 4.8, -1.0)), F.axes("h", 2.4, 2.1, 2.4), B_HEAD + 0.15)
        tail = F.hp((0, 4.6, -2.6)), F.hp((0.6, 0.4, -6.6))
        F.cap("hair_dark", tail[0], tail[1], 1.6, 0.9, B_HEAD + 0.1 - 1.0, cast=False)

    def weapon(self, F: Fr):
        P, sk = F.P, F.sk
        if P.get("axe") == "back":
            F_ = F.tp((4.0, 3.0, -7.4))
            axe(F, F_, F.tn((-0.4, 0.8, -0.45)), ab=F.tn((-1.0, 0.0, 0.0)), bias=-1.0)
        elif P.get("axe") == "ground":
            g = P["axe_at"]
            axe(F, g, P["wd"], ab=P.get("ab"), bias=B_WEAP)
        elif P.get("axe") != "none":
            axe(F, sk["hand_r"], P.get("wd", self.CARRY["wd"]), ab=P.get("ab", self.CARRY["ab"]))
        if P.get("banner"):
            self.banner(F, P["banner"])

    def banner(self, F: Fr, B, pole=28.0):
        """The War Banner: B = (foot of the pole, direction, wave phase). A red cloth on a crossbar
        with a bone skull, hanging to the boss's left so it never hides his face."""
        foot, d, wave = B
        d = norm(d)
        top = add(foot, mul(d, pole))
        F.cap("haft", foot, top, 1.0, 0.9, B_WEAP + 0.1, cast=False)
        F.blade("iron", top, d, 3.4, 1.3, B_WEAP + 0.1)
        side = (1.0, 0.0, 0.0)
        bar0, bar1 = add(top, mul(d, -2.0)), add(add(top, mul(d, -2.0)), mul(side, 12.0))
        F.cap("haft", bar0, bar1, 0.8, 0.8, B_WEAP + 0.12, cast=False)
        fl = []
        n = 6
        for i in range(n + 1):  # top edge along the bar
            fl.append(add(bar0, mul(side, 12.0 * i / n)))
        for i in range(n, -1, -1):  # ragged lower edge, waving
            t = i / n
            w = 1.4 * math.sin(TAU * (wave + t * 0.8))
            drop = 15.0 + (2.4 if i % 2 else 0.0) + 0.8 * w
            fl.append(add(add(bar0, mul(side, 12.0 * t)), add(mul(d, -drop), (0.0, 0.0, w))))
        zf = F.poly("cloth_red", fl, B_WEAP + 0.05)
        F.line(MAROON, add(bar0, add(mul(side, 1.0), mul(d, -1.6))), add(bar0, add(mul(side, 11.0), mul(d, -1.6))),
               z=zf + 0.01)
        mid = add(add(bar0, mul(d, -7.6)), mul(side, 6.0))
        F.sph("bone", mid, 2.2, z=zf + 0.02)
        F.dot(INK, add(mid, (-0.8, 0.3, 2.0)), z=zf + 0.03)
        F.dot(INK, add(mid, (0.8, 0.3, 2.0)), z=zf + 0.03)

    # ---------------------------------------------------------- poses
    def poses(self, anim, facing):
        sp = self.spec
        C = self.CARRY
        if anim == "idle":
            return idle_poses(4, bob=0.9, extra=lambda i, n: dict(C, lh=None, jaw=0.15 * (i % 2)))
        if anim == "walk":
            def ex(i, n):
                a = TAU * i / n
                return dict(rh=add(C["rh"], (0.0, 0.8 * math.cos(2 * a), 0.8 * math.cos(a))), wd=C["wd"], ab=C["ab"])
            return walk_poses(sp, 6, stride=5.0, lift=2.6, bob=1.0, swing=4.5, arms="l", extra=ex)
        if anim == "cleave":
            frames = [
                dict(twist=0.85, lean=0.12, drop=2.6, rf=(7.0, 0, -3.0), lf=(-6.0, 0, 5.0), hpitch=0.1, jaw=0.6,
                     rh=(12.5, 21.0, -6.0), wd=(0.55, 0.35, -0.75), ab=(0.75, 0.0, 0.55), lh=(-13.0, 28.0, 8.0)),
                dict(twist=0.3, lean=0.16, drop=2.2, rf=(7.0, 0, -3.0), lf=(-6.0, 0, 5.0), jaw=0.8,
                     rh=(11.0, 23.0, 6.0), wd=(0.9, 0.1, 0.45), ab=(-0.45, 0.0, 0.9)),
                dict(twist=-0.4, lean=0.25, drop=3.2, rf=(7.0, 0, -3.0), lf=(-6.0, 0, 5.0), jaw=1.0,
                     rh=(2.0, 22.0, 12.0), wd=(0.1, -0.05, 1.0), ab=(-1.0, 0.0, 0.1)),
                dict(twist=-0.85, lean=0.2, drop=3.2, rf=(7.0, 0, -3.0), lf=(-6.0, 0, 5.0), jaw=0.6,
                     rh=(-8.0, 21.0, 8.0), wd=(-0.8, -0.15, 0.55), ab=(-0.55, 0.0, -0.8)),
                dict(twist=-0.3, lean=0.08, drop=1.2, jaw=0.2, rh=(-2.0, 24.0, 8.0), wd=(-0.4, 0.6, 0.3),
                     ab=(-0.6, 0.2, 0.6)),
            ]
            for P in frames[1:4]:
                two_hand(P)
            frames[2]["@down"] = dict(rh=(2.0, 24.0, 7.0), wd=(0.15, -0.35, 1.0))
            frames[2]["@down"]["lh"] = add(frames[2]["@down"]["rh"], mul(norm(frames[2]["@down"]["wd"]), 4.5))
            return frames
        if anim == "skull_splitter":
            f = [
                dict(lean=-0.22, drop=1.0, hpitch=-0.3, jaw=0.7, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 3.0),
                     rh=(1.5, 47.0, -2.5), wd=(0.0, -0.45, -0.9), ab=(0.0, 0.0, -1.0)),
                dict(lean=-0.05, drop=0.6, hpitch=-0.15, jaw=0.9, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 3.0),
                     rh=(1.0, 42.0, 3.0), wd=(0.0, 0.55, -0.84), ab=(0.0, 1.0, 0.0),
                     **{"@down": dict(rh=(1.0, 38.0, 3.0), wd=(0.0, 0.45, -0.89))}),
                dict(lean=0.35, drop=3.0, jaw=1.0, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 5.0),
                     rh=(1.0, 30.0, 11.0), wd=(0.0, 0.1, 1.0), ab=(0.0, -1.0, 0.1)),
                dict(lean=0.55, drop=6.0, jaw=0.6, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 6.0),
                     rh=(1.0, 17.0, 10.0), wd=(0.0, -0.7, 0.7), ab=(0.0, -1.0, 0.0),
                     **{"@down": dict(rh=(1.0, 19.0, 6.0), wd=(0.0, -0.92, 0.38))}),
                dict(lean=0.5, drop=5.4, jaw=0.2, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 6.0),
                     rh=(1.0, 18.0, 10.0), wd=(0.0, -0.7, 0.7), ab=(0.0, -1.0, 0.0),
                     **{"@down": dict(rh=(1.0, 20.0, 6.0), wd=(0.0, -0.92, 0.38))}),
            ]
            for P in f:
                two_hand(P)
                if "@down" in P:
                    two_hand(P["@down"])
            return f
        if anim == "war_cry":
            return [
                dict(lean=-0.18, hpitch=-0.45, jaw=1.0, drop=0.5, rh=(14.0, 34.0, 2.0), wd=(0.5, 0.84, -0.2),
                     ab=(1.0, 0.0, 0.0), lh=(-17.0, 38.0, 2.0)),
                dict(lean=-0.24, hpitch=-0.55, jaw=1.2, drop=0.2, rh=(14.5, 36.0, 1.0), wd=(0.45, 0.87, -0.2),
                     ab=(1.0, 0.0, 0.0), lh=(-17.5, 40.0, 1.0)),
                dict(lean=-0.24, hpitch=-0.55, jaw=1.2, drop=0.6, roll=0.04, rh=(14.0, 35.0, 1.0),
                     wd=(0.48, 0.85, -0.2), ab=(1.0, 0.0, 0.0), lh=(-17.0, 39.0, 1.0)),
                dict(lean=-0.05, hpitch=-0.1, jaw=0.4, drop=0.4, rh=(11.0, 30.0, 6.0), wd=(0.3, 0.8, -0.4),
                     ab=(1.0, 0.2, 0.0), lh=(-12.0, 24.0, 4.0)),
            ]
        if anim == "war_banner":
            return [
                dict(axe="back", lean=-0.1, hpitch=-0.2, jaw=0.6, rh=(9.0, 43.0, 4.0), lh=(9.0, 36.0, 4.0),
                     banner=((9.0, 20.0, 4.0), (0.0, 1.0, 0.0), 0.0)),
                dict(axe="back", lean=0.1, jaw=0.9, drop=1.5, rh=(9.0, 38.0, 7.0), lh=(9.0, 31.0, 7.0),
                     banner=((9.0, 11.0, 8.0), (0.0, 1.0, -0.05), 0.25)),
                dict(axe="back", lean=0.25, jaw=1.0, drop=3.5, rh=(9.0, 30.0, 9.0), lh=(9.0, 24.0, 9.0),
                     banner=((9.0, 1.0, 5.0), (0.0, 1.0, -0.05), 0.5)),
                dict(axe="back", lean=-0.1, jaw=0.6, drop=0.5, rh=(9.0, 22.0, 8.0), lh=(-14.0, 42.0, 2.0),
                     hpitch=-0.25, banner=((9.0, 1.0, 5.0), (0.0, 1.0, -0.05), 0.75)),
            ]
        if anim == "loom":
            return [
                dict(axe="back", lean=0.35, drop=4.0, hpitch=0.25, jaw=0.5, rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0),
                     rh=(5.0, 30.0, 8.0), lh=(-5.0, 30.0, 8.0), roll=0.0),
                dict(axe="back", lean=0.15, drop=2.0, jaw=0.8, rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0),
                     rh=(13.0, 38.0, 3.0), lh=(-13.0, 38.0, 3.0), scale=1.04),
                dict(axe="back", lean=-0.1, drop=0.5, hpitch=-0.3, jaw=1.1, rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0),
                     rh=(15.0, 44.0, 0.0), lh=(-15.0, 44.0, 0.0), scale=1.08),
                dict(axe="back", lean=-0.12, drop=0.4, hpitch=-0.35, jaw=1.2, rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0),
                     rh=(15.0, 45.0, 0.0), lh=(-15.0, 45.0, 0.0), scale=1.1),
            ]
        if anim == "stagger":
            return [
                dict(lean=0.3, drop=3.5, roll=0.1, hpitch=0.35, hroll=0.2, eyes="daze", jaw=0.4,
                     rh=(9.0, 24.0, 4.0), wd=(0.1, -1.0, 0.05), ab=(1.0, 0.0, 0.0), lh=(-12.0, 16.0, 4.0)),
                dict(lean=0.24, drop=3.0, roll=-0.08, hpitch=0.25, hroll=-0.15, eyes="daze", jaw=0.3,
                     rh=(9.0, 25.0, 4.0), wd=(0.05, -1.0, 0.05), ab=(1.0, 0.0, 0.0), lh=(-11.0, 18.0, 5.0)),
            ]
        if anim == "death":
            ground_axe = dict(axe="ground", axe_at=(14.0, 1.4, 1.0), wd=(0.35, 0.0, -1.0), ab=(1.0, 0.0, 0.0))
            return [
                dict(lean=-0.3, hpitch=-0.45, jaw=1.1, drop=0.5, rh=(15.0, 36.0, 4.0), wd=(0.4, 0.6, 0.6),
                     ab=(1.0, 0.0, 0.0), lh=(-15.0, 36.0, 4.0)),
                dict(lean=-0.1, drop=4.0, root=(0.0, -1.5), jaw=0.8, rh=(13.0, 18.0, 8.0), wd=(0.2, -0.6, 0.75),
                     ab=(1.0, 0.0, 0.0), lh=(-12.0, 20.0, 6.0), eyes="daze", rf=(6.4, 0.0, 2.0), lf=(-6.4, 0.0, 1.0)),
                dict(lean=-0.05, drop=9.0, root=(0.0, -2.5), jaw=0.6, rf=(6.4, 0.0, 3.0), lf=(-6.4, 0.0, 2.0),
                     eyes="daze", rh=(13.0, 8.0, 4.0), lh=(-12.0, 8.0, 4.0), **ground_axe),
                dict(lean=-0.6, drop=11.0, root=(0.0, -3.5), off=(2.0, -2.0), jaw=0.6, hpitch=-0.3, rf=(6.0, 0.0, 6.0),
                     lf=(-6.0, 0.0, 5.0), eyes="daze", rh=(15.0, 14.0, -2.0), lh=(-15.0, 14.0, -2.0), yaw=0.35,
                     **ground_axe),
                dict(lean=-1.15, drop=13.4, root=(0.0, -3.0), off=(2.0, -10.0), jaw=0.5, hpitch=-0.2, rf=(5.0, 0.5, 11.0),
                     lf=(-5.0, 0.4, 10.0), eyes="shut", rh=(15.0, 6.0, -6.0), lh=(-8.0, 8.0, -24.0), yaw=1.3,
                     **ground_axe),
                self._fallen(0.0, eyes="shut", jaw=0.5),
                self._fallen(1.0, eyes="shut", jaw=0.3),
                self._fallen(1.0, eyes="shut", jaw=0.3, settle=True),
            ]
        raise KeyError(anim)

    def _fallen(self, t, settle=False, **kw):
        """On his back across the frame, face turned to the camera, one arm flung over his head,
        the other out beside him, the axe dropped at his side."""
        P = dict(lean=-1.5, drop=12.6 + 0.4 * t, root=(0.0, -2.0), yaw=1.5708, hyaw=0.8, off=(2.0, -12.0),
                 rf=(5.0, 0.6, 12.0), lf=(-5.0, 0.6, 11.0 - 2.0 * t), rh=(12.0, 1.8, -8.0 - 2.0 * t),
                 lh=(-6.0, 1.8, -30.0), axe="ground", axe_at=(12.0, 1.4, 10.0), wd=(0.0, 0.0, -1.0),
                 ab=(1.0, 0.0, 0.0))
        if settle:
            P["hyaw"] = 0.9
        P.update(kw)
        return P

    def fx(self):
        frames = []
        for i in range(4):
            fb = _Mini(32, 48, base=46.0)
            F = Fr(fb, "down", {})
            self.banner(F, ((7.0, 0.0, 0.0), (0.0, 1.0, 0.0), i / 4), pole=40.0)
            frames.append(F.r.render())
        img = style.strip(frames)
        return [("war_banner", img, (32, 48), 4, 1, 6, True, (16, 45))]


class _Mini(Boss):
    """A small stage for effects drawn with the boss's own parts."""

    def __init__(self, w, h, base=None, cx=None):
        self.W, self.H = w, h
        self.base = base if base is not None else h - 2.0
        self.cx = cx if cx is not None else w / 2
        self.spec = None


WARDENS = [OrcWarchief()]


def build(only=None) -> None:
    run_group("fam_wardens", WARDENS, only=only)


if __name__ == "__main__":
    build(sys.argv[1:] or None)
