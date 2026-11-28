"""Goblins: the Goblin Runt, the Goblin Hornblower and the Goblin Sapper (the Goblin and the Goblin Slinger
are drawn in monsters.py).

    python tools/art/build_all.py fam_goblins

One body plan, the slice goblin's: a hunched green runt with big ears, a long nose, a ragged loincloth. It is
built on monkit's biped, so the proportions are rescaled rather than copied, and each type adds its own prop:
the runt nothing but teeth, the Hornblower a curled war horn, the Sapper a powder keg and goggles.
Also fx/goblin_keg (the thrown keg) and fx/goblin_sapper_blast.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from monkit import *  # noqa: F401,F403
from monkit import (BIPED, biped_attack, biped_death, biped_frame, biped_idle, biped_walk, fx_disc, fx_outline, fxc,
                    mat, run_family)

mat("g_cap", [MAROON, BARK, LEATHER, TAN], 1, lit=0.62, mid=0.05)
mat("g_horn", [BARK, LEATHER, TAN, FAIR, RIME], 2, lit=0.55, mid=0.0)
mat("g_keg", [MAROON, BARK, LEATHER, TAN], 2, lit=0.6, mid=0.05)
mat("g_band", [DEEP, SLATE, IRON, RIME], 2, lit=0.5, mid=0.0)


def gob_head(r, c):
    s, H, S, P = c.s, c.H, c.S, c.P
    skin = S["skin"]
    ear = S.get("ear", 5.8)
    zh, zd = c.zh, c.zh + 1.0
    mouth = P.get("mouth", 0)
    if c.side:
        a = math.pi + 0.5
        root0, root1 = (H[0] - 1.8 * s, H[1] - 2.2 * s), (H[0] - 2.4 * s, H[1] + 0.6 * s)
        tip = (H[0] - 2.0 * s + ear * s * 1.1 * math.cos(a), H[1] - 1.0 * s + ear * s * 1.1 * math.sin(a))
        r.poly(skin, [root0, tip, root1], 4.0, mode="edge")
        r.ellipse(skin, *H, 3.9 * s * S.get('hs', 1.0), 3.6 * s * S.get('hs', 1.0), zh)
        r.poly(skin, [(H[0] + 2.6 * s, H[1] - 0.6 * s), (H[0] + 6.2 * s, H[1] + 1.6 * s), (H[0] + 2.8 * s, H[1] + 1.7 * s)], zh + 0.2, mode="edge")
        r.dot(FLAME, H[0] + 1.6 * s, H[1] - 0.2 * s, zd)
        r.line(PINE, H[0] + 0.6 * s, H[1] - 1.4 * s, H[0] + 2.6 * s, H[1] - 0.8 * s, zd)
        my = H[1] + 2.2 * s
        r.line(INK, H[0] + 0.8 * s, my, H[0] + 3.0 * s, my - 0.2, zd)
        r.dot(WHITE, H[0] + 2.2 * s, my - 0.2, zd + 0.1)
        if mouth:
            r.line(INK, H[0] + 1.2 * s, my + 0.9, H[0] + 2.4 * s, my + 0.9, zd)
    else:
        front = c.front
        for sx in (-1, 1):
            a = -0.42
            root0 = (H[0] + sx * 3.2 * s, H[1] - 1.6 * s)
            root1 = (H[0] + sx * 3.4 * s, H[1] + 0.9 * s)
            tip = (H[0] + sx * (3.6 + ear * math.cos(a)) * s, H[1] + ear * math.sin(a) * s - 0.4 * s)
            r.poly(skin, [root0, tip, root1], 4.0, mode="edge")
            if front:
                mid = lerp_pt(root0, root1, 0.5)
                r.line(PINE, *mid, *lerp_pt(mid, tip, 0.55), 4.1)
        r.ellipse(skin, *H, 4.4 * s * S.get('hs', 1.0), 3.8 * s * S.get('hs', 1.0), zh)
        if front:
            ey = H[1] + 0.2 * s
            r.dot(FLAME, H[0] - 2.0 * s, ey, zd)
            r.dot(FLAME, H[0] + 1.6 * s, ey, zd)
            r.line(PINE, H[0] - 3.0 * s, ey - 1.0, H[0] - 1.2 * s, ey - 0.6, zd)
            r.line(PINE, H[0] + 2.6 * s, ey - 1.0, H[0] + 0.8 * s, ey - 0.6, zd)
            r.dot(VENOM, H[0] - 0.2 * s, H[1] + 1.2 * s, zd)
            my = H[1] + 2.4 * s
            r.line(INK, H[0] - 1.6 * s, my, H[0] + 1.2 * s, my, zd)
            r.dot(WHITE, H[0] - 1.0 * s, my, zd + 0.1)
            if mouth:
                r.line(INK, H[0] - 1.0 * s, my + 0.9, H[0] + 0.6 * s, my + 0.9, zd)
                r.dot(WHITE, H[0] + 1.0 * s, my, zd + 0.1)
        else:
            r.line(PINE, H[0] - 0.2, H[1] + 1.0 * s, H[0] - 0.2, H[1] + 3.0 * s, zd)
    dec = S.get("head_deco")
    if dec:
        dec(r, c)


def gob_torso_deco(r, c):
    s, T, S = c.s, c.T, c.S
    lo = T[1] + 2.6 * s
    if c.side:
        pts = [(T[0] - 3.8 * s, lo - 0.4), (T[0] + 3.4 * s, lo), (T[0] + 3.2 * s, lo + 2.6 * s), (T[0] + 2.0 * s, lo + 3.5 * s), (T[0] + 0.8 * s, lo + 2.6 * s),
               (T[0] - 0.6 * s, lo + 3.4 * s), (T[0] - 1.8 * s, lo + 2.3 * s), (T[0] - 3.8 * s, lo + 2.6 * s)]
    else:
        pts = [(T[0] - 4.0 * s, lo), (T[0] + 4.0 * s, lo), (T[0] + 3.6 * s, lo + 2.6 * s), (T[0] + 2.4 * s, lo + 3.6 * s), (T[0] + 1.4 * s, lo + 2.6 * s),
               (T[0] + 0.2 * s, lo + 3.7 * s), (T[0] - 1.0 * s, lo + 2.5 * s), (T[0] - 2.2 * s, lo + 3.4 * s), (T[0] - 3.6 * s, lo + 2.6 * s)]
    r.poly("loin", pts, 3.0)
    td = S.get("torso_extra")
    if td:
        td(r, c)


# ------------------------------------------------------------------ the Hornblower
def horn_prop(r, c):
    """A curled ivory war horn held to the mouth, its bell pointing out and down."""
    s, H, P = c.s, c.H, c.P
    blow = P.get("blow", 0.0)
    if c.side:
        m = (H[0] + 3.4 * s, H[1] + 2.2 * s)
        pts = [m, (m[0] + 2.6 * s, m[1] + 0.4 * s), (m[0] + 4.4 * s, m[1] + 2.4 * s), (m[0] + 4.8 * s, m[1] + 5.0 * s)]
        r.limb("g_horn", pts, [0.9 * s, 1.1 * s, 1.5 * s, 2.0 * s], 7.0, sep=True)
        r.ellipse("mouth", pts[-1][0] + 0.2, pts[-1][1] + 1.0 * s, 1.5 * s, 0.7 * s, 7.1)
    elif c.front:
        m = (H[0] + 0.6 * s, H[1] + 2.6 * s)
        pts = [m, (m[0] + 2.4 * s, m[1] + 1.0 * s), (m[0] + 4.2 * s, m[1] + 2.0 * s), (m[0] + 5.0 * s, m[1] + 4.2 * s)]
        r.limb("g_horn", pts, [0.9 * s, 1.1 * s, 1.5 * s, 2.0 * s], 7.0, sep=True)
        r.ellipse("mouth", pts[-1][0], pts[-1][1] + 1.0 * s, 1.6 * s, 0.8 * s, 7.1)
    else:
        m = (H[0] + 1.0 * s, H[1] + 1.0 * s)
        pts = [m, (m[0] + 3.0 * s, m[1] - 0.6 * s), (m[0] + 5.0 * s, m[1] + 1.4 * s), (m[0] + 5.0 * s, m[1] + 3.8 * s)]
        r.limb("g_horn", pts, [0.9 * s, 1.1 * s, 1.5 * s, 1.9 * s], 1.0)


def horn_cap(r, c):
    s, H = c.s, c.H
    if c.side:
        r.shaggy("g_cap", H[0] - 0.6 * s, H[1] - 1.6 * s, 3.6 * s, 2.2 * s, 5.5, tufts=3, depth=0.1, a0=3.4, a1=6.0)
        r.line(RIME, H[0] - 2.0 * s, H[1] - 3.6 * s, H[0] - 3.6 * s, H[1] - 7.0 * s, 5.6)
    else:
        r.shaggy("g_cap", H[0], H[1] - 1.8 * s, 4.2 * s, 2.2 * s, 5.5, tufts=4, depth=0.1, a0=3.3, a1=6.1)
        r.line(RIME, H[0] + 2.0 * s, H[1] - 3.6 * s, H[0] + 3.4 * s, H[1] - 7.0 * s, 5.6)


def horn_poses(anim, facing):
    if anim == "attack":
        # raise the horn (held wind-up), blow, blow harder, lower
        if facing == "side":
            return [dict(hy=-0.6, hx=-0.4, wh=(3.2, -4.0), oh=(1.6, -3.0), blow=0.0, mouth=0),
                    dict(hy=-1.4, hx=-0.8, wh=(3.2, -4.4), oh=(1.6, -3.4), blow=1.0, mouth=1, by=-0.6),
                    dict(hy=-1.0, wh=(3.4, -4.2), oh=(1.8, -3.2), blow=1.0, mouth=1, by=-0.2),
                    dict(hy=0.0, wh=(3.0, 3.0), oh=(2.6, 3.4))]
        if facing == "down":
            return [dict(hy=-0.6, wh=(-3.0, -4.2), oh=(3.0, 3.8)),
                    dict(hy=-1.4, wh=(-3.0, -4.6), oh=(3.0, 3.4), by=-0.6),
                    dict(hy=-1.0, wh=(-3.0, -4.4), oh=(3.0, 3.6), by=-0.2),
                    dict(wh=(-5.0, 4.5), oh=(5.0, 4.5))]
        return [dict(hy=-0.6, wh=(3.0, -3.0), oh=(-3.0, 3.8)), dict(hy=-1.4, wh=(3.0, -3.4), oh=(-3.0, 3.4), by=-0.6),
                dict(hy=-1.0, wh=(3.0, -3.2), oh=(-3.0, 3.6)), dict(wh=(5.0, 4.5), oh=(-5.0, 4.5))]
    return None


HORNBLOWER = dict(w=24, h=24, s=1.0, hip=5.0, tor=8.2, trx=4.4, try_=3.7, head_h=13.2, hrx=4.4, hry=3.8, hfwd=3.0, lr=1.25,
                  arm=(3.6, 3.8), head=gob_head, torso_deco=gob_torso_deco, head_deco=horn_cap, post=horn_prop, ear=5.6, lay_x=12.0,
                  foot_r=1.9)


# ------------------------------------------------------------------ the Sapper
def keg_at(r, p, s, z, fuse=True, lit=0.0):
    r.ellipse("g_keg", p[0], p[1], 3.1 * s, 3.0 * s, z)
    r.line(IRON, p[0] - 2.6 * s, p[1] - 1.0 * s, p[0] + 2.6 * s, p[1] - 1.0 * s, z + 0.05)
    r.line(IRON, p[0] - 2.6 * s, p[1] + 1.2 * s, p[0] + 2.6 * s, p[1] + 1.2 * s, z + 0.05)
    if fuse:
        r.line(TAN, p[0], p[1] - 3.0 * s, p[0] + 1.2 * s, p[1] - 4.4 * s, z + 0.06)
        r.dot(FLAME, p[0] + 1.4 * s, p[1] - 4.8 * s, z + 0.1)
        if lit > 0.5:
            r.dot(WHITE, p[0] + 1.4 * s, p[1] - 5.8 * s, z + 0.12)


def sapper_prop(r, c):
    s, P = c.s, c.P
    if P.get("keg", True):
        mid = ((c.wh[0] + c.oh[0]) / 2, (c.wh[1] + c.oh[1]) / 2 - (1.0 * s if not c.side else 0.0))
        if c.up:
            keg_at(r, (mid[0], mid[1] - 1.0 * s), s, 1.4, fuse=False)
        else:
            keg_at(r, (mid[0] + (1.2 * s if c.side else 0.0), mid[1] - 1.8 * s), s, 7.2, lit=P.get("lit", 0.0))


def goggles(r, c):
    s, H = c.s, c.H
    if c.front:
        for sx, dx in ((-1, -2.0), (1, 1.6)):
            r.ellipse("g_band", H[0] + dx * s, H[1] + 0.2 * s, 1.7 * s, 1.5 * s, 6.0)
            r.dot(RIME, H[0] + dx * s - 0.4, H[1] - 0.4 * s, 6.1)
        r.line(BARK, H[0] - 4.0 * s, H[1] + 0.2 * s, H[0] - 3.4 * s, H[1] + 0.2 * s, 5.9)
        r.line(BARK, H[0] + 3.4 * s, H[1] + 0.2 * s, H[0] + 4.0 * s, H[1] + 0.2 * s, 5.9)
    elif c.side:
        r.ellipse("g_band", H[0] + 1.6 * s, H[1] - 0.2 * s, 1.8 * s, 1.6 * s, 6.0)
        r.dot(RIME, H[0] + 1.2 * s, H[1] - 0.8 * s, 6.1)
        r.line(BARK, H[0] - 3.4 * s, H[1] - 0.2 * s, H[0] - 0.2 * s, H[1] - 0.2 * s, 5.9)
    else:
        r.line(BARK, H[0] - 4.0 * s, H[1] - 0.4 * s, H[0] + 4.0 * s, H[1] - 0.4 * s, 5.9)


def sapper_belt(r, c):
    s, T = c.s, c.T
    if c.front or c.side:
        r.line(LEATHER, T[0] - 3.6 * s, T[1] - 2.0 * s, T[0] + 3.0 * s, T[1] + 2.2 * s, 3.2)
        r.dot(IRON, T[0] - 1.0 * s, T[1] - 0.2 * s, 3.3)
        r.dot(IRON, T[0] + 1.0 * s, T[1] + 1.0 * s, 3.3)


def sapper_poses(anim, facing):
    carry = lambda d: dict(wh=(-2.6 * (1 if d == "down" else -1) if d != "side" else 1.0, 4.0), oh=(2.6 * (1 if d == "down" else -1) if d != "side" else 3.6, 4.2))
    if anim != "attack":
        return None
    if facing == "side":
        return [dict(bx=-1.4, by=0.8, hx=-0.8, wh=(-1.0, -8.0), oh=(1.0, -8.4), lit=1.0, lf=(1.8, 0), rf=(-1.4, 0)),
                dict(bx=-0.6, by=0.4, wh=(1.0, -9.5), oh=(3.0, -9.5), lit=1.0, lf=(1.8, 0), rf=(-1.2, 0)),
                dict(bx=1.6, by=1.2, hx=1.0, wh=(7.0, -1.0), oh=(8.4, -1.4), lit=1.0, lf=(2.6, 0), rf=(-2.0, 0), keg=False),
                dict(bx=0.4, by=0.4, wh=(4.0, 4.0), oh=(4.6, 4.0), keg=False)]
    if facing == "down":
        return [dict(by=0.6, hy=-0.4, wh=(-3.4, -8.0), oh=(3.4, -8.0), lit=1.0, lf=(-0.6, 0), rf=(0.6, 0)),
                dict(by=0.2, wh=(-3.0, -9.5), oh=(3.0, -9.5), lit=1.0),
                dict(by=1.4, hy=1.2, wh=(-4.0, 6.0), oh=(4.0, 6.0), lit=1.0, keg=False),
                dict(by=0.6, wh=(-5.0, 4.5), oh=(5.0, 4.5), keg=False)]
    return [dict(by=0.6, wh=(3.4, -8.0), oh=(-3.4, -8.0), lf=(-0.6, 0), rf=(0.6, 0)),
            dict(by=0.2, wh=(3.0, -9.5), oh=(-3.0, -9.5)),
            dict(by=0.8, hy=-0.6, wh=(4.0, -7.0), oh=(-4.0, -7.0), keg=False),
            dict(by=0.4, wh=(5.0, 4.5), oh=(-5.0, 4.5), keg=False)]


SAPPER = dict(w=24, h=24, s=1.0, hip=4.8, tor=7.8, trx=5.0, try_=3.9, head_h=12.8, hrx=4.4, hry=3.8, hfwd=2.8, lr=1.3,
              arm=(3.6, 3.8), head=gob_head, torso_deco=gob_torso_deco, torso_extra=sapper_belt, head_deco=goggles,
              post=sapper_prop, ear=5.2, lay_x=12.0, foot_r=1.9)


# ------------------------------------------------------------------ the Runt
def runt_attack(facing):
    out = biped_attack("thrust", facing, 6.0)
    for P in out:
        P["mouth"] = 1
        P.pop("wh", None)
        P.pop("oh", None)
    return out


RUNT = dict(w=24, h=24, s=0.8, hip=4.6, tor=7.4, trx=4.4, try_=3.9, head_h=12.4, hrx=5.0, hry=4.4, hfwd=2.6, lr=1.5, arm=(3.6, 3.8), hs=1.15,
            head=gob_head, torso_deco=gob_torso_deco, ear=6.4, lay_x=12.0, foot_r=2.0)


def goblin_creature(cid, S, poses_fn=None, attack=None):
    S2 = {**BIPED, **S}
    w, h = S2["w"], S2["h"]

    def poses(anim, facing):
        if anim == "idle":
            P = biped_idle()
            if poses_fn and anim == "idle":
                return [dict(p, **(idle_hold(S2, facing) or {})) for p in P]
            return P
        if anim == "move":
            return [dict(p, **(idle_hold(S2, facing) or {})) for p in biped_walk(facing)]
        if anim == "attack":
            if poses_fn:
                got = poses_fn(anim, facing)
                if got:
                    return got
            return attack(facing)
        if anim == "death":
            return [dict(p, keg=False, blow=0.0) for p in biped_death()]
        raise KeyError(anim)
    return dict(id=cid, w=w, h=h, frame=biped_frame(S2), poses=poses, anims=("idle", "move", "attack", "death"), S=S2)


def idle_hold(S, facing):
    """Where the hands rest between attacks: the Sapper cradles the keg, the Hornblower holds the horn at his hip."""
    if S.get("post") is sapper_prop:
        if facing == "side":
            return dict(wh=(1.4, 4.2), oh=(3.4, 4.4))
        return dict(wh=(-3.0, 4.4), oh=(3.0, 4.4)) if facing == "down" else dict(wh=(3.0, 4.4), oh=(-3.0, 4.4))
    if S.get("post") is horn_prop:
        return dict(blow=0.0)
    return None


def build_all():
    return [goblin_creature("goblin_runt", RUNT, None, lambda f: runt_attack(f)),
            goblin_creature("goblin_hornblower", HORNBLOWER, horn_poses, None),
            goblin_creature("goblin_sapper", SAPPER, sapper_poses, None)]


# ------------------------------------------------------------------ effects
def keg_fx(t):
    img = fxc(12, 12)
    ang = t * math.pi / 2
    fx_disc(img, 6, 6, 4.2, LEATHER)
    fx_disc(img, 5, 5, 2.4, TAN)
    for k in range(-1, 2):
        x = 6 + math.cos(ang) * 3.6 * k
        y = 6 + math.sin(ang) * 3.6 * k
        pixel.px(img, int(x), int(y), IRON)
    fx = int(6 + math.cos(ang - 1.2) * 5)
    fy = int(6 + math.sin(ang - 1.2) * 5)
    pixel.px(img, fx, fy, FLAME)
    return fx_outline(img)


def blast_fx(i, n=6, size=48):
    img = fxc(size, size)
    t = (i + 1) / n
    c = size / 2
    g = np.random.default_rng(7 + i)
    if t < 0.99:
        rr = 6 + t * 17
        fx_disc(img, c, c, rr, EMBER)
        fx_disc(img, c - 0.6, c - 0.8, rr * 0.82, FLAME)
        if t < 0.7:
            fx_disc(img, c - 1.0, c - 1.2, rr * 0.55, LANTERN)
        if t < 0.4:
            fx_disc(img, c - 1.0, c - 1.2, rr * 0.3, WHITE)
        for k in range(9):
            a = g.random() * 6.283
            d = rr * (0.9 + 0.5 * g.random())
            fx_disc(img, c + math.cos(a) * d, c + math.sin(a) * d * 0.8, 1.6 - 0.8 * t, EMBER if k % 2 else FLAME)
    if t > 0.35:
        for k in range(7):
            a = k * 0.9 + t
            d = 10 + 12 * t + 2 * (k % 3)
            fx_disc(img, c + math.cos(a) * d, c + math.sin(a) * d * 0.8 - 3 * t, 2.4 * t, STEEL if k % 2 else SLATE)
    return fx_outline(img, MAROON)


def goblin_fx(fam, sheet):
    from sheet import BG_SNOW
    sheet.title("goblin effects: the thrown keg and the blast")
    keg = style.strip([keg_fx(t) for t in range(4)])
    fam.sheet(keg, "fx", "goblin_keg", (12, 12), 4, fps=12, loop=True, pivot=(6, 6), extra={"note": "thrown 80 px, spins"})
    blast = style.strip([blast_fx(i) for i in range(6)])
    fam.sheet(blast, "fx", "goblin_sapper_blast", (48, 48), 6, fps=14, loop=False, pivot=(24, 24), extra={"note": "keg blast, circle of 40 px"})
    for img, name in ((keg, "goblin_keg"), (blast, "goblin_sapper_blast")):
        sheet.add(img, name, k=4)
        sheet.add(img, "snow", k=4, bg=BG_SNOW)


def build(review_only=None) -> None:
    run_family("goblins", build_all(), review_only=review_only, extra=goblin_fx)
