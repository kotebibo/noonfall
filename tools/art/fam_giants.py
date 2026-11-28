"""Giants: Troll and Ogre.

    python tools/art/build_all.py fam_giants

Big slow bruisers on the biped plan (famkit.biped) at u = 1.5, 48 x 48: heavy shoulders, long arms,
small heads. The Troll is a mossy dark-green hunch whose old wounds close (Brick scars and fresh Ember
flesh); the Ogre is a Tan hulk whose hide has turned to Steel plates, with a stone maul. Writes
game/assets/sprites/monster/<id>_<anim>.png, tools/art/manifests/fam_giants.json and
tools/art/sheets/fam_giants.png.
"""

from __future__ import annotations

import math

import pixel
import style
from famkit import (Creature, M, Mat, Rig, bp_attack, bp_death, bp_move, biped, build_family, fit_len, ik, polar)
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RIME, SLATE,
                   STEEL, TAN, VENOM, WHITE)

M.update({
    "troll": Mat([DEEP, PINE, GOBLIN, VENOM], 2, lit=0.7, mid=0.05),
    "troll_dark": Mat([DEEP, PINE, GOBLIN, VENOM], 0, lit=0.75, mid=-0.1),
    "ogre": Mat([BARK, LEATHER, TAN, FAIR], 2, lit=0.64, mid=0.1),
    "ogre_dark": Mat([BARK, LEATHER, TAN, FAIR], 1, lit=0.75, mid=0.0),
    "gi_steel": Mat([DEEP, SLATE, STEEL, ICE, RIME], 2, lit=0.5, mid=0.0, hi=0.9),
    "gi_stone": Mat([DEEP, SLATE, STEEL, IRON, RIME], 2, lit=0.5, mid=0.0, hi=0.9),
    "gi_cloth": Mat([MAROON, BARK, LEATHER, TAN], 1, lit=0.62, mid=0.05),
})


def tusks(r, x, y, z, u, side_dir=1.0):
    r.dot(WHITE, x - 1.6 * u, y, z)
    r.dot(WHITE, x + 1.6 * u, y, z)
    r.dot(RIME, x - 1.6 * u, y + 1.0, z)
    r.dot(RIME, x + 1.6 * u, y + 1.0, z)


# ================================================================ Troll
def troll_torso(C):
    r, u, B = C.r, C.u, C.B
    # a pale belly, moss on the shoulders, old scars closing
    if C.facing == "down":
        r.ellipse("troll", B[0], B[1] + 2.0 * u, 4.4 * u, 3.8 * u, 2.1)
        r.ellipse("troll_dark", B[0], B[1] + 2.6 * u, 3.4 * u, 2.8 * u, 2.05) if False else None
        r.line(BRICK, B[0] - 3.0 * u, B[1] - 1.0 * u, B[0] - 1.0 * u, B[1] + 1.0 * u, 2.4)
        r.line(EMBER, B[0] + 2.0 * u, B[1] + 1.6 * u, B[0] + 3.6 * u, B[1] + 0.4 * u, 2.4)
    elif C.facing == "side":
        r.line(BRICK, B[0] - 2.0 * u, B[1] - 1.0 * u, B[0], B[1] + 1.4 * u, 2.4)
        r.line(EMBER, B[0] + 1.4 * u, B[1] + 2.4 * u, B[0] + 3.0 * u, B[1] + 1.6 * u, 2.4)
    else:
        r.line(BRICK, B[0] - 2.0 * u, B[1] - 3.0 * u, B[0] + 1.0 * u, B[1] + 0.0 * u, 2.4)
        r.line(EMBER, B[0] + 2.0 * u, B[1] + 2.0 * u, B[0] + 3.0 * u, B[1] + 4.0 * u, 2.4)
        for k in range(3):  # a ridge of boil-like knobs down the spine
            r.dot(VENOM, B[0], B[1] - 4.0 * u + k * 2.8 * u, 2.5)
    for dx, dy in ((-4.2, -5.0), (4.0, -5.4), (-1.0, -5.6)):
        r.dot(VENOM, B[0] + dx * u * (0.7 if C.side else 1.0), B[1] + dy * u, 2.6)
        r.dot(PINE, B[0] + dx * u * (0.7 if C.side else 1.0) + 1, B[1] + dy * u + 1, 2.6)


def troll_head(C):
    r, u, H = C.r, C.u, C.H
    jaw = C.P.get("jaw", 0.0)
    if C.facing == "up":
        r.ellipse("troll", *H, 3.6 * u, 3.2 * u, 5.0, sep=True)
        for k in range(3):
            r.dot(VENOM, H[0] - 1.6 * u + k * 1.6 * u, H[1] - 2.4 * u, 5.2)
        return
    r.ellipse("troll", *H, 3.8 * u, 3.3 * u, 5.0, sep=True)
    if C.front:
        for sx in (-1, 1):  # long ears
            r.poly("troll", [(H[0] + sx * 3.2 * u, H[1] - 1.2 * u), (H[0] + sx * 6.4 * u, H[1] - 2.6 * u), (H[0] + sx * 3.4 * u, H[1] + 0.8 * u)], 4.8, mode="edge")
        r.line(DEEP, H[0] - 3.0 * u, H[1] - 1.2 * u, H[0] - 0.8 * u, H[1] - 0.6 * u, 5.4)  # heavy brow
        r.line(DEEP, H[0] + 3.0 * u, H[1] - 1.2 * u, H[0] + 0.8 * u, H[1] - 0.6 * u, 5.4)
        r.dot(FLAME, H[0] - 1.6 * u, H[1] - 0.2 * u, 5.6)
        r.dot(FLAME, H[0] + 1.6 * u, H[1] - 0.2 * u, 5.6)
        r.ellipse("mouth", H[0], H[1] + 2.0 * u + jaw * 0.6, 2.6 * u, (0.7 + 0.8 * jaw) * u, 5.3)
        tusks(r, H[0], H[1] + 1.4 * u, 5.8, u)
    else:
        r.poly("troll", [(H[0] - 2.6 * u, H[1] - 1.2 * u), (H[0] - 5.4 * u, H[1] - 2.4 * u), (H[0] - 2.8 * u, H[1] + 0.8 * u)], 4.8, mode="edge")
        r.ellipse("troll", H[0] + 3.0 * u, H[1] + 1.0 * u, 2.4 * u, 2.2 * u, 5.1)  # the heavy jaw
        r.line(DEEP, H[0] + 0.6 * u, H[1] - 1.6 * u, H[0] + 3.6 * u, H[1] - 0.8 * u, 5.4)
        r.dot(FLAME, H[0] + 2.0 * u, H[1] - 0.2 * u, 5.6)
        r.ellipse("mouth", H[0] + 3.4 * u, H[1] + 2.4 * u + jaw * 0.4, 1.8 * u, (0.6 + 0.7 * jaw) * u, 5.3)
        r.dot(WHITE, H[0] + 2.6 * u, H[1] + 1.6 * u, 5.8)
        r.dot(WHITE, H[0] + 4.6 * u, H[1] + 1.6 * u, 5.8)


def claws_hand(C, hand, kind, z, sx, mat_="troll"):
    r, u = C.r, C.u
    r.ellipse(mat_ if kind == "w" else mat_ + "_dark", hand[0], hand[1] + 0.6 * u, 2.4 * u, 2.2 * u, z + 0.1, sep=True)
    if C.facing != "up":
        for k in (-1, 0, 1):
            r.dot(RIME, hand[0] + k * 1.2 * u, hand[1] + 2.8 * u, z + 0.2)


def troll_pad(C, sh, z, kind):
    C.r.ellipse("troll", sh[0], sh[1] - 0.4 * C.u, 3.2 * C.u, 2.8 * C.u, z, sep=True)
    C.r.dot(VENOM, sh[0] - 1.0 * C.u, sh[1] - 2.0 * C.u, z + 0.1)


TROLL = dict(W=48, H=48, base=45, u=1.5, skin="troll", dark="troll_dark", arm="troll", legmat="troll_dark", ty=-12.2, trx=6.0,
             try_=5.6, hy0=-19.0, sw=6.8, sy0=-15.4, hip_y=-7.4, hw=2.6, stance=3.6, leg_r=2.3, arm_l1=5.0, arm_l2=5.2,
             arm_r=2.1, head_fwd=2.4, hand_ymin=8.0, torso=troll_torso, head=troll_head, hand=claws_hand, shoulder_pad=troll_pad,
             hgt=22.0)


def troll_frame(facing, P):
    return biped(TROLL, facing, P)


def troll_poses(anim, facing):
    u = TROLL["u"]
    low = dict(wh=(1.0, 10.5), oh=(1.0, 10.5))
    if anim == "idle":
        return [dict(low, hy=0.4 * u), dict(low, by=0.7 * u, hy=0.6 * u)]
    if anim == "move":
        return [dict(P, wh=(P.get("wh", (1, 8))[0], 10.0), oh=(P.get("oh", (1, 8))[0], 10.0)) for P in bp_move(u, facing, 1.5, 1.0, 0.7, 0.6)]
    if anim == "attack":  # Rending Slam
        return bp_attack(u, facing, "slam", lean=0.55)[:4]
    if anim == "attack2":  # Swipe
        return bp_attack(u, facing, "swing")[:4]
    if anim == "death":
        return bp_death(TROLL, fall=-1.5, dx=16.0, lie=9.0)
    raise KeyError(anim)


# ================================================================ Ogre
def ogre_torso(C):
    r, u, B = C.r, C.u, C.B
    # a great belly, steel plates grown into the hide, a rope belt and a hide loincloth
    r.ellipse("ogre", B[0], B[1] + 2.4 * u, 5.8 * u * (0.8 if C.side else 1.0), 4.4 * u, 2.1)
    if C.facing == "down":
        r.poly("gi_steel", [(B[0] - 5.6 * u, B[1] - 5.0 * u), (B[0] - 1.2 * u, B[1] - 5.6 * u), (B[0] - 1.6 * u, B[1] - 0.4 * u),
                            (B[0] - 5.4 * u, B[1] - 0.2 * u)], 2.4, mode="dome", sep=True)
        r.poly("gi_steel", [(B[0] + 1.6 * u, B[1] - 5.6 * u), (B[0] + 5.6 * u, B[1] - 4.6 * u), (B[0] + 5.2 * u, B[1] + 0.6 * u),
                            (B[0] + 1.8 * u, B[1] - 0.6 * u)], 2.4, mode="dome", sep=True)
        for dx, dy in ((-4.4, -3.8), (-2.4, -4.4), (3.0, -4.2), (4.4, -2.6)):
            r.dot(IRON, B[0] + dx * u, B[1] + dy * u, 2.7)
        r.poly("gi_cloth", [(B[0] - 5.4 * u, B[1] + 4.0 * u), (B[0] + 5.4 * u, B[1] + 4.0 * u), (B[0] + 4.6 * u, B[1] + 8.4 * u),
                            (B[0] + 0.0, B[1] + 7.0 * u), (B[0] - 4.6 * u, B[1] + 8.4 * u)], 2.6, mode="dome")
        r.line(LEATHER, B[0] - 5.4 * u, B[1] + 4.0 * u, B[0] + 5.4 * u, B[1] + 4.0 * u, 2.8)
    elif C.facing == "side":
        r.poly("gi_steel", [(B[0] - 3.0 * u, B[1] - 5.0 * u), (B[0] + 2.0 * u, B[1] - 4.6 * u), (B[0] + 1.6 * u, B[1] + 0.2 * u),
                            (B[0] - 3.0 * u, B[1] + 0.0 * u)], 2.4, mode="dome", sep=True)
        for dx, dy in ((-2.0, -3.6), (0.6, -3.2)):
            r.dot(IRON, B[0] + dx * u, B[1] + dy * u, 2.7)
        r.poly("gi_cloth", [(B[0] - 3.6 * u, B[1] + 4.0 * u), (B[0] + 3.8 * u, B[1] + 4.0 * u), (B[0] + 3.0 * u, B[1] + 8.0 * u),
                            (B[0] - 3.0 * u, B[1] + 8.0 * u)], 2.6, mode="dome")
    else:
        r.poly("gi_steel", [(B[0] - 5.0 * u, B[1] - 5.4 * u), (B[0] + 5.0 * u, B[1] - 5.4 * u), (B[0] + 4.4 * u, B[1] + 0.8 * u),
                            (B[0] - 4.4 * u, B[1] + 0.8 * u)], 2.4, mode="dome", sep=True)
        for k in range(3):
            r.dot(IRON, B[0] - 3.0 * u + k * 3.0 * u, B[1] - 3.6 * u, 2.7)
        r.poly("gi_cloth", [(B[0] - 5.4 * u, B[1] + 3.4 * u), (B[0] + 5.4 * u, B[1] + 3.4 * u), (B[0] + 4.6 * u, B[1] + 8.0 * u),
                            (B[0] - 4.6 * u, B[1] + 8.0 * u)], 2.6, mode="dome")


def ogre_head(C):
    r, u, H = C.r, C.u, C.H
    jaw = C.P.get("jaw", 0.0)
    r.ellipse("ogre", *H, 3.8 * u, 3.5 * u, 5.0, sep=True)
    if C.facing == "up":
        r.line(BARK, H[0] - 2.4 * u, H[1] - 2.0 * u, H[0] + 2.4 * u, H[1] - 2.0 * u, 5.2)
        return
    if C.front:
        for sx in (-1, 1):
            r.ellipse("ogre", H[0] + sx * 3.8 * u, H[1] + 0.2 * u, 1.2 * u, 1.8 * u, 4.9)
        r.line(BARK, H[0] - 3.0 * u, H[1] - 1.4 * u, H[0] - 0.8 * u, H[1] - 0.6 * u, 5.4)
        r.line(BARK, H[0] + 3.0 * u, H[1] - 1.4 * u, H[0] + 0.8 * u, H[1] - 0.6 * u, 5.4)
        r.dot(INK, H[0] - 1.6 * u, H[1] - 0.2 * u, 5.6)
        r.dot(INK, H[0] + 1.6 * u, H[1] - 0.2 * u, 5.6)
        r.ellipse("ogre_dark", H[0], H[1] + 1.2 * u, 1.2 * u, 1.0 * u, 5.2)  # big nose
        r.ellipse("mouth", H[0], H[1] + 2.6 * u + jaw * 0.5, 2.4 * u, (0.6 + 0.8 * jaw) * u, 5.3)
        tusks(r, H[0], H[1] + 2.2 * u, 5.8, u)
    else:
        r.ellipse("ogre_dark", H[0] + 3.2 * u, H[1] + 0.8 * u, 1.6 * u, 1.5 * u, 5.1)  # nose
        r.line(BARK, H[0] + 0.6 * u, H[1] - 1.6 * u, H[0] + 3.4 * u, H[1] - 0.8 * u, 5.4)
        r.dot(INK, H[0] + 2.0 * u, H[1] - 0.2 * u, 5.6)
        r.ellipse("mouth", H[0] + 2.6 * u, H[1] + 2.6 * u + jaw * 0.4, 1.8 * u, (0.6 + 0.7 * jaw) * u, 5.3)
        r.dot(WHITE, H[0] + 1.8 * u, H[1] + 2.0 * u, 5.8)
        r.dot(WHITE, H[0] + 3.6 * u, H[1] + 2.0 * u, 5.8)


def maul(r, hand, ang, z, u):
    ln = fit_len(r, hand, ang, 12.0 * u, margin=8.0)
    tip = polar(hand, ang, ln)
    r.capsule("wood", *polar(hand, ang + math.pi, 2.0 * u), *tip, 0.9 * u, 0.9 * u, z, cast=False)
    nx, ny = -math.sin(ang), math.cos(ang)
    ux, uy = math.cos(ang), math.sin(ang)
    w, l = 3.4 * u, 2.6 * u
    c = polar(tip, ang, 0.0)
    pts = [(c[0] + nx * w - ux * l, c[1] + ny * w - uy * l), (c[0] + nx * w + ux * l, c[1] + ny * w + uy * l),
           (c[0] - nx * w + ux * l, c[1] - ny * w + uy * l), (c[0] - nx * w - ux * l, c[1] - ny * w - uy * l)]
    r.poly("gi_stone", pts, z + 0.2, mode="dome", sep=True)
    r.line(IRON, c[0] + nx * w * 0.8, c[1] + ny * w * 0.8, c[0] - nx * w * 0.8, c[1] - ny * w * 0.8, z + 0.3)


def ogre_hand(C, hand, kind, z, sx):
    r, u = C.r, C.u
    r.ellipse("ogre" if kind == "w" else "ogre_dark", hand[0], hand[1] + 0.4 * u, 2.4 * u, 2.2 * u, z + 0.1, sep=True)
    if kind == "w" and C.P.get("maul", 1):
        maul(r, hand, C.hand_ang, z + 0.2, u)


def ogre_pad(C, sh, z, kind):
    C.r.ellipse("gi_steel", sh[0], sh[1] - 0.4 * C.u, 3.4 * C.u, 2.8 * C.u, z, sep=True)
    C.r.dot(IRON, sh[0] - 1.0 * C.u, sh[1] - 1.4 * C.u, z + 0.1)
    C.r.dot(IRON, sh[0] + 1.0 * C.u, sh[1] - 1.4 * C.u, z + 0.1)


OGRE = dict(W=48, H=48, base=45, u=1.5, skin="ogre", dark="ogre_dark", arm="ogre", legmat="ogre_dark", ty=-12.0, trx=6.6,
            try_=6.0, hy0=-19.4, hrx=3.8, hry=3.5, sw=7.2, sy0=-15.2, hip_y=-7.2, hw=2.8, stance=3.8, leg_r=2.2, arm_l1=4.6,
            arm_l2=4.8, arm_r=2.3, head_fwd=1.8, hand_ymin=10.0, torso=ogre_torso, head=ogre_head, hand=ogre_hand,
            shoulder_pad=ogre_pad, hgt=22.0)


def ogre_frame(facing, P):
    return biped(OGRE, facing, P)


def ogre_poses(anim, facing):
    u = OGRE["u"]
    if anim == "idle":
        return [dict(wh=(1.5, 8.5), oh=(1.5, 9.0)), dict(by=0.8 * u, hy=0.5 * u, wh=(1.5, 8.5), oh=(1.5, 9.0))]
    if anim == "move":
        return bp_move(u, facing, 1.4, 1.0, 0.8, 0.5)
    if anim == "attack":  # Maul
        return bp_attack(u, facing, "slam", lean=0.55)[:4]
    if anim == "attack2":  # Ground Stomp: a foot lifted and held, then slammed down
        side = facing == "side"
        ft = (2.0, -7.0) if side else (0.0, -7.0)
        rest = dict(wh=(1.5, 8.0), oh=(1.5, 8.0), maul=0)
        return [dict(rest, lf=ft, by=-1.2 * u, hy=-0.6 * u, wh=(3.0, 3.0), oh=(3.0, 3.0)),
                dict(rest, lf=ft, by=-1.8 * u, hy=-0.8 * u, wh=(3.5, -2.0), oh=(3.5, -2.0)),
                dict(rest, lf=(0, 0), by=2.4 * u, hy=1.4 * u, wh=(0.5, 9.0), oh=(0.5, 9.0)),
                dict(rest, lf=(0, 0), by=1.4 * u, hy=0.8 * u, wh=(1.0, 8.5), oh=(1.0, 8.5))]
    if anim == "death":
        return bp_death(OGRE, fall=-1.5, dx=16.0, lie=10.0)
    raise KeyError(anim)


def build() -> None:
    cs = [
        Creature("troll", 48, 48, 44, troll_frame, troll_poses, ("idle", "move", "attack", "attack2", "death")),
        Creature("ogre", 48, 48, 44, ogre_frame, ogre_poses, ("idle", "move", "attack", "attack2", "death")),
    ]
    build_family("giants", cs, None)


if __name__ == "__main__":
    build()
