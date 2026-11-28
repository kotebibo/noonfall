"""The wardens: every rift warden and the floor 2 hidden boss, except Hoarfang (boss.py). 128 x 128 frames
(designed on a 64 px stage and drawn at K = 2; see Warden).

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
from bosskit import (B_ARM, B_HEAD, B_LEG, B_TORSO, B_WEAP, MAT, Boss, Fr, Spec, add, blend, cross, idle_poses,  # noqa: E402
                     lerp3, mul, norm, perp_to, rot_t, run_group, show_face, sub, walk_poses)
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


# ================================================================ the scale of a warden
class Warden(Boss):
    """A rift warden: designed on a 64 px stage, drawn at K = 2 into 128 px frames (about three delvers
    tall), so the outline and every fixed pixel keep the delvers' density while the body gains detail."""
    K = 2.0


# ================================================================ The Orc Warchief
SKIN_O = Mat([DEEP, PINE, GOBLIN, VENOM], 2, lit=0.74, mid=0.16, tex="hide")
SKIN_O_D = Mat([DEEP, PINE, GOBLIN, VENOM], 1, lit=0.8, mid=0.0, tex="hide")
TROUSERS = MAT["bark"].textured("cloth")
MANTLE = MAT["leather"].textured("fur")


class OrcWarchief(Warden):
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
            F.leg(side, TROUSERS, boot="dark")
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
        F.shag(MANTLE, F.tp((0, 17.6, -3.6)), F.axes("t", 9.0, 2.6, 3.4), B_TORSO + 0.4, tufts=8, depth=0.22,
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
                F.eye(col, e, B_HEAD + 0.3, n=nf, th=-0.25, centre=F.hp((0, 0.6, 4.8)), brow=DEEP)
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


# ================================================================ Grusk the Unthawed
SKIN_T = Mat([MAROON, BARK, LEATHER, TAN], 2, lit=0.68, mid=0.14, tex="hide")
SKIN_T_L = Mat([BARK, LEATHER, TAN, FAIR], 1, lit=0.6, mid=0.0)
MOSS = Mat([INK, PINE, GOBLIN, VENOM], 1, lit=0.72, mid=0.0, tex="fur_fine")
FURLOIN = Mat([INK, MAROON, BARK, LEATHER], 2, lit=0.7, mid=0.1, tex="fur")
ICE_T = Mat([SLATE, STEEL, ICE, RIME, WHITE], 2, lit=0.62, mid=0.08, hi=0.93, tex="ice")
PUFF = Mat([ICE, RIME, WHITE], 1, lit=0.4, mid=-0.4)


def club(F: Fr, grip, d, L=19.0, bias=B_WEAP):
    """A frozen log: thin at the grip, swelling to a knotted, ice-crusted head."""
    d = norm(d)
    L *= F.fit
    a, m, e = sub(grip, mul(d, 2.5)), add(grip, mul(d, L * 0.5)), add(grip, mul(d, L))
    g = F.r.group()
    F.cap("bark", a, m, 2.0, 2.6, bias, grp=g, cast=False)
    F.cap("bark", m, e, 2.6, 3.6, bias, grp=g, cast=False)
    side = perp_to(d, (1.0, 0.0, 0.0))
    up = cross(d, side)
    F.sph("bark", add(m, mul(side, 2.2)), 1.3, bias + 0.05, grp=g)
    F.ell(ICE_T, add(grip, mul(d, L * 0.86)), [(d, 3.6), (side, 4.0), (up, 4.0)], bias + 0.1)
    for k, (a_, b_) in enumerate(((0.7, 1.0), (-0.8, 0.6), (0.2, -1.0))):
        n = norm(add(mul(side, a_), mul(up, b_)))
        F.blade(ICE_T, add(add(grip, mul(d, L * 0.8 + k)), mul(n, 3.0)), add(n, mul(d, 0.4)), 3.4, 1.2, bias + 0.12)


class Grusk(Warden):
    id = "grusk"
    title = "Grusk the Unthawed (Rimehollow variant warden)"
    base = 57.0
    home = RIME
    home_name = "snow"
    spec = Spec(hip=19.0, hip_u=5.6, thigh=10.0, shin=9.6, foot_u=6.6, chest_v=12.0, sh_v=17.0, sh_u=11.5,
                neck_v=18.5, head_v=3.6, upper=11.6, fore=11.2, r_thigh=5.0, r_knee=4.0, r_ankle=3.4,
                r_upper=4.6, r_elbow=3.9, r_wrist=3.6, r_hand=3.8, foot=(4.0, 1.9, 5.4), hoff=(0.0, -3.0, 6.0))
    anims = [("idle", 3, 6, True), ("walk", 3, 7, True), ("sweep", 3, 10, False), ("breath", 3, 8, False),
             ("smother", 1, 8, False), ("floe_toss", 3, 8, False), ("deep_cold", 1, 6, False),
             ("stagger", 1, 6, True), ("death", 1, 8, False)]
    attacks = ["sweep", "breath", "smother", "floe_toss", "deep_cold"]

    DRAG = dict(rh=(13.0, 14.0, 2.0), wd=(0.15, -0.42, -0.9))

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        for side in ("r", "l"):
            F.leg(side, SKIN_T)
        F.ell(ICE_T, lerp3(sk["hip_l"], sk["knee_l"], 0.55), F.axes("p", 4.6, 4.2, 4.0), B_LEG + 0.2)
        # torso: pot belly, deep chest, the hump of the back
        F.ell(SKIN_T, F.pp((0, 1.4, 0.4)), F.axes("p", 7.6, 5.2, 6.8), B_TORSO - 0.2)
        F.ell(SKIN_T, F.tp((0, 6.8, 2.0)), F.axes("t", 9.6, 7.0, 9.0), B_TORSO - 0.1)
        F.ell(SKIN_T, F.tp((0, 13.0, 0.2)), F.axes("t", 12.0, 7.4, 8.2), B_TORSO)
        F.ell(SKIN_T, F.tp((0, 17.4, -4.6)), F.axes("t", 10.0, 5.2, 5.8), B_TORSO - 0.3)
        n = F.tn((0, 0, 1))
        F.line(BARK, F.tp((-1.0, 9.8, 9.6)), F.tp((-7.0, 11.0, 7.4)), 0.25, n=n)
        F.line(BARK, F.tp((1.0, 9.8, 9.6)), F.tp((6.6, 11.2, 7.6)), 0.25, n=n)
        F.dot(BARK, F.tp((0.0, 4.6, 11.0)), 0.3, n=n)  # navel
        # the ice he has not thawed out of: his left flank, shoulder and back
        F.ell(ICE_T, F.tp((-8.4, 11.6, 1.0)), F.axes("t", 4.6, 7.0, 6.6), B_TORSO + 0.2)
        spikes = P.get("spikes", 0.0)
        for (u, v, f, du, dv, df, ln) in (
                (-11.0, 19.0, -1.0, -0.7, 1.0, -0.1, 6.0), (-7.4, 21.0, -3.0, -0.3, 1.0, -0.3, 7.0),
                (-3.0, 21.4, -5.0, 0.0, 1.0, -0.5, 5.4), (-12.6, 15.0, 1.0, -1.0, 0.6, 0.2, 4.6),
                (2.6, 20.6, -6.0, 0.3, 1.0, -0.6, 3.6 + 3.0 * spikes),
                (6.6, 19.6, -5.0, 0.6, 1.0, -0.5, 2.0 + 3.6 * spikes)):
            F.blade(ICE_T, F.tp((u, v, f)), F.tn((du, dv, df)), ln, 1.7, B_ARM + 0.7 if u < -9 else B_TORSO + 0.6)
        # moss along the spine and a hide loincloth
        F.shag(MOSS, F.tp((0.0, 18.4, -6.0)), F.axes("t", 5.4, 3.0, 2.6), B_TORSO + 0.3, tufts=6, depth=0.3,
               a0=0.4, a1=2.7, phase=ph)
        F.shag(FURLOIN, F.pp((0, -0.6, 0.6)), F.axes("p", 8.6, 4.6, 7.6), B_TORSO + 0.05, tufts=9, depth=0.18,
               a0=0.35, a1=2.8, phase=ph)
        # arms: the right bare, the left still cased in ice to a great frozen fist
        F.arm("r", SKIN_T)
        g = F.arm("l", SKIN_T)
        el, ha = sk["el_l"], sk["hand_l"]
        F.cap(ICE_T, lerp3(el, ha, 0.15), ha, sp.r_elbow * 1.3, sp.r_wrist * 1.5, B_ARM + 0.08, grp=g)
        F.ell(ICE_T, ha, F.axes("t", 5.2, 4.6, 5.0), B_ARM + 0.15)
        F.line(STEEL, lerp3(el, ha, 0.3), lerp3(el, ha, 0.75), B_ARM + 0.6, n=F.tn((0, 0.4, 1)))
        F.line(STEEL, add(ha, (-2.0, 1.4, 4.0)), add(ha, (1.6, -1.0, 4.4)), B_ARM + 0.6, n=F.tn((0, 0.3, 1)))
        for (a_, b_, c_) in ((-0.8, 0.6, 0.3), (0.2, 1.0, -0.4), (-0.4, -0.2, 1.0)):
            F.blade(ICE_T, add(ha, mul(norm((a_, b_, c_)), 3.6)), (a_, b_, c_), 3.2, 1.3, B_ARM + 0.2)
        self.head(F)
        if P.get("club") == "ground":
            club(F, P["club_at"], P["wd"], bias=B_LEG)
        elif P.get("club") != "none":
            club(F, sk["hand_r"], P.get("wd", self.DRAG["wd"]))
        if P.get("floe"):
            self.floe(F, P["floe"])
        if P.get("puff"):
            self.puff(F, P["puff"])

    def head(self, F: Fr):
        P = F.P
        jaw, eyes = P.get("jaw", 0.0), P.get("eyes", "open")
        nf = F.hn((0, 0, 1))
        F.ell(SKIN_T, F.hp((0, 0, 0)), F.axes("h", 5.2, 4.6, 5.2), B_HEAD)
        F.ell(SKIN_T, F.hp((0, -3.4 - jaw * 1.6, 2.6)), F.axes("h", 5.6, 2.8, 4.4), B_HEAD + 0.05)  # wide jaw
        F.ell(SKIN_T, F.hp((0, 1.6, 4.0)), F.axes("h", 5.0, 1.5, 1.6), B_HEAD + 0.1)  # brow ridge
        if jaw > 0.05:
            F.ell("mouth", F.hp((0, -2.6 - jaw * 0.8, 5.6)), F.axes("h", 3.6, 0.6 + jaw * 1.4, 1.2), B_HEAD + 0.12)
        F.ell(SKIN_T_L, F.hp((0, -0.4, 5.8)), F.axes("h", 2.0, 2.6, 2.4), B_HEAD + 0.25)  # the great nose
        for sx in (-1, 1):  # underbite tusks and drooping ears
            F.blade("ivory", F.hp((sx * 2.8, -3.6 - jaw * 1.6, 5.6)), F.hn((sx * 0.2, 1.0, 0.2)), 2.8, 0.9,
                    B_HEAD + 0.2)
            F.blade(SKIN_T, F.hp((sx * 5.0, 0.0, 0.0)), F.hn((sx * 1.0, -0.3, -0.5)), 3.4, 1.4, B_HEAD - 0.05)
        col = {"open": RIME, "daze": STEEL}.get(eyes, BARK)
        for sx in (-1, 1):
            F.eye(col, F.hp((sx * 2.4, 0.8, 4.8)), B_HEAD + 0.3, n=nf, th=-0.2, centre=F.hp((0, 0.8, 4.8)), brow=MAROON,
                  glint=WHITE if eyes == "open" else None)
        F.shag(MOSS, F.hp((0.6, 3.4, -2.4)), F.axes("h", 3.2, 1.9, 3.2), B_HEAD + 0.05, tufts=5, depth=0.35,
               a0=3.3, a1=6.1)
        F.ell(ICE_T, F.hp((-4.0, 1.6, -0.6)), F.axes("h", 2.4, 3.2, 3.4), B_HEAD + 0.1)  # ice on his left temple
        for u in (-2.4, 0.0, 2.4):  # an icicle beard
            F.blade(ICE_T, F.hp((u, -5.6 - jaw * 1.6, 4.4)), F.hn((u * 0.06, -1.0, 0.1)), 3.6 - abs(u) * 0.3, 1.1,
                    B_HEAD + 0.3)

    def floe(self, F: Fr, c):
        """A slab of lake ice: a flat block with jagged shards on its rim."""
        F.ell(ICE_T, c, [((1, 0, 0), 7.6), ((0, 1, 0), 3.8), ((0, 0, 1), 6.4)], B_WEAP + 0.3)
        for k in range(5):
            a = TAU * (k + 0.3) / 5
            n = (math.cos(a), 0.15, math.sin(a))
            F.blade(ICE_T, add(c, (6.0 * n[0], 1.6, 5.0 * n[2])), n, 3.4, 1.6, B_WEAP + 0.32)
        F.line(WHITE, add(c, (-4.0, 2.6, 2.0)), add(c, (1.0, 3.4, 0.0)), B_WEAP + 0.4)

    def puff(self, F: Fr, k):
        """Frost breath leaving the mouth (white and rime only; the cone itself is the telegraph)."""
        m = F.hp((0, -2.4, 7.0))
        d = F.hn((0, -0.25, 1.0))
        for i in range(3):
            F.sph(PUFF, add(m, mul(d, 3.0 + i * 3.4 * k)), 1.6 + i * 0.9 * k, B_HEAD + 1.0 + i * 0.1)

    # ---------------------------------------------------------- poses
    def poses(self, anim, facing):
        sp, D = self.spec, self.DRAG
        if anim == "idle":
            return idle_poses(4, bob=1.0, extra=lambda i, n: dict(D, lean=0.28 + 0.03 * (i % 2), jaw=0.15 * (i % 2)))
        if anim == "walk":
            def ex(i, n):
                a = TAU * i / n
                return dict(lean=0.3, rh=add(D["rh"], (0.0, 0.8 * math.cos(2 * a), 1.4 * math.cos(a))), wd=D["wd"],
                            roll=0.07 * math.cos(a))
            return walk_poses(sp, 6, stride=5.4, lift=2.2, bob=1.3, swing=5.0, arms="l", extra=ex)
        if anim == "sweep":
            st = dict(rf=(7.5, 0, -3.0), lf=(-7.0, 0, 5.0))
            return [
                dict(st, twist=0.9, lean=0.2, drop=3.0, jaw=0.6, rh=(15.0, 26.0, -8.0), wd=(0.35, 0.6, -0.7),
                     lh=(-14.0, 18.0, 9.0)),
                dict(st, twist=0.25, lean=0.25, drop=3.0, jaw=0.9, rh=(14.0, 22.0, 8.0), wd=(0.85, 0.1, 0.55),
                     lh=(-13.0, 18.0, 4.0)),
                dict(st, twist=-0.6, lean=0.35, drop=4.0, jaw=1.0, rh=(0.0, 20.0, 13.0), wd=(-0.55, -0.1, 0.85),
                     lh=(-13.0, 18.0, -2.0), **{"@down": dict(rh=(2.0, 22.0, 8.0), wd=(-0.75, -0.1, 0.65))}),
                dict(st, twist=-0.9, lean=0.3, drop=3.4, jaw=0.5, rh=(-12.0, 18.0, 6.0), wd=(-0.85, -0.3, -0.3),
                     lh=(-12.0, 18.0, -6.0)),
            ]
        if anim == "breath":
            back = dict(rh=(13.0, 22.0, -8.0), wd=(0.2, -0.5, -0.85), lh=(-14.0, 22.0, -7.0))
            return [
                dict(back, lean=-0.3, hpitch=-0.5, drop=0.0, jaw=0.15),
                dict(back, lean=0.42, hpitch=0.12, drop=3.0, jaw=1.2, puff=0.4),
                dict(back, lean=0.46, hpitch=0.14, drop=3.2, jaw=1.3, puff=1.0),
                dict(D, lean=0.3, drop=1.0, jaw=0.4),
            ]
        if anim == "smother":
            return [
                dict(D, lean=-0.12, hpitch=-0.25, jaw=0.8, lh=(-7.0, 47.0, 2.0), rf=(7.0, 0, 2.0), lf=(-7.0, 0, -2.0)),
                dict(D, lean=0.25, jaw=1.0, drop=2.0, lh=(-5.0, 34.0, 11.0)),
                dict(D, lean=0.6, hpitch=0.2, jaw=0.8, drop=6.0, lh=(-4.0, 8.0, 11.0), lf=(-7.0, 0, 3.0)),
                dict(D, lean=0.55, hpitch=0.2, jaw=0.4, drop=5.6, lh=(-4.0, 8.0, 11.0), lf=(-7.0, 0, 3.0)),
            ]
        if anim == "floe_toss":
            gc = dict(club="ground", club_at=(12.0, 21.0, -3.0), wd=(0.05, -1.0, 0.0))  # planted beside him
            return [
                dict(gc, lean=-0.1, hpitch=-0.35, jaw=0.7, drop=1.0, rh=(6.0, 43.0, 1.0), lh=(-6.0, 43.0, 1.0),
                     floe=(0.0, 47.0, 1.0)),
                dict(gc, lean=-0.32, hpitch=-0.2, jaw=0.9, drop=0.5, rh=(5.0, 42.0, -5.0), lh=(-5.0, 42.0, -5.0),
                     floe=(0.0, 45.0, -7.0)),
                dict(gc, lean=0.35, jaw=1.2, drop=3.0, rh=(5.0, 32.0, 13.0), lh=(-5.0, 32.0, 13.0),
                     floe=(0.0, 34.0, 20.0), **{"@down": dict(floe=(0.0, 36.0, 14.0))}),
                dict(gc, lean=0.45, jaw=0.6, drop=3.5, rh=(6.0, 18.0, 12.0), lh=(-6.0, 18.0, 12.0)),
            ]
        if anim == "deep_cold":
            gc = dict(club="ground", club_at=(16.0, 1.6, -10.0), wd=(0.3, 0.0, 1.0), rf=(8.0, 0, -2.0),
                      lf=(-8.0, 0, -2.0))
            return [
                dict(gc, lean=0.55, drop=7.0, hpitch=0.3, jaw=0.3, rh=(9.0, 2.0, 11.0), lh=(-9.0, 2.0, 11.0),
                     spikes=0.4),
                dict(gc, lean=0.45, drop=6.0, hpitch=-0.2, jaw=0.9, rh=(9.0, 2.0, 10.0), lh=(-9.0, 2.0, 10.0),
                     spikes=0.8, puff=0.5),
                dict(gc, lean=0.3, drop=5.0, hpitch=-0.5, jaw=1.3, rh=(9.0, 3.0, 9.0), lh=(-9.0, 3.0, 9.0),
                     spikes=1.0, puff=1.0),
                dict(gc, lean=0.32, drop=5.0, hpitch=-0.45, jaw=1.2, rh=(9.0, 3.0, 9.0), lh=(-9.0, 3.0, 9.0),
                     spikes=1.0, puff=0.8),
            ]
        if anim == "stagger":
            return [dict(D, lean=0.55, drop=4.5, roll=0.1, hpitch=0.35, hroll=0.25, eyes="daze", jaw=0.5,
                         lh=(-11.0, 6.0, 8.0)),
                    dict(D, lean=0.5, drop=4.0, roll=-0.06, hpitch=0.3, hroll=-0.1, eyes="daze", jaw=0.4,
                         lh=(-10.0, 7.0, 9.0))]
        if anim == "death":
            gc = dict(club="ground", club_at=(14.0, 1.6, -11.0), wd=(0.3, 0.0, 1.0))
            return [
                dict(D, lean=-0.3, hpitch=-0.5, jaw=1.2, drop=0.5, lh=(-16.0, 34.0, 4.0)),
                dict(D, lean=0.2, drop=4.0, jaw=0.8, eyes="daze", lh=(-12.0, 16.0, 8.0)),
                dict(gc, lean=0.4, drop=9.0, jaw=0.6, eyes="daze", rh=(10.0, 3.0, 10.0), lh=(-10.0, 3.0, 10.0),
                     rf=(7.0, 0, -4.0), lf=(-7.0, 0, -3.0)),
                dict(gc, lean=0.9, drop=12.0, jaw=0.4, eyes="shut", rh=(12.0, 3.0, 16.0), lh=(-10.0, 3.0, 18.0),
                     rf=(7.0, 0, -7.0), lf=(-7.0, 0, -6.0), yaw=-0.5, autofit=True),
                dict(gc, lean=1.3, drop=13.6, jaw=0.3, eyes="shut", rh=(12.0, 2.0, 14.0), lh=(-8.0, 2.0, 22.0),
                     rf=(6.0, 0.5, -14.0), lf=(-6.0, 0.5, -13.0), yaw=-1.2, autofit=True),
                self._fallen(0.0), self._fallen(1.0), self._fallen(1.0, shed=True),
            ]
        raise KeyError(anim)

    def _fallen(self, t, shed=False):
        """Face down across the frame, the iced arm flung out past his head, the club behind him."""
        return dict(lean=1.48, drop=14.0 + 0.4 * t, yaw=-1.5708, hyaw=-0.6, eyes="shut", jaw=0.3, autofit=True,
                    rf=(5.0, 0.6, -19.0), lf=(-6.0, 0.6, -18.0 + t), rh=(13.0, 2.0, 6.0), lh=(-6.0, 2.0, 25.0),
                    club="ground", club_at=(16.0, 1.6, -10.0), wd=(0.4, 0.0, 1.0), spikes=0.0 if shed else 0.6)

    def fx(self):
        out = []
        frames = []
        for i in range(4):
            F = Fr(_Mini(24, 24, base=17.0), "down", {})
            with F.r.local(i * TAU / 16, (12.0, 12.0)):
                self.floe(F, (0.0, 5.0, 0.0))
            frames.append(F.r.render())
        out.append(("floe", style.strip(frames), (24, 24), 4, 1, 12, True, (12, 12)))
        frames = []
        cloud = Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.4, mid=-0.3)
        for i in range(4):
            F = Fr(_Mini(32, 24), "down", {})
            k = (i + 1) / 4
            for j in range(4):
                F.r.ellipse(cloud, 4.0 + j * 6.4 * k, 12.0 + 1.4 * math.sin(j * 2.1 + i), 2.4 + j * 1.2 * k,
                            2.0 + j * 1.0 * k, j * 0.1)
            if i < 3:
                F.r.dot(style.FROST, 4.0 + 6.4 * k, 12.0, 9.0)
                F.r.dot(style.FROST, 4.0 + 12.8 * k, 11.0, 9.0)
            frames.append(F.r.render())
        out.append(("breath", style.strip(frames), (32, 24), 4, 1, 10, False, (4, 12)))
        return out


# ================================================================ knights: shared armour, helms, swords, capes
def sword(F: Fr, grip, d, L=21.0, w=1.7, guard=4.2, blade="blade", hilt="iron", grip_mat="haft", bias=B_WEAP,
          flat=None, fuller=IRON):
    """A longsword from the fist along d: pommel, grip, crossguard, a blade that shows its flat."""
    d = norm(d)
    L *= F.fit
    b = show_face(F.V, d, perp_to(d, flat or (1.0, 0.0, 0.0)), lim=1.2)
    F.sph(hilt, sub(grip, mul(d, 4.0)), 1.4, z=F.z(grip) + bias - 0.05)
    F.cap(grip_mat, sub(grip, mul(d, 3.4)), add(grip, mul(d, 1.6)), 0.95, 0.95, bias - 0.06, cast=False)
    g0 = add(grip, mul(d, 2.2))
    F.cap(hilt, add(g0, mul(b, guard)), sub(g0, mul(b, guard)), 0.95, 0.95, bias + 0.02, cast=False)
    base = add(grip, mul(d, 3.0))
    tip = add(grip, mul(d, L))
    sh = add(grip, mul(d, L - 4.0))
    pts = [add(base, mul(b, w)), add(sh, mul(b, w * 0.9)), tip, sub(sh, mul(b, w * 0.9)), sub(base, mul(b, w))]
    F.poly(blade, pts, bias, mode="edge", cast=False)
    F.line(fuller, add(base, mul(d, 1.0)), add(base, mul(d, (L - 6.0))), bias + 0.01)  # the fuller
    return tip


def cape(F: Fr, mat, ph=0.0, top_w=8.0, hem_w=11.0, length=None, back=5.0, flare=4.0, tatter=True, bias=-0.6):
    """A cloak hung from the shoulders, falling behind the body to a ragged hem near the ground."""
    sp = F.sp
    length = length if length is not None else sp.hip + sp.sh_v - 4.0
    top = [F.tp((-top_w, sp.sh_v + 0.5, -back)), F.tp((top_w, sp.sh_v + 0.5, -back))]
    lean = max(0.0, F.sk["rot"][1])
    top_v = F.sk["pel"][1] + sp.sh_v + 0.5
    hem = []
    n = 7
    for i in range(n + 1):
        t = i / n
        wav = math.sin(TAU * (ph + t * 0.9))
        h = F.pp((hem_w * (2 * t - 1), 0.0, -back - flare - 1.2 * wav - 8.0 * lean))
        v = max(2.0 + 0.45 * (back + flare), top_v - length - (1.6 if (tatter and i % 2) else 0.0))
        hem.append((h[0], v, h[2]))
    pts = [top[0], top[1]] + list(reversed(hem))
    zc = F.z(F.tp((0, sp.chest_v, -back - 3.0)))
    F.poly(mat, pts, z=zc + bias, mode="dome")


def tabard(F: Fr, mat, w=5.0, top=11.0, drop=13.0, f=None, emblem=None, ph=0.0):
    """Front and back panels of cloth from the chest to below the knees."""
    for fs in (1, -1):
        ff = (f or 6.2) * fs
        sw = 0.8 * math.sin(TAU * ph) * fs
        pts = [F.tp((-w, top, ff)), F.tp((w, top, ff)), F.pp((w + 0.6 + sw, -drop, ff * 0.95)),
               F.pp((sw, -drop - 1.6, ff * 0.95)), F.pp((-w - 0.6 + sw, -drop, ff * 0.95))]
        z = F.poly(mat, pts, B_TORSO + 0.15)
        if emblem and fs == 1:
            emblem(F, z)


def greathelm(F: Fr, metal, eye=SOUL_LIGHT, plume=None, ph=0.0, crest=True):
    """A flat-topped great helm with a cross of eye slits; an optional plume of horsehair."""
    nf = F.hn((0, 0, 1))
    F.ell(metal, F.hp((0, 0, 0)), F.axes("h", 4.8, 5.6, 4.9), B_HEAD)
    F.ell(metal, F.hp((0, -1.6, 1.8)), F.axes("h", 4.4, 3.6, 3.6), B_HEAD + 0.05)  # the face plate
    if F.sees(nf, -0.3):
        F.line(INK, F.hp((-3.6, 0.8, 4.6)), F.hp((3.6, 0.8, 4.6)), B_HEAD + 0.2, n=nf, th=-0.3)
        F.line(INK, F.hp((0, 0.8, 5.0)), F.hp((0, -3.6, 5.2)), B_HEAD + 0.2, n=nf, th=-0.3)
        for sx in (-1, 1):
            F.eye(eye, F.hp((sx * 1.8, 0.8, 4.9)), B_HEAD + 0.3, n=nf, th=-0.3, brow=None)
        for k in range(3):
            F.dot(SLATE, F.hp((2.2, -1.6 - k * 1.1, 4.6)), B_HEAD + 0.25, n=nf, th=-0.2)  # breaths
    F.ell(metal, F.hp((0, 4.6, 0)), F.axes("h", 4.0, 1.0, 4.1), B_HEAD + 0.1)  # the flat crown
    if plume:
        F.shag(plume, F.hp((0, 6.0, -1.4)), F.axes("h", 1.8, 2.6, 4.4), B_HEAD + 0.15, tufts=5, depth=0.3,
               a0=0.4, a1=3.0, phase=ph)
        F.cap(plume, F.hp((0, 5.6, -3.0)), F.hp((0.4, 1.0, -8.0 - 1.0 * math.sin(TAU * ph))), 1.6, 0.8,
              B_HEAD - 1.2, cast=False)


def plate_body(F: Fr, metal, under, cloth=None, ph=0.0, pauldron=5.0, gut=0.0):
    """Armoured legs, cuirass, fauld and pauldrons over a mail undercoat."""
    sp, sk = F.sp, F.sk
    for side in ("r", "l"):
        g = F.leg(side, under, boot=metal)
        F.cap(metal, lerp3(sk["knee_" + side], sk["ankle_" + side], 0.15), sk["ankle_" + side], sp.r_knee * 1.12,
              sp.r_ankle * 1.18, B_LEG + 0.05, grp=g)
        F.sph(metal, sk["knee_" + side], sp.r_knee * 1.2, B_LEG + 0.1, grp=g)
        F.cap(metal, lerp3(sk["hip_" + side], sk["knee_" + side], 0.25), lerp3(sk["hip_" + side], sk["knee_" + side], 0.85),
              sp.r_thigh * 1.08, sp.r_knee * 1.1, B_LEG + 0.05, grp=g)
    F.ell(under, F.pp((0, 0.6, 0)), F.axes("p", sp.hip_u + 2.6, 4.4, 5.0), B_TORSO - 0.2)
    F.frustum(metal, F.pp((0, 3.6, 0.0)), (sp.hip_u + 2.8, 5.0), F.pp((0, -3.0, 0.0)),
              (sp.hip_u + 3.8, 6.0), B_TORSO + 0.05)  # the fauld
    F.ell(metal, F.tp((0, 6.4, 0.6 + gut)), F.axes("t", sp.sh_u - 2.4, 5.6, 5.4 + gut), B_TORSO - 0.1)
    F.ell(metal, F.tp((0, sp.chest_v + 1.0, 0.4)), F.axes("t", sp.sh_u - 0.6, 6.4, 6.0), B_TORSO)
    n = F.tn((0, 0, 1))
    F.line(SLATE, F.tp((0, sp.chest_v + 5.0, 6.2)), F.tp((0, 3.0, 6.0 + gut)), 0.25, n=n)  # the cuirass ridge
    if cloth is not None:
        cloth(F)
    for side in ("r", "l"):
        g = F.arm(side, under, hand_mat=metal)
        el, ha = sk["el_" + side], sk["hand_" + side]
        F.cap(metal, lerp3(el, ha, 0.15), lerp3(el, ha, 0.85), sp.r_elbow * 1.12, sp.r_wrist * 1.2, B_ARM + 0.05,
              grp=g)
        F.sph(metal, el, sp.r_elbow * 1.15, B_ARM + 0.08, grp=g)
    for side, sx in (("r", 1), ("l", -1)):
        c = add(sk["sh_" + side], F.tn((sx * 1.2, 1.2, -0.4)))
        F.ell(metal, c, F.axes("t", pauldron, pauldron * 0.7, pauldron), B_ARM + 0.6, sep=True)
        F.ell(metal, add(c, F.tn((sx * 1.0, -2.6, 0.0))), F.axes("t", pauldron * 0.8, pauldron * 0.45, pauldron * 0.9),
              B_ARM + 0.55)
    F.ell(metal, F.tp((0, sp.neck_v - 0.6, -0.4)), F.axes("t", 4.4, 2.0, 4.2), B_TORSO + 0.5)  # gorget


# ================================================================ The Last Vigil
PALE = Mat([DEEP, SLATE, IRON, RIME, WHITE], 2, lit=0.72, mid=0.18, hi=0.96, tex="plate")
MAIL = Mat([INK, DEEP, SLATE, STEEL], 1, lit=0.75, mid=0.0, tex="scale")
VIOLET = Mat([INK, DEEP, SOUL_DARK, SOUL_LIGHT], 2, lit=0.72, mid=0.08, tex="cloth")
SHROUD = Mat([INK, DEEP, SLATE, STEEL], 2, lit=0.66, mid=0.1, tex="cloth")
WAX = Mat([TAN, FAIR, RIME, WHITE], 2, lit=0.5, mid=-0.1)
GRAVE = Mat([DEEP, SLATE, STEEL, ICE, WHITE], 2, lit=0.45, mid=-0.1, hi=0.92, tex="stone")


class LastVigil(Warden):
    id = "last_vigil"
    title = "The Last Vigil (Pale Sanctum warden, band II)"
    base = 57.0
    home = RIME
    home_name = "sanctum"
    spec = Spec(hip=20.5, hip_u=4.8, thigh=11.0, shin=10.4, foot_u=5.6, chest_v=11.5, sh_v=16.5, sh_u=10.0,
                neck_v=19.0, head_v=5.2, upper=10.0, fore=9.6, r_thigh=4.0, r_knee=3.2, r_ankle=2.7,
                r_upper=3.6, r_elbow=3.1, r_wrist=2.7, r_hand=2.8, foot=(3.0, 1.7, 4.4))
    anims = [("idle", 3, 5, True), ("walk", 3, 8, True), ("cut", 3, 10, False), ("hilt", 3, 10, False),
             ("lunge", 3, 10, False), ("lance", 3, 8, False), ("toll", 1, 8, False), ("ward", 1, 6, False),
             ("stagger", 1, 6, True), ("death", 1, 8, False)]
    attacks = ["cut", "hilt", "lunge", "lance", "toll", "ward"]

    REST = dict(rh=(1.0, 23.0, 8.0), lh=(-1.0, 25.0, 8.0), wd=(0.0, -1.0, 0.06))

    def emblem(self, F, z):
        c = F.tp((0, 7.0, 6.6))
        F.line(RIME, add(c, F.tn((0, 3.0, 0))), add(c, F.tn((0, -3.6, 0))), z=z + 0.05)
        F.line(RIME, add(c, F.tn((-2.0, 1.0, 0))), add(c, F.tn((2.0, 1.0, 0))), z=z + 0.05)

    def draw(self, F: Fr):
        P, sk = F.P, F.sk
        ph = P.get("ph", 0.0)
        cape(F, SHROUD, ph, hem_w=10.0, back=5.0, flare=5.0)
        for u in (-4.0, 3.0):  # folds down the back of the shroud
            F.line(DEEP, F.tp((u, 14.0, -7.0)), F.pp((u * 1.5, -14.0, -11.0)), -0.3, n=F.tn((0, 0, -1)))
        plate_body(F, PALE, MAIL, cloth=lambda F_: tabard(F_, VIOLET, w=4.6, ph=ph, emblem=self.emblem), ph=ph)
        for sx, k in ((1, 0), (-1, 1)):  # unlit candle stubs set in wax on the pauldrons
            base = add(sk["sh_r" if sx > 0 else "sh_l"], F.tn((sx * 1.6, 4.4, -1.0 + k)))
            F.cap(WAX, base, add(base, (0, 3.0 - k, 0)), 0.9, 0.9, B_ARM + 0.7, cast=False)
            F.dot(INK, add(base, (0, 3.4 - k, 0)), B_ARM + 0.8)
        greathelm(F, PALE, eye=SOUL_LIGHT, plume=Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.6, mid=0.0), ph=ph)
        if P.get("sword") == "ground":
            sword(F, P["sword_at"], P["wd"], bias=B_LEG, blade=GRAVE, fuller=SOUL_LIGHT, hilt=PALE)
        else:
            sword(F, sk["hand_r"], P.get("wd", self.REST["wd"]), L=22.0, w=1.9, blade=GRAVE, fuller=SOUL_LIGHT,
                  hilt=PALE)

    def poses(self, anim, facing):
        sp, R = self.spec, self.REST
        if anim == "idle":
            return idle_poses(4, bob=0.6, extra=lambda i, n: dict(R, hpitch=0.12))
        if anim == "walk":
            def ex(i, n):
                a = TAU * i / n
                return dict(rh=(8.0, 24.0 + 0.6 * math.cos(2 * a), 6.0), wd=(0.22, 0.85, -0.45))
            return walk_poses(sp, 6, stride=5.4, lift=2.6, bob=0.8, swing=4.0, arms="l", extra=ex)
        if anim == "cut":
            f = [dict(twist=0.7, lean=-0.05, drop=1.5, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 4.0),
                      rh=(9.0, 40.0, -2.0), wd=(0.3, 0.55, -0.78)),
                 dict(twist=0.2, lean=0.12, drop=1.5, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 4.0),
                      rh=(6.0, 35.0, 9.0), wd=(-0.1, 0.35, 1.0)),
                 dict(twist=-0.5, lean=0.3, drop=3.5, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 5.0),
                      rh=(-4.0, 22.0, 10.0), wd=(-0.6, -0.45, 0.65)),
                 dict(twist=-0.3, lean=0.15, drop=2.0, rh=(-3.0, 24.0, 8.0), wd=(-0.5, -0.6, 0.6))]
            for P in f:
                two_hand(P, 4.0)
            return f
        if anim == "hilt":
            f = [dict(lean=0.2, drop=2.0, twist=-0.2, rf=(6.0, 0, -4.0), lf=(-6.0, 0, 3.0), rh=(3.0, 31.0, 4.0),
                      wd=(0.25, 0.25, -0.95)),
                 dict(lean=0.35, drop=3.0, root=(0.0, 3.0), rf=(6.0, 0, -2.0), lf=(-6.0, 0, 7.0),
                      rh=(1.0, 31.0, 15.0), wd=(0.1, 0.25, -1.0)),
                 dict(lean=0.1, drop=1.5, rh=(2.0, 28.0, 8.0), wd=(0.2, 0.3, -0.95))]
            for P in f:
                two_hand(P, 3.6)
            return f
        if anim == "lunge":
            f = [dict(lean=0.45, drop=6.0, rf=(5.0, 0, -9.0), lf=(-5.0, 0, 6.0), twist=0.35, rh=(8.0, 19.0, -2.0),
                      wd=(-0.1, 0.12, 1.0), lh=(-12.0, 28.0, 8.0)),
                 dict(lean=0.55, drop=5.0, root=(0.0, 6.0), rf=(5.0, 0, -4.0), lf=(-5.0, 0, 13.0), twist=-0.1,
                      rh=(3.0, 26.0, 20.0), wd=(-0.05, 0.0, 1.0), lh=(-12.0, 26.0, -4.0)),
                 dict(lean=0.5, drop=5.0, root=(0.0, 7.0), rf=(5.0, 0, -3.0), lf=(-5.0, 0, 14.0), twist=-0.15,
                      rh=(3.0, 25.0, 21.0), wd=(-0.05, -0.1, 1.0), lh=(-12.0, 26.0, -5.0)),
                 dict(lean=0.2, drop=2.0, root=(0.0, 3.0), rf=(5.0, 0, 0.0), lf=(-5.0, 0, 6.0),
                      rh=(6.0, 22.0, 9.0), wd=(0.0, -0.5, 0.85))]
            for P in f:
                r0 = P.get("root", (0.0, 0.0))
                P["root"] = (r0[0], min(r0[1], 2.5))
                P["@down"] = dict(root=(r0[0], min(r0[1], 1.0)), lf=(-5.0, 0, min(P.get("lf", (0, 0, 6.0))[2], 6.0)),
                                  rf=(5.0, 0, max(P.get("rf", (0, 0, -6.0))[2], -6.0)))
                if "wd" in P and P["wd"][2] > 0.9:
                    P["@down"]["wd"] = (P["wd"][0], -0.4, 0.92)
                    P["@down"]["rh"] = (P["rh"][0], P["rh"][1], min(P["rh"][2], 10.0))
                    P["@side"] = dict(wd=(P["wd"][0], -0.55, 0.84), rh=(P["rh"][0], P["rh"][1], min(P["rh"][2], 12.0)))
            return f
        if anim == "lance":
            f = [dict(lean=-0.05, drop=0.5, hpitch=-0.1, rh=(0.6, 31.0, 7.0), wd=(0.0, 1.0, 0.08)),
                 dict(lean=0.25, drop=2.5, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 5.0), rh=(1.0, 30.0, 13.0),
                      wd=(0.0, 0.05, 1.0), **{"@down": dict(wd=(0.0, -0.3, 0.95))}),
                 dict(lean=0.3, drop=3.0, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 5.0), rh=(1.0, 29.0, 14.0),
                      wd=(0.0, 0.0, 1.0), **{"@down": dict(wd=(0.0, -0.35, 0.94))}),
                 dict(lean=0.1, drop=1.0, rh=(2.0, 26.0, 9.0), wd=(0.0, -0.6, 0.8))]
            for P in f:
                two_hand(P, 3.8)
                if "@down" in P:
                    P["@down"]["lh"] = add(P["rh"], mul(norm(P["@down"]["wd"]), 3.8))
            return f
        if anim == "toll":
            f = [dict(lean=-0.12, hpitch=-0.3, drop=0.5, rh=(0.6, 45.0, 4.0), wd=(0.0, -1.0, 0.05)),
                 dict(lean=0.3, drop=6.0, rh=(0.6, 24.0, 8.0), wd=(0.0, -1.0, 0.1)),
                 dict(lean=0.4, drop=7.0, hpitch=0.25, rh=(0.6, 21.0, 8.0), wd=(0.0, -1.0, 0.1)),
                 dict(lean=0.3, drop=5.0, hpitch=0.2, rh=(0.6, 22.0, 8.0), wd=(0.0, -1.0, 0.1))]
            for P in f:
                two_hand(P, -3.6)
            return f
        if anim == "ward":
            kneel = dict(drop=9.5, rf=(5.0, 0.0, -9.5), lf=(-5.0, 0.0, 4.0), lean=0.12, hpitch=0.45,
                         rh=(0.8, 23.0, 6.0), lh=(-0.8, 25.0, 6.0), wd=(0.0, -1.0, 0.04))
            return [dict(kneel, ph=0.0), dict(kneel, ph=0.25, hpitch=0.5), dict(kneel, ph=0.5, hpitch=0.42),
                    dict(kneel, ph=0.75, hpitch=0.35, drop=9.0)]
        if anim == "stagger":
            return [dict(R, lean=0.35, drop=3.5, roll=0.1, hpitch=0.4, hroll=0.2, ph=0.2),
                    dict(R, lean=0.3, drop=3.0, roll=-0.06, hpitch=0.3, hroll=-0.1, ph=0.6)]
        if anim == "death":
            ground = dict(sword="ground", sword_at=(13.0, 1.4, 2.0), wd=(0.15, 0.0, -1.0))
            return [
                dict(R, lean=-0.25, hpitch=-0.5, drop=0.5, rh=(12.0, 30.0, 8.0), lh=(-12.0, 32.0, 6.0),
                     wd=(0.3, 0.3, 0.9)),
                dict(lean=0.15, drop=9.5, rf=(5.0, 0.0, -9.5), lf=(-5.0, 0.0, 4.0), hpitch=0.5, rh=(0.8, 23.0, 6.0),
                     lh=(-0.8, 25.0, 6.0), wd=(0.0, -1.0, 0.04)),
                dict(lean=0.3, drop=11.0, rf=(5.0, 0.0, -9.5), lf=(-5.0, 0.0, -6.0), hpitch=0.6, rh=(1.0, 20.0, 6.0),
                     lh=(-1.0, 21.0, 6.0), wd=(0.35, -0.9, 0.2), autofit=True),
                dict(ground, autofit=True, lean=0.25, roll=-0.35, drop=12.0, rf=(5.0, 0.0, -9.5), lf=(-5.0, 0.0, -6.0),
                     hpitch=0.6, rh=(8.0, 10.0, 6.0), lh=(-9.0, 4.0, 6.0)),
                dict(ground, lean=-0.7, roll=-0.6, drop=14.0, yaw=-0.6, rf=(5.0, 0.4, 2.0), lf=(-5.0, 0.4, -2.0),
                     hpitch=0.2, rh=(10.0, 4.0, -6.0), lh=(-12.0, 2.0, -2.0), autofit=True),
                self._fallen(0.0), self._fallen(1.0), self._fallen(1.0, plume=True),
            ]
        raise KeyError(anim)

    def _fallen(self, t, plume=False):
        """On his back, head to the right, gauntlets crossed on his chest as if laid in state, sword beside."""
        return dict(lean=-1.5, drop=sp_hip(self) - 4.4 + 0.3 * t, yaw=-1.5708, hyaw=-0.5, autofit=True,
                    rf=(4.0, 0.6, 18.0), lf=(-4.0, 0.6, 18.0 - t), rh=(-2.0, 7.0, -10.0), lh=(2.0, 7.0, -12.0),
                    sword="ground", sword_at=(9.0, 1.4, -4.0), wd=(0.05, 0.0, 1.0), ph=0.4 if plume else 0.0)

    def fx(self):
        out = []
        frames = []
        for i, lit in enumerate((True, True, True, False)):
            F = Fr(_Mini(12, 20, base=19.0), "down", {})
            F.cap(WAX, (0.0, 1.0, 0.0), (0.0, 9.0, 0.0), 2.2, 2.0, 0.0)
            F.r.line(INK, 6.0, 8.0 - 1.0, 6.0, 9.0, 2.0)
            if lit:
                fl = 2.4 + 0.6 * math.sin(i * 2.1)
                F.r.ellipse(Mat([EMBER, FLAME, style.LANTERN], 1, lit=0.3, mid=-0.3), 6.0, 7.0 - fl, 1.3, fl, 3.0)
                F.r.dot(WHITE, 6.0, 7.0 - fl * 0.6, 4.0)
            else:
                F.r.line(STEEL, 6.0, 7.0, 7.0, 3.0, 3.0)
            frames.append(F.r.render())
        out.append(("candle", style.strip(frames), (12, 20), 4, 1, 6, False, (6, 18)))
        frames = []
        lance = Mat([INK, SOUL_DARK, SOUL_LIGHT, WHITE], 1, lit=0.5, mid=-0.2)
        for i in range(3):
            F = Fr(_Mini(32, 16, base=8.0, cx=0.0, world=True), "down", {})
            w = (1.6, 2.8, 2.2)[i]
            F.r.capsule(lance, 1.0, 8.0, 30.0, 8.0, w, w * 0.8, 0.0)
            for k in range(4):
                F.r.dot(WHITE, 4.0 + k * 7.0 + i * 2.0, 8.0 + (1 if (k + i) % 2 else -1), 1.0)
            frames.append(F.r.render())
        out.append(("lance", style.strip(frames), (32, 16), 3, 1, 12, True, (0, 8)))
        return out


def sp_hip(b):
    return b.spec.hip


# ================================================================ The Likeness
GOLD = Mat([BARK, LEATHER, TAN, FAIR, WHITE], 2, lit=0.6, mid=0.05, hi=0.9)
GOLD_D = Mat([MAROON, BARK, LEATHER, TAN], 2, lit=0.7, mid=0.1)
MIRROR = Mat([SLATE, STEEL, ICE, RIME, WHITE], 2, lit=0.35, mid=-0.25, hi=0.75, tex="ice")


def dissolve(img: np.ndarray, t: float) -> np.ndarray:
    """Remove a growing share of the pixels in an ordered pattern (a body thinning into nothing)."""
    out = img.copy()
    h, w = img.shape[:2]
    m = pixel.bayer(w, h, 4) < t
    out[m] = 0
    return out


class Likeness(Warden):
    id = "likeness"
    title = "The Likeness (Gilded Ruin warden, band II)"
    base = 58.0
    home = BARK
    home_name = "gilt"
    spec = Spec(hip=22.0, hip_u=4.2, thigh=11.8, shin=11.2, foot_u=4.8, chest_v=12.2, sh_v=17.0, sh_u=9.6,
                neck_v=19.0, head_v=5.2, upper=10.8, fore=10.4, r_thigh=3.7, r_knee=2.8, r_ankle=2.3,
                r_upper=3.0, r_elbow=2.6, r_wrist=2.2, r_hand=2.5, foot=(2.5, 1.5, 3.9))
    anims = [("idle", 3, 5, True), ("walk", 3, 7, True), ("bash", 3, 10, False), ("cut", 3, 10, False),
             ("volley", 3, 8, False), ("dash", 3, 10, False), ("face_turn", 1, 8, False), ("burst", 1, 8, False),
             ("placed", 1, 8, False), ("vanish", 1, 8, False), ("crystallise", 1, 6, False),
             ("shatterglass", 1, 10, False), ("stagger", 1, 6, True), ("death", 1, 8, False)]
    attacks = ["bash", "cut", "volley", "dash", "face_turn", "burst", "placed", "vanish", "crystallise", "shatterglass"]

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        for side in ("r", "l"):
            g = F.leg(side, GOLD, boot=GOLD_D)
            F.cap(MIRROR, lerp3(sk["knee_" + side], sk["ankle_" + side], 0.2),
                  lerp3(sk["knee_" + side], sk["ankle_" + side], 0.8), 2.2, 1.8, B_LEG + 0.05, grp=g)
            F.sph(GOLD_D, sk["knee_" + side], 2.4, B_LEG + 0.1, grp=g)
        F.ell(GOLD, F.pp((0, 0.8, 0)), F.axes("p", 5.2, 3.6, 4.0), B_TORSO - 0.2)
        F.ell(GOLD_D, F.tp((0, 5.6, 0)), F.axes("t", 3.8, 4.0, 3.4), B_TORSO - 0.1)  # the wasp waist
        F.ell(GOLD, F.tp((0, 12.2, 0)), F.axes("t", 8.2, 6.0, 5.2), B_TORSO)
        n = F.tn((0, 0, 1))
        F.ell(MIRROR, F.tp((0, 12.0, 3.6)), F.axes("t", 4.4, 3.8, 1.8), B_TORSO + 0.1)  # the breast mirror
        F.line(STEEL, F.tp((-2.6, 14.0, 5.0)), F.tp((1.6, 10.0, 5.2)), 0.3, n=n)  # a crack across it
        F.ell(MIRROR, F.tp((0, 12.0, -3.4)), F.axes("t", 4.6, 4.0, 1.8), B_TORSO + 0.1)  # and one on the back
        F.ell(GOLD, F.tp((0, sp.neck_v - 1.2, 0)), F.axes("t", 2.0, 2.2, 2.0), B_TORSO + 0.4)
        form = P.get("form")
        for side, sx in (("r", 1), ("l", -1)):
            g = F.arm(side, GOLD, hand_mat=GOLD_D)
            el, ha = sk["el_" + side], sk["hand_" + side]
            F.cap(MIRROR, lerp3(el, ha, 0.2), lerp3(el, ha, 0.8), 2.0, 1.7, B_ARM + 0.05, grp=g)
            F.sph(GOLD_D, sk["sh_" + side], 3.0, B_ARM + 0.5, sep=True)
        if form == "shield":
            ha = sk["hand_l"]
            d = norm(P.get("sd", (0.0, 0.0, 1.0)))
            F.ell(MIRROR, add(ha, mul(d, 2.0)), [(d, 1.4), (perp_to(d, (1, 0, 0)), 7.6), (perp_to(d, (0, 1, 0)), 8.6)],
                  B_ARM + 0.4)
            F.ell(GOLD_D, add(ha, mul(d, 2.6)), [(d, 0.8), (perp_to(d, (1, 0, 0)), 1.8), (perp_to(d, (0, 1, 0)), 1.8)],
                  B_ARM + 0.5)
        if form in ("blade", "dash"):
            ha, el = sk["hand_r"], sk["el_r"]
            d = norm(P.get("bd", sub(ha, el)))
            b = show_face(F.V, d, perp_to(d, (1.0, 0.0, 0.0)))
            L = 15.0 * F.fit
            pts = [add(ha, mul(b, 2.0)), add(add(ha, mul(d, L * 0.7)), mul(b, 1.8)), add(ha, mul(d, L)),
                   add(add(ha, mul(d, L * 0.6)), mul(b, -1.2)), add(ha, mul(b, -1.6))]
            F.poly(MIRROR, pts, B_WEAP + 0.2, mode="edge", cast=False)
        if form == "bow":
            ha = sk["hand_l"]
            aim = norm(P.get("aim", (0.0, 0.0, 1.0)))
            up = perp_to((0.0, 1.0, 0.0), aim)
            tips = [add(add(ha, mul(up, s_ * 9.0)), mul(aim, -3.0)) for s_ in (1, -1)]
            F.cap(MIRROR, tips[0], add(ha, mul(aim, 1.2)), 1.2, 1.4, B_WEAP + 0.2, cast=False)
            F.cap(MIRROR, add(ha, mul(aim, 1.2)), tips[1], 1.4, 1.2, B_WEAP + 0.2, cast=False)
            nock = sk["hand_r"]
            F.line(RIME, tips[0], nock, B_WEAP + 0.25)
            F.line(RIME, nock, tips[1], B_WEAP + 0.25)
            if P.get("arrow", True):
                F.line(WHITE, nock, add(ha, mul(aim, 5.0)), B_WEAP + 0.3)
        self.head(F)
        sh = P.get("shell", 0.0)
        if sh > 0:
            self.shell(F, sh, P.get("burst", 0.0))

    def head(self, F: Fr):
        nf = F.hn((0, 0, 1))
        P = F.P
        # a thin gilt ring behind the head, standing up like a halo
        ring = [F.hp((math.cos(a) * 7.4, 1.0 + math.sin(a) * 7.4, -2.6)) for a in np.linspace(0, TAU, 25)[:-1]]
        F.poly(GOLD, ring, B_HEAD - 1.4, mode="edge")
        F.ell(GOLD_D, F.hp((0, 0, 0)), F.axes("h", 4.2, 5.4, 4.0), B_HEAD)  # the gilt rim of the face
        if F.sees(nf, -0.15):
            F.ell(MIRROR, F.hp((0, 0, 1.2)), F.axes("h", 3.6, 4.8, 3.0), B_HEAD + 0.1)  # no face: a mirror
            F.line(WHITE, F.hp((-1.8, 2.4, 4.0)), F.hp((0.6, -1.6, 4.1)), B_HEAD + 0.3, n=nf, th=-0.15)
        F.blade(GOLD, F.hp((0, 5.0, 0)), F.hn((0, 1, -0.1)), 3.0, 1.0, B_HEAD + 0.1)
        if P.get("shards"):  # the face mirror broken across the floor beside the head
            h = F.sk["head"]
            for k, (du, df, a) in enumerate(((5.0, 3.0, 0.4), (-3.0, 6.0, 2.0), (7.0, -2.0, 3.9), (1.0, 8.0, 5.1))):
                F.blade(MIRROR, (h[0] + du, 0.8, h[2] + df), (math.cos(a), 0.0, math.sin(a)), 3.0, 1.2, B_LEG)

    def shell(self, F: Fr, k, burst=0.0):
        """The crystal shell: mirror shards standing round the body; burst throws them outward."""
        c = F.tp((0, 6.0, 0))
        for i in range(9):
            a = TAU * (i + 0.5) / 9
            r_ = 11.0 + 9.0 * burst
            base = add(c, (math.cos(a) * r_, -10.0 + 7.0 * (i % 3) + 6.0 * burst * math.sin(a * 2), math.sin(a) * r_ * 0.8))
            ln = (6.0 + 3.0 * (i % 2)) * k * (1.0 - 0.4 * burst)
            d = norm((math.cos(a) * (0.3 + burst), 1.0 - burst * 0.8, math.sin(a) * (0.3 + burst)))
            F.blade(MIRROR, base, d, ln, 2.0, z=F.z(base) + 2.0)

    # ---------------------------------------------------------- poses
    def poses(self, anim, facing):
        sp = self.spec
        if anim == "idle":
            return idle_poses(4, bob=0.6, extra=lambda i, n: dict(lift=0.6 * math.sin(TAU * i / n),
                                                                     rf=(4.0, 0.6, 0.0), lf=(-4.0, 0.6, 0.0)))
        if anim == "walk":  # a glide: the feet barely leave the ground
            return walk_poses(sp, 4, stride=4.2, lift=1.0, bob=0.4, swing=2.5)
        if anim == "bash":
            return [dict(form="shield", lean=0.25, drop=3.5, rf=(5.0, 0, -5.0), lf=(-5.0, 0, 4.0), twist=-0.3,
                         lh=(-3.0, 27.0, 9.0), rh=(6.0, 24.0, -3.0)),
                    dict(form="shield", lean=0.4, drop=3.0, root=(0.0, 3.0), rf=(5.0, 0, -2.0), lf=(-5.0, 0, 8.0),
                         twist=-0.45, lh=(-1.0, 28.0, 16.0), rh=(6.0, 24.0, -4.0)),
                    dict(form="shield", lean=0.15, drop=1.5, lh=(-4.0, 26.0, 9.0), rh=(6.0, 24.0, 0.0))]
        if anim == "cut":
            return [dict(form="blade", twist=0.6, lean=-0.05, drop=1.0, rh=(8.0, 40.0, -3.0), bd=(0.2, 0.5, -0.85),
                         lh=(-10.0, 30.0, 6.0), rf=(5.0, 0, -3.0), lf=(-5.0, 0, 4.0)),
                    dict(form="blade", twist=-0.3, lean=0.25, drop=2.5, rh=(-2.0, 28.0, 12.0), bd=(-0.4, -0.3, 0.86),
                         lh=(-10.0, 26.0, -2.0), rf=(5.0, 0, -3.0), lf=(-5.0, 0, 4.0)),
                    dict(form="blade", twist=-0.6, lean=0.2, drop=2.0, rh=(-8.0, 22.0, 8.0), bd=(-0.8, -0.4, 0.3),
                         lh=(-10.0, 24.0, -4.0))]
        if anim == "volley":
            return [dict(form="bow", twist=-0.7, lean=-0.05, drop=0.5, rf=(4.0, 0, -4.0), lf=(-4.0, 0, 5.0),
                         lh=(-2.0, 32.0, 14.0), rh=(4.0, 33.0, -1.0), aim=(0.0, 0.0, 1.0)),
                    dict(form="bow", twist=-0.7, lean=0.0, drop=0.5, rf=(4.0, 0, -4.0), lf=(-4.0, 0, 5.0),
                         lh=(-2.0, 32.0, 14.0), rh=(3.0, 33.0, 8.0), aim=(0.0, 0.0, 1.0), arrow=False),
                    dict(form="bow", twist=-0.5, drop=0.3, lh=(-4.0, 30.0, 12.0), rh=(5.0, 28.0, 4.0),
                         aim=(0.0, 0.0, 1.0), arrow=False)]
        if anim == "dash":
            return [dict(form="dash", lean=0.6, drop=7.0, rf=(4.5, 0, -9.0), lf=(-4.5, 0, 5.0), rh=(8.0, 22.0, -10.0),
                         lh=(-8.0, 22.0, -10.0), bd=(0.1, 0.0, -1.0)),
                    dict(form="dash", lean=0.7, drop=6.0, root=(0.0, 3.0), rf=(4.5, 1.5, -8.0), lf=(-4.5, 0, 9.0),
                         rh=(4.0, 26.0, 16.0), lh=(-8.0, 22.0, -10.0), bd=(-0.05, -0.2, 1.0),
                         **{"@down": dict(root=(0.0, 0.0), lf=(-4.5, 0, 5.0), rh=(4.0, 26.0, 10.0))}),
                    dict(form="dash", lean=0.3, drop=3.0, rh=(6.0, 22.0, 6.0), lh=(-6.0, 22.0, -2.0),
                         bd=(0.0, -0.6, 0.8))]
        if anim == "face_turn":
            return [dict(rh=(3.0, 39.0, 6.0), lh=(-3.0, 39.0, 6.0), hroll=0.25, drop=0.5),
                    dict(rh=(4.0, 38.0, 5.0), lh=(-2.0, 40.0, 5.0), hroll=-0.2, hyaw=0.9, drop=0.5),
                    dict(hyaw=0.0, drop=0.3, rh=(9.0, 22.0, 4.0), lh=(-9.0, 22.0, 4.0))]
        if anim == "burst":
            return [dict(lean=0.3, drop=4.0, hpitch=0.3, rh=(-4.0, 31.0, 6.0), lh=(4.0, 31.0, 6.0),
                         rf=(5.0, 0, 0.0), lf=(-5.0, 0, 0.0)),
                    dict(lean=-0.05, drop=0.5, hpitch=-0.1, rh=(16.0, 36.0, 2.0), lh=(-16.0, 36.0, 2.0),
                         rf=(6.0, 0, 0.0), lf=(-6.0, 0, 0.0)),
                    dict(lean=-0.1, drop=0.5, rh=(14.0, 28.0, 3.0), lh=(-14.0, 28.0, 3.0))]
        if anim == "placed":
            return [dict(lean=-0.1, rh=(4.0, 46.0, 3.0), lh=(-9.0, 22.0, 6.0), hpitch=-0.3, roll=-0.08),
                    dict(lean=0.3, drop=2.0, rh=(3.0, 22.0, 13.0), lh=(-9.0, 22.0, 2.0), hpitch=0.1,
                         **{"@down": dict(rh=(3.0, 24.0, 9.0))}),
                    dict(lean=0.1, drop=1.0, rh=(7.0, 21.0, 6.0), lh=(-8.0, 22.0, 3.0))]
        if anim == "vanish":
            wrap = dict(yaw=0.7, lean=0.1, rh=(-5.0, 31.0, 5.0), lh=(5.0, 29.0, 5.0), hpitch=0.3, drop=1.0)
            return [dict(wrap), dict(wrap, dissolve=0.35), dict(wrap, dissolve=0.7)]
        if anim == "crystallise":
            v = dict(rh=(10.0, 44.0, 0.0), lh=(-10.0, 44.0, 0.0), hpitch=-0.35, lean=-0.1)
            return [dict(v, shell=0.25), dict(v, shell=0.55), dict(v, shell=0.85), dict(v, shell=1.0, drop=0.6)]
        if anim == "shatterglass":
            tight = dict(lean=0.25, drop=4.0, hpitch=0.4, rh=(3.0, 26.0, 5.0), lh=(-3.0, 26.0, 5.0),
                         rf=(4.0, 0, 0.0), lf=(-4.0, 0, 0.0))
            return [dict(tight, shell=1.0), dict(tight, shell=1.0, burst=0.5, lean=-0.1, drop=1.0,
                                                 rh=(15.0, 32.0, 2.0), lh=(-15.0, 32.0, 2.0)),
                    dict(tight, shell=0.8, burst=1.0, lean=-0.15, drop=0.5, rh=(15.0, 30.0, 2.0),
                         lh=(-15.0, 30.0, 2.0))]
        if anim == "stagger":
            return [dict(lean=0.3, drop=3.0, roll=0.12, hroll=0.35, hpitch=0.3, rh=(8.0, 14.0, 6.0)),
                    dict(lean=0.25, drop=2.6, roll=-0.08, hroll=-0.25, hpitch=0.25, lh=(-8.0, 15.0, 6.0))]
        if anim == "death":
            return [
                dict(lean=-0.3, hpitch=-0.5, rh=(14.0, 36.0, 4.0), lh=(-14.0, 34.0, 4.0), shell=0.4, burst=1.0),
                dict(lean=0.2, drop=6.0, hpitch=0.4, hroll=0.3, rh=(8.0, 12.0, 6.0), lh=(-8.0, 12.0, 6.0)),
                dict(lean=0.3, drop=11.0, rf=(4.0, 0, -9.0), lf=(-4.0, 0, -8.0), hpitch=0.5, rh=(7.0, 4.0, 7.0),
                     lh=(-7.0, 4.0, 7.0)),
                dict(lean=-0.6, drop=13.0, yaw=0.6, rf=(4.0, 0.5, 6.0), lf=(-4.0, 0.5, 4.0), hpitch=-0.2,
                     rh=(10.0, 6.0, -4.0), lh=(-10.0, 6.0, -4.0), autofit=True),
                dict(lean=-1.2, drop=15.0, yaw=1.2, rf=(4.0, 0.5, 13.0), lf=(-4.0, 0.5, 11.0),
                     rh=(11.0, 2.0, -6.0), lh=(-11.0, 2.0, -6.0), autofit=True),
                self._fallen(0.0), self._fallen(1.0), self._fallen(1.0, cracked=True),
            ]
        raise KeyError(anim)

    def _fallen(self, t, cracked=False):
        return dict(lean=-1.52, drop=self.spec.hip - 3.4 + 0.3 * t, yaw=1.5708, hyaw=0.7, autofit=True,
                    rf=(3.5, 0.6, 17.0), lf=(-4.0, 0.6, 15.5 + t), rh=(10.0, 1.6, -6.0), lh=(-6.0, 1.6, -26.0),
                    shards=cracked)

    def frame(self, facing, P):
        img = Boss.frame(self, facing, P)
        k = P.get("dissolve", 0.0)
        return dissolve(img, k) if k else img

    def fx(self):
        out = []
        # the mask: drawn in greys so the game can tint it with the owner's slot colour (multiply)
        F = Fr(_Mini(14, 16, base=8.0, cx=7.0), "down", {})
        F.r.ellipse(Mat([STEEL, IRON, RIME, WHITE], 2, lit=0.4, mid=-0.2), 7.0, 8.0, 5.2, 6.4, 0.0)
        for sx in (-1, 1):
            F.r.line(INK, 7.0 + sx * 2.6 - 1.0, 7.0, 7.0 + sx * 2.6 + 0.6, 7.0, 1.0)
        F.r.line(STEEL, 6.0, 11.0, 8.0, 11.0, 1.0)
        out.append(("mask", F.r.render(), (14, 16), 1, 1, 1, False, (7, 8)))
        frames = []
        for k, burst in ((1.0, 0.0), (1.0, 0.0), (0.8, 0.45)):
            F = Fr(self, "down", dict(shell=k))
            F.sk = __import__("bosskit").skeleton(self.spec, {})
            self.shell(F, k, burst)
            img = F.r.render()
            if len(frames) == 1:  # cracked: dark seams through every shard
                m = img[..., 3] > 0
                cr = (np.indices(m.shape).sum(axis=0) % 7 == 0) & m & ~((img[..., 0] == INK[0]) & (img[..., 1] == INK[1]))
                img[cr] = SLATE
            frames.append(img)
        out.append(("shell", style.strip(frames), (64, 64), 3, 1, 6, False, (32, 56)))
        return out


# ================================================================ Ser Halrec the Forsworn
BLACKPLATE = Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.66, mid=0.12, hi=0.95, tex="plate")
WINE = Mat([INK, MAROON, BRICK, EMBER], 2, lit=0.72, mid=0.1, tex="cloth")
CHAIN_C = IRON


def chain(F: Fr, a, b, n=6, bias=B_ARM + 0.3, sag=0.0):
    """A chain of links from a to b: alternating Iron and Slate pixels, sagging by `sag`."""
    pts = []
    for i in range(n + 1):
        t = i / n
        p = lerp3(a, b, t)
        pts.append((p[0], p[1] - sag * 4 * t * (1 - t), p[2]))
    for i in range(n):
        F.cap("iron", pts[i], pts[i + 1], 0.9, 0.9, z=F.z(pts[i]) + bias, cast=False)
        F.dot(RIME if i % 2 == 0 else SLATE, pts[i], z=F.z(pts[i]) + bias + 0.05)


class Halrec(Warden):
    id = "halrec"
    title = "Ser Halrec the Forsworn (Sanguine Bastion warden, band I)"
    base = 57.0
    home = MAROON
    home_name = "keep"
    spec = Spec(hip=20.5, hip_u=4.8, thigh=11.0, shin=10.4, foot_u=5.6, chest_v=11.5, sh_v=16.5, sh_u=10.2,
                neck_v=19.0, head_v=5.0, upper=10.0, fore=9.6, r_thigh=4.0, r_knee=3.2, r_ankle=2.7,
                r_upper=3.6, r_elbow=3.1, r_wrist=2.7, r_hand=2.8, foot=(3.0, 1.7, 4.4))
    anims = [("idle", 3, 5, True), ("walk", 3, 8, True), ("cut", 3, 10, False), ("lunge", 3, 10, False),
             ("shackle_ring", 1, 10, False), ("oath", 1, 6, False), ("stagger", 1, 6, True), ("death", 1, 8, False)]
    attacks = ["cut", "lunge", "shackle_ring", "oath"]

    CARRY = dict(rh=(10.0, 16.0, 4.0), wd=(0.1, -0.55, 0.83))

    def row_facing(self, anim):
        return "up" if anim == "oath" else "down"  # he kneels facing the altar, his branded back to the hall

    def emblem(self, F, z):
        c = F.tp((0, 5.4, 6.8))  # a broken sword: the oath he forswore
        F.line(INK, add(c, F.tn((0, 3.6, 0))), add(c, F.tn((0, 0.6, 0))), z=z + 0.05)
        F.line(INK, add(c, F.tn((0.6, -0.6, 0))), add(c, F.tn((0.6, -3.6, 0))), z=z + 0.05)
        F.line(INK, add(c, F.tn((-2.0, 2.0, 0))), add(c, F.tn((2.0, 2.0, 0))), z=z + 0.05)

    def draw(self, F: Fr):
        P, sk = F.P, F.sk
        ph = P.get("ph", 0.0)
        plate_body(F, BLACKPLATE, MAIL, cloth=lambda F_: tabard(F_, WINE, w=4.8, top=8.6, ph=ph, emblem=self.emblem),
                   ph=ph, pauldron=5.4)
        # the oath brand on his back: dull ember, white-hot in the break window
        bk = F.tn((0, 0, -1))
        brand = P.get("brand", 0)
        if F.sees(bk, 0.0):
            col = (BRICK, EMBER, WHITE)[brand]
            c = F.tp((0, 13.4, -6.6))
            for a3, b3 in (((-2.6, 2.6, 0), (2.6, -2.6, 0)), ((2.6, 2.6, 0), (-2.6, -2.6, 0)), ((0, 3.4, 0), (0, -3.4, 0))):
                F.line(col, add(c, F.tn(a3)), add(c, F.tn(b3)), 0.6, n=bk)
            if brand == 2:
                for a3 in ((-3.4, 0, 0), (3.4, 0, 0), (0, 4.2, 0)):
                    F.dot(RIME, add(c, F.tn(a3)), 0.6, n=bk)
        # manacles and their broken chains
        for side in ("r", "l"):
            el, ha = sk["el_" + side], sk["hand_" + side]
            cuff = lerp3(el, ha, 0.72)
            F.cap("iron", lerp3(el, ha, 0.62), lerp3(el, ha, 0.82), 3.2, 3.2, B_ARM + 0.2)
            swing = P.get("chains")
            if swing is None:
                chain(F, cuff, add(cuff, (0.6, -7.0, 0.6)), n=4, sag=0.0)
            else:
                d = norm(sub(cuff, F.tp((0, 10, 0))))
                d = norm((d[0], 0.15, d[2]))
                chain(F, cuff, add(cuff, mul(d, swing)), n=6)
        # helm: a great helm with a split crest
        greathelm(F, BLACKPLATE, eye=EMBER, plume=None)
        for sx in (-1, 1):
            F.blade(BLACKPLATE, F.hp((sx * 1.0, 5.0, -0.6)), F.hn((sx * 0.5, 1.0, -0.4)), 4.4, 1.3, B_HEAD + 0.15)
        if P.get("sword") == "ground":
            sword(F, P["sword_at"], P["wd"], bias=B_LEG, L=20.0)
        else:
            sword(F, sk["hand_r"], P.get("wd", self.CARRY["wd"]), L=20.0, w=1.7)

    def poses(self, anim, facing):
        sp, C = self.spec, self.CARRY
        if anim == "idle":
            return idle_poses(4, bob=0.6, extra=lambda i, n: dict(C, hpitch=0.05))
        if anim == "walk":
            def ex(i, n):
                a = TAU * i / n
                return dict(rh=add(C["rh"], (0.0, 0.6 * math.cos(2 * a), 1.2 * math.cos(a))), wd=C["wd"])
            return walk_poses(sp, 6, stride=5.2, lift=2.6, bob=0.8, swing=4.0, arms="l", extra=ex)
        if anim == "cut":  # a backhand draw from his left hip across the front
            return [dict(twist=-0.75, lean=0.15, drop=2.5, rf=(6.0, 0, 4.0), lf=(-6.0, 0, -3.0), rh=(-9.0, 22.0, 3.0),
                         wd=(-0.55, -0.15, -0.8), lh=(-12.0, 22.0, -2.0)),
                    dict(twist=-0.1, lean=0.2, drop=2.5, rf=(6.0, 0, 4.0), lf=(-6.0, 0, -3.0), rh=(4.0, 27.0, 11.0),
                         wd=(0.3, 0.1, 0.95), lh=(-10.0, 24.0, 0.0)),
                    dict(twist=0.6, lean=0.25, drop=3.0, rf=(6.0, 0, 4.0), lf=(-6.0, 0, -3.0), rh=(12.0, 28.0, 5.0),
                         wd=(0.85, 0.2, -0.45), lh=(-10.0, 24.0, 4.0)),
                    dict(twist=0.3, lean=0.1, drop=1.5, rh=(11.0, 22.0, 4.0), wd=(0.4, -0.6, 0.6))]
        if anim == "lunge":
            f = [dict(twist=0.5, lean=0.35, drop=6.0, rf=(5.0, 0, -9.0), lf=(-5.0, 0, 6.0), rh=(9.0, 33.0, -2.0),
                      wd=(-0.1, 0.0, 1.0), lh=(-10.0, 31.0, 12.0)),
                 dict(twist=-0.2, lean=0.55, drop=5.0, root=(0.0, 2.5), rf=(5.0, 0, -5.0), lf=(-5.0, 0, 9.0),
                      rh=(3.0, 28.0, 13.0), wd=(-0.05, -0.15, 1.0), lh=(-12.0, 26.0, -6.0)),
                 dict(twist=-0.25, lean=0.55, drop=5.0, root=(0.0, 2.5), rf=(5.0, 0, -5.0), lf=(-5.0, 0, 9.0),
                      rh=(3.0, 27.0, 13.0), wd=(-0.05, -0.2, 1.0), lh=(-12.0, 26.0, -6.0)),
                 dict(lean=0.15, drop=2.0, rh=(8.0, 20.0, 7.0), wd=(0.1, -0.6, 0.8))]
            for P in f:
                P["@down"] = dict(root=(0.0, 0.0), lf=(-5.0, 0, 5.0), rh=(P["rh"][0], P["rh"][1], min(P["rh"][2], 9.0)),
                                  wd=(P["wd"][0], -0.45, 0.9))
                P["@side"] = dict(wd=(P["wd"][0], -0.5, 0.86), rh=(P["rh"][0], P["rh"][1], min(P["rh"][2], 10.0)))
            return f
        if anim == "shackle_ring":
            return [dict(C, lean=0.1, drop=2.0, rh=(14.0, 18.0, 2.0), lh=(-14.0, 18.0, 2.0), wd=(0.4, -0.7, 0.5),
                         chains=None),
                    dict(C, twist=0.5, drop=2.5, rh=(15.0, 26.0, -3.0), lh=(-15.0, 26.0, 3.0), wd=(0.8, 0.0, -0.5),
                         chains=13.0),
                    dict(C, twist=-0.4, drop=2.5, rh=(15.0, 26.0, 3.0), lh=(-15.0, 26.0, -3.0), wd=(0.8, 0.0, 0.5),
                         chains=16.0),
                    dict(C, twist=0.2, drop=2.5, rh=(15.5, 27.0, 0.0), lh=(-15.5, 27.0, 0.0), wd=(0.9, 0.0, 0.0),
                         chains=16.0),
                    dict(C, drop=1.0, rh=(12.0, 18.0, 4.0), lh=(-12.0, 18.0, 4.0), wd=C["wd"])]
        if anim == "oath":
            kneel = dict(drop=9.5, rf=(5.0, 0.0, -9.5), lf=(-5.0, 0.0, 4.0), lean=0.2, hpitch=0.5,
                         rh=(0.8, 23.0, 7.0), lh=(-0.8, 25.0, 7.0), wd=(0.0, -1.0, 0.04))
            return [dict(kneel, brand=0), dict(kneel, brand=1, ph=0.2), dict(kneel, brand=2, ph=0.4, hpitch=0.55),
                    dict(kneel, brand=2, ph=0.6, hpitch=0.55), dict(kneel, brand=1, lean=0.0, hpitch=-0.2, ph=0.8)]
        if anim == "stagger":
            return [dict(C, lean=0.35, drop=3.5, roll=0.1, hpitch=0.4, hroll=0.2, ph=0.2),
                    dict(C, lean=0.3, drop=3.0, roll=-0.06, hpitch=0.3, hroll=-0.1, ph=0.6)]
        if anim == "death":
            ground = dict(sword="ground", sword_at=(-12.0, 1.4, 4.0), wd=(0.2, 0.0, -1.0))
            return [
                dict(C, lean=-0.3, hpitch=-0.5, drop=0.5, rh=(13.0, 30.0, 6.0), lh=(-13.0, 32.0, 6.0),
                     wd=(0.3, 0.4, 0.86)),
                dict(C, lean=0.3, drop=6.0, hpitch=0.4, rh=(10.0, 14.0, 8.0), wd=(0.2, -0.7, 0.7)),
                dict(ground, lean=0.35, drop=10.5, rf=(5.0, 0.0, -9.5), lf=(-5.0, 0.0, -8.0), hpitch=0.6,
                     rh=(8.0, 6.0, 8.0), lh=(-8.0, 6.0, 8.0)),
                dict(ground, lean=0.9, drop=13.0, rf=(5.0, 0.0, -11.0), lf=(-5.0, 0.0, -10.0), hpitch=0.3,
                     rh=(10.0, 3.0, 14.0), lh=(-10.0, 3.0, 14.0), yaw=-0.4, autofit=True),
                dict(ground, lean=1.3, drop=14.5, rf=(5.0, 0.5, -15.0), lf=(-5.0, 0.5, -14.0), rh=(12.0, 2.0, 12.0),
                     lh=(-10.0, 2.0, 16.0), yaw=-1.1, autofit=True),
                self._fallen(0.0), self._fallen(1.0), self._fallen(1.0, cold=True),
            ]
        raise KeyError(anim)

    def _fallen(self, t, cold=False):
        """Face down, the brand on his back gone cold, one hand still reaching for the sword."""
        return dict(lean=1.5, drop=self.spec.hip - 5.6 + 0.3 * t, yaw=-1.5708, hyaw=-0.7, autofit=True,
                    rf=(5.0, 0.6, -18.0), lf=(-4.0, 0.6, -17.0 + t), rh=(12.0, 1.8, 6.0), lh=(-9.0, 1.8, 14.0 + t),
                    sword="ground", sword_at=(-13.0, 1.4, 8.0), wd=(0.15, 0.0, 1.0), brand=0 if cold else 1)

    def fx(self):
        frames = []
        bolt = Mat([INK, SOUL_DARK, SOUL_LIGHT, WHITE], 1, lit=0.4, mid=-0.3)
        for i in range(4):
            F = Fr(_Mini(16, 32, base=30.0, world=True), "down", {})
            if i < 3:
                xs = [8.0, 6.0, 10.0, 7.0, 9.0][: 3 + i]
                pts = [(8.0 + (k % 2) * 2.0 - 1.0, 2.0 + k * (24.0 * (i + 1) / 3) / 4) for k in range(5)]
                for k in range(4):
                    F.r.capsule(bolt, pts[k][0], pts[k][1], pts[k + 1][0], pts[k + 1][1], 1.2, 1.0, 1.0)
            if i >= 2:
                F.r.ellipse(bolt, 8.0, 28.0, 5.0 + i, 2.2, 0.5)
                F.r.dot(WHITE, 8.0, 28.0, 2.0)
            frames.append(F.r.render())
        return [("oath_strike", style.strip(frames), (16, 32), 4, 1, 12, False, (8, 29))]


# ================================================================ Duke Veyran
PALLOR = Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.7, mid=0.1)
DOUBLET = Mat([INK, DEEP, SLATE, STEEL], 1, lit=0.72, mid=0.0, tex="cloth")
CAPE_OUT = Mat([INK, DEEP, SLATE, STEEL], 1, lit=0.75, mid=0.05, tex="cloth")
HEART = Mat([MAROON, BRICK, EMBER, FAIR], 1, lit=0.45, mid=-0.2)
MIST = Mat([DEEP, MAROON, BRICK, EMBER], 2, lit=0.55, mid=-0.1)


def rapier(F: Fr, grip, d, L=21.0, bias=B_WEAP):
    d = norm(d)
    L *= F.fit
    b = show_face(F.V, d, perp_to(d, (1.0, 0.0, 0.0)))
    F.sph("iron", sub(grip, mul(d, 2.6)), 1.1, z=F.z(grip) + bias)
    # a swept basket guard
    F.ell("iron", add(grip, mul(d, 1.2)), [(d, 1.0), (b, 2.8), (perp_to(cross(d, b), (0, 1, 0)), 2.4)], bias + 0.05)
    F.cap("blade", add(grip, mul(d, 2.0)), add(grip, mul(d, L)), 0.75, 0.45, bias, cast=False)
    F.line(WHITE, add(grip, mul(d, 4.0)), add(grip, mul(d, L * 0.8)), bias + 0.01)


class Veyran(Warden):
    id = "veyran"
    title = "Duke Veyran (Sanguine Bastion variant warden)"
    base = 57.0
    home = MAROON
    home_name = "keep"
    spec = Spec(hip=22.0, hip_u=4.0, thigh=11.8, shin=11.2, foot_u=4.6, chest_v=12.0, sh_v=17.0, sh_u=9.0,
                neck_v=19.4, head_v=5.0, upper=10.6, fore=10.2, r_thigh=3.4, r_knee=2.6, r_ankle=2.2,
                r_upper=2.9, r_elbow=2.5, r_wrist=2.1, r_hand=2.3, foot=(2.4, 1.5, 4.0))
    anims = [("idle", 3, 5, True), ("walk", 3, 8, True), ("thrusts", 3, 12, False), ("crimson_arc", 3, 10, False),
             ("mist_step", 1, 10, False), ("feast", 1, 6, False), ("heart", 1, 6, False), ("stagger", 1, 6, True),
             ("death", 1, 8, False)]
    attacks = ["thrusts", "crimson_arc", "mist_step", "feast", "heart"]

    POISE = dict(rh=(7.0, 21.0, 6.0), wd=(0.2, -0.75, 0.6), lh=(-3.0, 26.0, -5.0))

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        wrap = P.get("wrap", 0.0)
        flare = P.get("flare", 0.0)
        # the cape: black outside, wine within; it opens like wings when he spreads his arms
        cape(F, CAPE_OUT, ph, top_w=8.5, hem_w=10.0 + 7.0 * flare, back=4.5, flare=4.0 + 6.0 * flare,
             length=sp.hip + sp.sh_v - 6.0)
        if flare > 0.2:
            for sx in (-1, 1):
                F.poly(WINE, [F.tp((sx * 7.0, sp.sh_v, -4.6)), F.tp((sx * (9.0 + 7.0 * flare), sp.sh_v - 14.0, -6.0)),
                              F.tp((sx * 4.0, sp.sh_v - 16.0, -6.6))], z=F.z(F.tp((0, 10, -6))) - 0.4)
        for side in ("r", "l"):
            F.leg(side, DOUBLET, boot=Mat([INK, INK, DEEP, SLATE], 2, lit=0.6, mid=0.0))
        F.ell(DOUBLET, F.pp((0, 0.6, 0)), F.axes("p", 5.4, 3.8, 4.4), B_TORSO - 0.2)
        F.frustum(WINE, F.pp((0, 2.4, 0)), (5.6, 4.6), F.pp((0, -6.0, 0)), (6.8, 5.6), B_TORSO - 0.05)  # coat skirts
        F.ell(DOUBLET, F.tp((0, 6.0, 0.4)), F.axes("t", 5.0, 4.6, 4.2), B_TORSO - 0.1)
        F.ell(DOUBLET, F.tp((0, 12.0, 0.2)), F.axes("t", 7.6, 5.8, 5.0), B_TORSO)
        n = F.tn((0, 0, 1))
        F.ell(WINE, F.tp((0, 11.0, 4.0)), F.axes("t", 2.0, 5.6, 1.4), B_TORSO + 0.1)  # the waistcoat's front
        F.line(RIME, F.tp((0, 15.0, 5.0)), F.tp((0, 13.0, 5.4)), 0.3, n=n)  # the cravat
        for k in range(3):
            F.dot(FAIR, F.tp((0.0, 11.0 - 2.4 * k, 5.4)), 0.32, n=n)  # buttons
        for side in ("r", "l"):
            F.arm(side, DOUBLET, hand_mat=PALLOR)
        # a high collar standing behind the head
        for sx in (-1, 1):
            F.poly(CAPE_OUT, [F.tp((sx * 2.0, sp.neck_v - 1.0, -2.0)), F.tp((sx * 7.6, sp.neck_v + 5.0, -2.6)),
                              F.tp((sx * 5.0, sp.neck_v + 7.0, -3.6)), F.tp((sx * 1.0, sp.neck_v + 2.0, -3.0))],
                   B_HEAD - 0.8)
        self.head(F)
        if wrap > 0:  # the cape drawn round him before the mist takes him
            F.poly(CAPE_OUT, [F.tp((-8.6, sp.sh_v + 0.5, 1.0)), F.tp((8.6, sp.sh_v + 0.5, 1.0)),
                              F.pp((9.0, -14.0, 3.0)), F.pp((0.0, -16.0, 7.0)), F.pp((-9.0, -14.0, 3.0))],
                   z=F.z(F.tp((0, 10, 6))) + 12.0)
            F.line(BRICK, F.tp((1.0, sp.sh_v, 6.6)), F.pp((1.4, -14.0, 7.0)), z=F.z(F.tp((0, 10, 6))) + 12.1,
                   n=F.tn((0, 0, 1)))
        if P.get("rapier", True):
            if P.get("rapier") == "ground":
                rapier(F, P["rapier_at"], P["wd"], bias=B_LEG)
            else:
                rapier(F, sk["hand_r"], P.get("wd", self.POISE["wd"]))
        hr = P.get("heart")
        if hr:
            self.heart(F, hr)

    def head(self, F: Fr):
        P = F.P
        nf = F.hn((0, 0, 1))
        jaw = P.get("jaw", 0.0)
        F.ell(PALLOR, F.hp((0, 0, 0)), F.axes("h", 3.8, 4.8, 4.2), B_HEAD)
        F.ell(PALLOR, F.hp((0, -2.6, 1.6)), F.axes("h", 2.6, 2.4, 2.8), B_HEAD + 0.05)  # long chin
        # slicked-back black hair with a widow's peak
        F.ell("hair_dark", F.hp((0, 1.8, -1.4)), F.axes("h", 4.1, 3.6, 4.0), B_HEAD + 0.08)
        F.blade("hair_dark", F.hp((0, 3.6, 3.0)), F.hn((0, -1.0, 0.25)), 2.6, 1.2, B_HEAD + 0.12)
        for sx in (-1, 1):
            F.blade(PALLOR, F.hp((sx * 3.6, 0.6, -0.4)), F.hn((sx * 1.0, 0.6, -0.5)), 3.0, 1.0, B_HEAD - 0.05)
        eyes = P.get("eyes", "open")
        col = {"open": EMBER, "daze": BRICK}.get(eyes, SLATE)
        for sx in (-1, 1):
            F.eye(col, F.hp((sx * 1.6, 0.4, 3.9)), B_HEAD + 0.3, n=nf, th=-0.2, centre=F.hp((0, 0.4, 3.9)), brow=DEEP)
        if jaw > 0.05:
            F.ell("mouth", F.hp((0, -2.4, 3.6)), F.axes("h", 1.8, 0.5 + jaw * 1.2, 1.0), B_HEAD + 0.2)
            for sx in (-1, 1):
                F.dot(WHITE, F.hp((sx * 1.0, -2.0, 4.2)), B_HEAD + 0.35, n=nf, th=-0.2)  # fangs
        else:
            F.line(SLATE, F.hp((-1.2, -2.2, 3.9)), F.hp((1.2, -2.2, 3.9)), B_HEAD + 0.25, n=nf, th=-0.2)

    def heart(self, F: Fr, H):
        pos, k = H
        F.ell(HEART, pos, [((1, 0, 0), 2.6 * k), ((0, 1, 0), 3.0 * k), ((0, 0, 1), 2.4 * k)], B_HEAD + 2.0)
        F.dot(FAIR, add(pos, (-0.8, 1.0, 2.0)), B_HEAD + 2.1)

    def poses(self, anim, facing):
        sp, Q = self.spec, self.POISE
        if anim == "idle":
            return idle_poses(4, bob=0.4, extra=lambda i, n: dict(Q, hyaw=0.05 * math.sin(TAU * i / n)))
        if anim == "walk":
            def ex(i, n):
                a = TAU * i / n
                return dict(rh=add(Q["rh"], (0.0, 0.0, 1.5 * math.cos(a))), wd=Q["wd"], lh=Q["lh"])
            return walk_poses(sp, 6, stride=5.6, lift=2.4, bob=0.6, arms=False, extra=ex)
        if anim == "thrusts":  # en garde, then three lunging thrusts
            g = dict(twist=-0.8, rf=(4.0, 0, 6.0), lf=(-4.0, 0, -6.0), drop=3.0)
            f = [dict(g, lean=0.05, rh=(4.0, 30.0, 10.0), wd=(0.0, 0.1, 1.0), lh=(-6.0, 40.0, -7.0)),
                 dict(g, lean=0.35, drop=5.0, root=(0.0, 3.0), rf=(4.0, 0, 11.0), rh=(2.0, 29.0, 18.0),
                      wd=(0.0, 0.0, 1.0), lh=(-8.0, 34.0, -10.0)),
                 dict(g, lean=0.1, rh=(4.0, 30.0, 10.0), wd=(0.0, 0.1, 1.0), lh=(-6.0, 40.0, -7.0)),
                 dict(g, lean=0.35, drop=5.0, root=(0.0, 3.0), rf=(4.0, 0, 11.0), rh=(2.0, 28.0, 18.0),
                      wd=(0.0, -0.05, 1.0), lh=(-8.0, 34.0, -10.0))]
            for P in f:
                P["@down"] = dict(root=(0.0, 0.0), rf=(4.0, 0, 5.0), rh=(P["rh"][0], P["rh"][1], min(P["rh"][2], 9.0)),
                                  wd=(0.0, -0.5, 0.86))
                P["@side"] = dict(rh=(P["rh"][0], P["rh"][1], min(P["rh"][2], 11.0)), wd=(0.0, -0.3, 0.95))
            return f
        if anim == "crimson_arc":
            return [dict(twist=-0.7, lean=-0.05, drop=1.5, rh=(-8.0, 40.0, -2.0), wd=(-0.55, 0.5, -0.65),
                         lh=(-14.0, 30.0, -4.0), flare=0.8, rf=(5.0, 0, 3.0), lf=(-5.0, 0, -3.0)),
                    dict(twist=0.1, lean=0.2, drop=2.5, rh=(-2.0, 30.0, 12.0), wd=(-0.3, 0.0, 1.0),
                         lh=(-12.0, 28.0, -6.0), flare=1.0),
                    dict(twist=0.7, lean=0.25, drop=3.0, rh=(12.0, 26.0, 7.0), wd=(0.9, -0.1, 0.4),
                         lh=(-12.0, 28.0, -4.0), flare=0.7),
                    dict(twist=0.4, lean=0.1, drop=1.5, rh=(10.0, 22.0, 5.0), wd=(0.6, -0.6, 0.5), lh=Q["lh"],
                         flare=0.3)]
        if anim == "mist_step":
            w = dict(Q, rapier=False, rh=(-4.0, 30.0, 6.0), lh=(4.0, 31.0, 6.0), hpitch=0.25, drop=1.0, wrap=1.0)
            return [dict(w), dict(w, dissolve=0.25), dict(w, dissolve=0.5, mist=1), dict(w, dissolve=0.8, mist=2),
                    dict(w, dissolve=0.45, mist=1, hpitch=0.0), dict(Q, hpitch=-0.1)]
        if anim == "feast":
            return [dict(Q, rapier=False, lean=-0.25, hpitch=-0.6, jaw=1.0, rh=(15.0, 42.0, 0.0), lh=(-15.0, 42.0, 0.0),
                         flare=1.0),
                    dict(Q, rapier=False, lean=-0.3, hpitch=-0.65, jaw=1.2, rh=(16.0, 43.0, -1.0),
                         lh=(-16.0, 43.0, -1.0), flare=1.0, ph=0.3),
                    dict(Q, rapier=False, lean=-0.28, hpitch=-0.6, jaw=1.1, rh=(15.5, 42.0, 0.0),
                         lh=(-15.5, 42.0, 0.0), flare=1.0, ph=0.6),
                    dict(Q, lean=0.0, hpitch=0.0, jaw=0.3)]
        if anim == "heart":
            hunch = dict(Q, rapier=False, lean=0.5, drop=4.0, hpitch=0.3, jaw=0.8, rh=(-2.0, 30.0, 7.0),
                         lh=(2.0, 31.0, 7.0))
            return [dict(hunch), dict(hunch, heart=((0.0, 34.0, 10.0), 0.7)),
                    dict(hunch, lean=0.1, hpitch=-0.3, drop=2.0, heart=((-9.0, 44.0, 6.0), 1.0),
                         rh=(8.0, 36.0, 8.0), lh=(-8.0, 36.0, 8.0)),
                    dict(Q, lean=0.0, heart=((-12.0, 48.0, 2.0), 1.0))]
        if anim == "stagger":
            return [dict(Q, lean=0.35, drop=3.0, roll=0.12, hpitch=0.35, hroll=0.3, eyes="daze"),
                    dict(Q, lean=0.3, drop=2.6, roll=-0.08, hpitch=0.3, hroll=-0.2, eyes="daze")]
        if anim == "death":
            ground = dict(rapier="ground", rapier_at=(12.0, 1.2, 6.0), wd=(0.3, 0.0, -1.0))
            return [
                dict(Q, lean=-0.35, hpitch=-0.6, jaw=1.0, rh=(13.0, 34.0, 4.0), lh=(-13.0, 34.0, 4.0), flare=0.8),
                dict(Q, lean=0.3, drop=5.0, hpitch=0.4, rh=(-1.0, 30.0, 7.0), lh=(1.0, 30.0, 7.0), eyes="daze"),
                dict(ground, lean=0.2, drop=10.5, rf=(4.0, 0.0, -9.0), lf=(-4.0, 0.0, 4.0), hpitch=0.5,
                     rh=(-1.0, 22.0, 7.0), lh=(1.0, 22.0, 7.0), eyes="daze"),
                dict(ground, lean=-0.7, drop=13.0, rf=(4.0, 0.0, 4.0), lf=(-4.0, 0.0, 6.0), yaw=0.6, hpitch=-0.2,
                     rh=(11.0, 6.0, -4.0), lh=(-11.0, 6.0, -4.0), eyes="shut", autofit=True),
                dict(ground, lean=-1.25, drop=15.0, rf=(4.0, 0.5, 12.0), lf=(-4.0, 0.5, 11.0), yaw=1.2,
                     rh=(12.0, 2.0, -6.0), lh=(-12.0, 2.0, -6.0), eyes="shut", flare=1.0, autofit=True),
                self._fallen(0.0), self._fallen(1.0), self._fallen(1.0, ash=True),
            ]
        raise KeyError(anim)

    def _fallen(self, t, ash=False):
        """On his back, the cape spread under him, arms wide, the rapier fallen from his hand."""
        return dict(lean=-1.52, drop=self.spec.hip - 3.4 + 0.3 * t, yaw=1.5708, hyaw=0.7, eyes="shut",
                    autofit=True, flare=1.0, rf=(3.5, 0.6, 18.0), lf=(-4.0, 0.6, 16.5 + t),
                    rh=(13.0, 1.6, -9.0), lh=(-13.0, 1.6, -9.0), rapier="ground", rapier_at=(14.0, 1.2, -4.0),
                    wd=(0.2, 0.0, 1.0), dissolve=0.2 if ash else 0.0)

    def frame(self, facing, P):
        img = Boss.frame(self, facing, P)
        k = P.get("dissolve", 0.0)
        if k:
            img = dissolve(img, k)
        m = P.get("mist", 0)
        if m:  # wine-dark mist where his body thins away
            F = Fr(self, facing, {})
            for i in range(3 + 2 * m):
                a = i * 2.3 + m
                F.r.ellipse(MIST, 32.0 + 9.0 * math.cos(a) * (0.6 + 0.3 * m), 36.0 + 10.0 * math.sin(a * 1.3),
                            2.6 + m, 2.2 + 0.6 * m, 9.0)
            mist = F.r.render()
            img = style.stamp(img, mist)
        return img

    def fx(self):
        out = []
        frames = []
        for i, k in enumerate((1.0, 1.15, 1.0, 0.92)):
            F = Fr(_Mini(16, 16, base=8.0, cx=8.0), "down", {})
            self.heart(F, ((0.0, 0.0, 0.0), k * 1.3))
            frames.append(F.r.render())
        out.append(("heart", style.strip(frames), (16, 16), 4, 1, 6, True, (8, 8)))
        frames = []
        for i in range(4):
            F = Fr(_Mini(24, 24, world=True), "down", {})
            for j in range(3 + i):
                a = j * 2.1 + i * 0.7
                F.r.ellipse(MIST, 12.0 + (3.0 + i * 1.5) * math.cos(a), 12.0 + (2.0 + i) * math.sin(a),
                            3.4 - 0.4 * i, 2.8 - 0.3 * i, 0.0)
            frames.append(F.r.render())
        out.append(("mist", style.strip(frames), (24, 24), 4, 1, 10, False, (12, 12)))
        return out


# ================================================================ Ferrun the Rivet Saint
CAST = Mat([INK, DEEP, SLATE, IRON, RIME], 3, lit=0.72, mid=0.12, deep=-0.35, tex="plate")
CAST_D = Mat([INK, DEEP, SLATE, IRON], 2, lit=0.75, mid=0.12, tex="hide")
FORGE = Mat([MAROON, BRICK, EMBER, FLAME], 2, lit=0.4, mid=-0.3)


def rivets(F: Fr, pts, n=None, bias=0.3):
    for q in pts:
        F.dot(RIME, q, bias, n=n)


def hammer(F: Fr, grip, d, L=18.0, bias=B_WEAP, head=1.35):
    """A forge hammer: an iron-bound haft and a heavy square head, one face hot from the forge."""
    d = norm(d)
    L *= F.fit
    F.cap("haft", sub(grip, mul(d, 3.0)), add(grip, mul(d, L)), 1.3, 1.3, bias - 0.05, cast=False)
    c = add(grip, mul(d, L))
    b = perp_to(d, (1.0, 0.0, 0.0))
    e = cross(d, b)
    k = head * (0.5 + 0.5 * F.fit)
    F.ell(CAST, c, [(b, 5.2 * k), (d, 3.4 * k), (e, 3.6 * k)], bias + 0.1)
    F.ell(FORGE, add(c, mul(b, 4.4 * k)), [(b, 1.4 * k), (d, 2.8 * k), (e, 3.0 * k)], bias + 0.12)
    F.dot(RIME, add(c, add(mul(d, 1.6), mul(b, -1.6))), z=F.z(c) + bias + 0.2)
    F.dot(RIME, add(c, add(mul(d, -1.6), mul(b, -1.6))), z=F.z(c) + bias + 0.2)


class Ferrun(Warden):
    id = "ferrun"
    title = "Ferrun the Rivet Saint (Iron Barrow warden, band I)"
    base = 57.0
    home = SLATE
    home_name = "vault"
    spec = Spec(hip=17.5, hip_u=5.4, thigh=9.6, shin=9.0, foot_u=6.4, chest_v=12.0, sh_v=17.0, sh_u=11.6,
                neck_v=18.8, head_v=4.6, upper=10.0, fore=9.6, r_thigh=5.0, r_knee=4.2, r_ankle=3.6,
                r_upper=4.6, r_elbow=4.0, r_wrist=3.6, r_hand=3.8, foot=(4.0, 2.0, 5.0), hoff=(0.0, -0.6, 1.6))
    anims = [("idle", 3, 5, True), ("walk", 3, 7, True), ("hammer", 3, 10, False), ("volley", 3, 10, False),
             ("lodestar", 3, 8, False), ("verdict", 1, 8, False), ("forge_brand", 1, 8, False), ("leap", 1, 8, False),
             ("stagger", 1, 6, True), ("death", 1, 8, False)]
    attacks = ["hammer", "volley", "lodestar", "verdict", "forge_brand", "leap"]

    CARRY = dict(rh=(13.0, 14.0, 3.0), wd=(0.05, -0.2, 1.0))

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        hot = P.get("hot", 0.0)
        # the riveted halo: an iron disc on a spike behind his head
        hc = F.tp((0, sp.neck_v + 4.8, -5.0))
        R, U, Fw = F.basis("t")
        F.ell(CAST_D, hc, [(R, 8.6), (U, 8.6), (Fw, 0.9)], -2.0, sep=True)
        for i in range(10):
            a = TAU * i / 10
            F.dot(RIME, add(hc, add(mul(R, 7.2 * math.cos(a)), add(mul(U, 7.2 * math.sin(a)), mul(Fw, -1.0)))), -1.9,
                  n=F.tn((0, 0, -1)))
            F.dot(RIME, add(hc, add(mul(R, 7.2 * math.cos(a)), add(mul(U, 7.2 * math.sin(a)), mul(Fw, 1.0)))), -1.9,
                  n=F.tn((0, 0, 1)))
        for side in ("r", "l"):
            g = F.leg(side, CAST_D, boot=CAST)
            F.sph(CAST, sk["knee_" + side], sp.r_knee * 1.2, B_LEG + 0.1, grp=g)
        F.ell(CAST_D, F.pp((0, 1.0, 0)), F.axes("p", 7.6, 5.0, 6.0), B_TORSO - 0.2)
        F.ell(CAST, F.tp((0, 6.6, 0.8)), F.axes("t", 8.8, 6.4, 7.0), B_TORSO - 0.1)
        F.ell(CAST, F.tp((0, 12.8, 0.4)), F.axes("t", 12.0, 7.2, 7.6), B_TORSO)
        n = F.tn((0, 0, 1))
        # the forge in his chest: a grate that glows, and burns white when he brands
        if F.sees(n, -0.1):
            gc = F.tp((0, 11.6, 7.4))
            F.ell(FORGE if hot < 0.5 else Mat([BRICK, EMBER, FLAME, WHITE], 2, lit=0.3, mid=-0.4), gc,
                  F.axes("t", 3.8, 3.4, 1.0), B_TORSO + 0.2)
            for k in (-1.6, 0.0, 1.6):
                F.line(INK, add(gc, F.tn((k, 3.0, 0.6))), add(gc, F.tn((k, -3.0, 0.6))), 0.4, n=n)
        rivets(F, [F.tp((u, v, 7.8)) for u, v in ((-9, 16), (-5, 17.5), (5, 17.5), (9, 16), (-8, 8), (8, 8))], n=n)
        rivets(F, [F.tp((u, v, -7.4)) for u, v in ((-8, 15), (0, 16.5), (8, 15), (-6, 7), (6, 7))], n=F.tn((0, 0, -1)))
        F.line(DEEP, F.tp((-11.0, 10.0, 6.0)), F.tp((11.0, 10.0, 6.0)), 0.3, n=n)  # a plate seam
        for side, sx in (("r", 1), ("l", -1)):
            g = F.arm(side, CAST_D, hand_mat=CAST)
            F.sph(CAST, sk["el_" + side], sp.r_elbow * 1.1, B_ARM + 0.1, grp=g)
            c = add(sk["sh_" + side], F.tn((sx * 1.6, 1.0, 0.0)))
            F.ell(CAST, c, F.axes("t", 5.6, 3.6, 5.6), B_ARM + 0.6, sep=True)
            F.dot(RIME, add(c, F.tn((sx * 1.0, 3.4, 2.0))), B_ARM + 0.7)
        # head: a riveted pot helm with a slot of forge light
        nf = F.hn((0, 0, 1))
        F.ell(CAST, F.hp((0, 0, 0)), F.axes("h", 4.8, 5.0, 4.8), B_HEAD)
        F.ell(CAST_D, F.hp((0, -3.4, 0.6)), F.axes("h", 4.4, 1.6, 4.4), B_HEAD + 0.05)
        if F.sees(nf, -0.2):
            F.line(EMBER if hot < 0.5 else FLAME, F.hp((-3.0, 0.4, 4.6)), F.hp((3.0, 0.4, 4.6)), B_HEAD + 0.2, n=nf,
                   th=-0.2)
            for u in (-3.6, 3.6):
                F.dot(RIME, F.hp((u, 2.6, 3.4)), B_HEAD + 0.2, n=nf, th=-0.2)
        F.blade(CAST, F.hp((0, 4.6, 0)), F.hn((0, 1, 0)), 2.6, 1.4, B_HEAD + 0.1)
        if P.get("hammer") == "ground":
            hammer(F, P["hammer_at"], P["wd"], bias=B_LEG)
        else:
            hammer(F, sk["hand_r"], P.get("wd", self.CARRY["wd"]))
        if P.get("rivet"):
            q = add(sk["hand_l"], F.tn((0.0, 0.0, 4.0 + P["rivet"])))
            F.sph(CAST, q, 1.3, B_WEAP + 1.0)
            F.dot(WHITE, q, B_WEAP + 1.1)

    def poses(self, anim, facing):
        sp, C = self.spec, self.CARRY
        if anim == "idle":
            return idle_poses(4, bob=0.5, extra=lambda i, n: dict(C, hot=0.0))
        if anim == "walk":
            def ex(i, n):
                a = TAU * i / n
                return dict(rh=add(C["rh"], (0.0, 0.5 * math.cos(2 * a), 1.0 * math.cos(a))), wd=C["wd"])
            return walk_poses(sp, 6, stride=4.6, lift=2.0, bob=1.2, swing=4.0, arms="l", extra=ex)
        if anim == "hammer":
            st = dict(rf=(7.0, 0, -3.0), lf=(-7.0, 0, 4.0))
            return [dict(st, twist=0.8, lean=0.0, drop=2.0, rh=(13.0, 38.0, -5.0), wd=(0.15, 0.45, -0.9),
                         lh=(-12.0, 26.0, 8.0)),
                    dict(st, twist=0.2, lean=0.2, drop=2.5, rh=(8.0, 34.0, 9.0), wd=(0.0, 0.6, 0.8),
                         lh=(-12.0, 24.0, 4.0)),
                    dict(st, twist=-0.3, lean=0.4, drop=4.0, rh=(2.0, 18.0, 11.0), wd=(-0.05, -0.6, 0.8),
                         lh=(-12.0, 22.0, 0.0), **{"@down": dict(rh=(2.0, 20.0, 7.0), wd=(0.0, -0.85, 0.5))}),
                    dict(st, twist=-0.2, lean=0.3, drop=3.0, rh=(3.0, 18.0, 10.0), wd=(0.0, -0.6, 0.8),
                         lh=(-12.0, 22.0, 2.0), **{"@down": dict(rh=(3.0, 20.0, 7.0), wd=(0.0, -0.85, 0.5))})]
        if anim == "volley":
            arm = dict(twist=-0.45, rf=(6.0, 0, -3.0), lf=(-6.0, 0, 4.0), rh=(13.0, 14.0, 0.0), wd=(0.1, -0.4, -0.9))
            return [dict(arm, lean=0.05, drop=1.5, lh=(-4.0, 34.0, 16.0)),
                    dict(arm, lean=-0.05, drop=1.0, lh=(-4.0, 35.0, 13.0), rivet=2.0),
                    dict(arm, lean=0.05, drop=1.5, lh=(-4.0, 34.0, 16.0), rivet=6.0)]
        if anim == "lodestar":
            pull = dict(lean=0.3, drop=4.0, rf=(8.0, 0, -2.0), lf=(-8.0, 0, -2.0), hot=0.6)
            return [dict(pull, rh=(8.0, 30.0, 13.0), lh=(-8.0, 30.0, 13.0), wd=(0.4, 0.9, 0.1)),
                    dict(pull, lean=0.2, rh=(9.0, 31.0, 11.0), lh=(-9.0, 31.0, 11.0), wd=(0.4, 0.9, 0.1)),
                    dict(twist=0.6, lean=0.2, drop=3.0, rh=(13.0, 30.0, -6.0), wd=(0.8, 0.2, -0.55),
                         lh=(-10.0, 26.0, 8.0), rf=(7.0, 0, -3.0), lf=(-7.0, 0, 4.0)),
                    dict(twist=-0.6, lean=0.35, drop=4.0, rh=(-6.0, 22.0, 12.0), wd=(-0.8, -0.2, 0.55),
                         lh=(-12.0, 22.0, -4.0), rf=(7.0, 0, -3.0), lf=(-7.0, 0, 4.0))]
        if anim == "verdict":
            f = [dict(lean=-0.1, hpitch=-0.2, drop=1.5, rh=(1.0, 41.0, -1.0), wd=(0.0, 0.4, -0.9),
                      rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0)),
                 dict(lean=-0.05, drop=0.5, rh=(1.0, 45.0, 3.0), wd=(0.0, 0.95, 0.3), rf=(7.0, 0, 0.0),
                      lf=(-7.0, 0, 0.0)),
                 dict(lean=0.35, drop=4.0, rh=(1.0, 26.0, 10.0), wd=(0.0, -0.3, 0.95), rf=(7.0, 0, 0.0),
                      lf=(-7.0, 0, 0.0)),
                 dict(lean=0.5, drop=6.0, rh=(1.0, 18.0, 8.0), wd=(0.0, -0.85, 0.5), rf=(7.0, 0, 0.0),
                      lf=(-7.0, 0, 0.0), hot=1.0),
                 dict(lean=0.45, drop=5.5, rh=(1.0, 19.0, 8.0), wd=(0.0, -0.85, 0.5), rf=(7.0, 0, 0.0),
                      lf=(-7.0, 0, 0.0))]
            for P in f:
                two_hand(P, 4.0)
            return f
        if anim == "forge_brand":
            return [dict(C, lean=-0.25, hpitch=-0.4, drop=1.0, rh=(15.0, 22.0, -6.0), lh=(-15.0, 22.0, -6.0),
                         wd=(0.3, -0.5, -0.8), hot=0.6, rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0)),
                    dict(C, lean=-0.3, hpitch=-0.5, drop=0.5, rh=(16.0, 24.0, -6.0), lh=(-16.0, 24.0, -6.0),
                         wd=(0.3, -0.5, -0.8), hot=1.0, rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0)),
                    dict(C, lean=-0.3, hpitch=-0.5, drop=0.5, rh=(16.0, 25.0, -5.0), lh=(-16.0, 25.0, -5.0),
                         wd=(0.3, -0.5, -0.8), hot=1.0, rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0)),
                    dict(C, lean=0.0, drop=1.0, hot=0.4)]
        if anim == "leap":
            return [dict(lean=0.4, drop=6.0, rh=(13.0, 12.0, -8.0), wd=(0.2, -0.1, -1.0), lh=(-12.0, 14.0, -6.0),
                         rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0)),
                    dict(lean=0.0, drop=0.0, lift=2.0, rf=(6.0, 2.5, -2.0), lf=(-6.0, 2.5, -2.0),
                         rh=(13.0, 30.0, 2.0), wd=(0.1, -0.5, -0.85), lh=(-13.0, 30.0, 2.0)),
                    dict(lean=0.5, drop=7.0, rh=(9.0, 20.0, 5.0), wd=(0.05, -0.95, 0.3), lh=(-10.0, 6.0, 8.0),
                         rf=(8.0, 0, 0.0), lf=(-8.0, 0, 0.0)),
                    dict(C, lean=0.1, drop=1.5)]
        if anim == "stagger":
            return [dict(C, lean=0.35, drop=3.0, roll=0.08, hpitch=0.35, hroll=0.2),
                    dict(C, lean=0.3, drop=2.6, roll=-0.06, hpitch=0.3, hroll=-0.1)]
        if anim == "death":
            ground = dict(hammer="ground", hammer_at=(14.0, 2.0, -4.0), wd=(0.2, 0.0, 1.0))
            return [
                dict(C, lean=-0.25, hpitch=-0.45, rh=(15.0, 30.0, 2.0), lh=(-15.0, 30.0, 2.0), hot=1.0),
                dict(C, lean=0.2, drop=5.0, hpitch=0.3, lh=(-12.0, 14.0, 6.0), hot=0.5),
                dict(ground, lean=0.3, drop=9.0, rf=(6.0, 0, -6.0), lf=(-6.0, 0, 3.0), rh=(10.0, 6.0, 8.0),
                     lh=(-10.0, 6.0, 8.0)),
                dict(ground, lean=-0.6, drop=11.0, rf=(6.0, 0, 5.0), lf=(-6.0, 0, 6.0), yaw=0.5, rh=(14.0, 8.0, -4.0),
                     lh=(-14.0, 8.0, -4.0), autofit=True),
                dict(ground, lean=-1.2, drop=13.0, rf=(6.0, 0.5, 10.0), lf=(-6.0, 0.5, 11.0), yaw=1.1,
                     rh=(15.0, 3.0, -6.0), lh=(-15.0, 3.0, -6.0), autofit=True),
                self._fallen(0.0), self._fallen(1.0), self._fallen(1.0, cold=True),
            ]
        raise KeyError(anim)

    def _fallen(self, t, cold=False):
        """On his back like a toppled statue, arms out stiff, the halo fallen flat behind his head."""
        return dict(lean=-1.5, drop=self.spec.hip - 6.4 + 0.3 * t, yaw=1.5708, autofit=True, hot=0.0 if cold else 0.3,
                    rf=(6.0, 0.6, 15.0), lf=(-6.0, 0.6, 15.0 - t), rh=(15.0, 2.0, -7.0), lh=(-15.0, 2.0, -7.0),
                    hammer="ground", hammer_at=(15.0, 2.0, 4.0), wd=(0.2, 0.0, 1.0))

    def fx(self):
        frames = []
        for i in range(2):
            F = Fr(_Mini(10, 10, world=True), "down", {})
            F.r.ellipse(CAST, 5.0, 5.0, 3.2, 2.4 + 0.6 * i, 0.0, a=0.6 * i)
            F.r.dot(WHITE, 4.0, 4.0, 1.0)
            frames.append(F.r.render())
        return [("rivet", style.strip(frames), (10, 10), 2, 1, 12, True, (5, 5))]


# ================================================================ The Foreman
SKIN_G = Mat([BARK, LEATHER, TAN, FAIR], 2, lit=0.7, mid=0.12)
BEARD = Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.66, mid=0.05, tex="fur_fine")
COPPER = Mat([MAROON, BRICK, EMBER, FLAME, FAIR], 2, lit=0.6, mid=0.05, hi=0.92)
VERDI = Mat([PINE, GOBLIN, VENOM], 1, lit=0.6, mid=0.0)
APRON = Mat([INK, MAROON, BARK, LEATHER], 2, lit=0.7, mid=0.1, tex="hide")
SHIRT = Mat([INK, DEEP, SLATE, STEEL], 2, lit=0.7, mid=0.12, tex="cloth")
GAS = Mat([INK, DEEP, PINE, GOBLIN], 2, lit=0.6, mid=0.0)


def pick(F: Fr, grip, d, L=17.0, bias=B_WEAP, pb=None):
    d = norm(d)
    L *= F.fit
    F.cap("haft", sub(grip, mul(d, 3.0)), add(grip, mul(d, L)), 1.2, 1.2, bias - 0.05, cast=False)
    c = add(grip, mul(d, L))
    b = show_face(F.V, d, perp_to(d, pb or (0.0, 0.0, 1.0)), lim=0.6)
    F.ell(COPPER, c, [(d, 1.8), (b, 2.0), (cross(d, b), 1.8)], bias + 0.08)
    for s_ in (1, -1):  # the two picks of the head, curving back towards the haft
        p0 = add(c, mul(b, 1.4 * s_))
        tip = add(add(c, mul(b, 9.0 * s_)), mul(d, -2.6))
        mid = add(add(c, mul(b, 5.0 * s_)), mul(d, 0.6))
        F.poly("iron", [add(p0, mul(d, 1.6)), add(mid, mul(d, 1.0)), tip, add(mid, mul(d, -0.8)), add(p0, mul(d, -1.6))],
               bias + 0.06, mode="edge", cast=False)


class Foreman(Warden):
    id = "foreman"
    title = "The Foreman (Verdigris Shaft warden, band I)"
    base = 57.0
    home = PINE
    home_name = "mine"
    spec = Spec(hip=14.5, hip_u=5.6, thigh=8.2, shin=7.4, foot_u=6.6, chest_v=11.5, sh_v=16.0, sh_u=11.4,
                neck_v=17.0, head_v=6.4, upper=10.0, fore=9.8, r_thigh=5.0, r_knee=4.2, r_ankle=3.6,
                r_upper=4.6, r_elbow=4.0, r_wrist=3.6, r_hand=3.8, foot=(4.2, 2.0, 5.6), hoff=(0.0, -1.0, 3.6))
    anims = [("idle", 3, 5, True), ("walk", 3, 7, True), ("pick_swing", 3, 10, False), ("cave_in", 1, 8, False),
             ("blackdamp", 1, 8, False), ("shift_change", 1, 8, False), ("firedamp", 1, 10, False),
             ("stagger", 1, 6, True), ("death", 1, 8, False)]
    attacks = ["pick_swing", "cave_in", "blackdamp", "shift_change", "firedamp"]

    CARRY = dict(rh=(9.0, 22.0, 7.0), wd=(0.3, 0.8, -0.5), pb=(0.0, 0.0, 1.0))

    def frame(self, facing, P):
        P = dict(P)
        P.setdefault("scale", 1.14)  # a gnome grown to a giant's size in the dark
        return Boss.frame(self, facing, P)

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        for side in ("r", "l"):
            F.leg(side, SHIRT, boot=APRON)
        F.ell(SHIRT, F.pp((0, 1.0, 0)), F.axes("p", 8.0, 5.0, 6.6), B_TORSO - 0.2)
        F.ell(SHIRT, F.tp((0, 6.6, 1.6)), F.axes("t", 10.0, 7.4, 9.4), B_TORSO - 0.1)  # a barrel belly
        F.ell(SHIRT, F.tp((0, 12.6, 0.0)), F.axes("t", 12.0, 7.0, 8.0), B_TORSO)
        # leather apron down the front, a belt of tools
        F.poly(APRON, [F.tp((-6.0, 15.0, 8.0)), F.tp((6.0, 15.0, 8.0)), F.pp((8.0, -9.0, 9.4)),
                       F.pp((-8.0, -9.0, 9.4))], B_TORSO + 0.3)
        F.ell(APRON, F.pp((0, 3.0, 0.4)), F.axes("p", 8.6, 1.7, 7.4), B_TORSO + 0.15)
        F.cap(COPPER, F.pp((-8.0, 3.0, 2.0)), F.pp((-9.0, -3.0, 3.0)), 1.0, 1.0, B_TORSO + 0.2)  # a hanging wrench
        for side in ("r", "l"):
            F.arm(side, SHIRT, hand_mat=SKIN_G)
            el, ha = sk["el_" + side], sk["hand_" + side]
            F.cap(SKIN_G, lerp3(el, ha, 0.45), ha, sp.r_elbow * 0.95, sp.r_wrist, B_ARM + 0.05)  # rolled sleeves
        self.head(F)
        if P.get("pick") == "ground":
            pick(F, P["pick_at"], P["wd"], bias=B_LEG, pb=(0.0, 1.0, 0.0))
        elif P.get("pick") != "none":
            pick(F, sk["hand_r"], P.get("wd", self.CARRY["wd"]), pb=P.get("pb"))
        if P.get("puff"):
            m = F.hp((0, -1.0, 7.0))
            for i in range(P["puff"]):
                F.sph(GAS, add(m, (i * 2.4 - 1.0, 1.0 + i * 2.6, 3.0 + i * 1.6)), 1.8 + i * 0.8, B_HEAD + 1.0 + i * 0.1)
        if P.get("sparks"):
            c = lerp3(sk["hand_r"], sk["hand_l"], 0.5)
            for k, (du, dv) in enumerate(((2, 3), (-3, 2), (4, -1), (-1, 4), (3, 5))[: P["sparks"]]):
                F.dot(FLAME if k % 2 else WHITE, add(c, (du, dv, 3.0)), B_WEAP + 1.0)

    def head(self, F: Fr):
        P = F.P
        nf = F.hn((0, 0, 1))
        cheeks = P.get("cheeks", 0.0)
        F.ell(SKIN_G, F.hp((0, 0, 0)), F.axes("h", 5.8, 5.4, 5.6), B_HEAD)
        if cheeks:
            for sx in (-1, 1):
                F.ell(SKIN_G, F.hp((sx * 3.6, -1.4, 3.6)), F.axes("h", 2.2, 2.0, 1.8), B_HEAD + 0.12)
        # a huge white beard falling over the chest
        F.shag(BEARD, F.hp((0, -6.0, 3.6)), F.axes("h", 6.8, 7.4, 3.4), B_HEAD + 0.1, tufts=7, depth=0.18,
               a0=0.3, a1=2.84, phase=P.get("ph", 0.0))
        F.ell(BEARD, F.hp((0, -1.2, 4.6)), F.axes("h", 5.0, 2.2, 1.8), B_HEAD + 0.15)  # the moustache
        F.ell(SKIN_G, F.hp((0, 0.4, 6.4)), F.axes("h", 2.0, 2.4, 2.2), B_HEAD + 0.2)  # a long nose
        for sx in (-1, 1):
            F.blade(SKIN_G, F.hp((sx * 5.4, 0.4, -0.6)), F.hn((sx * 1.0, 0.7, -0.4)), 3.6, 1.4, B_HEAD - 0.05)
            F.ell(BEARD, F.hp((sx * 2.4, 2.2, 4.6)), F.axes("h", 1.8, 0.8, 1.0), B_HEAD + 0.2)  # bushy brows
            F.eye(INK, F.hp((sx * 2.2, 1.1, 5.0)), B_HEAD + 0.3, n=nf, th=-0.2, centre=F.hp((0, 1.1, 5.0)), brow=None,
                  glint=RIME)
        # copper helmet with verdigris and a dead lamp
        F.ell(COPPER, F.hp((0, 2.6, -0.4)), F.axes("h", 6.2, 4.2, 6.2), B_HEAD + 0.25)
        F.ell(COPPER, F.hp((0, 1.0, 0.0)), F.axes("h", 7.4, 1.0, 7.2), B_HEAD + 0.22)
        for (u, v, f) in ((-3.0, 4.6, 2.0), (3.6, 4.0, -1.0), (0.6, 5.6, -3.0), (-4.6, 3.0, -2.6)):
            F.ell(VERDI, F.hp((u, v, f)), F.axes("h", 1.4, 0.9, 1.4), B_HEAD + 0.27)
        if F.sees(nf, -0.4):
            F.ell("dark", F.hp((0, 3.2, 5.6)), F.axes("h", 1.9, 1.8, 1.2), B_HEAD + 0.3)
            F.dot(SLATE, F.hp((-0.4, 3.6, 6.8)), B_HEAD + 0.35, n=nf, th=-0.4)
        if P.get("pipe"):
            F.cap(APRON, F.hp((1.0, -2.6, 6.0)), F.hp((3.6, -3.6, 9.0)), 0.7, 0.7, B_HEAD + 0.4)
            F.ell(APRON, F.hp((3.8, -2.6, 9.4)), F.axes("h", 1.3, 1.6, 1.3), B_HEAD + 0.42)

    def poses(self, anim, facing):
        sp, C = self.spec, self.CARRY
        if anim == "idle":
            return idle_poses(4, bob=0.8, extra=lambda i, n: dict(C, lean=0.12))
        if anim == "walk":
            def ex(i, n):
                a = TAU * i / n
                return dict(lean=0.15, rh=add(C["rh"], (0.0, 0.5 * math.cos(2 * a), 0.8 * math.cos(a))), wd=C["wd"],
                            roll=0.07 * math.cos(a))
            return walk_poses(sp, 6, stride=4.2, lift=2.0, bob=1.2, swing=4.0, arms="l", extra=ex)
        if anim == "pick_swing":
            st = dict(rf=(7.0, 0, -3.0), lf=(-7.0, 0, 4.0))
            f = [dict(st, twist=0.7, lean=0.0, drop=1.5, rh=(9.0, 33.0, -4.0), wd=(0.2, 0.4, -0.9), pb=(0, 1, 0)),
                 dict(st, twist=0.3, lean=0.15, drop=2.0, rh=(6.0, 32.0, 7.0), wd=(0.05, 0.7, 0.7), pb=(0, 0, 1)),
                 dict(st, twist=-0.1, lean=0.4, drop=3.5, rh=(3.0, 24.0, 11.0), wd=(0.0, -0.2, 1.0), pb=(0, 1, 0),
                      **{"@down": dict(rh=(3.0, 24.0, 7.0), wd=(0.0, -0.6, 0.8))}),
                 dict(st, twist=-0.2, lean=0.55, drop=4.5, rh=(3.0, 16.0, 10.0), wd=(0.0, -0.75, 0.65),
                      pb=(0, 0, 1), **{"@down": dict(rh=(3.0, 18.0, 6.0), wd=(0.0, -0.9, 0.4))}),
                 dict(st, lean=0.2, drop=2.0, rh=(6.0, 20.0, 8.0), wd=(0.1, -0.5, 0.85), pb=(0, 1, 0))]
            for P in f:
                two_hand(P, 4.0)
                if "@down" in P:
                    P["@down"]["lh"] = add(P["@down"]["rh"], mul(norm(P["@down"]["wd"]), 4.0))
            return f
        if anim == "cave_in":
            f = [dict(lean=-0.1, hpitch=-0.4, drop=1.5, rh=(1.5, 34.0, 1.0), wd=(0.05, 0.9, -0.4), pb=(0, 0, 1)),
                 dict(lean=-0.1, hpitch=-0.6, drop=0.5, rh=(1.0, 33.0, 3.0), wd=(0.0, 1.0, 0.2),
                      pb=(0, 0, 1)),
                 dict(lean=0.1, hpitch=0.1, drop=3.0, rh=(1.0, 32.0, 6.0), wd=(0.05, 0.9, 0.3), pb=(0, 0, 1)),
                 dict(C, lean=0.1, drop=1.0)]
            for P in f[:3]:
                two_hand(P, 4.0)
            return f
        if anim == "blackdamp":
            return [dict(C, pipe=True, cheeks=1.0, lean=-0.1, hpitch=-0.1, lh=(-3.0, 37.0, 9.0)),
                    dict(C, pipe=True, cheeks=1.0, lean=0.1, lh=(-6.0, 32.0, 8.0), puff=1),
                    dict(C, pipe=True, cheeks=0.0, lean=0.2, lh=(-8.0, 28.0, 7.0), puff=2),
                    dict(C, pipe=True, lean=0.15, puff=3)]
        if anim == "shift_change":
            return [dict(C, lean=-0.05, hpitch=-0.15, lh=(-2.0, 37.0, 8.0), pick="none", rh=(13.0, 46.0, 2.0)),
                    dict(C, lean=-0.1, hpitch=-0.2, lh=(-2.0, 37.0, 8.0), pick="none", rh=(16.0, 44.0, 2.0)),
                    dict(C, lean=-0.05, hpitch=-0.15, lh=(-2.0, 37.0, 8.0), pick="none", rh=(12.0, 47.0, 3.0))]
        if anim == "firedamp":
            strike = dict(lean=0.15, drop=1.5, pick="ground", pick_at=(13.0, 22.0, -4.0), wd=(0.05, -1.0, 0.05))
            return [dict(strike, rh=(5.0, 30.0, 12.0), lh=(-5.0, 30.0, 12.0)),
                    dict(strike, rh=(1.0, 30.0, 13.0), lh=(-2.0, 29.0, 12.0), sparks=3),
                    dict(strike, rh=(6.0, 31.0, 12.0), lh=(-6.0, 29.0, 12.0), sparks=5, lean=-0.1),
                    dict(C, lean=0.1)]
        if anim == "stagger":
            return [dict(C, lean=0.4, drop=3.0, roll=0.1, hpitch=0.35, hroll=0.25),
                    dict(C, lean=0.35, drop=2.6, roll=-0.06, hpitch=0.3, hroll=-0.15)]
        if anim == "death":
            ground = dict(pick="ground", pick_at=(15.0, 2.2, -14.0), wd=(0.1, 0.0, 1.0))
            return [
                dict(C, lean=-0.3, hpitch=-0.5, rh=(14.0, 30.0, 2.0), lh=(-14.0, 30.0, 2.0)),
                dict(C, lean=0.25, drop=4.0, hpitch=0.35, lh=(-12.0, 14.0, 6.0)),
                dict(ground, lean=0.35, drop=7.5, rf=(6.0, 0, -5.0), lf=(-6.0, 0, 3.0), rh=(10.0, 5.0, 8.0),
                     lh=(-10.0, 5.0, 8.0)),
                dict(ground, lean=0.0, roll=0.5, drop=9.0, rf=(6.0, 0, -2.0), lf=(-6.0, 0, 3.0), rh=(12.0, 4.0, 4.0),
                     lh=(-12.0, 8.0, 4.0), autofit=True),
                dict(ground, lean=-0.3, roll=1.1, drop=10.0, yaw=0.3, rf=(6.0, 1.0, 2.0), lf=(-6.0, 3.0, 4.0),
                     rh=(14.0, 2.0, 2.0), lh=(-6.0, 6.0, 8.0), autofit=True),
                self._fallen(0.0), self._fallen(1.0), self._fallen(1.0, settle=True),
            ]
        raise KeyError(anim)

    def _fallen(self, t, settle=False):
        """Toppled on his side like a felled barrel, beard spilled on the floor, helmet knocked askew."""
        return dict(lean=-0.2, roll=1.45, drop=self.spec.hip - 6.0 + 0.4 * t, yaw=-0.3, autofit=True,
                    hroll=0.3, rf=(6.0, 1.5, 6.0), lf=(-6.0, 6.0, 2.0 + t), rh=(10.0, 1.6, 12.0),
                    lh=(-8.0, 9.0, 8.0 if not settle else 9.0), pick="ground", pick_at=(15.0, 2.2, -6.0),
                    wd=(0.2, 0.0, 1.0))

    def fx(self):
        out = []
        frames = []
        for i in range(4):
            F = Fr(_Mini(32, 24, world=True), "down", {})
            k = 0.5 + 0.5 * min(i, 2) / 2
            for j in range(6):
                a = j * 1.05 + i * 0.3
                F.r.ellipse(GAS, 16.0 + 9.0 * k * math.cos(a), 13.0 + 5.0 * k * math.sin(a),
                            4.0 * k + (j % 2), 3.2 * k + 0.5, 0.0)
            if i == 3:
                F.r.dot(VENOM, 12.0, 11.0, 1.0)
            frames.append(F.r.render())
        out.append(("blackdamp", style.strip(frames), (32, 24), 4, 1, 6, True, (16, 13)))
        frames = []
        for i in range(3):
            F = Fr(_Mini(16, 24, world=True), "down", {})
            for j, (x, y0) in enumerate(((5.0, 2.0), (10.0, 6.0), (7.0, 11.0))):
                y = y0 + i * 5.0
                F.r.ellipse(CAST, x, y, 2.2 - 0.3 * j, 1.8, 0.0, a=j)
            frames.append(F.r.render())
        out.append(("rubble", style.strip(frames), (16, 24), 3, 1, 10, False, (8, 23)))
        return out


# ================================================================ Hael the Mazewright
GRANITE = Mat([INK, DEEP, SLATE, STEEL, ICE], 3, lit=0.74, mid=0.14, deep=-0.4, tex="stone")
HOOD = Mat([INK, DEEP, SLATE, STEEL], 1, lit=0.72, mid=0.0, tex="cloth")
ROBE = Mat([INK, BARK, LEATHER, TAN], 1, lit=0.7, mid=0.0, tex="cloth")


def mallet(F: Fr, grip, d, L=15.0, bias=B_WEAP):
    d = norm(d)
    L *= F.fit
    F.cap("haft", sub(grip, mul(d, 2.6)), add(grip, mul(d, L)), 1.2, 1.2, bias - 0.05, cast=False)
    c = add(grip, mul(d, L))
    b = perp_to(d, (1.0, 0.0, 0.0))
    k = 0.6 + 0.4 * F.fit
    F.ell(ROBE, c, [(b, 5.0 * k), (d, 3.4 * k), (cross(d, b), 3.4 * k)], bias + 0.1)  # a wooden maul
    F.ell("iron", add(c, mul(b, 4.4 * k)), [(b, 0.9), (d, 3.4 * k), (cross(d, b), 3.4 * k)], bias + 0.12)
    F.ell("iron", add(c, mul(b, -4.4 * k)), [(b, 0.9), (d, 3.4 * k), (cross(d, b), 3.4 * k)], bias + 0.12)


def chisel(F: Fr, grip, d, bias=B_WEAP):
    d = norm(d)
    F.cap("iron", sub(grip, mul(d, 2.0)), add(grip, mul(d, 7.0 * F.fit)), 0.9, 0.6, bias, cast=False)
    F.dot(WHITE, add(grip, mul(d, 7.0 * F.fit)), z=F.z(grip) + bias + 0.1)


class Hael(Warden):
    id = "hael"
    title = "Hael the Mazewright (Bastion of Echoes warden, band III)"
    base = 57.0
    home = INK
    home_name = "court"
    spec = Spec(hip=20.0, hip_u=5.0, thigh=10.6, shin=10.0, foot_u=5.8, chest_v=12.0, sh_v=17.0, sh_u=11.0,
                neck_v=19.0, head_v=4.6, upper=10.6, fore=10.0, r_thigh=4.4, r_knee=3.6, r_ankle=3.0,
                r_upper=4.2, r_elbow=3.6, r_wrist=3.2, r_hand=3.4, foot=(3.4, 1.8, 4.6), hoff=(0.0, -1.0, 2.6))
    anims = [("idle", 3, 5, True), ("walk", 3, 7, True), ("strike", 3, 10, False), ("lance", 3, 8, False),
             ("raise_walls", 1, 8, False), ("mark_quarry", 1, 8, False), ("leap", 1, 8, False),
             ("toll", 1, 8, False), ("stagger", 1, 6, True), ("death", 1, 8, False)]
    attacks = ["strike", "lance", "raise_walls", "mark_quarry", "leap", "toll"]

    CARRY = dict(rh=(12.0, 16.0, 4.0), wd=(0.1, -0.5, 0.86), lh=(-11.0, 18.0, 5.0))

    def draw(self, F: Fr):
        P, sk, sp = F.P, F.sk, F.sp
        ph = P.get("ph", 0.0)
        glow = P.get("glow", 0.0)
        for side in ("r", "l"):
            F.leg(side, GRANITE)
        # a mason's long robe split at the front, over a stone body
        F.frustum(ROBE, F.pp((0, 3.0, 0)), (7.6, 6.4), F.pp((0, -15.0, -0.6)), (9.6, 8.0), B_TORSO - 0.05,
                  hem=lambda t: 0.05 * math.sin(5 * t + ph * TAU))
        F.ell(GRANITE, F.tp((0, 6.6, 0.6)), F.axes("t", 8.6, 6.4, 6.8), B_TORSO - 0.1)
        F.ell(GRANITE, F.tp((0, 12.8, 0.2)), F.axes("t", 11.4, 7.2, 7.4), B_TORSO)
        n = F.tn((0, 0, 1))
        for (a3, b3) in (((-9, 15, 6.6), (9, 15, 6.6)), ((-8, 9.4, 7.4), (8, 9.4, 7.4)), ((-2, 15, 7.0), (-2, 9.4, 7.6)),
                         ((4, 9.4, 7.6), (4, 4.0, 7.6))):  # mortar courses: he is built, not born
            F.line(DEEP, F.tp(a3), F.tp(b3), 0.3, n=n)
        F.poly(ROBE, [F.tp((-7.0, 13.0, 6.6)), F.tp((7.0, 13.0, 6.6)), F.pp((6.6, -12.0, 8.2)),
                      F.pp((-6.6, -12.0, 8.2))], B_TORSO + 0.4)  # the leather apron
        F.ell(ROBE, F.pp((0, 3.0, 0.4)), F.axes("p", 8.0, 1.6, 7.2), B_TORSO + 0.3)
        for side in ("r", "l"):
            F.arm(side, GRANITE)
        # the hood, deep over a stone mask with two lit eyes
        nf = F.hn((0, 0, 1))
        F.ell(HOOD, F.tp((0, sp.neck_v - 0.4, -1.4)), F.axes("t", 9.0, 3.4, 6.4), B_TORSO + 0.5)  # the cowl's fall
        F.ell(HOOD, F.hp((0, 0.6, -0.8)), F.axes("h", 6.0, 6.4, 6.2), B_HEAD)
        F.blade(HOOD, F.hp((0, 4.6, -3.0)), F.hn((0, 0.6, -1.0)), 5.0, 2.2, B_HEAD - 0.2)
        if F.sees(nf, -0.2):
            F.ell(GRANITE, F.hp((0, -0.6, 3.6)), F.axes("h", 3.8, 4.6, 2.0), B_HEAD + 0.2)
            col = SOUL_LIGHT if glow < 0.5 else WHITE
            for sx in (-1, 1):
                F.line(col, F.hp((sx * 2.2 - 0.6, 0.6, 5.4)), F.hp((sx * 2.2 + 0.6, 0.6, 5.4)), B_HEAD + 0.4, n=nf,
                       th=-0.2)
            F.line(DEEP, F.hp((0, -1.0, 5.6)), F.hp((0, -3.6, 5.4)), B_HEAD + 0.35, n=nf, th=-0.2)
        if P.get("mallet") == "ground":
            mallet(F, P["mallet_at"], P["wd"], bias=B_LEG)
        else:
            mallet(F, sk["hand_r"], P.get("wd", self.CARRY["wd"]))
        if P.get("chisel", True):
            chisel(F, sk["hand_l"], P.get("cd", (0.0, -0.6, 0.8)))
        if P.get("rune"):  # a mason's mark kindled over his raised hand
            c = add(sk["hand_l"], (0.0, 5.0, 0.0))
            for a3, b3 in (((-2, 2, 0), (2, -2, 0)), ((-2, -2, 0), (2, 2, 0)), ((0, 3, 0), (0, -3, 0))):
                F.line(SOUL_LIGHT, add(c, a3), add(c, b3), z=F.z(c) + 6.0)

    def poses(self, anim, facing):
        sp, C = self.spec, self.CARRY
        if anim == "idle":
            return idle_poses(4, bob=0.5, extra=lambda i, n: dict(C, lean=0.08))
        if anim == "walk":
            def ex(i, n):
                a = TAU * i / n
                return dict(lean=0.1, rh=add(C["rh"], (0.0, 0.4 * math.cos(2 * a), 1.2 * math.cos(a))), wd=C["wd"])
            return walk_poses(sp, 6, stride=4.6, lift=2.0, bob=0.8, swing=3.6, arms="l", extra=ex)
        if anim == "strike":
            st = dict(rf=(6.5, 0, -3.0), lf=(-6.5, 0, 4.0))
            return [dict(st, twist=0.8, drop=1.5, rh=(12.0, 38.0, -5.0), wd=(0.2, 0.4, -0.9), lh=(-11.0, 26.0, 7.0)),
                    dict(st, twist=0.2, lean=0.2, drop=2.5, rh=(8.0, 34.0, 9.0), wd=(0.0, 0.6, 0.8),
                         lh=(-11.0, 24.0, 3.0)),
                    dict(st, twist=-0.3, lean=0.4, drop=4.0, rh=(2.0, 20.0, 9.0), wd=(0.0, -0.8, 0.6),
                         lh=(-11.0, 22.0, 0.0)),
                    dict(st, twist=-0.2, lean=0.3, drop=3.0, rh=(3.0, 20.0, 9.0), wd=(0.0, -0.8, 0.6),
                         lh=(-11.0, 22.0, 2.0))]
        if anim == "lance":  # chisel arm straight out at the shoulder, the maul braced behind
            aim = dict(twist=-0.6, rf=(6.0, 0, -4.0), lf=(-6.0, 0, 4.0), rh=(12.0, 24.0, -6.0), wd=(0.1, -0.3, -0.95))
            return [dict(aim, drop=1.5, lh=(-4.0, 35.0, 17.0), cd=(0.0, 0.0, 1.0), glow=0.6),
                    dict(aim, drop=1.0, lean=-0.05, lh=(-4.0, 35.0, 15.0), cd=(0.0, 0.0, 1.0), glow=1.0),
                    dict(aim, drop=1.0, lean=-0.05, lh=(-4.0, 35.0, 15.0), cd=(0.0, 0.0, 1.0), glow=1.0),
                    dict(C, drop=0.5)]
        if anim == "raise_walls":
            low = dict(lean=0.55, drop=8.0, rf=(7.0, 0, -3.0), lf=(-7.0, 0, -3.0), hpitch=0.3,
                       mallet="ground", mallet_at=(14.0, 1.8, -6.0), wd=(0.2, 0.0, 1.0))
            return [dict(low, rh=(7.0, 2.0, 10.0), lh=(-7.0, 2.0, 10.0), chisel=False),
                    dict(low, rh=(7.0, 1.5, 10.0), lh=(-7.0, 1.5, 10.0), chisel=False, glow=1.0),
                    dict(low, lean=0.3, drop=4.0, rh=(9.0, 12.0, 8.0), lh=(-9.0, 12.0, 8.0), chisel=False, glow=1.0),
                    dict(C, drop=1.0)]
        if anim == "mark_quarry":
            return [dict(C, lean=-0.05, hpitch=-0.25, lh=(-4.0, 48.0, 3.0), cd=(0.0, 1.0, 0.1), rune=True),
                    dict(C, lean=-0.05, hpitch=-0.2, lh=(-4.0, 48.0, 4.0), cd=(0.0, 1.0, 0.1), rune=True, glow=1.0),
                    dict(C, lean=0.15, lh=(-4.0, 34.0, 13.0), cd=(0.0, 0.2, 1.0), glow=1.0)]
        if anim == "leap":
            return [dict(lean=0.45, drop=7.0, rh=(13.0, 12.0, -8.0), wd=(0.2, -0.1, -1.0), lh=(-12.0, 14.0, -6.0),
                         rf=(7.0, 0, 0.0), lf=(-7.0, 0, 0.0)),
                    dict(lean=0.0, lift=2.0, rf=(6.0, 2.5, -2.0), lf=(-6.0, 2.5, -2.0), rh=(13.0, 30.0, 2.0),
                         wd=(0.1, -0.5, -0.85), lh=(-13.0, 30.0, 2.0)),
                    dict(lean=0.5, drop=7.0, rh=(9.0, 20.0, 5.0), wd=(0.05, -0.95, 0.3), lh=(-10.0, 6.0, 8.0),
                         rf=(8.0, 0, 0.0), lf=(-8.0, 0, 0.0)),
                    dict(C, lean=0.1, drop=1.5)]
        if anim == "toll":  # the maul two-handed overhead, brought down on the court's heart stone
            f = [dict(lean=-0.1, hpitch=-0.3, drop=1.0, rh=(1.0, 40.0, 0.0), wd=(0.0, 0.5, -0.86), glow=1.0,
                      chisel=False),
                 dict(lean=0.3, drop=4.0, rh=(1.0, 26.0, 9.0), wd=(0.0, -0.2, 0.98), glow=1.0, chisel=False),
                 dict(lean=0.5, drop=6.5, rh=(1.0, 19.0, 7.0), wd=(0.0, -0.9, 0.42), glow=1.0, chisel=False),
                 dict(lean=0.45, drop=6.0, rh=(1.0, 19.5, 7.0), wd=(0.0, -0.9, 0.42), chisel=False),
                 dict(C, drop=1.0)]
            for P in f[:4]:
                two_hand(P, 3.6)
            return f
        if anim == "stagger":
            return [dict(C, lean=0.35, drop=3.0, roll=0.1, hpitch=0.35, hroll=0.2),
                    dict(C, lean=0.3, drop=2.6, roll=-0.06, hpitch=0.3, hroll=-0.1)]
        if anim == "death":
            ground = dict(mallet="ground", mallet_at=(14.0, 1.8, -4.0), wd=(0.2, 0.0, 1.0))
            return [
                dict(C, lean=-0.25, hpitch=-0.45, rh=(15.0, 30.0, 2.0), lh=(-15.0, 30.0, 2.0), glow=1.0),
                dict(C, lean=0.25, drop=5.0, hpitch=0.35),
                dict(ground, lean=0.3, drop=9.5, rf=(6.0, 0, -7.0), lf=(-6.0, 0, 3.0), rh=(10.0, 5.0, 8.0),
                     lh=(-10.0, 5.0, 8.0)),
                dict(ground, lean=0.9, drop=12.0, rf=(6.0, 0, -9.0), lf=(-6.0, 0, -8.0), yaw=-0.5, rh=(11.0, 3.0, 14.0),
                     lh=(-10.0, 3.0, 15.0), autofit=True),
                dict(ground, lean=1.3, drop=14.0, rf=(6.0, 0.5, -14.0), lf=(-6.0, 0.5, -13.0), yaw=-1.1,
                     rh=(12.0, 2.0, 12.0), lh=(-9.0, 2.0, 18.0), autofit=True),
                self._fallen(0.0), self._fallen(1.0), self._fallen(1.0, cracked=True),
            ]
        raise KeyError(anim)

    def _fallen(self, t, cracked=False):
        """Face down like a toppled statue, the hood spilled forward, the maul beside him."""
        return dict(lean=1.5, drop=self.spec.hip - 5.2 + 0.3 * t, yaw=-1.5708, hyaw=-0.5, autofit=True,
                    rf=(5.0, 0.6, -18.0), lf=(-5.0, 0.6, -17.0 + t), rh=(12.0, 1.8, 6.0), lh=(-10.0, 1.8, 14.0),
                    mallet="ground", mallet_at=(-12.0, 1.8, 0.0), wd=(0.3, 0.0, 1.0), chisel=False)

    def fx(self):
        frames = []
        for i in range(3):
            F = Fr(_Mini(16, 16, world=True), "down", {})
            k = (0.6, 1.0, 0.85)[i]
            for a3, b3 in (((-5, -5), (5, 5)), ((-5, 5), (5, -5)), ((0, -6), (0, 6))):
                F.r.line(SOUL_LIGHT, 8 + a3[0] * k, 8 + a3[1] * k, 8 + b3[0] * k, 8 + b3[1] * k, 1.0)
            F.r.dot(WHITE, 8.0, 8.0, 2.0)
            frames.append(F.r.render(outline=SOUL_DARK))
        return [("mark", style.strip(frames), (16, 16), 3, 1, 6, True, (8, 8))]


# ================================================================ Ocul the Seven-Eyed
FLESH = Mat([INK, DEEP, SOUL_DARK, SOUL_LIGHT, RIME], 2, lit=0.72, mid=0.12, hi=0.97, tex="hide")
FLESH_D = Mat([INK, DEEP, SOUL_DARK, SOUL_LIGHT], 1, lit=0.75, mid=0.0, tex="hide")
SCLERA = Mat([STEEL, RIME, WHITE], 1, lit=0.4, mid=-0.3)
EYES = {  # name: (direction on the body, iris colour)
    "brow": ((0.0, 0.92, 0.38), BRICK),
    "warding": ((0.0, 0.15, 1.0), WHITE),
    "searing": ((0.62, -0.08, 0.78), FLAME),
    "blinking": ((-0.62, -0.08, 0.78), ICE),
    "stone_gaze": ((0.0, -0.6, 0.8), FAIR),
    "draining": ((0.96, 0.25, -0.1), SOUL_LIGHT),
    "mirror": ((-0.96, 0.25, -0.1), VENOM),
    "stilling": ((0.0, 0.35, -0.94), IRON),
}


class Ocul(Warden):
    id = "ocul"
    title = "Ocul the Seven-Eyed (Burning Court warden, band V)"
    base = 58.0
    home = BRICK
    home_name = "court"
    spec = None
    anims = [("idle", 3, 5, True), ("walk", 3, 6, True), ("lash", 3, 12, False), ("searing", 3, 8, False),
             ("stone_gaze", 3, 8, False), ("warding", 1, 8, False), ("blinking", 1, 8, False),
             ("draining", 1, 8, False), ("mirror", 1, 8, False), ("stilling", 1, 6, False),
             ("stagger", 1, 6, True), ("death", 1, 8, False)]
    attacks = ["lash", "searing", "stone_gaze", "warding", "blinking", "draining", "mirror", "stilling"]

    R = 16.0

    def draw(self, F: Fr):
        P = F.P
        h = P.get("h", 26.0) + 2.0
        tilt = P.get("tilt", 0.0)
        sq = P.get("sq", 1.0)  # vertical squash of the body (a blink gathers it)
        c = (0.0, h, 0.0)
        R = self.R
        T = lambda q: add(c, rot_t(q, 0.0, tilt, 0.0))  # noqa: E731
        Tn = lambda n: rot_t(n, 0.0, tilt, 0.0)  # noqa: E731
        # tentacles under the body: (root direction, list of joint offsets) per arm
        for k, arm in enumerate(P.get("arms", self.arms_rest(P.get("ph", 0.0)))):
            a = TAU * (k + 0.5) / 4
            root = T((math.cos(a) * R * 0.55, -R * 0.62 * sq, math.sin(a) * R * 0.55))
            pts = [root] + [add(root, q) for q in arm]
            g = F.r.group()
            rad = [4.2, 3.4, 2.6, 1.8, 1.1]
            for i in range(len(pts) - 1):
                F.cap(FLESH_D if (math.sin(a) < -0.2) else FLESH, pts[i], pts[i + 1], rad[i], rad[i + 1], 0.0, grp=g,
                      sep=True)
            for i in range(1, len(pts) - 1, 1):
                F.dot(EMBER, pts[i], 0.6, n=Tn((math.cos(a), -0.3, math.sin(a))))  # suckers
        # the body: a great lidded orb, darker below, with ridges like a brain of muscle
        F.ell(FLESH, c, [(Tn((1, 0, 0)), R), (Tn((0, 1, 0)), R * sq), (Tn((0, 0, 1)), R)], 0.0)
        for k in range(5):
            a = TAU * k / 5 + 0.3
            n = Tn((math.cos(a) * 0.7, 0.7, math.sin(a) * 0.7))
            F.line(DEEP, add(c, mul(n, R * 0.98)), add(c, mul(Tn((math.cos(a) * 0.96, 0.1, math.sin(a) * 0.96)), R)),
                   0.2, n=n)
        opened = P.get("open", ())
        shut = P.get("shut", False)
        for name, (d, col) in EYES.items():
            n = norm(Tn(d))
            if not F.sees(n, -0.15):
                continue
            size = 4.8 if name in ("brow",) else 4.2
            pos = add(c, mul(n, R * 0.92 * (sq if abs(d[1]) > 0.5 else 1.0)))
            up = perp_to((0.0, 1.0, 0.0), n)
            side = cross(up, n)
            is_open = (name == "brow" and not shut and not P.get("brow_shut")) or name in opened
            F.ell(FLESH_D, pos, [(side, size + 0.8), (up, size * 0.8 + 0.6), (n, 1.6)], 0.8)  # the socket rim
            if is_open:
                F.ell(SCLERA, add(pos, mul(n, 0.6)), [(side, size), (up, size * 0.75), (n, 1.2)], 1.0)
                F.ell(Mat([INK, col, col], 1, lit=0.5, mid=-0.5), add(pos, mul(n, 1.3)),
                      [(side, size * 0.55), (up, size * 0.55), (n, 0.8)], 1.2)
                F.dot(INK, add(pos, mul(n, 2.0)), 1.4, n=n)
            else:
                F.ell(FLESH, add(pos, mul(n, 0.4)), [(side, size), (up, size * 0.7), (n, 1.2)], 1.0)  # lid
                F.line(INK, add(add(pos, mul(side, -size)), mul(n, 1.6)), add(add(pos, mul(side, size)), mul(n, 1.6)),
                       1.1, n=n)
                if name != "brow":
                    F.dot(col, add(add(pos, mul(up, -0.6)), mul(n, 1.7)), 1.15, n=n)  # its colour shows at the seam
        if P.get("ward"):
            for k in range(6):
                a = math.pi * (0.15 + 0.7 * k / 5)
                q = add(c, (math.cos(a) * (R + 4.0) - 0.0, 2.0, math.sin(a) * (R + 4.0)))
                F.blade(SCLERA, q, (math.cos(a) * 0.3, 1.0, math.sin(a) * 0.3), 4.0, 1.4, 4.0)

    @staticmethod
    def arms_rest(ph, spread=1.0, curl=1.0, lift=0.0):
        out = []
        for k in range(4):
            a = TAU * (k + 0.5) / 4
            w = math.sin(TAU * ph + k * 1.4)
            dx, dz = math.cos(a) * spread, math.sin(a) * spread
            out.append([(dx * 2.0, -4.0 + lift, dz * 2.0), (dx * 3.6, -9.0 + lift * 1.5, dz * 3.6),
                        (dx * (4.0 + 1.2 * w), -13.0 + lift * 2.0, dz * (4.0 + 1.2 * w)),
                        (dx * (3.0 + 2.0 * curl * w), -16.0 + lift * 2.5, dz * (3.0 + 2.0 * curl * w))])
        return out

    def poses(self, anim, facing):
        A = self.arms_rest
        if anim == "idle":
            return [dict(h=26.0 + 0.8 * math.sin(TAU * i / 4), ph=i / 4) for i in range(4)]
        if anim == "walk":
            return [dict(h=26.5 + 0.6 * math.sin(TAU * i / 4), tilt=0.18, ph=i / 4,
                         arms=[[(x - 0.0, y, z - 2.5) for (x, y, z) in arm] for arm in A(i / 4, 0.8)]) for i in range(4)]
        if anim == "lash":
            def whip(back):
                arms = A(0.0, 0.8)
                arms[0] = [(1.0, -1.0, 3.0 * back), (2.0, 3.0, 8.0 * back), (2.0, 7.0, 12.0 * back),
                           (1.0, 10.0, 15.0 * back)]
                return arms
            return [dict(h=25.0, tilt=-0.25, arms=whip(-1.0), open=()),
                    dict(h=25.0, tilt=0.25, arms=[[(1.0, -2.0, 4.0), (2.0, -3.0, 10.0), (2.0, -4.0, 16.0),
                                                   (1.0, -5.0, 20.0)]] + A(0.3, 0.8)[1:]),
                    dict(h=25.5, tilt=0.1, ph=0.5)]
        if anim == "searing":
            back = A(0.2, 1.3, 0.3, lift=2.0)
            return [dict(h=27.0, tilt=-0.3, open=("searing",), arms=back),
                    dict(h=27.0, tilt=0.15, open=("searing",), arms=back),
                    dict(h=26.5, tilt=0.15, open=("searing",), arms=back)]
        if anim == "stone_gaze":
            fan = A(0.0, 1.6, 0.2, lift=3.0)
            return [dict(h=30.0, tilt=0.2, sq=1.08, open=("stone_gaze",), arms=fan),
                    dict(h=30.0, tilt=0.3, sq=1.08, open=("stone_gaze",), arms=fan),
                    dict(h=29.0, tilt=0.2, sq=1.04, open=("stone_gaze",), arms=fan)]
        if anim == "warding":
            shield = [[(0.0, 2.0, 6.0), (0.0, 7.0, 10.0), (0.0, 12.0, 12.0), (0.0, 16.0, 13.0)] for _ in range(4)]
            for k, arm in enumerate(shield):
                sx = (-1.6, -0.5, 0.5, 1.6)[k]
                shield[k] = [(x + sx * (j + 1) * 1.4, y, z) for j, (x, y, z) in enumerate(arm)]
            return [dict(h=24.0, tilt=0.15, open=("warding",), arms=shield),
                    dict(h=24.0, tilt=0.1, open=("warding",), arms=shield, ward=True),
                    dict(h=25.0, open=("warding",), ward=True)]
        if anim == "blinking":
            tight = [[(0.0, -3.0, 0.0), (0.0, -6.0, 0.0), (0.0, -8.0, 0.0), (0.0, -9.0, 0.0)] for _ in range(4)]
            return [dict(h=24.0, sq=0.8, open=("blinking",), arms=A(0.0, 0.3, 0.0)),
                    dict(h=22.0, sq=0.65, open=("blinking",), arms=tight),
                    dict(h=22.0, sq=0.65, open=("blinking",), arms=tight, dissolve=0.6),
                    dict(h=26.0, sq=1.1, open=("blinking",), arms=A(0.5, 1.4))]
        if anim == "draining":
            reach = [[(1.0, 0.0, 5.0), (2.0, 2.0, 11.0), (2.0, 3.0, 16.0), (1.0, 3.0, 19.0)] for _ in range(4)]
            for k in range(4):
                sx = (-1.5, -0.5, 0.5, 1.5)[k]
                reach[k] = [(x * sx, y - k % 2, z) for (x, y, z) in reach[k]]
            return [dict(h=22.0, tilt=0.35, open=("draining",), arms=reach),
                    dict(h=22.0, tilt=0.4, open=("draining",), arms=reach, ph=0.3),
                    dict(h=23.0, tilt=0.3, open=("draining",), ph=0.6)]
        if anim == "mirror":
            cross_ = [[(2.0, -2.0, 4.0), (-2.0, -6.0, 8.0), (-6.0, -10.0, 9.0), (-9.0, -12.0, 8.0)],
                      [(-2.0, -2.0, 4.0), (2.0, -6.0, 8.0), (6.0, -10.0, 9.0), (9.0, -12.0, 8.0)]] + A(0.0)[2:]
            return [dict(h=27.0, open=("mirror",), arms=cross_), dict(h=27.0, open=("mirror",), arms=cross_, ph=0.4),
                    dict(h=26.0, open=("mirror",))]
        if anim == "stilling":
            clock = []
            for k in range(4):
                a = TAU * k / 4 + 0.4
                clock.append([(math.cos(a) * 3.0, 4.0, math.sin(a) * 3.0), (math.cos(a) * 6.0, 12.0, math.sin(a) * 6.0),
                              (math.cos(a) * 7.0, 20.0, math.sin(a) * 7.0), (math.cos(a) * 6.0, 26.0, math.sin(a) * 6.0)])
            return [dict(h=21.0, open=("stilling",), arms=clock), dict(h=21.0, open=("stilling",), arms=clock, ph=0.25),
                    dict(h=21.0, open=("stilling",), arms=clock, ph=0.5), dict(h=24.0, open=("stilling",))]
        if anim == "stagger":
            return [dict(h=21.0, tilt=0.4, sq=0.92, shut=True, arms=A(0.1, 1.5, 0.2, lift=1.5)),
                    dict(h=20.5, tilt=0.3, sq=0.9, shut=True, arms=A(0.4, 1.5, 0.2, lift=1.5))]
        if anim == "death":
            def flop(t):
                return [[(math.cos(TAU * (k + 0.5) / 4) * (3 + 6 * t), -3.0 + 2.0 * t, math.sin(TAU * (k + 0.5) / 4) * 3.0),
                         (math.cos(TAU * (k + 0.5) / 4) * (6 + 10 * t), -6.0 + 4.5 * t, math.sin(TAU * (k + 0.5) / 4) * 5.0),
                         (math.cos(TAU * (k + 0.5) / 4) * (8 + 14 * t), -8.0 + 6.0 * t, math.sin(TAU * (k + 0.5) / 4) * 7.0),
                         (math.cos(TAU * (k + 0.5) / 4) * (9 + 17 * t), -9.5 + 7.5 * t, math.sin(TAU * (k + 0.5) / 4) * 8.0)]
                        for k in range(4)]
            return [dict(h=28.0, tilt=-0.4, open=tuple(EYES), arms=A(0.0, 1.6)),
                    dict(h=24.0, tilt=0.2, open=("warding", "searing"), arms=A(0.4, 1.4)),
                    dict(h=19.0, tilt=0.3, sq=0.92, shut=True, arms=flop(0.3)),
                    dict(h=15.0, tilt=0.4, sq=0.85, shut=True, arms=flop(0.6)),
                    dict(h=11.0, tilt=0.5, sq=0.72, shut=True, arms=flop(0.85)),
                    dict(h=8.6, tilt=0.55, sq=0.62, shut=True, arms=flop(1.0)),
                    dict(h=8.0, tilt=0.55, sq=0.58, shut=True, arms=flop(1.0), ph=0.2),
                    dict(h=7.6, tilt=0.6, sq=0.55, shut=True, arms=flop(1.0), ph=0.4)]
        raise KeyError(anim)

    def frame(self, facing, P):
        img = Boss.frame(self, facing, P)
        k = P.get("dissolve", 0.0)
        return dissolve(img, k) if k else img

    def fx(self):
        out = []
        F = Fr(_Mini(12, 10), "down", {})
        F.r.ellipse(FLESH, 6.0, 5.0, 4.6, 3.2, 0.0)
        F.r.line(MAROON, 2.0, 5.0, 10.0, 5.0, 1.0)
        out.append(("brow_shut", F.r.render(), (12, 10), 1, 1, 1, False, (6, 5)))
        frames = []
        beam = Mat([MAROON, EMBER, FLAME, FAIR, WHITE], 2, lit=0.4, mid=-0.3)
        for i in range(3):
            F = Fr(_Mini(32, 16, base=8.0, cx=0.0, world=True), "down", {})
            w = (2.0, 3.4, 2.8)[i]
            F.r.capsule(beam, 1.0, 8.0, 30.0, 8.0, w, w, 0.0)
            F.r.line(WHITE, 2.0, 8.0, 29.0, 8.0, 1.0)
            frames.append(F.r.render())
        out.append(("searing_beam", style.strip(frames), (32, 16), 3, 1, 12, True, (0, 8)))
        return out


class _Mini(Boss):
    """A small stage for effects drawn with the boss's own parts. It takes the scale of the boss being built
    (a thing he holds, throws or breathes grows with him); world=True keeps it at the delvers' scale (a
    projectile, a beam laid along a line, a mark or a cloud on the floor)."""

    def __init__(self, w, h, base=None, cx=None, world=False):
        if world:
            self.K = 1.0
        self.W, self.H = w, h
        self.base = base if base is not None else h - 2.0
        self.cx = cx if cx is not None else w / 2
        self.spec = None


WARDENS = [OrcWarchief(), Grusk(), LastVigil(), Likeness(), Halrec(), Veyran(), Ferrun(), Foreman(), Hael(), Ocul()]


def build(only=None) -> None:
    run_group("fam_wardens", WARDENS, only=only, sheet_width=2200, k=2)


if __name__ == "__main__":
    build(sys.argv[1:] or None)
