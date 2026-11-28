"""The Beastfolk's pact beasts (03 Races/Beastfolk.md, T-124): the Summon beast a Beastfolk calls to its side, one
kind per clan, the clan's own animal. They fight beside a delver, so they read as allies: each wears the pact's
braided cord at the neck in Soul light (the bond's colour), and none uses Signal.

    python tools/art/build_all.py fam_pact

pact_ember_lynx (a lean tawny lynx with soot markings and tufted ears), pact_tar_bear (a squat black-brown bear with a
tarry sheen), pact_snow_hare (a big white hare, long ears, quick) and pact_slate_wolf (a grey slate wolf), written as
monster/<id>_{idle,move,attack,death} (three rows) with the quadruped of monkit and fam_beasts' heads and tails.
Contact sheet tools/art/sheets/fam_pact.png, with a line-up beside a delver and a Razorhound.
"""

from __future__ import annotations

import json

import numpy as np

import pixel
import style
from fam_beasts import canid_front, canid_side, charge, pounce, quad_creature, stripes, tail_curve
from monkit import mat, run_family
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, ICE, INK, IRON, LEATHER, MAROON, RIME, SLATE, SOUL_DARK,
                   SOUL_LIGHT, STEEL, TAN, WHITE)

mat("p_lynx", [BARK, LEATHER, TAN, FAIR], 2, lit=0.66, mid=0.10)
mat("p_lynx_d", [MAROON, BARK, LEATHER, TAN], 1, lit=0.8, mid=0.0)
mat("p_lynx_b", [LEATHER, TAN, FAIR, RIME], 2, lit=0.66, mid=0.10)
mat("p_bear", [INK, DEEP, BARK, LEATHER], 2, lit=0.6, mid=0.08, hi=0.9)
mat("p_bear_d", [INK, INK, DEEP, BARK], 1, lit=0.78, mid=0.0)
mat("p_bear_b", [DEEP, BARK, LEATHER, TAN], 1, lit=0.66, mid=0.05)
mat("p_hare", [ICE, RIME, WHITE, WHITE], 1, lit=0.66, mid=0.10)
mat("p_hare_d", [STEEL, ICE, RIME, WHITE], 1, lit=0.8, mid=0.0)
mat("p_hare_b", [RIME, WHITE, WHITE, WHITE], 1, lit=0.7, mid=0.05)
mat("p_wolf", [DEEP, SLATE, STEEL, IRON], 2, lit=0.62, mid=0.06)
mat("p_wolf_d", [INK, DEEP, SLATE, STEEL], 1, lit=0.78, mid=0.0)
mat("p_wolf_b", [SLATE, STEEL, IRON, RIME], 2, lit=0.7, mid=0.05)


def bond(r, c):
    """The pact's braided cord at the neck, Soul light over Soul dark: every pact beast wears it."""
    s = c.s
    if c.side:
        C, H = c.C, c.H
        nx, ny = C[0] + (H[0] - C[0]) * 0.42, C[1] + (H[1] - C[1]) * 0.42
        for k in range(3):
            y = ny - 1.4 * s + k * 1.3 * s
            r.dot(SOUL_LIGHT if k % 2 == 0 else SOUL_DARK, nx + 0.4 * k * s, y, 4.8)
    elif c.front:
        H = c.H
        for k in range(-2, 3):
            r.dot(SOUL_LIGHT if k % 2 == 0 else SOUL_DARK, H[0] + k * 1.1 * s, H[1] + 4.6 * s + abs(k) * -0.3 * s, 5.2)
    else:
        H = c.H
        for k in range(-2, 3):
            r.dot(SOUL_LIGHT if k % 2 == 0 else SOUL_DARK, H[0] + k * 1.1 * s, H[1] + 2.2 * s, 1.9)


def tufts(r, c):
    """The lynx's black ear tufts and cheek ruff: what tells it from a fox at a glance."""
    s, H, hp = c.s, c.H, c.S["hp"]
    if c.side:
        tip = (H[0] - 2.8 * s, H[1] - hp["ear"] * s)
        r.line(INK, tip[0], tip[1], tip[0] - 0.4 * s, tip[1] - 1.6 * s, 4.9)
        r.dot(FAIR, H[0] - 0.6 * s, H[1] + 1.6 * s, 4.9)
        r.dot(FAIR, H[0] - 1.4 * s, H[1] + 1.2 * s, 4.9)
    elif c.front:
        for sx in (-1, 1):
            tip = (H[0] + sx * hp["ear_x"] * s, H[1] - hp["ear"] * s - 0.4 * s)
            r.line(INK, tip[0], tip[1], tip[0] + sx * 0.3 * s, tip[1] - 1.6 * s, 5.3)
            r.dot(FAIR, H[0] + sx * (hp["face_w"] + 0.2) * s, H[1] + 1.4 * s, 5.3)
    else:
        for sx in (-1, 1):
            tip = (H[0] + sx * hp["ear_x"] * s * 0.8, H[1] - hp["ear"] * s * 1.1 - 0.8 * s)
            r.line(INK, tip[0], tip[1], tip[0], tip[1] - 1.4 * s, 1.95)


def spots(col):
    """Soot spots along the lynx's back and flank."""
    def fn(r, c):
        s = c.s
        if c.side:
            for (u, dy) in [(0.15, -1.0), (0.35, 0.6), (0.55, -1.2), (0.75, 0.4), (0.9, -0.6)]:
                x = c.Hh[0] + (c.C[0] - c.Hh[0]) * u
                y = c.Hh[1] + (c.C[1] - c.Hh[1]) * u - 1.6 * s + dy * s
                r.dot(col, x, y, 2.6)
        else:
            for sx in (-1, 1):
                r.dot(col, c.C[0] + sx * 2.2 * s, (c.C[1] + c.Hq[1]) / 2, 3.3)
    return fn


def chain(*fns):
    def fn(r, c):
        for f in fns:
            f(r, c)
    return fn


LYNX = dict(s=0.8, fur="p_lynx", dark="p_lynx_d", belly="p_lynx_b", chest=(3.8, 3.3), haunch=(3.8, 3.1), lr=1.5,
            hp=dict(ear=5.6, ear_x=2.4, rx=2.8, ry=2.5, snout=3.2, snr=1.6, face_w=4.0, eye=FLAME, brow=BARK, fang=1.4,
                    fang_x=2.4),
            head_side=canid_side, head_front=canid_front, tail=tail_curve(3.2, 1.3, 2.7, -0.2, tuft=True),
            back=spots(DEEP), post=lambda r, c: (bond(r, c), tufts(r, c)), tail_front=False)
BEAR = dict(s=1.05, fur="p_bear", dark="p_bear_d", belly="p_bear_b", chest=(5.0, 4.4), haunch=(4.8, 4.2), lr=2.1,
            bh=8.6, l1=3.6, l2=3.8, neck=(4.6, 3.0), head_r=(3.2, 2.8),
            hp=dict(ear=3.0, ear_x=3.4, rx=3.2, ry=2.9, snout=3.6, snr=2.0, face_w=4.6, eye=EMBER, brow=INK),
            head_side=canid_side, head_front=canid_front, tail=tail_curve(2.0, 1.4, 2.8, 0.0),
            back=stripes(STEEL, 3, flank=False), post=bond, tail_front=False)
HARE = dict(s=0.6, fur="p_hare", dark="p_hare_d", belly="p_hare_b", chest=(3.6, 3.4), haunch=(4.4, 4.0), lr=1.4,
            bh=9.0, neck=(4.4, 4.6), head_r=(2.8, 2.6),
            hp=dict(ear=9.0, ear_x=1.6, rx=2.8, ry=2.6, snout=2.4, snr=1.6, face_w=3.6, eye=DEEP, brow=STEEL),
            head_side=canid_side, head_front=canid_front, tail=tail_curve(1.6, 1.8, 2.6, 0.0, tuft=True),
            post=bond)
WOLF = dict(s=0.9, fur="p_wolf", dark="p_wolf_d", belly="p_wolf_b", chest=(3.9, 3.4), haunch=(3.8, 3.1), lr=1.45,
            hp=dict(ear=5.0, ear_x=3.2, rx=2.7, ry=2.3, snout=5.2, snr=1.5, face_w=3.9, eye=ICE, brow=DEEP, fang=1.6,
                    fang_x=3.4),
            head_side=canid_side, head_front=canid_front, tail=tail_curve(7.0, 1.8, 2.95, 0.3, tuft=True),
            back=stripes(DEEP, 3), post=bond)

CREATURES = []


def build_all():
    return [quad_creature("pact_ember_lynx", 32, 24, LYNX, pounce),
            quad_creature("pact_tar_bear", 32, 32, BEAR, charge),
            quad_creature("pact_snow_hare", 24, 24, HARE, pounce),
            quad_creature("pact_slate_wolf", 32, 24, WOLF, pounce)]


def lineup(fam, sheet):
    """The four beside a real delver (the human vanguard) and a Razorhound, feet aligned, at 2x and 1x."""
    man = json.loads((style.SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"]
    man.update(fam.entries)
    items = []
    for key in ["delver/human_vanguard_idle", "monster/razorhound_idle"] + [f"monster/{c['id']}_idle" for c in CREATURES]:
        e = man[key]
        fw, fh = e["frame"]
        img = pixel.load(style.SPRITES / f"{key}.png")[0:fh, 0:fw].copy()
        a = img[..., 3]
        img[..., 3] = np.where((a == style.HAIR_ALPHA) | (a == style.CLOTH_ALPHA), 255, a)
        side = pixel.load(style.SPRITES / f"{key}.png")[fh:2 * fh, 0:fw].copy() if e.get("rows", 1) > 1 else None
        if side is not None:
            sa = side[..., 3]
            side[..., 3] = np.where((sa == style.HAIR_ALPHA) | (sa == style.CLOTH_ALPHA), 255, sa)
        items.append((img, side, int(e["pivot"][1])))
    H = max(i[0].shape[0] for i in items) + 6
    W = sum(i[0].shape[1] + (i[1].shape[1] if i[1] is not None else 0) + 8 for i in items) + 8
    for bg in (style.DEEP, style.SLATE):
        row = pixel.canvas(W, H, (*bg[:3], 255))
        x = 4
        for img, side, py in items:
            style.stamp(row, img, x, H - 3 - py)
            x += img.shape[1] + 2
            if side is not None:
                style.stamp(row, side, x, H - 3 - py)
                x += side.shape[1] + 6
        sheet.title("line-up: a delver (human vanguard), a Razorhound, then each pact beast down and side, feet aligned")
        sheet.add(row, "2x", k=2)
        sheet.add(row, "1x", k=1)
        sheet.newline()


def build(review_only=None) -> None:
    global CREATURES
    CREATURES = build_all()
    run_family("pact", CREATURES, review_only=review_only, extra=lineup)


if __name__ == "__main__":
    build()
