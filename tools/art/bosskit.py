"""Shared kit for the full-game bosses (fam_wardens.py, fam_lords.py). Not a family itself.

Bosses are posed in 3D and projected, so one pose gives all three rows:

- body space is (u, v, f): u to the boss's right, v up from the ground, f forward, in pixels;
- the view turns body space for the row (down faces the camera, side faces right, up faces
  away) and projects it onto the frame: x = cx + X, y = base - V + Z * DK, where Z points at
  the camera; the draw order of every part is its Z plus a layer bias;
- a part is an ellipsoid (drawn as its exact projected ellipse), a capsule, a flat polygon,
  a blade or a fixed pixel, all rendered by the puppet renderer of monsters.py, so light,
  outline and palette rules are the same as for Hoarfang;
- features (eyes, buckles, emblems) carry a normal and are only drawn while it faces the camera.

A death therefore ends in a real lying skeleton (pelvis on the ground, spine flat, limbs
splayed), not the standing figure turned on its side.
"""

from __future__ import annotations

import json
import math
from contextlib import contextmanager
from pathlib import Path

import numpy as np

import monsters
import pixel
import simids
import style
from monsters import M, Mat, Rig, spine_blade
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RIME,
                   SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

ROWS3 = ("down", "side", "up")
DK = 0.5  # screen pixels per pixel of depth towards the camera
CAM = (0.0, 0.55, 0.83)  # unit vector from the scene towards the camera, world (X, V, Z)

# draw-order biases by layer
B_LEG, B_TORSO, B_ARM, B_HEAD, B_WEAP = -1.0, 0.0, 3.0, 4.0, 3.1

# ---------------------------------------------------------------- shared materials
MAT = {
    "iron": Mat([DEEP, SLATE, IRON, RIME, WHITE], 2, lit=0.52, mid=0.0, hi=0.88),
    "steel": Mat([INK, DEEP, SLATE, STEEL, ICE], 3, lit=0.55, mid=0.02, hi=0.9),
    "dark": Mat([INK, DEEP, SLATE, STEEL], 1, lit=0.55, mid=-0.05, hi=0.92),
    "blade": Mat([DEEP, SLATE, IRON, RIME, WHITE], 2, lit=0.45, mid=-0.05, hi=0.85),
    "leather": Mat([MAROON, BARK, LEATHER, TAN], 2, lit=0.6, mid=0.05, tex="hide"),
    "bark": Mat([INK, MAROON, BARK, LEATHER], 2, lit=0.6, mid=0.0, tex="bark"),
    "haft": Mat([MAROON, BARK, LEATHER, TAN], 1, lit=0.5, mid=-0.1, tex="bark"),
    "cloth_red": Mat([MAROON, BRICK, EMBER, FLAME], 1, lit=0.62, mid=0.02, tex="cloth"),
    "wine": Mat([INK, MAROON, BRICK, EMBER], 1, lit=0.6, mid=0.0, tex="cloth"),
    "ivory": Mat([LEATHER, TAN, FAIR, WHITE], 2, lit=0.4, mid=-0.4),
    "bone": Mat([SLATE, IRON, RIME, WHITE], 2, lit=0.5, mid=-0.1, hi=0.9),
    "mouth": Mat([MAROON, MAROON, BRICK, EMBER], 1, lit=0.9, mid=-0.2),
    "ice": Mat([SLATE, STEEL, ICE, RIME, WHITE], 2, lit=0.5, mid=0.0, hi=0.85, tex="ice"),
    "hair_dark": Mat([INK, DEEP, SLATE, STEEL], 1, lit=0.6, mid=0.0, tex="fur_fine"),
    "soul": Mat([DEEP, SOUL_DARK, SOUL_LIGHT, WHITE], 1, lit=0.55, mid=-0.1, hi=0.9),
    "green": Mat([DEEP, PINE, GOBLIN, VENOM], 2, lit=0.62, mid=0.12, tex="hide"),
    "gold": Mat([BARK, LEATHER, TAN, FAIR, WHITE], 2, lit=0.5, mid=-0.05, hi=0.88),
    "copper": Mat([MAROON, BRICK, EMBER, FLAME, FAIR], 2, lit=0.5, mid=-0.05, hi=0.9),
    "stone": Mat([INK, DEEP, SLATE, STEEL, ICE], 2, lit=0.55, mid=0.0, hi=0.9, tex="stone"),
    "pale": Mat([STEEL, ICE, RIME, WHITE], 2, lit=0.55, mid=0.0),
}


# ---------------------------------------------------------------- 3D maths
def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def length(a):
    return math.sqrt(dot(a, a))


def norm(a):
    n = length(a)
    return (a[0] / n, a[1] / n, a[2] / n) if n > 1e-9 else (0.0, 1.0, 0.0)


def lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def rot_t(p, tw=0.0, ln=0.0, rl=0.0):
    """Turn a point: twist about up (right shoulder back for tw > 0), then lean forward, then roll right."""
    u, v, f = p
    if tw:
        c, s = math.cos(tw), math.sin(tw)
        u, f = u * c + f * s, -u * s + f * c
    if ln:
        c, s = math.cos(ln), math.sin(ln)
        v, f = v * c - f * s, v * s + f * c
    if rl:
        c, s = math.cos(rl), math.sin(rl)
        u, v = u * c + v * s, -u * s + v * c
    return (u, v, f)


def perp_to(d, hint):
    """The unit vector nearest `hint` that is perpendicular to d."""
    d = norm(d)
    p = sub(hint, mul(d, dot(hint, d)))
    if length(p) < 1e-4:
        p = sub((1.0, 0.0, 0.0), mul(d, d[0]))
    return norm(p)


def show_face(V, d, b, lim=1.0):
    """Turn a flat part's width vector b about its axis d (by at most lim radians) so that it
    shows more of its face to the camera: an axe bit or a flag seen edge-on reads as nothing."""
    d, b = norm(d), norm(b)
    c = cross(d, b)
    best, score = b, -1e9
    for i in range(-8, 9):
        t = lim * i / 8
        bt = add(mul(b, math.cos(t)), mul(c, math.sin(t)))
        x0, y0 = V.xy((0.0, 0.0, 0.0))
        x1, y1 = V.xy(bt)
        sc = math.hypot(x1 - x0, y1 - y0) / max(V.s, 1e-6) - 0.25 * abs(t)
        if sc > score:
            best, score = bt, sc
    return best


def ik3(a, b, l1, l2, pole):
    """Elbow or knee of a two-bone limb from a to b, bending towards pole. Returns (joint, reached end)."""
    d = sub(b, a)
    dist = length(d)
    if dist < 1e-6:
        return a, b
    n = mul(d, 1.0 / dist)
    if dist > l1 + l2 - 0.05:
        b = add(a, mul(n, l1 + l2 - 0.05))
        dist = l1 + l2 - 0.05
    x = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(0.0, l1 * l1 - x * x))
    pp = perp_to(n, pole)
    return add(a, add(mul(n, x), mul(pp, h))), b


# ---------------------------------------------------------------- the rig and the view
class XRig(Rig):
    """monsters.Rig with a pivot-aware grid cache and local turns for single parts."""

    def _grid(self):
        key = (self.rot, self.off, self.sy, self.psy, self.piv)
        if key == self._key:
            return
        px_, py_ = self.piv
        X = self.X0 - self.off[0]
        Y = self.Y0 - self.off[1]
        Y = py_ + (Y - py_) / self.psy
        c, s = math.cos(-self.rot), math.sin(-self.rot)
        dx, dy = X - px_, Y - py_
        X, Y = px_ + dx * c - dy * s, py_ + dx * s + dy * c
        Y = py_ + (Y - py_) / self.sy
        self.X, self.Y = X, Y
        self._key = key

    @contextmanager
    def local(self, rot, piv):
        saved = (self.rot, self.piv)
        self.rot, self.piv = rot, piv
        try:
            yield
        finally:
            self.rot, self.piv = saved


class View:
    def __init__(self, facing: str, cx: float, base: float, yaw: float = 0.0, scale: float = 1.0, dk: float = DK):
        th = {"down": 0.0, "side": math.pi / 2, "up": math.pi}[facing] + yaw
        self.facing = facing
        self.cx, self.base, self.dk, self.s = cx, base, dk, scale
        self.fX, self.fZ = math.sin(th), math.cos(th)
        self.rX, self.rZ = -math.cos(th), math.sin(th)

    def world(self, q):
        u, v, f = q
        return (u * self.rX + f * self.fX, v, u * self.rZ + f * self.fZ)

    def xy(self, q):
        X, V, Z = self.world(q)
        return (self.cx + X * self.s, self.base + (-V + Z * self.dk) * self.s)

    def z(self, q):
        return self.world(q)[2]

    def faces(self, n):
        X, V, Z = self.world(n)
        return V * CAM[1] + Z * CAM[2]

    def matrix(self):
        s = self.s
        return np.array([[self.rX * s, 0.0, self.fX * s], [self.rZ * self.dk * s, -s, self.fZ * self.dk * s]])

    def ellipse(self, axes):
        """Projected ellipse (rx, ry, angle) of an ellipsoid given as [(axis, radius), ...]."""
        A = np.array([np.array(norm(a)) * r for a, r in axes]).T
        Mx = self.matrix()
        S = Mx @ A @ A.T @ Mx.T
        w, E = np.linalg.eigh(S)
        ry, rx = math.sqrt(max(w[0], 1e-6)), math.sqrt(max(w[1], 1e-6))
        return rx, ry, math.atan2(E[1, 1], E[0, 1])


# ---------------------------------------------------------------- body plan
class Spec:
    """Proportions of an upright body, in pixels."""
    hip = 20.0
    hip_u = 4.5
    thigh = 11.0
    shin = 10.5
    ankle = 1.6
    foot_u = 5.0
    chest_v = 11.0
    sh_v = 15.0
    sh_u = 9.0
    neck_v = 18.0
    head_v = 5.0
    upper = 10.0
    fore = 9.5
    r_thigh, r_knee, r_ankle = 3.8, 3.0, 2.4
    r_upper, r_elbow, r_wrist, r_hand = 3.2, 2.7, 2.3, 2.4
    foot = (2.8, 1.6, 4.0)  # half sizes of a boot: across, up, along

    def __init__(self, **kw):
        for k, v in kw.items():
            setattr(self, k, v)


def skeleton(sp: Spec, P: dict) -> dict:
    """Joints in body space for pose P.

    P keys: root (u, f) shift, drop (pelvis down), lift, twist, lean, roll, hyaw, hpitch, hroll,
    hoff (u, v, f), rf / lf (feet, absolute), rh / lh (hands, absolute), rel (hands given
    relative to their shoulders when True)."""
    ru, rf_ = P.get("root", (0.0, 0.0))
    pel = (ru, sp.hip - P.get("drop", 0.0) + P.get("lift", 0.0), rf_)
    tw, ln, rl = P.get("twist", 0.0), P.get("lean", 0.0), P.get("roll", 0.0)
    sk = {"pel": pel, "rot": (tw, ln, rl)}
    T = lambda q: add(pel, rot_t(q, tw, ln, rl))  # noqa: E731
    sk["chest"] = T((0.0, sp.chest_v, 0.0))
    sk["neck"] = T((0.0, sp.neck_v, 0.0))
    hr = (tw + P.get("hyaw", 0.0), ln + P.get("hpitch", 0.0), rl + P.get("hroll", 0.0))
    sk["hrot"] = hr
    hoff = add(getattr(sp, "hoff", (0.0, 0.0, 0.0)), P.get("hoff", (0.0, 0.0, 0.0)))
    sk["head"] = add(add(sk["neck"], rot_t((0.0, sp.head_v, 0.0), *hr)), rot_t(hoff, tw, ln, rl))
    sk["prot"] = (tw * 0.3 + P.get("ptwist", 0.0), P.get("plean", ln * 0.15), rl * 0.5)
    for side, sx in (("r", 1.0), ("l", -1.0)):
        sk["sh_" + side] = T((sp.sh_u * sx, sp.sh_v, 0.0))
        hip = add(pel, rot_t((sp.hip_u * sx, 0.0, 0.0), *sk["prot"]))
        foot = P.get(side + "f", (ru + sp.foot_u * sx, 0.0, rf_))
        ankle = add(foot, (0.0, sp.ankle, 0.0))
        knee, ankle = ik3(hip, ankle, sp.thigh, sp.shin, (0.25 * sx, 0.0, 1.0))
        sk["hip_" + side], sk["knee_" + side], sk["ankle_" + side] = hip, knee, ankle
        sk["foot_" + side] = sub(ankle, (0.0, sp.ankle, 0.0))
        sh = sk["sh_" + side]
        hand = P.get(side + "h")
        if hand is None:
            hand = add(sh, (1.6 * sx, -(sp.upper + sp.fore) * 0.9, 1.6))
        elif P.get("rel"):
            hand = add(sh, hand)
        fit = P.get("fit", 1.0)
        if fit < 1.0:
            hand = add(sh, mul(sub(hand, sh), fit))
        el, hand = ik3(sh, hand, sp.upper, sp.fore, (0.55 * sx, -0.25, -1.0))
        sk["el_" + side], sk["hand_" + side] = el, hand
    return sk


def blend(a: dict, b: dict, t: float) -> dict:
    """In-between of two poses: numbers and tuples are mixed, anything else is taken from the nearer."""
    out = {}
    for k in set(a) | set(b):
        va, vb = a.get(k), b.get(k)
        if va is None or vb is None:
            out[k] = va if t < 0.5 and va is not None else (vb if vb is not None else va)
        elif isinstance(va, (int, float)) and isinstance(vb, (int, float)) and not isinstance(va, bool):
            out[k] = va + (vb - va) * t
        elif isinstance(va, tuple) and isinstance(vb, tuple) and len(va) == len(vb):
            out[k] = tuple(x + (y - x) * t for x, y in zip(va, vb))
        else:
            out[k] = va if t < 0.5 else vb
    return out


# ---------------------------------------------------------------- one frame being drawn
class Fr:
    """A frame in progress: the rig, the view, the skeleton and drawing helpers in body space."""

    def __init__(self, boss, facing: str, P: dict):
        self.boss, self.P = boss, P
        self.r = XRig(boss.W, boss.H, pivot=(boss.cx, boss.base), k=boss.render_k())
        self.r.rot = P.get("rot", 0.0)
        self.r.off = P.get("off", (0.0, 0.0))
        self.s = P.get("scale", 1.0)
        self.fit = P.get("fit", 1.0)  # < 1 when the frame had to be pulled in to stay inside its cell
        self.V = View(facing, boss.cx, boss.base, yaw=P.get("yaw", 0.0), scale=self.s)
        self.facing = facing
        self.sp = boss.spec
        self.sk = skeleton(boss.spec, P) if boss.spec is not None else {}

    # --- frames of reference
    def tp(self, q):
        return add(self.sk["pel"], rot_t(q, *self.sk["rot"]))

    def tn(self, n):
        return rot_t(n, *self.sk["rot"])

    def pp(self, q):
        return add(self.sk["pel"], rot_t(q, *self.sk["prot"]))

    def pn(self, n):
        return rot_t(n, *self.sk["prot"])

    def hp(self, q):
        return add(self.sk["head"], rot_t(q, *self.sk["hrot"]))

    def hn(self, n):
        return rot_t(n, *self.sk["hrot"])

    def xy(self, q):
        return self.V.xy(q)

    def z(self, q):
        return self.V.z(q)

    def sees(self, n, th=0.0):
        return self.V.faces(n) > th

    # --- parts
    def cap(self, mat, a, b, ra, rb=None, zb=0.0, z=None, **kw):
        rb = ra if rb is None else rb
        (x0, y0), (x1, y1) = self.xy(a), self.xy(b)
        zz = (self.z(a) + self.z(b)) / 2 + zb if z is None else z
        self.r.capsule(_m(mat), x0, y0, x1, y1, ra * self.s, rb * self.s, zz, **kw)
        return zz

    def ell(self, mat, c, axes, zb=0.0, z=None, **kw):
        rx, ry, a = self.V.ellipse(axes)
        x, y = self.xy(c)
        zz = self.z(c) + zb if z is None else z
        self.r.ellipse(_m(mat), x, y, rx, ry, zz, a=a, **kw)
        return zz

    def shag(self, mat, c, axes, zb=0.0, z=None, tufts=8, depth=0.2, a0=0.2, a1=math.pi - 0.2, phase=0.0, **kw):
        """A shaggy ellipsoid: tufts between screen angles a0 and a1 (0 = right, pi/2 = down)."""
        rx, ry, a = self.V.ellipse(axes)
        x, y = self.xy(c)
        zz = self.z(c) + zb if z is None else z
        self.r.shaggy(_m(mat), x, y, rx, ry, zz, a=a, tufts=tufts, depth=depth, a0=a0 - a, a1=a1 - a, phase=phase,
                      **kw)
        return zz

    def sph(self, mat, c, rad, zb=0.0, z=None, **kw):
        x, y = self.xy(c)
        zz = self.z(c) + zb if z is None else z
        self.r.ellipse(_m(mat), x, y, rad * self.s, rad * self.s * 1.05, zz, **kw)
        return zz

    def poly(self, mat, pts, zb=0.0, mode="dome", z=None, **kw):
        p2 = [self.xy(q) for q in pts]
        zz = sum(self.z(q) for q in pts) / len(pts) + zb if z is None else z
        self.r.poly(_m(mat), p2, zz, mode=mode, **kw)
        return zz

    def blade(self, mat, base, d, ln, width, bias=0.0, z=None, sep=False):
        b2 = self.xy(base)
        t2 = self.xy(add(base, mul(norm(d), ln)))
        L = math.hypot(t2[0] - b2[0], t2[1] - b2[1])
        if L < 0.3:
            return None
        zz = self.z(base) + bias if z is None else z
        spine_blade(self.r, b2, math.atan2(t2[1] - b2[1], t2[0] - b2[0]), L, zz, width=width * self.s, mat=_m(mat),
                    sep=sep)
        return zz

    def dot(self, colour, q, bias=0.0, n=None, th=0.0, z=None):
        if n is not None and not self.sees(n, th):
            return
        x, y = self.xy(q)
        self.r.dot(colour, x, y, self.z(q) + bias if z is None else z)

    def eye(self, colour, q, bias=0.0, n=None, th=0.0, centre=None, brow=INK, angry=True, glint=WHITE, z=None):
        """An eye. At render scale 1 it is the one pixel it always was; drawn at K > 1 it is a 2 x 2 eye in
        a socket of Ink under a brow that slants down to the nose (angry) or lies flat, with a 1 px glint on
        its upper inner corner. `centre` (the head) tells the inner side from the outer."""
        if n is not None and not self.sees(n, th):
            return
        zz = self.z(q) + bias if z is None else z
        x, y = self.xy(q)
        if self.r.k <= 1.0:
            self.r.dot(colour, x, y, zz)
            return
        side = 0
        if centre is not None:
            cx = self.xy(centre)[0]
            side = -1 if x < cx - 0.4 else (1 if x > cx + 0.4 else 0)  # -1: the viewer's left eye
        ix = 1 if side <= 0 else 0  # the inner column of the 2 x 2 block
        ox = 0 if side <= 0 else 1
        if side == 1:
            ix, ox = 0, 1
        offs_socket = [(-1, 2), (0, 2), (1, 2), (2, 2)]
        if side:
            offs_socket += [((-1 if side < 0 else 2), 0), ((-1 if side < 0 else 2), 1)]
        self.r.pix(INK, x, y, zz - 0.002, [(dx - 1, dy - 1) for dx, dy in offs_socket])
        if brow is not None:
            if angry and side:
                bro = [((-1 if side < 0 else 2), -2), (ox, -2), (ix, -1), ((2 if side < 0 else -1), -1)]
            else:
                bro = [(-1, -1), (0, -1), (1, -1), (2, -1)]
            self.r.pix(brow, x, y, zz - 0.001, [(dx - 1, dy - 1) for dx, dy in bro])
        self.r.pix(colour, x, y, zz, [(-1, -1), (0, -1), (-1, 0), (0, 0)])
        if glint is not None and glint != colour:
            self.r.pix(glint, x, y, zz + 0.001, [(ix - 1, -1)])

    def line(self, colour, a, b, bias=0.0, n=None, th=0.0, z=None):
        if n is not None and not self.sees(n, th):
            return
        (x0, y0), (x1, y1) = self.xy(a), self.xy(b)
        zz = (self.z(a) + self.z(b)) / 2 + bias if z is None else z
        self.r.line(colour, x0, y0, x1, y1, zz)

    def frustum(self, mat, top_c, top_r, bot_c, bot_r, zb=0.0, z=None, n=24, hem=None, **kw):
        """A skirt or robe: the hull of two projected rings (radii (ru, rf)); hem(t) wobbles the lower ring."""
        pts = []
        for ring, (c, (ru, rf)) in enumerate(((top_c, top_r), (bot_c, bot_r))):
            for i in range(n):
                t = 2 * math.pi * i / n
                k = 1.0 + (hem(t) if (hem and ring == 1) else 0.0)
                pts.append(self.xy(add(c, (math.cos(t) * ru * k, 0.0, math.sin(t) * rf * k))))
        hull = _hull(pts)
        zz = (self.z(top_c) + self.z(bot_c)) / 2 + zb if z is None else z
        self.r.poly(_m(mat), hull, zz, mode="dome", **kw)
        return zz

    # --- limbs
    def far(self, side, joint="hip_"):
        """-1 when a limb is on the far side of the body (its root well behind the pelvis), else 0."""
        return -1 if self.z(self.sk[joint + side]) < self.z(self.sk["pel"]) - 2.5 else 0

    def leg(self, side, mat, boot=None, bias=B_LEG, sep=False, r_scale=1.0):
        sp, sk = self.sp, self.sk
        g = self.r.group()
        lv = self.far(side)
        hip, knee, ankle = sk["hip_" + side], sk["knee_" + side], sk["ankle_" + side]
        self.cap(mat, hip, knee, sp.r_thigh * r_scale, sp.r_knee * r_scale, bias, grp=g, sep=sep, bias=lv)
        self.cap(mat, knee, ankle, sp.r_knee * r_scale, sp.r_ankle * r_scale, bias, grp=g, sep=sep, bias=lv)
        fw, fh, fl = sp.foot
        foot = sk["foot_" + side]
        fd = self.pn((0.0, 0.0, 1.0))
        c = add(add(foot, (0.0, fh, 0.0)), mul(fd, fl * 0.35))
        self.ell(boot or mat, c, [(self.pn((1.0, 0.0, 0.0)), fw), ((0.0, 1.0, 0.0), fh), (fd, fl)], bias + 0.1, grp=g,
                 bias=lv)
        return g

    def arm(self, side, mat, hand_mat=None, bias=B_ARM, sep=True, r_scale=1.0):
        sp, sk = self.sp, self.sk
        g = self.r.group()
        lv = self.far(side, "sh_")
        sh, el, ha = sk["sh_" + side], sk["el_" + side], sk["hand_" + side]
        self.cap(mat, sh, el, sp.r_upper * r_scale, sp.r_elbow * r_scale, bias, grp=g, sep=sep, bias=lv)
        self.cap(mat, el, ha, sp.r_elbow * r_scale, sp.r_wrist * r_scale, bias, grp=g, sep=sep, bias=lv)
        self.sph(hand_mat or mat, ha, sp.r_hand * r_scale, bias + 0.1, grp=g, bias=lv)
        return g

    def basis(self, which="t"):
        f = {"t": self.tn, "p": self.pn, "h": self.hn}[which]
        return f((1.0, 0.0, 0.0)), f((0.0, 1.0, 0.0)), f((0.0, 0.0, 1.0))

    def axes(self, which, ru, rv, rf):
        R, U, F = self.basis(which)
        return [(R, ru), (U, rv), (F, rf)]


def _m(mat):
    if isinstance(mat, Mat):
        return mat
    return MAT[mat] if mat in MAT else M[mat]


def _hull(pts):
    pts = sorted(set((round(x, 4), round(y, 4)) for x, y in pts))
    if len(pts) < 3:
        return pts

    def cr(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lo, hi = [], []
    for p in pts:
        while len(lo) >= 2 and cr(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(hi) >= 2 and cr(hi[-2], hi[-1], p) <= 0:
            hi.pop()
        hi.append(p)
    return lo[:-1] + hi[:-1]


# ---------------------------------------------------------------- standard poses
def idle_poses(n=4, bob=0.8, sway=0.0, extra=None):
    out = []
    for i in range(n):
        t = math.sin(2 * math.pi * i / n)
        P = dict(drop=bob * (0.5 - 0.5 * math.cos(2 * math.pi * i / n)), roll=sway * t, ph=i / n)
        if extra:
            P.update(extra(i, n))
        out.append(P)
    return out


def walk_poses(sp: Spec, n=6, stride=5.0, lift=2.4, bob=0.9, swing=4.0, arms=True, extra=None):
    """A walk cycle in place: feet move along f, the lifted foot swings forward."""
    out = []
    for i in range(n):
        ph = 2 * math.pi * i / n
        P = {"ph": i / n}
        for side, sx, off in (("r", 1.0, 0.0), ("l", -1.0, math.pi)):
            a = ph + off
            f = stride * math.cos(a)
            v = lift * max(0.0, math.sin(a))
            P[side + "f"] = (sp.foot_u * sx * 0.9, v, f)
        P["drop"] = bob * (0.5 + 0.5 * math.cos(2 * ph))
        P["roll"] = 0.03 * math.cos(ph)
        P["twist"] = -0.06 * math.cos(ph)
        if arms:
            for side, sx, off in (("r", 1.0, math.pi), ("l", -1.0, 0.0)):
                if arms is True or side in arms:
                    a = ph + off
                    P[side + "h_rel"] = (sx * 2.0, -(sp.upper + sp.fore) * 0.86, 1.6 + swing * math.cos(a))
        if extra:
            P.update(extra(i, n))
        out.append(P)
    return out


# ---------------------------------------------------------------- a boss
FX_K = 1.0  # the render scale of the boss whose effects are being drawn (set by build_boss)


class Boss:
    """Subclass per boss: id, title, W, H, base, cx, spec, anims and draw(); poses(anim) gives the
    facing-free pose list, frame(facing, P) renders one frame.

    W, H, base, cx and every pose are in design pixels; K is the render scale. A frame is
    round(W * K) x round(H * K) output pixels (OW x OH), the parts sampled at K times the design
    resolution, so the outline stays one pixel while the surfaces gain detail."""
    id = "boss"
    title = "Boss"
    W = H = 64
    base = 62.0
    cx = 32.0
    K = None  # None: an effect stage takes the scale of the boss being built (FX_K)
    spec: Spec | None = None
    home = style.SLATE  # the arena floor the sheet shows it on
    home_name = "arena"
    anims: list = []  # (name, rows, fps, loop)
    attacks: list = []  # anim names whose held first frames must differ
    one_row_facing = "down"

    def render_k(self) -> float:
        return float(self.K) if self.K is not None else FX_K

    @property
    def OW(self) -> int:
        return int(round(self.W * self.render_k()))

    @property
    def OH(self) -> int:
        return int(round(self.H * self.render_k()))

    def pivot_out(self) -> tuple[int, int]:
        """The feet in output pixels: the bottom edge of the feet is base, the pivot row the one above."""
        return (self.OW // 2, int(round(self.base * self.render_k())) - 1)

    def poses(self, anim: str, facing: str) -> list:
        raise KeyError(anim)

    def draw(self, F: Fr) -> None:
        raise NotImplementedError

    def frame(self, facing: str, P: dict) -> np.ndarray:
        P = dict(P)
        ov = P.pop("@" + facing, None)
        for k in [k for k in P if isinstance(k, str) and k.startswith("@")]:
            P.pop(k)
        if ov:
            P.update(ov)
        for side in ("r", "l"):  # a hand given relative to its shoulder (walk cycles)
            if side + "h_rel" in P and self.spec is not None:
                sk = skeleton(self.spec, P)
                P[side + "h"] = add(sk["sh_" + side], P.pop(side + "h_rel"))
        F = Fr(self, facing, P)
        self.draw(F)
        return F.r.render()

    def fx(self) -> list:
        """[(name, img, (fw, fh), frames, rows, fps, loop, pivot or None)]"""
        return []

    FITS = (1.0, 0.94, 0.88, 0.82, 0.76, 0.7)

    def fitted(self, facing: str, P: dict) -> np.ndarray:
        """Render P; if anything would touch the cell's edge, pull the hands and weapons in a little."""
        img = None
        if P.get("autofit") or "off" in P:  # a fallen body: slide it inside the cell instead
            img = self.frame(facing, P)
            k = self.render_k()
            W_, H_ = img.shape[1], img.shape[0]
            for _ in range(10):
                if edge_ok(img):
                    return img
                m = monsters.body_mask(img)
                ys, xs = np.nonzero(m)
                dx = (2 - xs.min() if xs.min() < 2 else 0) - (xs.max() - (W_ - 3) if xs.max() > W_ - 3 else 0)
                dy = (2 - ys.min() if ys.min() < 2 else 0) - (ys.max() - (H_ - 3) if ys.max() > H_ - 3 else 0)
                if xs.min() == 0 or xs.max() == W_ - 1:  # clipped: the overhang is unknown, step further
                    dx += 3 if xs.min() == 0 else -3
                if ys.min() == 0 or ys.max() == H_ - 1:
                    dy += 3 if ys.min() == 0 else -3
                ox, oy = P.get("off", (0.0, 0.0))
                P = dict(P, off=(ox + dx / k, oy + dy / k))  # the shift is in design pixels
                img = self.frame(facing, P)
            return img
        for fit in self.FITS:
            Q = dict(P, fit=fit) if fit < 1.0 else P
            img = self.frame(facing, Q)
            if edge_ok(img):
                return img
        # last resort: nudge the whole figure up to 3 px off its pivot, then sideways (a lunge's reach)
        for k in range(1, 4):
            for dx in (0, -k, k):
                Q = dict(P, fit=0.85, off=(dx, -k))
                img2 = self.frame(facing, Q)
                if edge_ok(img2):
                    return img2
        return img

    def strip(self, anim: str, nrows: int) -> np.ndarray:
        facings = ROWS3 if nrows == 3 else (self.row_facing(anim),)
        out = []
        for f in facings:
            frames = []
            for P in self.poses(anim, f):
                P = {k: v for k, v in P.items() if v is not None}
                frames.append(self.fitted(f, P))
            out.append(style.strip(frames))
        return style.rows(out)

    def row_facing(self, anim):
        return self.one_row_facing


def edge_ok(f: np.ndarray) -> bool:
    a = monsters.body_mask(f)
    return not (a[0].any() or a[-1].any() or a[:, 0].any() or a[:, -1].any())


# ---------------------------------------------------------------- building and sheets
def check_fx(img, name):
    style.check(img, name)


def first_frame(img, fw, fh, row=0):
    return img[row * fh:(row + 1) * fh, 0:fw]


def build_boss(b: Boss, fam: style.Family, category="boss", sheet_width=1600, k=3) -> tuple[str, dict]:
    from sheet import Sheet

    global FX_K
    built = {}
    OW, OH = b.OW, b.OH
    bid = simids.sim_id(b.id)        # the strips the game looks up carry the simulation's names
    for anim, nrows, fps, loop in b.anims:
        img = b.strip(anim, nrows)
        n = img.shape[1] // OW
        monsters.check_reserved(img, f"{b.id}_{anim}")
        monsters.check_edges(img, OW, OH, f"{b.id}_{anim}")
        for name in simids.moves(b.id, anim):
            fam.sheet(img, category, f"{bid}_{name}", (OW, OH), n, rows=nrows, fps=fps, loop=loop,
                      pivot=b.pivot_out())
        built[anim] = img
    fxs = []
    FX_K = b.render_k()
    try:
        fx_list = b.fx()
    finally:
        FX_K = 1.0
    for name, img, (fw, fh), frames, rows_, fps, loop, pivot in fx_list:
        # effects drawn on a stage of the boss's scale come out K times their design size
        ow, oh = img.shape[1] // frames, img.shape[0] // rows_
        extra = None
        if (ow, oh) != (fw, fh):
            if pivot is not None:
                pivot = (int(round(pivot[0] * ow / fw)), int(round(pivot[1] * oh / fh)))
            extra = {"body_scale": round(ow / fw, 3)}  # drawn at the boss's scale (tools: the attack previews)
        fam.sheet(img, "fx", f"{b.id}_{name}", (ow, oh), frames, rows=rows_, fps=fps, loop=loop, pivot=pivot,
                  extra=extra)
        fxs.append((name, img))
    sheet = Sheet(f"boss_{bid}", width=sheet_width)
    sheet.title(f"{b.title}  {OW}x{OH}")
    for anim, nrows, _, _ in b.anims:
        sheet.add(built[anim], f"{bid}_" + " / ".join(simids.moves(b.id, anim)), k=k)
        sheet.add(built[anim], f"on {b.home_name}", k=k, bg=b.home)
    sheet.title("every strip at 1x")
    for anim, _, _, _ in b.anims:
        sheet.add(built[anim], anim, k=1, gap=8)
        sheet.add(built[anim], b.home_name, k=1, bg=b.home, gap=16)
    if b.attacks:
        sheet.title("held first frames (down, side, up where drawn): " + ", ".join(b.attacks))
        held = []
        for anim in b.attacks:
            nrows = next(n for a, n, _, _ in b.anims if a == anim)
            for r_ in range(nrows):
                held.append(first_frame(built[anim], OW, OH, r_))
        per = max(1, (sheet_width - 40) // (OW * (2 if OW <= 64 else 1) + 4))
        for i in range(0, len(held), per):
            row = style.strip(held[i:i + per])
            sheet.add(row, None, k=2 if OW <= 64 else 1)
            sheet.newline()
        per1 = max(1, (sheet_width - 40) // (OW + 2))
        for i in range(0, len(held), per1):
            sheet.add(monsters.silhouette(style.strip(held[i:i + per1])), None, k=1, bg=style.RIME)
            sheet.newline()
    if fxs:
        sheet.title("effects")
        for name, img in fxs:
            kk = 3 if img.shape[1] < 400 else (2 if img.shape[1] < 700 else 1)
            sheet.add(img, f"fx {b.id}_{name}", k=kk)
            sheet.add(img, b.home_name, k=kk, bg=b.home)
    sheet.title(f"size line-up at 2x and 1x: a delver (human vanguard 32x32), a goblin, a yeti, then idle down, side, up "
                f"({OW}x{OH}, pivots aligned)")
    items = lineup_refs()
    py = b.pivot_out()[1]
    for r_ in range(3):
        items.append((first_frame(built["idle"], OW, OH, r_), py))
    for bg in (style.DEEP, b.home):
        sheet.add(monsters.lineup(items, bg, k=2), None, k=1)
    sheet.newline()
    for bg in (style.DEEP, b.home):
        sheet.add(monsters.lineup(items, bg, k=1), None, k=1)
    return sheet.save(), built


_REFS = None


def lineup_refs() -> list:
    """The size references every boss sheet stands beside: a real delver and two ordinary monsters,
    first idle frame facing down, with their pivot rows (from the manifest)."""
    global _REFS
    if _REFS is None:
        man = json.loads((style.SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"]
        out = []
        for key in ("delver/human_vanguard_idle", "monster/goblin_idle", "monster/yeti_idle"):
            if key not in man:
                continue
            fw, fh = man[key]["frame"]
            img = pixel.load(style.SPRITES / f"{key}.png")[0:fh, 0:fw].copy()
            a = img[..., 3]
            img[..., 3] = np.where((a == style.HAIR_ALPHA) | (a == style.CLOTH_ALPHA), 255, a)
            out.append((img, int(man[key]["pivot"][1])))
        _REFS = out
    return list(_REFS)


def run_group(name: str, bosses: list, only: list[str] | None = None, sheet_width=1600, k=3) -> list[str]:
    """Build every boss of a group (or only some, merging into the existing manifest fragment)."""
    fam = style.Family(name)
    paths = []
    todo = [b for b in bosses if not only or b.id in only]
    for b in todo:
        p, _ = build_boss(b, fam, sheet_width=sheet_width, k=k)
        print(p)
        paths.append(p)
    if only:
        frag = style.MANIFESTS / f"{name}.json"
        old = json.loads(frag.read_text(encoding="utf-8")) if frag.exists() else {}
        ids = [b.id for b in todo]
        sims = [simids.sim_id(i) for i in ids]
        keep = {k_: v for k_, v in old.items()
                if not any(k_.startswith(f"boss/{i}_") or k_.startswith(f"fx/{i}_") for i in ids)
                and not any(k_.startswith(f"boss/{i}_") for i in sims)}
        keep.update(fam.entries)
        fam.entries = keep
    fam.write()
    return paths


def fx_strip(frames: list[np.ndarray]) -> np.ndarray:
    return style.strip(frames)


def sheet_crop(path, out, box):
    from PIL import Image
    Image.open(path).crop(box).save(out)
