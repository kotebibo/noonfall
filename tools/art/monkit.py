"""Shared puppets and the family builder for the full-game monster modules (fam_*.py).

Three body plans, all drawn with monsters.Rig and parameterised by a spec dict S, so a family
reads as one hand: biped (goblins, orcs, undead, fey, saurians), quad (beasts, drakes) and
flier. Sizes are in design units (about one pixel on a 32 px canvas); S["s"] scales them for
24 px and 48 px canvases. Pose numbers are in units too, positive y down.

Not a family itself (build_all only picks up fam_*.py).
"""

from __future__ import annotations

import math
import os
from pathlib import Path
from types import SimpleNamespace

import numpy as np

import pixel
import style
from monsters import (lift_rim, M, Mat, Rig, body_mask, check_edges, check_reserved, delver_placeholder, first_frames, ik,
                      leg_knee, lerp, lerp_pt, lineup, polar, silhouette, spine_blade, build_strip)
from style import (LANTERN, SIGNAL, FROST, BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RIME,
                   SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)


ROWS3 = ("down", "side", "up")
FPS = {"idle": 6, "move": 8, "attack": 10, "death": 8}
REVIEW = Path(os.environ.get("NF_REVIEW_DIR", "")) if os.environ.get("NF_REVIEW_DIR") else None


def mat(name, ramp, base, lit=0.66, mid=0.08, **kw):
    M[name] = Mat(ramp, base, lit=lit, mid=mid, **kw)
    return name


# ------------------------------------------------------------------ small drawing helpers
def eyes(r, c, colour=FLAME, spread=1.9, dy=0.0, z=None, both_side=False):
    z = c.zh + 1.0 if z is None else z
    s = c.s
    if c.front:
        r.dot(colour, c.H[0] - spread * s, c.H[1] + dy * s, z)
        r.dot(colour, c.H[0] + (spread - 0.3) * s, c.H[1] + dy * s, z)
    elif c.side:
        r.dot(colour, c.H[0] + 1.7 * s, c.H[1] + dy * s, z)


def blob_poly(cx, cy, rx, ry, n=8, wob=0.0, ph=0.0):
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        k = 1 + wob * math.sin(t * 3 + ph)
        pts.append((cx + math.cos(t) * rx * k, cy + math.sin(t) * ry * k))
    return pts


# ------------------------------------------------------------------ biped
BIPED = dict(s=1.0, hip=10.0, tor=15.5, trx=4.4, try_=4.6, head_h=22.5, hrx=4.2, hry=3.9, hfwd=2.6, lr=1.3,
             arm=(4.4, 4.6), skin="gob", dark="gob_dark", lean=0.0, legs=True, foot_r=1.9, hip_w=1.9, stance=2.8)


def biped(r: Rig, S: dict, P: dict, facing: str) -> None:
    S = {**BIPED, **S}
    s = S["s"]
    cx, base = r.w / 2, r.h - 2.0
    side, front = facing == "side", facing == "down"
    bx, by = P.get("bx", 0.0) * s, P.get("by", 0.0) * s
    hx, hy = P.get("hx", 0.0) * s, P.get("hy", 0.0) * s
    skin, dark = S["skin"], S["dark"]
    lr = S["lr"] * s
    c = SimpleNamespace(s=s, facing=facing, front=front, side=side, up=facing == "up", P=P, S=S, base=base, cx=cx)
    tor_y = base - S["tor"] * s + by
    if side:
        T = (cx + bx - 0.4 * s, tor_y)
        H = (cx + bx + S["hfwd"] * s + hx, base - S["head_h"] * s + by + hy)
    else:
        T = (cx + bx, tor_y)
        H = (cx + bx + hx, base - S["head_h"] * s + by + hy)
    c.T, c.H = T, H
    c.zh = 5.0
    c.zt = 2.0
    c.trx, c.try_ = S["trx"] * s, S["try_"] * s
    pre = S.get("pre")
    if pre:
        pre(r, c)
    # legs
    if S["legs"]:
        hipy = base - S["hip"] * s + by
        lf, rf = P.get("lf", (0.0, 0.0)), P.get("rf", (0.0, 0.0))
        if side:
            for k, (f, z) in enumerate(((rf, 0.5), (lf, 3.5))):
                hip = (T[0] + (0.6 if k else -0.6) * s, hipy)
                foot = (cx + ((2.0 if k else -1.6) + f[0]) * s, base - 1.0 * s + f[1] * s)
                m = skin if k else dark
                g = r.group()
                r.capsule(m, *hip, foot[0], foot[1] - 0.4 * s, lr * 1.05, lr * 0.9, z, grp=g)
                r.ellipse(m, foot[0] + 0.9 * s, foot[1] + 0.1, S["foot_r"] * s, 0.95 * s, z + 0.1, grp=g)
        else:
            for sx, f in ((-1, lf), (1, rf)):
                hip = (T[0] + sx * S["hip_w"] * s, hipy)
                foot = (cx + sx * S["stance"] * s + f[0] * s, base - 1.0 * s + f[1] * s)
                g = r.group()
                r.capsule(skin, *hip, foot[0], foot[1] - 0.4 * s, lr * 1.05, lr * 0.9, 1.0, grp=g)
                r.ellipse(skin, foot[0] + sx * 0.4 * s, foot[1] + 0.1, S["foot_r"] * s * 0.9, 0.95 * s, 1.1, grp=g)
    # arms
    a1, a2 = S["arm"]
    za = 6.5 if (front or side) else 1.5
    ws = -1 if front else 1  # weapon-arm side on screen (down: viewer-left)
    tr = S["trx"] * s

    def hand(key, default, sx):
        v = P.get(key)
        d = (default[0] * s, default[1] * s) if v is None else (v[0] * s, v[1] * s)
        return (T[0] + d[0], T[1] + d[1])

    if side:
        wsh = (T[0] + 0.4 * s, T[1] - S["try_"] * 0.4 * s)
        osh = wsh
        wh = hand("wh", (2.4, 4.2), 1)
        oh = hand("oh", (3.0, 3.6), 1)
    else:
        wsh = (T[0] + ws * tr * 0.85, T[1] - S["try_"] * 0.5 * s)
        osh = (T[0] - ws * tr * 0.85, T[1] - S["try_"] * 0.5 * s)
        wh = hand("wh", (ws * (S["trx"] + 1.0), 4.5), ws)
        oh = hand("oh", (-ws * (S["trx"] + 1.0), 4.5), -ws)
    c.wh, c.oh, c.wsh, c.osh = wh, oh, wsh, osh
    c.za, c.ws = za, ws

    def arm(sh, h, m, z, bend, sep):
        reach = (a1 + a2) * s - 0.3
        dx, dy = h[0] - sh[0], h[1] - sh[1]
        d = math.hypot(dx, dy)
        if d > reach:
            h = (sh[0] + dx * reach / d, sh[1] + dy * reach / d)
        el = ik(sh, h, a1 * s, a2 * s, bend)
        g = r.group()
        r.limb(m, [sh, el, h], [lr * 1.1, lr, lr * 0.95], z, grp=g, sep=sep)
        r.ellipse(m, h[0], h[1], lr * 1.08, lr * 1.02, z + 0.1, grp=g)
        return h

    if side:
        c.oh = arm(osh, oh, dark, 0.8, 1, False)
    else:
        c.oh = arm(osh, oh, skin, za, ws, front)
    # torso
    torso = S.get("torso")
    if torso:
        torso(r, c)
    else:
        a = -0.5 if side else 0.0
        r.ellipse(skin, *T, S["trx"] * s * (0.92 if side else 1.0), S["try_"] * s, c.zt, a=a + S["lean"])
    td = S.get("torso_deco")
    if td:
        td(r, c)
    # head
    hd = S.get("head")
    if hd:
        hd(r, c)
    else:
        r.ellipse(S.get("head_mat", skin), *H, S["hrx"] * s * (0.88 if side else 1.0), S["hry"] * s, c.zh)
    # weapon arm
    c.wh = arm(wsh, wh, skin, za, 1 if side else -ws, front or side)
    w = S.get("weapon")
    if w:
        w(r, c)
    post = S.get("post")
    if post:
        post(r, c)


def biped_frame(S):
    S = {**BIPED, **S}
    def fn(facing, P):
        if P.get("dead"):
            return biped_dead(S)
        r = Rig(S["w"], S["h"], pivot=(S["w"] / 2, S["h"] - 2.0))
        r.rot = P.get("rot", 0.0)
        r.off = (P.get("off", (0.0, 0.0))[0] * S.get("s", 1.0), P.get("off", (0.0, 0.0))[1] * S.get("s", 1.0))
        r.sy = P.get("sy", 1.0)
        r.psy = P.get("psy", 1.0)
        biped(r, S, P, facing)
        return r.render()
    return fn


def biped_dead(S):
    s = S.get("s", 1.0)
    r = Rig(S["w"], S["h"], pivot=(S["w"] / 2, S["h"] - 2.0))
    r.rot = -1.5708
    r.off = (S.get("lay_x", 12.5) * s, -(S.get("tor", 15.5) - 6.0) * s * 0.5 + S.get("lay_y", 0.0) * s)
    r.psy = 0.82
    P = dict(lf=(1.0, 0.0), rf=(-1.2, 0.0), wh=S.get("dead_wh", (1.0, 5.5)), oh=(-2.0, 5.0), hy=0.6, dead=False, lying=True)
    biped(r, S, P, "side")
    return r.render()


def biped_walk(facing):
    if facing == "side":
        return [dict(lf=(1.6, 0), rf=(-1.6, 0)), dict(lf=(0.4, -1.0), rf=(0, 0), by=0.7),
                dict(lf=(-1.6, 0), rf=(1.6, 0)), dict(lf=(0, 0), rf=(0.4, -1.0), by=0.7)]
    return [dict(lf=(0, -1.0), bx=-0.3), dict(by=0.6), dict(rf=(0, -1.0), bx=0.3), dict(by=0.6)]


def biped_idle():
    return [dict(), dict(by=0.6, hy=0.4)]


def biped_death(facing_unused=None, wh=None):
    return [dict(rot=-0.16, bx=-0.8, hx=-1.0, hy=-0.6, lf=(1.2, 0), rf=(-0.8, 0)),
            dict(by=3.0, hx=0.6, hy=1.4, lf=(1.8, 0), rf=(-1.0, 0)),
            dict(rot=-0.95, off=(2.4, -2.6), by=1.8, lf=(2.2, -0.4)),
            dict(dead=True)]


# attack motions: hand offsets from the torso centre, per facing; four frames, the first is the wind-up held
def biped_attack(kind, facing, reach=9.0):
    d, s_, u = facing == "down", facing == "side", facing == "up"
    if kind == "thrust":
        if s_:
            return [dict(bx=-1.2, by=0.8, hx=-0.8, wh=(-4.5, 2.0), lf=(1.8, 0), rf=(-1.4, 0)),
                    dict(bx=0.4, by=0.6, wh=(reach * 0.55, 2.4), lf=(1.8, 0), rf=(-1.2, 0)),
                    dict(bx=1.8, by=0.8, hx=1.0, wh=(reach, 2.8), lf=(2.6, 0), rf=(-2.0, 0)),
                    dict(bx=0.5, by=0.3, wh=(4.0, 3.5), lf=(1.0, 0), rf=(-0.8, 0))]
        if d:
            return [dict(by=1.0, hy=-0.6, wh=(-5.5, -3.0), oh=(5.5, 4.0), lf=(-0.6, 0), rf=(0.6, 0)),
                    dict(by=0.6, wh=(-5.0, 3.0)),
                    dict(by=1.6, hy=1.4, wh=(-3.0, reach), lf=(-0.8, 0), rf=(0.8, 0)),
                    dict(by=0.4, wh=(-4.5, 5.5))]
        return [dict(by=1.0, wh=(5.5, 4.0), lf=(-0.6, 0), rf=(0.6, 0)),
                dict(by=0.4, hy=-0.4, wh=(5.0, -2.0)),
                dict(by=-0.2, hy=-1.0, wh=(3.0, -reach), lf=(-0.6, 0), rf=(0.6, 0)),
                dict(by=0.3, wh=(5.0, -2.0))]
    if kind == "overhead":
        if s_:
            return [dict(bx=-1.4, by=-0.2, hx=-1.0, hy=-0.8, wh=(-1.5, -9.0), oh=(-1.0, -7.0), lf=(1.4, 0), rf=(-1.2, 0)),
                    dict(bx=-0.4, by=0.4, wh=(2.0, -11.0), oh=(1.5, -8.0), lf=(1.6, 0), rf=(-1.2, 0)),
                    dict(bx=2.0, by=2.0, hx=1.4, hy=1.6, wh=(reach * 0.9, 5.5), oh=(reach * 0.7, 4.0), lf=(2.4, 0), rf=(-2.0, 0)),
                    dict(bx=1.6, by=1.6, hx=1.0, hy=1.2, wh=(reach * 0.9, 6.0), oh=(reach * 0.7, 4.5), lf=(2.4, 0), rf=(-2.0, 0))]
        if d:
            return [dict(by=-0.4, hy=-0.8, wh=(-5.0, -10.5), oh=(5.0, -10.0), lf=(-0.8, 0), rf=(0.8, 0)),
                    dict(by=0.2, wh=(-5.0, -12.0), oh=(5.0, -11.5)),
                    dict(by=2.2, hy=1.8, wh=(-4.0, reach + 1), oh=(4.0, reach), lf=(-1.0, 0), rf=(1.0, 0)),
                    dict(by=2.0, hy=1.6, wh=(-4.0, reach + 1), oh=(4.0, reach), lf=(-1.0, 0), rf=(1.0, 0))]
        return [dict(by=-0.4, wh=(5.0, -10.5), oh=(-5.0, -10.0), lf=(-0.8, 0), rf=(0.8, 0)),
                dict(by=0.2, wh=(5.0, -12.0), oh=(-5.0, -11.5)),
                dict(by=1.4, hy=-0.6, wh=(4.0, -reach), oh=(-4.0, -reach + 1)),
                dict(by=1.2, hy=-0.4, wh=(4.0, -reach), oh=(-4.0, -reach + 1))]
    if kind == "shoot":  # a raised throwing/aiming arm, then the release
        if s_:
            return [dict(bx=-1.2, by=0.6, hx=-0.6, wh=(-2.5, -6.5), oh=(5.0, -2.0), lf=(1.8, 0), rf=(-1.4, 0)),
                    dict(bx=-0.6, by=0.4, wh=(-3.5, -7.5), oh=(6.0, -3.0), lf=(1.8, 0), rf=(-1.4, 0)),
                    dict(bx=1.0, by=0.6, hx=0.8, wh=(6.5, -2.0), oh=(3.0, 3.0), lf=(2.4, 0), rf=(-1.8, 0)),
                    dict(bx=0.4, by=0.3, wh=(4.0, 3.0), oh=(3.0, 3.5), lf=(1.0, 0), rf=(-0.8, 0))]
        if d:
            return [dict(by=0.6, hy=-0.4, wh=(-5.0, -8.0), oh=(5.0, 4.0), lf=(-0.6, 0), rf=(0.6, 0)),
                    dict(by=0.6, wh=(-5.0, -9.0), oh=(5.0, 3.0)),
                    dict(by=1.0, hy=1.0, wh=(-4.0, 7.0), oh=(5.0, 3.0), lf=(-0.6, 0), rf=(0.6, 0)),
                    dict(by=0.4, wh=(-5.5, 4.5))]
        return [dict(by=0.6, wh=(5.0, -8.0), oh=(-5.0, 4.0), lf=(-0.6, 0), rf=(0.6, 0)),
                dict(by=0.6, wh=(5.0, -9.0), oh=(-5.0, 3.0)),
                dict(by=0.0, hy=-0.6, wh=(4.0, -9.5), oh=(-5.0, 3.0)),
                dict(by=0.3, wh=(5.5, 3.5))]
    if kind == "cast":  # both arms lifted, a staff or palm forward, then thrust out
        if s_:
            return [dict(by=0.6, hy=-0.6, wh=(3.5, -5.0), oh=(1.5, -4.0)),
                    dict(by=-0.4, hy=-1.0, wh=(4.5, -8.0), oh=(2.5, -7.0)),
                    dict(bx=1.0, by=0.4, hx=0.8, wh=(9.0, -1.5), oh=(7.0, 0.5)),
                    dict(bx=0.6, wh=(8.0, 0.0), oh=(6.0, 1.5))]
        if d:
            return [dict(by=0.6, hy=-0.6, wh=(-5.5, -4.0), oh=(5.5, -4.0)),
                    dict(by=-0.4, hy=-1.0, wh=(-6.0, -9.5), oh=(6.0, -9.5)),
                    dict(by=0.8, hy=0.8, wh=(-3.5, 6.0), oh=(3.5, 6.0)),
                    dict(by=0.6, wh=(-4.0, 5.0), oh=(4.0, 5.0))]
        return [dict(by=0.6, wh=(5.5, -4.0), oh=(-5.5, -4.0)),
                dict(by=-0.4, wh=(6.0, -9.5), oh=(-6.0, -9.5)),
                dict(by=0.4, hy=-0.8, wh=(3.5, -8.0), oh=(-3.5, -8.0)),
                dict(by=0.4, wh=(4.0, -6.0), oh=(-4.0, -6.0))]
    raise KeyError(kind)


# ------------------------------------------------------------------ quadruped
QUAD = dict(s=1.0, bh=9.4, chest_x=3.6, haunch_x=-5.8, chest=(4.0, 3.5), haunch=(4.0, 3.3), l1=4.2, l2=4.6,
            lr=1.5, neck=(5.4, 4.0), fur="fur_br", dark="fur_br_dark", belly="belly_br", head_r=(2.8, 2.4),
            rest_f=3.6, rest_b=-5.8)


def quad(r: Rig, S: dict, P: dict, facing: str) -> None:
    S = {**QUAD, **S}
    s = S["s"]
    cx, base = r.w / 2, r.h - 2.0
    cxs = cx + (S.get("x0", -1.0) * s if facing == "side" else 0.0)
    X = lambda u: cxs + u * s
    Y = lambda u: base - u * s
    hv = S.get("hover", 0.0) * s
    lift = hv * 0.55
    by = P.get("by", 0.0) * s - hv
    fur, dark, belly = S["fur"], S["dark"], S["belly"]
    legs = {k: P.get(k, (0.0, 0.0)) for k in ("fl", "fr", "bl", "br")}
    x0 = P.get("x", 0.0) * s
    c = SimpleNamespace(s=s, facing=facing, side=facing == "side", front=facing == "down", up=facing == "up", P=P, S=S,
                        base=base, cx=cx, zh=3.6)
    lr = S["lr"] * s
    if facing == "side":
        fh, bh = P.get("fh", 0.0) * s, P.get("bh", 0.0) * s
        C = (X(S["chest_x"]) + x0, Y(S["bh"]) + by + fh)
        Hh = (X(S["haunch_x"]) + x0, Y(S["bh"]) + by + bh)
        c.C, c.Hh = C, Hh
        for key, top, rest, bend in (("fr", (C[0] - 1.0 * s, C[1] + 1.2 * s), S["rest_f"] + 0.2, 1.0),
                                     ("br", (Hh[0] + 1.6 * s, Hh[1] + 1.0 * s), S["rest_b"] + 2.0, -1.0)):
            paw = (X(rest) + x0 + legs[key][0] * s, base - 0.9 * s + legs[key][1] * s - lift)
            knee = leg_knee(top, paw, S["l1"] * s, S["l2"] * s, bend)
            r.limb(dark, [top, knee, paw], [lr * 0.9, lr * 0.6, lr * 0.5], 0.5)
            r.ellipse(dark, paw[0] + 0.7 * s, paw[1] + 0.1, lr * 0.9, 0.85 * s, 0.6)
        H = (C[0] + S["neck"][0] * s + P.get("hx", 0.0) * s, C[1] - (S["neck"][1] - 0.0) * s + P.get("hy", 0.0) * s)
        c.H = H
        tail = S.get("tail")
        if tail:
            tail(r, c)
        hr = S["haunch"]
        r.ellipse(fur, *Hh, hr[0] * s, hr[1] * s, 2.0, a=0.1)
        r.capsule(fur, Hh[0] + 1.0 * s, Hh[1] - 0.6 * s, C[0] - 1.0 * s, C[1] - 0.8 * s, 2.4 * s, 2.8 * s, 2.1, grp=50)
        r.ellipse(belly, C[0] + 0.4 * s, C[1] + 1.4 * s, S["chest"][0] * 0.8 * s, S["chest"][1] * 0.68 * s, 2.2, grp=50)
        r.ellipse(fur, *C, S["chest"][0] * s, S["chest"][1] * s, 2.3, a=-0.2, grp=50)
        r.capsule(fur, C[0] + 1.4 * s, C[1] - 0.6 * s, H[0] - 1.0 * s, H[1] + 0.6 * s, 2.6 * s, 2.0 * s, 2.4, grp=50)
        back = S.get("back")
        if back:
            back(r, c)
        hs = S.get("head_side")
        if hs:
            hs(r, c)
        for key, top, rest, bend in (("fl", (C[0] + 0.6 * s, C[1] + 1.4 * s), S["rest_f"] + 2.0, 1.0),
                                     ("bl", (Hh[0] + 0.6 * s, Hh[1] + 1.2 * s), S["rest_b"] + 4.4, -1.0)):
            paw = (X(rest) + x0 + legs[key][0] * s, base - 0.9 * s + legs[key][1] * s - lift)
            knee = leg_knee(top, paw, S["l1"] * s, S["l2"] * s, bend)
            r.limb(fur, [top, knee, paw], [lr, lr * 0.68, lr * 0.55], 4.0, sep=True)
            r.ellipse(fur, paw[0] + 0.7 * s, paw[1] + 0.1, lr, 0.9 * s, 4.1)
        post = S.get("post")
        if post:
            post(r, c)
    else:
        front = facing == "down"
        fh, bh = P.get("fh", 0.0) * s, P.get("bh", 0.0) * s
        ch, hh = S["chest"], S["haunch"]
        b0 = S["bh"] * 0.78  # the legs are foreshortened in these views
        if front:
            # facing the camera: the head low and forward, shoulders and forelegs splayed, the back running up the
            # screen behind the head (foreshortened) to the haunch at the top
            Hq, Bd, C = (X(0) + x0, Y(b0 + 6.2) + by + bh), (X(0) + x0, Y(b0 + 3.3) + by), (X(0) + x0, Y(b0 + 0.4) + by + fh)
            far, near, far_top, near_top = ("bl", "br"), ("fl", "fr"), Hq, C
            H = (X(0) + x0 + P.get("hx", 0.0) * s, Y(b0 - 2.6) + by + fh + P.get("hy", 0.0) * s)
        else:
            # facing away: haunches and tail nearest, the back running down the screen to the shoulders, the head above
            C, Bd, Hq = (X(0) + x0, Y(b0 + 5.0) + by + fh), (X(0) + x0, Y(b0 + 2.4) + by), (X(0) + x0, Y(b0 - 0.8) + by + bh)
            far, near, far_top, near_top = ("fl", "fr"), ("bl", "br"), C, Hq
            H = (X(0) + x0 + P.get("hx", 0.0) * s, Y(b0 + 8.0) + by + fh + P.get("hy", 0.0) * s)
        c.C, c.Hq, c.Bd, c.H = C, Hq, Bd, H
        for key, sx in zip(far, (-1, 1)):
            if front:
                top = (X(sx * 3.2), far_top[1] + 1.4 * s)
                paw = (X(sx * 5.4) + legs[key][0] * s, base - 7.0 * s + legs[key][1] * s - lift + by * 0.3)
            else:
                top = (X(sx * 3.6), far_top[1] + 1.8 * s)
                paw = (X(sx * 5.6) + legs[key][0] * s, base - 6.8 * s + legs[key][1] * s - lift + by * 0.3)
            r.limb(dark, [top, paw], [lr * 0.95, lr * 0.65], 0.5)
            r.ellipse(dark, paw[0], paw[1] + 0.2, lr * 0.9, 0.9 * s, 0.6)
        tail = S.get("tail")
        if tail and front and S.get("tail_front", True):
            tail(r, c)
        if front:
            r.ellipse(fur, *Hq, hh[0] * s * 1.0, hh[1] * s * 0.95, 2.0)
            r.capsule(fur, Hq[0], Hq[1] + 0.6 * s, C[0], C[1], hh[0] * 0.9 * s, ch[0] * 1.15 * s, 2.2, grp=50)
            r.ellipse(fur, *Bd, ch[0] * 0.8 * s, ch[1] * 0.7 * s, 2.5, grp=50)
            r.capsule(dark, Hq[0], Hq[1] + 0.4 * s, C[0], C[1] - 0.6 * s, 0.7 * s, 0.9 * s, 2.55, grp=50)  # the spine
            for sx in (-1, 1):  # the shoulders, either side of the head
                r.ellipse(fur, C[0] + sx * ch[0] * 1.05 * s, C[1] + 1.0 * s, 2.8 * s, 3.2 * s, 3.2, sep=True)
        else:
            r.ellipse(fur, *C, ch[0] * 1.25 * s, ch[1] * 0.8 * s, 2.0, sep=True)
            r.capsule(fur, C[0], C[1], Hq[0], Hq[1], ch[0] * 0.8 * s, hh[0] * 1.1 * s, 2.3, grp=50)
            r.ellipse(fur, *Bd, ch[0] * 0.6 * s, ch[1] * 0.6 * s, 2.5, grp=50)
            r.capsule(dark, C[0], C[1] + 0.4 * s, Hq[0], Hq[1] - 0.8 * s, 0.9 * s, 0.7 * s, 2.55, grp=50)  # the spine
            r.ellipse(fur, *Hq, hh[0] * s * 1.45, hh[1] * s * 1.1, 3.0)
        back = S.get("back")
        if back:
            back(r, c)
        if tail and not front:
            tail(r, c)
        if front:
            hf = S.get("head_front")
            if hf:
                hf(r, c)
        else:
            hb = S.get("head_back")
            if hb:
                hb(r, c)
            else:
                hp = S.get("hp")
                if hp:
                    for sx in (-1, 1):
                        r.tri(fur, (H[0] + sx * 0.6 * s, H[1] - 1.6 * s), (H[0] + sx * 3.2 * s, H[1] - 0.4 * s),
                              (H[0] + sx * hp["ear_x"] * s * 0.8, H[1] - hp["ear"] * s * 1.1 - 0.8 * s), 1.7)
                r.ellipse(fur, *H, S["head_r"][0] * s * 1.3, S["head_r"][1] * s * 1.25, 1.6)
            for sx in (-1, 1):
                r.ellipse(fur, Hq[0] + sx * 2.8 * s, Hq[1] + 0.8 * s, 2.9 * s, 3.2 * s, 3.05, sep=True)
        for key, sx in zip(near, (-1, 1)):
            if front:
                top = (X(sx * 3.9), C[1] + 1.8 * s)
                paw = (X(sx * 6.4) + legs[key][0] * s, base - 0.9 * s + legs[key][1] * s - lift)
            else:
                top = (X(sx * 3.8), near_top[1] + 2.0 * s)
                paw = (X(sx * 4.6) + legs[key][0] * s, base - 0.9 * s + legs[key][1] * s - lift)
            r.limb(fur, [top, paw], [lr * 1.05, lr * 0.68], 5.0 if not front else 4.0, sep=True)
            r.ellipse(fur, paw[0], paw[1] + 0.1, lr, 0.95 * s, 5.1 if not front else 4.1)
        post = S.get("post")
        if post:
            post(r, c)


def quad_frame(S):
    S = {**QUAD, **S}
    def fn(facing, P):
        if P.get("dead"):
            return quad_dead(S)
        r = Rig(S["w"], S["h"], pivot=(S["w"] / 2, S["h"] - 2.0))
        r.rot = P.get("rot", 0.0)
        r.off = (P.get("off", (0, 0))[0] * S["s"], P.get("off", (0, 0))[1] * S["s"])
        quad(r, S, P, facing)
        return r.render()
    return fn


def quad_dead(S):
    """On its back, legs up: the side pose turned half a circle, so its head lies to the left."""
    r = Rig(S["w"], S["h"], pivot=(S["w"] / 2, S["h"] - 2.0))
    s = S["s"]
    r.rot = 3.1416 - 0.12
    r.off = (-0.5 * s, -(S["bh"] + 3.4) * s)
    P = dict(fl=(2.0, -1.0), fr=(3.0, -0.4), bl=(-1.5, -1.0), br=(-3.0, -0.4), jaw=0.5, hy=0.5, dead=False, lying=True)
    quad(r, S, P, "side")
    return r.render()


def quad_walk(facing, stride=2.2):
    k = stride
    if facing == "side":
        return [dict(fl=(k, -0.4), fr=(-k * 0.5, 0), bl=(-k, 0), br=(k * 0.5, -0.6), by=0.2),
                dict(fl=(k * 0.3, -1.6), fr=(-k, 0), bl=(-k * 0.3, 0), br=(k, 0), by=-0.7),
                dict(fl=(-k, 0), fr=(k, -0.4), bl=(k, -0.6), br=(-k * 0.5, 0), by=0.2),
                dict(fl=(-k * 0.3, 0), fr=(k * 0.3, -1.6), bl=(k * 0.5, -1.2), br=(-k * 0.3, 0), by=-0.7)]
    return [dict(fl=(0, -1.0), br=(0, -1.0), by=0.0), dict(by=-0.6), dict(fr=(0, -1.0), bl=(0, -1.0), by=0.0), dict(by=-0.6)]


def quad_idle():
    return [dict(), dict(by=0.5, fh=-0.3, hy=0.4)]


def quad_death():
    return [dict(hy=-1.4, hx=-0.5, by=-0.4, jaw=1.0),
            dict(by=2.2, fh=1.6, hy=2.2, jaw=0.6, fl=(1.6, 0), fr=(1.0, 0)),
            dict(by=2.8, fh=2.2, bh=1.4, hy=2.8, jaw=0.4, fl=(3.0, 0), fr=(2.4, 0), bl=(2.4, 0), br=(1.6, 0), rot=0.5, off=(1.0, -1.0)),
            dict(dead=True)]


# ------------------------------------------------------------------ flier
def wing(r: Rig, root, ang, length, chord, mat_, z, n=4, sweep=0.5, flip=1, ribs=None, **kw):
    """A scalloped wing: leading edge from the root to the tip along ang, trailing edge back with n feathers.
    ribs: a colour for feather or finger lines from the leading edge to each scallop."""
    ca, sa = math.cos(ang), math.sin(ang)
    nx, ny = -sa * flip, ca * flip  # towards the trailing side
    tip = (root[0] + ca * length, root[1] + sa * length)
    pts = [(root[0] - nx * 0.6, root[1] - ny * 0.6), (root[0] + ca * length * 0.5 - nx * chord * 0.12, root[1] + sa * length * 0.5 - ny * chord * 0.12), tip]
    trail = []
    for i in range(n, -1, -1):
        t = i / n
        px, py = root[0] + ca * length * t, root[1] + sa * length * t
        depth = chord * (1.0 - 0.45 * t) * (1.0 if i % 2 == 0 else 0.72)
        q = (px + nx * depth - ca * sweep * t * 2, py + ny * depth - sa * sweep * t * 2)
        pts.append(q)
        trail.append((t, (px, py), q))
    r.poly(mat_, pts, z, mode="dome", **kw)
    if ribs is not None:
        for t, lead, q in trail:
            if 0.12 < t < 1.0:
                r.line(ribs, lead[0] + nx * 0.8, lead[1] + ny * 0.8, lead[0] + (q[0] - lead[0]) * 0.86, lead[1] + (q[1] - lead[1]) * 0.86, z + 0.05)
    return tip


FLIER = dict(s=1.0, hover=6.0, body=(4.0, 3.4), body_y=11.0, head_r=(2.6, 2.4), neck=(3.6, 2.4), wing_len=11.0,
             wing_chord=6.0, wing_n=4, wing_root=(0.0, 2.2), mat="f_wolf", dark="f_wolf_d", wmat="f_wolf", wdark="f_wolf_d",
             tail_len=6.0, legs=True)


def flier(r: Rig, S: dict, P: dict, facing: str) -> None:
    """Hovering creature: body, head, two wings flapped by P["wing"] (0 up .. 1 down), a tail and hanging legs."""
    S = {**FLIER, **S}
    s = S["s"]
    cx, base = r.w / 2, r.h - 2.0
    by = P.get("by", 0.0) * s
    t = min(1.0, max(0.0, P.get("wing", 0.5)))
    side, front = facing == "side", facing == "down"
    m, dk, wm, wd = S["mat"], S["dark"], S["wmat"], S["wdark"]
    bx_, by_ = S["body"]
    B = (cx + (P.get("bx", 0.0) * s) - (1.0 * s if side else 0.0), base - (S["hover"] + S["body_y"] - 6.0) * s + by)
    c = SimpleNamespace(s=s, facing=facing, side=side, front=front, up=facing == "up", P=P, S=S, base=base, cx=cx, B=B, zh=5.0, t=t)
    wl, wc, n = S["wing_len"] * s, S["wing_chord"] * s, S["wing_n"]
    rib = (S.get("rib_col") or M[wm].ramp[0]) if S.get("ribs", True) else None
    if side:
        H = (B[0] + S["neck"][0] * s + P.get("hx", 0.0) * s, B[1] - S["neck"][1] * s + P.get("hy", 0.0) * s)
        c.H = H
        sh = (B[0] - 0.6 * s, B[1] - bx_ * 0.1 * s - 1.0 * s)
        ang = -2.0 - 1.6 * t
        wing(r, (sh[0] + 0.8 * s, sh[1] - 0.6 * s), ang + 0.25, wl * 0.92, wc * 0.9, wd, 0.5, n=n, flip=1, ribs=rib)
        tl = S.get("tail")
        if tl:
            tl(r, c)
        else:
            tail_fan(r, B, S, s, side=True)
        if S.get("legs"):
            for k, z in ((0, 0.8), (1, 3.6)):
                hp = (B[0] + (-0.6 + k * 1.6) * s, B[1] + by_ * 0.6 * s)
                r.limb(dk if not k else m, [hp, (hp[0] + 0.6 * s, hp[1] + 2.6 * s), (hp[0] + 1.4 * s, hp[1] + 4.0 * s)], [0.9 * s, 0.7 * s, 0.6 * s], z)
        r.ellipse(m, *B, bx_ * s, by_ * s, 2.0, a=-0.35)
        bd = S.get("body_deco")
        if bd:
            bd(r, c)
        r.capsule(m, B[0] + 1.6 * s, B[1] - 0.8 * s, H[0] - 0.8 * s, H[1] + 0.6 * s, 2.2 * s, 1.8 * s, 2.4)
        hd = S.get("head")
        if hd:
            hd(r, c)
        else:
            r.ellipse(m, *H, S["head_r"][0] * s, S["head_r"][1] * s, 4.0)
        wing(r, sh, ang, wl, wc, wm, 1.8, n=n, flip=1, sep=True, ribs=rib)
    else:
        sgn = -1 if front else 1
        H = (B[0] + P.get("hx", 0.0) * s, B[1] + (S["neck"][1] * 0.9 * s if front else -S["neck"][1] * 0.8 * s) + P.get("hy", 0.0) * s)
        c.H = H
        e = lerp(S.get("wing_up", 0.85), -0.4, t)
        for sx in (-1, 1):
            root = (B[0] + sx * bx_ * 0.7 * s, B[1] - 1.2 * s)
            ang = (math.pi + e) if sx < 0 else -e
            fl = -sgn * (1 if sx > 0 else -1)
            wing(r, root, ang, wl, wc * 1.3, wm, 1.0, n=n, flip=fl, sep=True, sweep=0.6, ribs=rib)
        tl = S.get("tail")
        if tl:
            tl(r, c)
        else:
            tail_fan(r, B, S, s, side=False, front=front)
        if S.get("legs") and front:
            for sx in (-1, 1):
                hp = (B[0] + sx * 1.6 * s, B[1] + by_ * 0.7 * s)
                r.limb(m, [hp, (hp[0] + sx * 0.4 * s, hp[1] + 3.0 * s)], [0.9 * s, 0.6 * s], 3.4)
        r.ellipse(m, *B, bx_ * s * 0.95, by_ * s * 1.25, 2.5 if front else 3.0)
        bd = S.get("body_deco")
        if bd:
            bd(r, c)
        hd = S.get("head")
        if hd:
            hd(r, c)
        else:
            r.ellipse(m, *H, S["head_r"][0] * s, S["head_r"][1] * s, 5.0)
    post = S.get("post")
    if post:
        post(r, c)


def tail_fan(r, B, S, s, side, front=False):
    m = S["dark"]
    L = S["tail_len"] * s
    if side:
        pts = [(B[0] - 2.0 * s, B[1] - 0.6 * s), (B[0] - 2.0 * s - L, B[1] - 1.6 * s), (B[0] - 1.6 * s - L, B[1] + 1.6 * s), (B[0] - 2.0 * s, B[1] + 1.2 * s)]
    else:
        dy = -1 if front else 1
        pts = [(B[0] - 1.4 * s, B[1] + dy * 2.0 * s), (B[0] - 3.8 * s, B[1] + dy * (2.0 * s + L * 0.9)), (B[0] - 1.9 * s, B[1] + dy * (2.0 * s + L * 1.05)),
               (B[0], B[1] + dy * (2.0 * s + L * 0.85)), (B[0] + 1.9 * s, B[1] + dy * (2.0 * s + L * 1.05)), (B[0] + 3.8 * s, B[1] + dy * (2.0 * s + L * 0.9)),
               (B[0] + 1.4 * s, B[1] + dy * 2.0 * s)]
    r.poly(m, pts, 0.6 if front or side else 4.0, mode="dome")


def flier_frame(S):
    S = {**FLIER, **S}

    def fn(facing, P):
        if P.get("dead"):
            return flier_dead(S)
        r = Rig(S["w"], S["h"], pivot=(S["w"] / 2, S["h"] - 2.0))
        r.rot = P.get("rot", 0.0)
        r.off = (P.get("off", (0, 0))[0] * S["s"], P.get("off", (0, 0))[1] * S["s"])
        flier(r, S, P, facing)
        return r.render()
    return fn


def flier_dead(S):
    r = Rig(S["w"], S["h"], pivot=(S["w"] / 2, S["h"] - 2.0))
    r.rot = 3.1416 - 0.2
    r.off = (0.0, -(S.get("hover", 6.0) + S.get("body_y", 11.0) - 2.0) * S["s"])
    flier(r, S, dict(wing=0.95, lying=True, hy=0.4), "side")
    return r.render()


# ------------------------------------------------------------------ building a family
def death_row(creature):
    return ("side",)


def fit_frame(img):
    """Slide a frame sideways (and down) by whole pixels until no body pixel sits on its border."""
    b = body_mask(img)
    h, w = b.shape
    xs = np.nonzero(b.any(axis=0))[0]
    ys = np.nonzero(b.any(axis=1))[0]
    if len(xs) == 0:
        return img
    dx = 0
    if xs[0] < 1:
        dx = 1 - int(xs[0])
    elif xs[-1] > w - 2:
        dx = (w - 2) - int(xs[-1])
    dy = 1 - int(ys[0]) if ys[0] < 1 else 0
    if ys[-1] > h - 2 and dy == 0:
        dy = (h - 2) - int(ys[-1])
    if dx == 0 and dy == 0:
        return img
    out = np.zeros_like(img)
    sx0, sx1 = max(0, -dx), min(w, w - dx)
    sy0, sy1 = max(0, -dy), min(h, h - dy)
    out[sy0 + dy:sy1 + dy, sx0 + dx:sx1 + dx] = img[sy0:sy1, sx0:sx1]
    return out


def sheet_strips(cr):
    out = {}
    for anim in cr["anims"]:
        rows_ = ("side",) if anim == "death" else ROWS3
        fr = cr["frame"]
        out[anim] = build_strip(lambda f, P, fr=fr, cid=cr["id"]: lift_rim(cid, fit_frame(fr(f, P))), cr["poses"], anim, rows_)
    return out


def creature_review(cr, strips, k=3):
    from sheet import BG_SNOW, Sheet
    w, h = cr["w"], cr["h"]
    sh = Sheet(f"rev_{cr['id']}", width=1500)
    sh.title(f"{cr['id'].replace('_', ' ')}  {w}x{h}")
    for anim, img in strips.items():
        sh.add(img, f"{cr['id']}_{anim}", k=k)
        sh.add(img, "on snow", k=k, bg=BG_SNOW)
    sh.newline()
    py = h - 3
    items = [(delver_placeholder(), 29)]
    for anim in ("idle", "attack"):
        items += [(f, py) for f in first_frames(strips[anim], w, h)]
    for bg in (style.DEEP, BG_SNOW):
        sh.add(lineup(items, bg, k=2), None, k=1)
    sh.add(lineup([(silhouette(i), p) for i, p in items], BG_SNOW, k=2), "silhouettes", k=1)
    return sh


def run_family(name: str, creatures: list[dict], extra=None, review_only=None) -> None:
    """Write every creature's strips, the manifest fragment and the family sheet."""
    from sheet import BG_SNOW, Sheet
    fam = style.Family(name)
    sheet = Sheet(f"fam_{name}", width=1500)
    built = {}
    for cr in creatures:
        if review_only and cr["id"] not in review_only:
            continue
        strips = sheet_strips(cr)
        w, h = cr["w"], cr["h"]
        for anim, img in strips.items():
            n = img.shape[1] // w
            rows_ = img.shape[0] // h
            check_reserved(img, f"{cr['id']}_{anim}")
            try:
                check_edges(img, w, h, f"{cr['id']}_{anim}")
            except ValueError as e:
                if not review_only:
                    raise
                print("WARN", e)
            fam.sheet(img, "monster", f"{cr['id']}_{anim}", (w, h), n, rows=rows_,
                      fps=FPS.get(anim, 10), loop=anim in ("idle", "move"), pivot=(w // 2, h - 3))
        built[cr["id"]] = strips
        k = 3 if w <= 32 else 2
        sheet.title(f"{cr['id'].replace('_', ' ')}  {w}x{h}")
        for anim, img in strips.items():
            sheet.add(img, f"{cr['id']}_{anim}", k=k)
        sheet.newline()
        for anim, img in strips.items():
            sheet.add(img, f"{anim} 1x", k=1, gap=8)
            sheet.add(img, "snow", k=1, bg=BG_SNOW, gap=16)
        if REVIEW:
            REVIEW.mkdir(parents=True, exist_ok=True)
            rv = creature_review(cr, strips, k=k)
            pixel.save(rv.render(), REVIEW / f"{cr['id']}.png")
    sheet.title("size line-up: delver placeholder, then every idle (down, side, up) on the cave floor and on snow")
    for bg in (style.DEEP, BG_SNOW):
        items = [(delver_placeholder(), 29)]
        for cr in creatures:
            if cr["id"] in built:
                for f in first_frames(built[cr["id"]]["idle"], cr["w"], cr["h"])[:2]:
                    items.append((f, cr["h"] - 3))
        # wrap into rows of at most 1450 px
        row, rowsz = [], 0
        for it in items:
            if rowsz + it[0].shape[1] + 6 > 700 and row:
                sheet.add(lineup(row, bg, k=2), None, k=1)
                row, rowsz = [], 0
            row.append(it)
            rowsz += it[0].shape[1] + 6
        if row:
            sheet.add(lineup(row, bg, k=2), None, k=1)
        sheet.newline()
    sheet.title("silhouettes, filled: the idle and the held wind-up, one view each")
    sil = [(silhouette(delver_placeholder()), 29)]
    for cr in creatures:
        if cr["id"] in built:
            for anim in ("idle", "attack"):
                f = first_frames(built[cr["id"]][anim], cr["w"], cr["h"])[1]
                sil.append((silhouette(f), cr["h"] - 3))
    row, rowsz = [], 0
    for it in sil:
        if rowsz + it[0].shape[1] + 6 > 700 and row:
            sheet.add(lineup(row, BG_SNOW, k=2), None, k=1)
            row, rowsz = [], 0
        row.append(it)
        rowsz += it[0].shape[1] + 6
    if row:
        sheet.add(lineup(row, BG_SNOW, k=2), None, k=1)
    if extra:
        extra(fam, sheet)
    if not review_only:
        fam.write()
    print(sheet.save())


# ------------------------------------------------------------------ effect helpers (fx/ sprites made by the family modules)
def fxc(w, h):
    return pixel.canvas(w, h)


def fx_outline(img, col=INK):
    m = img[..., 3] > 0
    ring = pixel.dilate(m) & ~m
    img[ring] = col
    return img


def fx_disc(img, cx, cy, r, col):
    m = pixel.disc_mask(img.shape[1], img.shape[0], cx, cy, r)
    img[m] = col


def fx_ellipse_ring(img, cx, cy, rx, ry, col, th=1.0):
    h, w = img.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.sqrt(((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2)
    img[(d <= 1.0) & (d >= 1.0 - th / max(rx, ry))] = col


def fx_line(img, x0, y0, x1, y1, col):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        t = i / max(n, 1)
        pixel.px(img, int(round(x0 + (x1 - x0) * t)), int(round(y0 + (y1 - y0) * t)), col)


def fx_bolt(w, h, seed, thick=1, cores=(WHITE, RIME, ICE), forks=2):
    """A horizontal lightning line from the left edge to the right edge with jitter and short forks."""
    g = np.random.default_rng(seed)
    img = fxc(w, h)
    y = h // 2
    pts = [(1, y)]
    x = 1
    while x < w - 2:
        x += int(g.integers(3, 6))
        y = int(np.clip(y + g.integers(-3, 4), 2, h - 3))
        pts.append((min(x, w - 2), y))
    glow = fxc(w, h)
    for a, b in zip(pts, pts[1:]):
        fx_line(glow, a[0], a[1] - 1, b[0], b[1] - 1, cores[2])
        fx_line(glow, a[0], a[1] + 1, b[0], b[1] + 1, cores[2])
    for a, b in zip(pts, pts[1:]):
        fx_line(glow, a[0], a[1], b[0], b[1], cores[1])
    for k in range(forks):
        a = pts[int(g.integers(1, len(pts) - 1))]
        d = int(g.choice([-1, 1]))
        fx_line(glow, a[0], a[1], a[0] + 3, a[1] + d * 4, cores[2])
    for a, b in zip(pts, pts[1:]):
        fx_line(glow, a[0], a[1], b[0], b[1], cores[0]) if thick > 1 else None
    img[glow[..., 3] > 0] = glow[glow[..., 3] > 0]
    mid = np.zeros((h, w), bool)
    for a, b in zip(pts, pts[1:]):
        tmp = fxc(w, h)
        fx_line(tmp, a[0], a[1], b[0], b[1], WHITE)
        mid |= tmp[..., 3] > 0
    img[mid] = cores[0]
    return img


def fx_puff(w, h, t, seed, cols=(WHITE, RIME, ICE, STEEL), n=7, spread=1.0):
    """A drift of round puffs that swell and thin: t in 0..1."""
    g = np.random.default_rng(seed)
    img = fxc(w, h)
    for i in range(n):
        ang = g.random() * 6.283
        d = (0.25 + 0.75 * g.random()) * t * spread
        x = w / 2 + math.cos(ang) * d * w * 0.4
        y = h * 0.62 + math.sin(ang) * d * h * 0.28
        rad = (1.0 + 2.2 * g.random()) * (0.6 + 0.8 * t) * (1.0 - 0.6 * t * t)
        if rad < 0.7:
            continue
        fx_disc(img, x, y, rad, cols[1])
        fx_disc(img, x - 0.5, y - 0.6, rad * 0.62, cols[0])
        pixel.px(img, int(x + rad * 0.5), int(y + rad * 0.5), cols[2])
    return fx_outline(img, cols[3])
