"""Milestone 4's devices and set pieces (C7 M4 devices.json, drawn by id): what the rift sheets and the floor-lord and
war-camp fights place in the world and the art had not drawn yet, plus devices.json for the client: every device kind
with the sheet that draws it and the frame of each state.

    python tools/art/build_all.py fam_devices_m4

Sheets (tiles/<key>, frame_names say what each frame is):
  device_drop_hammer       the Iron Barrow's anvil and drop-hammer (32x48): raised, warn_0, warn_1, falling, struck,
                           and chained (a sealed rift chains the hammer: no rite)
  device_quicksilver_basin the basin of the Quicksilver Draught (16x16): dry, filled_0, filled_1 (silver, not ember)
  device_oil_keg           the Verdigris Shaft's oil keg on its cradle (16x16): full, drawing, empty
  device_miner_lamp        the miner's lamp a delver carries (8x12, at the hand): lit_0, lit_1, shut, out
  device_lift_cage         the Foreman's lift cage (32x40, solid 32x32)
  device_stele             the Cartographer's Stele (24x40): idle, glow_0, glow_1, offered
  device_anchor            one of Old Hollowmaw's six stone anchors (16x24): whole, cracked, shattered
  device_war_drum          a war camp drum (24x24): still, struck, broken
  device_camp_banner_red   the war camp's banner (16x32, flapping); _black when the Overlord answers
  rimehollow_grusk_ice     Grusk frozen in the ice before the seal (128x128, his own frame and pivot): frozen,
                           cracking, thawed

Colours: no Signal (the game draws danger), no Frost except the ice Grusk is frozen in, no Lantern (the lamps burn
Flame, as the Shaft's rack does).
"""

from __future__ import annotations

import json
import math

import numpy as np

import pixel
import style
from fam_floors import lay, line, px
from pixel import canvas, ellipse_mask, outline
from sheet import Sheet
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, ICE, INK, IRON, LEATHER, MAROON, RIME, SLATE,
                   SOUL_DARK, SOUL_LIGHT, STEEL, TAN, WHITE)
from tilekit import ell, finish, poly, vol

STRIPS: dict[str, dict] = {}


def put(name, frames, names, fps=1, loop=False, note="", pivot=None, solid=None, kind="prop"):
    STRIPS[name] = dict(frames=frames, names=names, fps=fps, loop=loop, note=note, pivot=pivot, solid=solid, kind=kind)


def rect(l, x0, y0, x1, y1, c):
    l[y0:y1, x0:x1] = c


def rivet(l, x, y):
    px(l, [(x, y)], RIME)
    px(l, [(x + 1, y + 1)], DEEP)


# ------------------------------------------------------------------ the Iron Barrow: the drop-hammer and the basin
def anvil(l, top):
    """A 32 px anvil whose face is row `top`: horn to the left, heel to the right, a waisted iron foot."""
    poly(l, [(2, top + 1), (8, top), (27, top), (30, top + 2), (27, top + 5), (6, top + 5)], IRON)
    poly(l, [(2, top + 1), (8, top), (27, top), (28, top + 1), (6, top + 2)], RIME)        # the struck face
    rect(l, 6, top + 4, 27, top + 6, SLATE)
    poly(l, [(11, top + 6), (21, top + 6), (19, top + 10), (13, top + 10)], SLATE)          # the waist
    rect(l, 13, top + 6, 15, top + 10, STEEL)
    poly(l, [(8, top + 10), (24, top + 10), (26, top + 14), (6, top + 14)], DEEP)          # the foot
    rect(l, 8, top + 10, 24, top + 11, SLATE)
    px(l, [(10, top + 12), (22, top + 12)], STEEL)


def hammer_head(l, y, glow=0):
    """The drop-hammer's iron block between the guides, its top at row y, a ring for the chain."""
    rect(l, 8, y, 24, y + 10, IRON)
    rect(l, 8, y, 24, y + 1, RIME)
    rect(l, 8, y + 8, 24, y + 10, SLATE)
    rect(l, 8, y, 9, y + 10, STEEL)
    rect(l, 23, y, 24, y + 10, DEEP)
    for x in (10, 21):
        rivet(l, x, y + 3)
        rivet(l, x, y + 6)
    rect(l, 14, y + 3, 18, y + 7, MAROON if glow == 0 else (BRICK if glow == 1 else EMBER))   # the rite's sigil
    px(l, [(15, y + 4), (16, y + 5)], BRICK if glow == 0 else FLAME)
    rect(l, 15, y - 2, 17, y, STEEL)                                                         # the chain ring


def guides(l, top=2, bottom=36):
    for x in (3, 26):
        rect(l, x, top, x + 3, bottom, BARK)
        rect(l, x, top, x + 1, bottom, LEATHER)
        rect(l, x + 2, top, x + 3, bottom, MAROON)
        for y in range(top + 4, bottom, 8):
            rect(l, x, y, x + 3, y + 1, IRON)
    rect(l, 2, top, 30, top + 3, BARK)
    rect(l, 2, top, 30, top + 1, LEATHER)
    for x in (5, 26):
        rivet(l, x, top + 1)


def chain(l, x, y0, y1, c=STEEL):
    for y in range(y0, y1):
        px(l, [(x + (y // 2) % 2, y)], c if y % 2 else IRON)


def drop_hammer(state):
    l = lay(32, 48)
    guides(l)
    anvil(l, 33)
    if state == "raised":
        chain(l, 15, 5, 8)
        hammer_head(l, 8)
    elif state in ("warn_0", "warn_1"):
        # released a hair: the chain slack, the block rattling in its guides, the sigil warming
        d = 0 if state == "warn_0" else 1
        chain(l, 15 + d, 5, 9)
        hammer_head(l, 9 + d, glow=1 + d)
        px(l, [(7, 10 + d), (24, 12 - d)], RIME)
    elif state == "falling":
        hammer_head(l, 20, glow=2)
        chain(l, 15, 5, 18)
    elif state == "struck":
        hammer_head(l, 23, glow=2)
        chain(l, 15, 5, 21)
    else:                                                  # chained: a sealed rift, no rite
        hammer_head(l, 8)
        for k in range(4):
            line(l, 6, 9 + k * 2, 25, 11 + k * 2 - 2, STEEL)
        px(l, [(6, 9), (25, 15)], IRON)
        rect(l, 14, 19, 18, 23, IRON)                      # the padlock
        rect(l, 15, 17, 17, 19, STEEL)
    out = finish(l)
    if state == "falling":                                  # the drop's streaks, unoutlined
        for (x, y0, y1) in [(9, 13, 18), (12, 10, 17), (19, 11, 17), (22, 14, 18)]:
            for y in range(y0, y1 + 1):
                out[y, x] = (*(SLATE if y == y0 else STEEL)[:3], 255)
    if state == "struck":                                   # sparks off the face, the rite's moment
        for (x, y, c) in [(4, 31, FLAME), (2, 28, EMBER), (28, 30, FLAME), (30, 27, EMBER), (7, 27, FAIR),
                          (25, 26, FAIR), (1, 33, EMBER), (31, 32, FLAME)]:
            out[y, x] = (*c[:3], 255)
    return out


def basin(state):
    l = lay()
    rect(l, 3, 9, 13, 14, IRON)                           # an iron font on a squat foot
    rect(l, 3, 9, 4, 14, RIME)
    rect(l, 12, 9, 13, 14, SLATE)
    rect(l, 5, 14, 11, 15, DEEP)
    l[ellipse_mask(16, 16, 8, 8.5, 6.0, 2.8)] = STEEL
    l[ellipse_mask(16, 16, 8, 8.2, 6.0, 1.0)] = RIME       # the rim's lip
    inner = ellipse_mask(16, 16, 8, 8.8, 4.6, 1.8)
    if state == "dry":
        l[inner] = DEEP
        px(l, [(6, 9), (10, 9)], SLATE)
    else:
        l[inner] = IRON                                    # quicksilver: a silver skin with moving glints
        k = 0 if state == "filled_0" else 1
        px(l, [(5 + k * 2, 8), (6 + k * 2, 8), (10 - k, 9)], WHITE)
        px(l, [(8 - k, 9), (11, 8 + k)], RIME)
    return finish(l)


# ------------------------------------------------------------------ the Verdigris Shaft: keg, lamp, lift cage
def keg(state):
    l = lay()
    rect(l, 2, 12, 14, 14, BARK)                           # the cradle
    rect(l, 2, 12, 14, 13, LEATHER)
    px(l, [(3, 14), (12, 14)], BARK)
    body = ellipse_mask(16, 16, 8, 8, 5.6, 4.6)
    vol(l, body, (MAROON, BARK, LEATHER))
    for x in (5, 11):
        rect(l, x, 4, x + 1, 13, IRON)
    px(l, [(5, 4), (11, 4)], RIME)
    rect(l, 7, 7, 10, 10, BARK)                             # the head with its tap
    rect(l, 7, 7, 10, 8, LEATHER)
    rect(l, 12, 8, 15, 9, IRON)
    px(l, [(14, 8)], RIME)
    if state == "drawing":
        for y in (10, 11, 12, 14):
            px(l, [(14, y)], DEEP if y % 2 else SLATE)       # a thread of oil
    if state == "empty":
        px(l, [(8, 5), (9, 5)], DEEP)                        # the bung out, dry
        px(l, [(8, 6)], INK)
    else:
        px(l, [(8, 5), (9, 5)], LEATHER)
    out = finish(l)
    if state == "drawing":
        out[15, 13:16] = (*DEEP[:3], 255)                    # the pool under the tap
    return out


def lamp(state):
    """The miner's lamp, held at the hand: a tin hood, a glass chimney, a wire bail."""
    l = canvas(8, 12)
    px(l, [(2, 1), (3, 0), (4, 0), (5, 1)], IRON)           # the bail
    rect(l, 1, 2, 7, 4, STEEL)                               # the hood
    rect(l, 1, 2, 7, 3, RIME)
    rect(l, 1, 4, 7, 9, SLATE)                               # the chimney's frame
    if state in ("lit_0", "lit_1"):
        rect(l, 2, 4, 6, 9, FAIR if state == "lit_0" else TAN)
        px(l, [(3, 6), (4, 5) if state == "lit_0" else (3, 5), (4, 6), (3, 7), (4, 7)], FLAME)
        px(l, [(4 if state == "lit_0" else 3, 6)], WHITE)
    elif state == "shut":
        rect(l, 2, 4, 6, 9, IRON)                            # the tin shutter closed over the glass
        line(l, 2, 6, 5, 6, STEEL)
        px(l, [(5, 7)], FLAME)                               # a sliver of flame at the seam
    else:
        rect(l, 2, 4, 6, 9, DEEP)                            # out: dark glass, a cold wick
        px(l, [(3, 7), (4, 7)], BARK)
        px(l, [(2, 5)], STEEL)
    rect(l, 1, 9, 7, 11, IRON)                               # the oil font
    rect(l, 1, 10, 7, 11, SLATE)
    return pixel.outline(l, INK)


def lift_cage():
    l = lay(32, 40)
    rect(l, 2, 6, 30, 38, DEEP)                              # the shaft behind
    rect(l, 2, 6, 30, 9, SLATE)
    for x in range(3, 30, 5):                                # iron bars
        rect(l, x, 9, x + 2, 36, IRON)
        rect(l, x, 9, x + 1, 36, RIME)
    rect(l, 1, 4, 31, 7, BARK)                               # the head frame and its sheave
    rect(l, 1, 4, 31, 5, LEATHER)
    ell(l, 16, 3, 4.0, 3.0, (SLATE, IRON, RIME))
    px(l, [(16, 3)], DEEP)
    line(l, 16, 6, 16, 12, STEEL)
    rect(l, 1, 34, 31, 38, BARK)                             # the floor of the cage
    rect(l, 1, 34, 31, 35, LEATHER)
    for x in (2, 29):
        rect(l, x, 4, x + 2, 38, MAROON)
    for (x, y) in [(4, 20), (9, 22), (25, 24)]:              # verdigris on the bars
        px(l, [(x, y)], style.GOBLIN)
    return finish(l)


# ------------------------------------------------------------------ the Cartographer's Stele and Hollowmaw's anchors
def stele(state):
    l = lay(24, 40)
    poly(l, [(5, 10), (19, 10), (20, 36), (4, 36)], SLATE)   # the slab
    poly(l, [(5, 10), (8, 10), (7, 36), (4, 36)], STEEL)
    poly(l, [(17, 10), (19, 10), (20, 36), (18, 36)], DEEP)
    ell(l, 12, 9, 7.5, 4.0, (DEEP, SLATE, STEEL))              # the rounded head
    l[ellipse_mask(24, 40, 12, 7, 3.0, 1.5)] = INK            # the cup the shard is laid in
    rect(l, 2, 35, 22, 39, DEEP)                              # the plinth
    rect(l, 2, 35, 22, 36, SLATE)
    lit = state in ("glow_0", "glow_1", "offered")
    groove = SOUL_LIGHT if lit else DEEP
    # the floor engraved on its face: four rooms and the paths between, the rifts' marks at the edges
    for (x0, y0, x1, y1) in [(8, 14, 11, 17), (13, 15, 16, 18), (8, 22, 11, 25), (13, 26, 16, 29)]:
        line(l, x0, y0, x1, y0, groove)
        line(l, x0, y1, x1, y1, groove)
        line(l, x0, y0, x0, y1, groove)
        line(l, x1, y0, x1, y1, groove)
    for (a, b) in [((11, 16), (13, 16)), ((9, 17), (9, 22)), ((11, 24), (14, 26)), ((15, 18), (15, 26))]:
        line(l, *a, *b, groove)
    for (x, y) in [(6, 19), (18, 21), (6, 30), (18, 31)]:
        px(l, [(x, y)], SOUL_DARK if not lit else (WHITE if state == "glow_1" else SOUL_LIGHT))
    out = finish(l)
    if state in ("glow_1", "offered"):
        for (x, y) in [(12, 2), (9, 4), (15, 4)]:
            out[y, x] = (*SOUL_LIGHT[:3], 255)
    if state == "offered":                                     # the shard set in the cup
        for (x, y, c) in [(12, 5, WHITE), (11, 6, RIME), (12, 6, ICE), (13, 6, STEEL), (12, 4, RIME)]:
            out[y, x] = (*c[:3], 255)
    return out


def anchor(state):
    l = lay(16, 24)
    if state == "shattered":
        rect(l, 3, 18, 13, 22, SLATE)                          # a stump and its rubble
        rect(l, 3, 18, 13, 19, STEEL)
        for (x, y, c) in [(1, 21, SLATE), (2, 20, STEEL), (13, 21, SLATE), (14, 20, DEEP), (6, 16, STEEL),
                          (10, 17, SLATE)]:
            px(l, [(x, y), (x + 1, y)], c)
        line(l, 5, 18, 7, 20, DEEP)
        return finish(l)
    poly(l, [(4, 6), (12, 6), (13, 21), (3, 21)], SLATE)       # a squat hewn post
    poly(l, [(4, 6), (6, 6), (5, 21), (3, 21)], STEEL)
    poly(l, [(11, 6), (12, 6), (13, 21), (12, 21)], DEEP)
    ell(l, 8, 6, 4.5, 2.5, (DEEP, STEEL, ICE))
    rect(l, 2, 20, 14, 23, DEEP)
    rect(l, 2, 20, 14, 21, SLATE)
    ell(l, 8, 12, 3.0, 3.0, (DEEP, IRON, RIME))                # the iron mooring ring
    l[ellipse_mask(16, 24, 8, 12, 1.6, 1.6)] = SLATE
    for (x, y) in [(5, 9), (10, 16), (6, 18)]:
        px(l, [(x, y)], DEEP)
    if state == "cracked":
        for a, b in [((7, 5), (9, 9)), ((9, 9), (8, 14)), ((8, 14), (10, 20)), ((5, 15), (7, 18))]:
            line(l, *a, *b, INK)
        px(l, [(10, 10), (6, 13)], ICE)
    return finish(l)


# ------------------------------------------------------------------ the war camp
def drum(state):
    l = lay(24, 24)
    if state == "broken":
        poly(l, [(4, 14), (20, 14), (19, 21), (5, 21)], BARK)   # the shell split, the hide torn
        poly(l, [(4, 14), (9, 14), (8, 21), (5, 21)], LEATHER)
        l[ellipse_mask(24, 24, 12, 14, 8.0, 2.6)] = BARK
        l[ellipse_mask(24, 24, 12, 14, 6.5, 1.8)] = INK
        for a, b in [((6, 13), (9, 9)), ((15, 13), (18, 10)), ((11, 12), (12, 8))]:
            line(l, *a, *b, TAN)                                # rags of hide
        for (x, y) in [(2, 20), (21, 19), (3, 22), (20, 22)]:
            px(l, [(x, y), (x + 1, y)], LEATHER)               # splinters
        line(l, 9, 15, 10, 21, INK)
        return finish(l)
    poly(l, [(3, 8), (21, 8), (19, 21), (5, 21)], BARK)        # the shell, hide-laced
    poly(l, [(3, 8), (8, 8), (7, 21), (5, 21)], LEATHER)
    poly(l, [(17, 8), (21, 8), (19, 21), (17, 21)], MAROON)
    for k in range(5):
        x = 5 + k * 3
        line(l, x, 9, x + 2, 19, TAN)
    head = ellipse_mask(24, 24, 12, 8, 9.0, 3.2)
    vol(l, head, (LEATHER, TAN, FAIR))
    px(l, [(7, 7), (16, 9)], LEATHER)
    rect(l, 5, 21, 19, 23, DEEP)
    if state == "struck":
        l[ellipse_mask(24, 24, 12, 8, 5.0, 1.6)] = FAIR          # the skin dimpled under the blow
        px(l, [(12, 8)], WHITE)
    out = finish(l)
    if state == "struck":
        for (x, y) in [(1, 6), (22, 5), (2, 3), (21, 2)]:
            out[y, x] = (*TAN[:3], 255)
    return out


def banner(colour, f):
    """A camp banner on a spear-pole: red (BRICK over MAROON) for the Warchief, black for the Overlord."""
    l = lay(16, 32)
    rect(l, 2, 2, 4, 31, BARK)
    rect(l, 2, 2, 3, 31, LEATHER)
    px(l, [(2, 1), (3, 0), (3, 1)], IRON)
    cloth = (MAROON, BRICK, EMBER) if colour == "red" else (INK, DEEP, SLATE)
    sway = [0, 1, 2, 1][f]
    for y in range(4, 20):
        w = 10 - max(0, (y - 14)) // 2
        off = int(round(math.sin((y + f * 3) * 0.5) * 0.8)) + (sway if y > 12 else 0)
        for x in range(4, 4 + w):
            c = cloth[1]
            if x == 4 + w - 1 or y == 4:
                c = cloth[0]
            if (x + y + f) % 7 == 0:
                c = cloth[2]
            xx = min(15, x + off)
            l[y, xx] = c
    # tattered tail
    for x in range(5, 12, 2):
        px(l, [(min(15, x + sway), 20 + (x % 3))], cloth[0])
    # the camp's mark: a tusked skull in bone
    sk = BARK if colour == "red" else TAN
    for (x, y) in [(8, 8), (9, 8), (10, 8), (7, 9), (11, 9), (8, 10), (10, 10), (8, 12), (10, 12), (9, 11)]:
        px(l, [(min(15, x + (sway if y > 12 else 0)), y)], sk if colour == "red" else (FAIR if (x + y) % 2 else TAN))
    px(l, [(8, 9), (10, 9)], INK)
    return finish(l)


# ------------------------------------------------------------------ Grusk in the ice
def grusk_ice(state):
    """His own idle frame (facing down) sealed in a block of ice: frozen, cracking, then the ice in pieces at his
    feet. Same 128x128 frame and pivot as boss/grusk_idle, so it is drawn where he will wake."""
    man = json.loads((style.SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"]
    info = man["boss/grusk_idle"]
    fw, fh = info["frame"]
    body = pixel.load(style.SPRITES / "boss/grusk_idle.png")[0:fh, 0:fw].copy()
    out = canvas(fw, fh)
    m = body[..., 3] > 0
    ys, xs = np.nonzero(m)
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max())
    pal = {tuple(c[:3]): c for c in (INK, DEEP, SLATE, STEEL, ICE, RIME, WHITE)}
    if state != "thawed":
        # the troll seen through the ice: his own pixels pushed to the cold ramp by brightness
        rgb = body[..., :3].astype(int)
        lum = (rgb * np.array([3, 6, 1])).sum(-1) / 10
        ramp = [DEEP, SLATE, STEEL, ICE, RIME]
        idx = np.clip((lum / 255.0 * len(ramp) + 0.3).astype(int), 0, len(ramp) - 1)
        tinted = np.zeros_like(body)
        for i, c in enumerate(ramp):
            sel = m & (idx == i)
            tinted[sel] = (*c[:3], 255)
        # the block: a faceted slab a little larger than him
        bx0, bx1, by0, by1 = x0 - 6, x1 + 6, y0 - 8, y1 + 2
        block = polygon = pixel.polygon_mask(fw, fh, [(bx0 + 4, by0), (bx1 - 6, by0 + 2), (bx1, by0 + 14), (bx1 - 2, by1),
                                                      (bx0 + 3, by1), (bx0, by0 + 18)], ss=2)
        out[block] = (*ICE[:3], 255)
        inner = pixel.polygon_mask(fw, fh, [(bx0 + 7, by0 + 4), (bx1 - 8, by0 + 6), (bx1 - 4, by0 + 15), (bx1 - 5, by1 - 3),
                                            (bx0 + 6, by1 - 3), (bx0 + 4, by0 + 19)], ss=2)
        out[inner] = (*RIME[:3], 255)
        out[m] = tinted[m]
        # facets and glints over him: the ice is in front
        for k in range(6):
            yy = by0 + 6 + k * (by1 - by0) // 6
            xx = bx0 + 5 + (k * 7) % max(1, (bx1 - bx0 - 10))
            for t in range(5):
                if 0 <= yy - t < fh and 0 <= xx + t < fw and block[yy - t, xx + t]:
                    out[yy - t, xx + t] = (*WHITE[:3], 255)
        edge = block & ~pixel.shift(block, 1, 0) | block & ~pixel.shift(block, -1, 0) | \
            block & ~pixel.shift(block, 0, 1) | block & ~pixel.shift(block, 0, -1)
        out[edge] = (*FROST[:3], 255)                       # the cold rim (cold: Frost is allowed)
        out[by1 - 1:by1 + 1, bx0 + 2:bx1 - 1][block[by1 - 1:by1 + 1, bx0 + 2:bx1 - 1]] = (*STEEL[:3], 255)
        if state == "cracking":
            rng = np.random.default_rng(4471)
            for _ in range(7):
                x, y = int(rng.integers(bx0 + 6, bx1 - 6)), int(rng.integers(by0 + 4, by1 - 16))
                for _s in range(18):
                    for dx in (0, 1):
                        if 0 <= x + dx < fw and block[y, x + dx]:
                            out[y, x + dx] = (*(INK if dx == 0 else WHITE)[:3], 255)
                    x += int(rng.integers(-1, 2))
                    y += 1
                    if not (0 <= x < fw and 0 <= y < fh):
                        break
            # meltwater at his feet
            out[by1 + 1, bx0 + 4:bx1 - 4] = (*ICE[:3], 255)
        out = pixel.outline(out, INK)
    else:
        out[m] = body[m]
        # the block in pieces round his feet
        rng = np.random.default_rng(9311)
        for _ in range(14):
            cx = int(rng.integers(x0 - 10, x1 + 10))
            cy = int(rng.integers(y1 - 10, y1 + 4))
            r = int(rng.integers(2, 5))
            sh = ellipse_mask(fw, fh, cx, cy, r, r * 0.7)
            sh &= ~m
            out[sh] = (*RIME[:3], 255)
            out[sh & ~pixel.shift(sh, 1, 1)] = (*ICE[:3], 255)
        out = pixel.outline(out, INK)
    return out, tuple(info["pivot"])


# ------------------------------------------------------------------ the client's index of devices.json kinds
DEVICES_ART = {
    "brazier": {"sheet": "tiles/rimehollow_brazier", "states": {"lit": [0, 1], "unlit": 2, "spent": 2}},
    "font": {"sheet": "tiles/sanguine_bastion_chapel_font", "states": {"still": 0, "used": 1}, "event": "event:device:font"},
    "lodestone": {"sheet": "tiles/iron_barrow_lodestone", "states": {"idle": 0, "hum": [1, 2]}, "event": "event:hum"},
    "basin": {"sheet": "tiles/device_quicksilver_basin", "states": {"dry": 0, "filled": [1, 2]},
              "event": "event:rite:quicksilver_draught"},
    "anvil": {"sheet": "tiles/device_drop_hammer", "states": {"raised": 0, "warning": [1, 2], "falling": 3, "struck": 4,
                                                               "chained": 5}, "event": "event:anvil"},
    "lamp_rack": {"sheet": "tiles/verdigris_shaft_lamp_rack", "states": {"full": 0, "empty": 1}},
    "oil_keg": {"sheet": "tiles/device_oil_keg", "states": {"full": 0, "drawing": 1, "empty": 2}, "event": "event:lamp:filled"},
    "lamp": {"sheet": "tiles/device_miner_lamp", "states": {"lit": [0, 1], "shut": 2, "out": 3},
             "note": "carried: drawn at the delver's hand (the light itself is the dark layer's)"},
    "cracked_wall": {"sheet": "tiles/verdigris_shaft_cracked_wall", "states": {"cracked": 0, "broken": 1}},
    "lift_cage": {"sheet": "tiles/device_lift_cage", "states": {"still": 0}},
    "war_drum": {"sheet": "tiles/device_war_drum", "states": {"still": 0, "struck": 1, "broken": 2}, "event": "event:drum"},
    "camp_banner": {"sheet": "tiles/device_camp_banner_red", "black": "tiles/device_camp_banner_black",
                    "states": {"flying": [0, 1, 2, 3]}, "note": "black when the Overlord answers"},
    "lantern": {"sheet": "fx/morrowgrim_lantern", "states": {"lit": "loop"}},
    "anchor": {"sheet": "tiles/device_anchor", "states": {"whole": 0, "cracked": 1, "shattered": 2}},
    "stele": {"sheet": "tiles/device_stele", "states": {"idle": 0, "glow": [1, 2], "offered": 3}, "event": "event:stele"},
    "grusk_ice": {"sheet": "tiles/rimehollow_grusk_ice", "states": {"frozen": 0, "cracking": 1, "thawed": 2},
                  "note": "the variant's tell: drawn at Grusk's place from 90 ticks before the seal"},
}


def build() -> None:
    STRIPS.clear()
    put("device_drop_hammer", [drop_hammer(s) for s in ("raised", "warn_0", "warn_1", "falling", "struck", "chained")],
        ["raised", "warn_0", "warn_1", "falling", "struck", "chained"], fps=8, solid=(28, 10), kind="hazard",
        note="the Anvil Rite: the hammer falls every 300 ticks after a 36-tick warning (warn frames), "
             "52 blunt on the anvil tile; chained in a sealed rift")
    put("device_quicksilver_basin", [basin(s) for s in ("dry", "filled_0", "filled_1")], ["dry", "filled_0", "filled_1"],
        fps=3, note="the Quicksilver Draught: a 45-tick channel; dry in a sealed rift")
    put("device_oil_keg", [keg(s) for s in ("full", "drawing", "empty")], ["full", "drawing", "empty"],
        note="a 30-tick refill within 24 px", solid=(12, 4))
    put("device_miner_lamp", [lamp(s) for s in ("lit_0", "lit_1", "shut", "out")], ["lit_0", "lit_1", "shut", "out"],
        fps=6, pivot=(4, 1), note="held at the hand: pivot at the bail")
    put("device_lift_cage", [lift_cage()], ["still"], solid=(32, 32), note="the Foreman's lift cage, solid")
    put("device_stele", [stele(s) for s in ("idle", "glow_0", "glow_1", "offered")], ["idle", "glow_0", "glow_1", "offered"],
        fps=4, solid=(16, 6), note="the Cartographer's Stele: an offering laid with a 30-tick Interact within 24 px")
    put("device_anchor", [anchor(s) for s in ("whole", "cracked", "shattered")], ["whole", "cracked", "shattered"],
        solid=(10, 4), note="Old Hollowmaw's anchor: shelters within 12 px on the far side; shatters after its second Inhale")
    put("device_war_drum", [drum(s) for s in ("still", "struck", "broken")], ["still", "struck", "broken"], fps=2,
        solid=(16, 6), note="a war-drum, 120 health; break all three within 2,700 ticks")
    put("device_camp_banner_red", [banner("red", f) for f in range(4)], [f"flap_{f}" for f in range(4)], fps=4, loop=True,
        solid=(4, 2), note="the war camp's banner")
    put("device_camp_banner_black", [banner("black", f) for f in range(4)], [f"flap_{f}" for f in range(4)], fps=4,
        loop=True, solid=(4, 2), note="the black banner: the Overlord answers this Bell")
    ice = [grusk_ice(s) for s in ("frozen", "cracking", "thawed")]
    put("rimehollow_grusk_ice", [i[0] for i in ice], ["frozen", "cracking", "thawed"], pivot=ice[0][1],
        note="Grusk in the ice, seen from the door 90 ticks before the seal")

    fam = style.Family("fam_devices_m4")
    for name, s in STRIPS.items():
        img = style.strip(s["frames"])
        fh, fw = s["frames"][0].shape[:2]
        extra = {"frame_names": s["names"], "kind": s["kind"], "note": s["note"]}
        if s["solid"]:
            extra["solid_footprint_px"] = list(s["solid"])
        fam.sheet(img, "tiles", name, (fw, fh), len(s["frames"]), fps=s["fps"], loop=s["loop"],
                  pivot=s["pivot"] or (fw // 2, fh - 1), extra=extra)
    fam.write()
    doc = {"about": "Every devices.json kind (C7 M4) and the sheet that draws it, with the frame of each state "
                    "(python tools/art/fam_devices_m4.py). A list is a loop; 'event' is its map_m4.json effect.",
           "devices": DEVICES_ART}
    (style.SPRITES / "devices.json").write_text(json.dumps(doc, indent=1, sort_keys=True) + "\n", encoding="utf-8",
                                                newline="\n")
    print(contact())


def contact() -> str:
    """Each device at 3x on its rift's floor and at 1x beside a delver."""
    man = json.loads((style.SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"]
    vw, vh = man["delver/human_vanguard_idle"]["frame"]
    delver = pixel.load(style.SPRITES / "delver/human_vanguard_idle.png")[0:vh, 0:vw].copy()
    a = delver[..., 3]
    delver[..., 3] = np.where((a == style.HAIR_ALPHA) | (a == style.CLOTH_ALPHA), 255, a)
    floors = {"device_drop_hammer": "iron_barrow", "device_quicksilver_basin": "iron_barrow", "device_oil_keg": "verdigris_shaft",
              "device_miner_lamp": "verdigris_shaft", "device_lift_cage": "verdigris_shaft", "device_stele": "lantern_caves",
              "device_anchor": "lantern_caves", "device_war_drum": "shale_waste", "device_camp_banner_red": "shale_waste",
              "device_camp_banner_black": "shale_waste", "rimehollow_grusk_ice": "rimehollow"}
    sh = Sheet("devices_m4", width=1500)
    for name, s in STRIPS.items():
        fh, fw = s["frames"][0].shape[:2]
        atlas = pixel.load(style.SPRITES / f"tiles/{floors[name]}_atlas.png")
        tile = atlas[0:16, 0:16]
        sh.title(f"{name}  {fw}x{fh}: " + ", ".join(s["names"]))
        for f, nm in zip(s["frames"], s["names"]):
            bg = np.tile(tile, ((fh + 23) // 16, (fw + 23) // 16, 1))[:fh + 8, :fw + 8].copy()
            style.stamp(bg, f, 4, 4)
            sh.add(bg, nm, k=3 if fw <= 48 else 2)
        # 1x beside a delver, feet aligned
        hh = max(fh, vh) + 8
        ww = fw + vw + 24
        row = np.tile(tile, ((hh + 15) // 16, (ww + 15) // 16, 1))[:hh, :ww].copy()
        piv = s["pivot"][1] if s["pivot"] else fh - 1
        foot = hh - 4
        style.stamp(row, s["frames"][0], 4, foot - piv)
        style.stamp(row, delver, fw + 16, foot - man["delver/human_vanguard_idle"]["pivot"][1])
        sh.add(row, "1x beside a delver", k=1)
        sh.add(row, "2x", k=2)
        sh.newline()
    return sh.save()


if __name__ == "__main__":
    build()
