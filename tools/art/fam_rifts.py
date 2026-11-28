"""Rift tilesets: one 8 x 5 atlas for each rift other than the Rimehollow (8 atlases) plus signature props and hazards.

    python tools/art/build_all.py fam_rifts          # all 8
    python tools/art/fam_rifts.py gilded_ruin        # from tools/art, just one

Same cell names and layout as tiles.py (see tilekit.py); the JSON beside each atlas says what the four prop cells are
and lists the prop strips. Contact sheets: tools/art/sheets/<key>.png.

Keys: echo_bastion (Bastion of Echoes, F5), sanguine_bastion (F1), burning_court (F9), gilded_ruin (F4),
iron_barrow (F1), pale_sanctum (F3), verdigris_shaft (F1), winter_court (F8).
"""

from __future__ import annotations

import math
import sys

import numpy as np

import pixel
import style
import tilekit as K
from fam_floors import lay, line, px, post, with_layer
from pixel import canvas, ellipse_mask, outline, polygon_mask, rng, shift
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON, PINE, RIME,
                   SHADOW, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)
from tilekit import (T, anim, ell, finish, floor_rgba, one, poly, prisms, stamp_layer, states, stone_up, theme, vol,
                     bones, chest, gear, flame_rgba)

REGISTRY: dict = {}


def reg(fn):
    REGISTRY[fn.__name__] = fn
    return fn


def arcs(l, cx, cy, radii, col, dirn=1):
    yy, xx = np.mgrid[0:l.shape[0], 0:l.shape[1]]
    d = np.hypot(xx + 0.5 - cx, yy + 0.5 - cy)
    for r in radii:
        m = (np.abs(d - r) < 0.6) & ((xx + 0.5 - cx) * dirn > 0)
        l[m] = col


# =================================================================== Bastion of Echoes
@reg
def echo_bastion():
    EC = (DEEP, SLATE, STEEL, ICE)

    def d0(th, seed):  # echo rings in the floor
        img = floor_rgba(th, seed)
        yy, xx = np.mgrid[0:T, 0:T]
        d = np.hypot(xx - 7.5, yy - 7.5)
        for r in (2.6, 5.0, 7.4):
            m = np.abs(d - r) < 0.55
            img[m] = SOUL_DARK
            if r < 7:
                img[m & (pixel.bayer(T, T) < 0.4)] = SOUL_LIGHT
        return img

    def d1(th, seed):  # a worn echo mark on the floor before a door
        img = floor_rgba(th, seed)
        l = lay()
        arcs(l, 3, 8, (3, 5.5, 8), SOUL_DARK)
        arcs(l, 3, 8, (3,), SOUL_LIGHT)
        l[7:9, 1:4] = SOUL_LIGHT
        return style.stamp(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        img[7:9, 4:12] = DEEP
        img[7, 4:12] = SLATE
        px(img, [(7, 7), (8, 7)], SOUL_DARK)
        return img

    def fdet(th, seed, face):  # the echo mark: three nested arcs, noticed from 24 px
        img = face.copy()
        l = lay()
        arcs(l, 4, 9, (2, 4.5, 7), SOUL_DARK)
        arcs(l, 4, 9, (2, 4.5), SOUL_LIGHT)
        l[8:10, 2:5] = SOUL_LIGHT
        return style.stamp(img, l)

    def c_shards(th):
        return prisms((DEEP, SOUL_DARK, SOUL_LIGHT, WHITE), [(4, 4, 6, 0), (12, 4, 8, 1), (8, 5, 11, 0)], base_ramp=EC)

    def c_bust(th):
        l = lay()
        l[10:14, 4:12] = SLATE
        l[10, 4:12] = STEEL
        l[13, 4:12] = DEEP
        ell(l, 8, 6, 3.2, 3.8, (DEEP, SLATE, STEEL))
        l[9:11, 5:11] = SLATE
        return finish(l)

    def c_fork(th):
        l = lay()
        l[9:14, 7:9] = IRON
        l[2:9, 5:6] = STEEL
        l[2:9, 10:11] = STEEL
        l[8, 5:11] = STEEL
        l[2:4, 5] = ICE
        l[2:4, 10] = ICE
        px(l, [(3, 4), (12, 4), (2, 6), (13, 6)], SOUL_LIGHT)
        l[13, 5:11] = DEEP
        return finish(l)

    def c_dust(th):
        l = lay()
        ell(l, 8, 12, 6, 2.4, (DEEP, SLATE, STEEL))
        ell(l, 6, 10.5, 3, 1.6, (DEEP, SLATE, STEEL))
        px(l, [(10, 11), (5, 10)], ICE)
        return finish(l)

    def mark(f):
        l = lay()
        l[2:14, 9:14] = DEEP
        arcs(l, 7, 8, (2.5, 5, 7.5), SOUL_DARK if f == 0 else SOUL_LIGHT)
        arcs(l, 7, 8, (2.5,), SOUL_LIGHT if f == 0 else WHITE)
        l[7:9, 4:8] = SOUL_LIGHT if f == 0 else WHITE
        return finish(l, shadow=False)

    def sentinel(f):
        l = lay(16, 24)
        l[17:21, 3:13] = SLATE
        l[17, 3:13] = STEEL
        l[20, 3:13] = DEEP
        body = polygon_mask(16, 24, [(5, 18), (4, 8), (6, 3), (10, 3), (12, 8), (11, 18)], ss=4)
        vol(l, body, (DEEP, SLATE, STEEL))
        if f:
            px(l, [(6, 8), (9, 8)], SOUL_LIGHT)
            l[10, 6:10] = INK
            px(l, [(6, 10), (9, 10)], SOUL_DARK)
        return finish(l)

    def gold_chest(o):
        return finish(chest(body=(BARK, LEATHER, TAN), trim=(LEATHER, FLAME, FAIR), open_=o, lockc=FAIR))

    def echo_flame(f, tell):
        l = lay(16, 24)
        for y in range(15, 22):
            l[y, 4:12] = STEEL
            l[y, 4:6] = ICE
            l[y, 10:12] = SLATE
        l[21, 2:14] = SLATE
        bowl = polygon_mask(16, 24, [(1.5, 12), (14.5, 12), (12, 17), (4, 17)], ss=4)
        l[bowl] = IRON
        l[bowl & (np.mgrid[0:24, 0:16][1] >= 8)] = SLATE
        l[12, 2:14] = RIME
        l[ellipse_mask(16, 24, 8, 12, 5.8, 1.9)] = MAROON if not tell else DEEP
        base = finish(l)
        fl = K.flame_rgba(16, 11, f * 2, 4, 3.0)
        if tell:
            m = fl[..., 3] > 0
            fl[m] = ICE
            fl[m & shift(m, 1, 1) & shift(m, -1, 0)] = RIME
        layer = canvas(16, 24)
        layer[2:13, :] = fl
        return style.stamp(base, outline(layer, INK))

    th = theme(key="echo_bastion", label="Bastion of Echoes", region="Bastion of Echoes", where="Floor 5 rift, the chamber maze",
               seed=510000, fstyle="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0], fw=[.08, .72, .17, .03, 0],
               floor=[INK, DEEP, SLATE, SOUL_DARK, SOUL_LIGHT], fkinds=["plain", "pebbles", "crack", "patchy"],
               top=[INK, INK, DEEP, SLATE], tstyle="slab", face=[INK, DEEP, SLATE, STEEL], lip=STEEL, wstyle="slab",
               rock=EC, gate=("slab", (STEEL, SLATE, DEEP)), frame=(STEEL, SLATE, DEEP), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_shards, "crystal_5": c_bust, "spike": c_fork, "pebbles": c_dust},
               labels={"crystal_3": "echo_shards", "crystal_5": "blank_bust", "spike": "tuning_fork", "pebbles": "dust",
                       "floor_detail_0": "echo_rings", "floor_detail_1": "worn_echo_mark", "wall_face_detail": "echo_mark",
                       "wall_top_detail": "inlay"},
               room="open")
    strips = {"echo_mark": anim([mark(0), mark(1)], fps=2, names=["dim", "bright"], note="marks the true door of a chamber on the route; noticed from 24 px"),
              "blank_sentinel": states([sentinel(0), sentinel(1)], ["blank", "woken"], kind="hazard", note="Resonance: one more Blank Idol sentinel per stack", solid=(10, 6)),
              "golden_chest": states([gold_chest(False), gold_chest(True)], ["closed", "open"], note="the rare golden chest, in the dead end farthest from the route"),
              "echo_flame": anim([echo_flame(0, False), echo_flame(1, False), echo_flame(0, True), echo_flame(1, True)], fps=6,
                                 names=["lit_0", "lit_1", "hollow_echo_0", "hollow_echo_1"], note="entry brazier; pale frames when a Hollow Echo hunts the maze", solid=(12, 8))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 6, 3), ("spike", 9, 3), ("echo_mark:1", 4, 2), ("blank_sentinel:1", 5, 6), ("golden_chest:0", 9, 6),
            ("echo_flame:0", 2, 6), ("floor_detail_0", 7, 4), ("floor_detail_1", 3, 5), ("pebbles", 10, 7)]
    return th, strips, spec


# =================================================================== Sanguine Bastion
@reg
def sanguine_bastion():
    BL = (INK, MAROON, BRICK, EMBER)

    def d0(th, seed):  # old blood
        img = floor_rgba(th, seed)
        l = lay()
        ell(l, 7, 8, 4.0, 3.0, (INK, MAROON, BRICK))
        for (x, y) in [(12, 5), (3, 12), (11, 12), (13, 9)]:
            l[y, x] = BRICK
            l[y, x + 1 if x < 15 else x] = MAROON
        l[7:9, 6:8] = BRICK
        return style.stamp(img, l)

    def d1(th, seed):  # weeds in the cracks
        img = floor_rgba(th, seed)
        l = lay()
        for (x, y) in [(3, 6), (11, 11), (7, 3)]:
            px(l, [(x, y), (x - 1, y - 1), (x + 1, y - 1), (x, y - 2)], GOBLIN)
            px(l, [(x, y - 1)], PINE)
        crack = canvas(T, T)
        line(crack, 1, 4, 14, 10, MAROON)
        return style.stamp(style.stamp(img, crack), l)

    def tdet(th, seed, top):
        img = top.copy()
        for x in range(0, 16, 4):
            img[3:6, x:x + 2] = INK
            img[3, x:x + 2] = BRICK
        px(img, [(6, 11), (7, 11), (6, 12)], BRICK)
        return img

    def fdet(th, seed, face):  # a ragged banner
        img = face.copy()
        l = lay()
        l[3:14, 4:12] = BRICK
        l[3:14, 4] = EMBER
        l[3:5, 4:12] = MAROON
        for x in range(4, 12, 2):
            l[13, x:x + 1] = 0
            l[12, x] = MAROON
        l[3, 3:13] = IRON
        px(l, [(7, 7), (8, 7), (7, 8), (8, 8), (7, 9), (6, 9), (9, 9)], INK)
        return style.stamp(img, l)

    def c_coffin(th):
        l = lay()
        poly(l, [(3, 6), (13, 6), (14, 9), (12, 14), (4, 14), (2, 9)], BARK)
        poly(l, [(3, 6), (13, 6), (14, 9), (8, 9), (2, 9)], LEATHER)
        l[7:13, 7:9] = MAROON
        l[9, 5:11] = MAROON
        l[13, 4:12] = INK
        return finish(l)

    def c_candles(th):
        l = lay()
        l[12:14, 4:12] = IRON
        l[12, 4:12] = RIME
        l[6:12, 7:9] = IRON
        l[7, 3:13] = IRON
        for x in (3, 7, 11):
            l[5:7, x:x + 2] = FAIR
        l = finish(l)
        for x in (3, 7, 11):
            px(l, [(x, 3), (x, 4)], FLAME)
            px(l, [(x, 3)], LANTERN)
        return l

    def c_statue(th):
        l = lay()
        l[11:14, 4:12] = SLATE
        l[11, 4:12] = STEEL
        l[6:11, 6:10] = STEEL
        l[6:11, 6:7] = ICE
        ell(l, 8, 4.5, 2.2, 2.2, (SLATE, STEEL, ICE))
        for (x, y) in [(8, 3), (9, 4)]:
            l[y, x] = 0
        l[7, 3:6] = STEEL
        return finish(l)

    def c_bones(th):
        return finish(bones(tone=(SLATE, ICE, RIME, WHITE), seed=21))

    def well(f):
        l = lay(16, 24)
        l[10:20, 2:14] = SLATE
        l[10:20, 2:4] = STEEL
        l[10:20, 12:14] = DEEP
        ell(l, 8, 12, 6.2, 2.8, (DEEP, STEEL, ICE))
        l[ellipse_mask(16, 24, 8, 12, 4.4, 1.6)] = INK if not f else DEEP
        if f:
            px(l, [(6, 12), (9, 12)], ICE)
        for x in (3, 12):
            l[3:11, x:x + 2] = BARK
        l[2:4, 2:14] = BARK
        l[2, 2:14] = LEATHER
        l[4:9, 8] = BARK
        l[9, 7:10] = IRON
        return finish(l)

    def font(f):
        l = lay()
        l[9:14, 5:11] = SLATE
        l[9:14, 5:7] = STEEL
        l[13, 4:12] = DEEP
        ell(l, 8, 8, 5.4, 2.6, (SLATE, STEEL, ICE))
        l[ellipse_mask(T, T, 8, 8, 3.8, 1.4)] = DEEP
        px(l, [(7, 8), (9, 8)] if f == 0 else [(6, 8), (10, 8), (8, 7)], RIME)
        return finish(l)

    def banner(f):
        l = lay(16, 32)
        l[2:30, 3:5] = BARK
        l[2:30, 3] = LEATHER
        l[1, 3:5] = IRON
        for x in range(5, 14):
            dy = int(round(math.sin((x + f * 2) * 0.8) * 1.2))
            l[3 + dy:15 + dy, x] = BRICK
            l[3 + dy, x] = EMBER
            l[14 + dy, x] = MAROON
            if x % 2:
                l[15 + dy, x] = MAROON
        px(l, [(9, 8), (10, 8), (9, 9)], INK)
        l[28:31, 1:7] = SLATE
        return finish(l)

    th = theme(key="sanguine_bastion", label="Sanguine Bastion", region="Sanguine Bastion", where="Floor 1 rift, the ruined keep",
               seed=520000, fstyle="flag", fcell=7.0, seam=0.75, floor=[DEEP, SLATE, STEEL, STEEL, ICE], fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, MAROON, MAROON, BRICK], tstyle="brick", face=[INK, MAROON, BRICK, FAIR], lip=FAIR, wstyle="brick",
               rock=(INK, DEEP, SLATE, STEEL), gate=("bars", (IRON, SLATE, DEEP)), frame=(STEEL, SLATE, MAROON), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_coffin, "crystal_5": c_candles, "spike": c_statue, "pebbles": c_bones},
               labels={"crystal_3": "coffin", "crystal_5": "candelabra", "spike": "headless_statue", "pebbles": "bones",
                       "floor_detail_0": "old_blood", "floor_detail_1": "weedy_crack", "wall_face_detail": "ragged_banner",
                       "wall_top_detail": "crenel_gaps"},
               portal=(SOUL_DARK, SOUL_LIGHT), room="hall")
    strips = {"bailey_well": states([well(0), well(1)], ["still", "ripple"], note="the bailey well: a 30-tick channel removes 5 curse stacks, once per delver", solid=(12, 8)),
              "chapel_font": states([font(0), font(1)], ["still", "ripple"], note="the chapel font: removes 5 curse stacks, once per delver", solid=(10, 5)),
              "keep_banner": anim([banner(i) for i in range(4)], fps=4, names=[f"flap_{i}" for i in range(4)], note="tattered keep banner, 16x32", solid=(6, 4))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 6, 3), ("spike", 9, 3), ("bailey_well:0", 4, 6), ("chapel_font:1", 8, 6), ("keep_banner:1", 10, 6),
            ("floor_detail_0", 7, 4), ("pebbles", 2, 7), ("floor_detail_1", 6, 7)]
    return th, strips, spec


# =================================================================== Burning Court
@reg
def burning_court():
    HT = (INK, MAROON, BRICK, EMBER)

    def d0(th, seed):  # glowing grate
        img = floor_rgba(th, seed)
        img[3:13, 3:13] = INK
        for x in range(4, 13, 3):
            img[3:13, x] = MAROON
        for y in range(5, 13, 3):
            img[y, 3:13] = MAROON
        px(img, [(5, 6), (8, 9), (10, 5)], EMBER)
        img[3, 3:13] = BRICK
        return img

    def d1(th, seed):  # ember cracks
        img = floor_rgba(th, seed)
        g = rng(seed)
        x, y = 0, 6
        for _ in range(20):
            img[y % T, x % T] = MAROON
            if _ % 3 == 0:
                img[y % T, x % T] = EMBER
            x += 1
            y += int(g.choice([0, 0, 1, -1]))
        return img

    def tdet(th, seed, top):
        img = top.copy()
        for (x, y) in [(3, 4), (4, 4), (9, 9), (10, 9), (12, 5)]:
            img[y, x] = EMBER
        px(img, [(3, 4), (10, 9)], FLAME)
        return img

    def fdet(th, seed, face):  # a furnace mouth: an arched opening, fire inside (a real light source)
        img = face.copy()
        l = lay()
        l[5:14, 3:13] = INK
        l[4, 5:11] = INK
        l[6:14, 4:12] = MAROON
        for x in range(5, 11):
            h = 3 + (x * 5) % 4
            l[14 - h:14, x] = EMBER
            l[14 - h + 1:14, x] = FLAME if x % 2 else EMBER
        l[11:14, 6:10] = FLAME
        l[12:14, 7:9] = LANTERN
        img = style.stamp(img, l)
        img[3, 2:14] = IRON
        return img

    def c_coals(th):
        l = lay()
        for (cx, cy, rx, ry) in [(5, 11, 3.4, 2.2), (11, 11, 3.2, 2.0), (8, 8, 3.0, 2.2)]:
            K.rock(l, cx, cy, rx, ry, (INK, MAROON, BRICK, EMBER))
        px(l, [(5, 11), (10, 10), (8, 8), (12, 12)], EMBER)
        px(l, [(8, 8)], FLAME)
        return finish(l)

    def c_pillar(th):  # pillar with a carved eye
        l = lay()
        l[3:14, 4:12] = BRICK
        l[3:14, 4:6] = EMBER
        l[3:14, 10:12] = MAROON
        l[2:4, 3:13] = EMBER
        l[13:15, 3:13] = MAROON
        l[7:10, 5:11] = INK
        l[8, 6:10] = FLAME
        l[8, 7:9] = LANTERN
        return finish(l)

    def c_spike(th):
        l = lay()
        poly(l, [(4, 14), (6, 7), (8, 1), (11, 7), (12, 14)], BRICK)
        poly(l, [(4, 14), (6, 7), (8, 1), (8.5, 8), (8, 14)], EMBER)
        poly(l, [(9.5, 8), (12, 14), (10, 14)], MAROON)
        l[13, 5:12] = MAROON
        return finish(l)

    def c_ash(th):
        l = lay()
        ell(l, 8, 11, 6.5, 3.0, (INK, DEEP, SLATE))
        ell(l, 6, 9, 3.0, 1.8, (INK, DEEP, SLATE))
        px(l, [(11, 10), (4, 12)], EMBER)
        return finish(l)

    def lit(f):
        img = canvas(T, T, EMBER)
        yy, xx = np.mgrid[0:T, 0:T]
        v = np.sin((xx * 2 + yy) / T * 2 * np.pi + f * np.pi / 2) + 0.7 * np.sin((yy * 2 - xx) / T * 2 * np.pi - f * np.pi / 2)
        img[v > 0.3] = FLAME
        img[v > 1.4] = LANTERN
        img[v < -0.7] = BRICK
        img[(xx % 8 == 0) | (yy % 8 == 0)] = MAROON
        return img

    def warn(f):
        img = canvas(T, T, DEEP)
        yy, xx = np.mgrid[0:T, 0:T]
        img[(xx % 8 == 0) | (yy % 8 == 0)] = INK
        m = pixel.bayer(T, T) < (0.25 + 0.25 * f)
        img[m & (xx % 8 != 0) & (yy % 8 != 0)] = MAROON
        px(img, [(3, 3), (11, 11), (11, 4)], BRICK)
        return img

    def eye(st):
        l = lay()
        l[4:13, 2:14] = BRICK
        l[4:13, 2:4] = EMBER
        l[4, 2:14] = EMBER
        l[12, 2:14] = MAROON
        e = ellipse_mask(T, T, 8, 8.5, 5.0, 2.8)
        if st == 0:
            l[e] = FAIR
            l[ellipse_mask(T, T, 8, 8.5, 2.2, 2.2)] = EMBER
            l[8:10, 7:9] = INK
        elif st == 1:
            l[e] = MAROON
            l[8:9, 3:13] = INK
            l[9, 4:12] = BRICK
        else:
            l[e] = FAIR
            l[ellipse_mask(T, T, 8, 8.5, 2.2, 2.2)] = FLAME
            l[8:10, 7:9] = INK
            px(l, [(2, 3), (13, 3), (8, 2)], FLAME)
        return finish(l)

    th = theme(key="burning_court", label="Burning Court", region="The Burning Court", where="Floor 9 rift, the furnace palace",
               seed=530000, fstyle="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0], fw=[.10, .70, .17, .03, 0],
               floor=[INK, DEEP, MAROON, BRICK, EMBER], fkinds=["plain", "pebbles", "crack", "patchy"],
               top=[INK, INK, MAROON, BRICK], tstyle="brick", face=[INK, MAROON, BRICK, EMBER], lip=FLAME, wstyle="slab",
               rock=HT, gate=("bars", (EMBER, BRICK, MAROON)), frame=(FLAME, EMBER, BRICK), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_coals, "crystal_5": c_pillar, "spike": c_spike, "pebbles": c_ash},
               labels={"crystal_3": "coal_heap", "crystal_5": "eye_pillar", "spike": "furnace_spike", "pebbles": "ash",
                       "floor_detail_0": "glowing_grate", "floor_detail_1": "ember_cracks", "wall_face_detail": "furnace_mouth",
                       "wall_top_detail": "embers"},
               room="hall")
    strips = {"tide_lit": anim([lit(i) for i in range(4)], fps=4, names=[f"burn_{i}" for i in range(4)], kind="hazard",
                               note="the lit half of the cinder tide: Scorch +4 per tick; overlay floor tile, 8 px cell seams"),
              "tide_warning": anim([warn(0), warn(1)], fps=6, names=["glow_0", "glow_1"], kind="hazard",
                                   note="the dark half during the 45-tick warning before the swap"),
              "seven_eyes": states([eye(0), eye(1), eye(2)], ["open", "shuttered", "watching"], note="carved eyes; shuttering one (60-tick channel) adds 30 ticks to the tide period", solid=(12, 8))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 6, 3), ("spike", 9, 3), ("tide_lit:0", 3, 5), ("tide_lit:1", 4, 5), ("tide_lit:2", 3, 6), ("tide_lit:3", 4, 6),
            ("tide_warning:1", 5, 5), ("tide_warning:0", 5, 6), ("seven_eyes:0", 8, 6), ("pebbles", 10, 7), ("floor_detail_0", 8, 4)]
    return th, strips, spec


# =================================================================== Gilded Ruin
@reg
def gilded_ruin():
    GD = (BARK, LEATHER, TAN, FAIR)

    def d0(th, seed):  # gilt inlay lines
        img = floor_rgba(th, seed)
        img[7:9, :] = BARK
        img[7, :] = TAN
        for x in range(2, 16, 5):
            img[7:9, x:x + 2] = FLAME
        img[5:11, 7:9] = BARK
        img[5, 7:9] = TAN
        return img

    def d1(th, seed):  # a split slab with gilt flaking
        img = floor_rgba(th, seed)
        line(img, 2, 2, 12, 13, INK)
        line(img, 3, 2, 13, 13, MAROON)
        px(img, [(5, 8), (9, 6), (11, 11), (4, 4)], FLAME)
        px(img, [(9, 6)], FAIR)
        return img

    def tdet(th, seed, top):
        img = top.copy()
        for (x, y) in [(3, 3), (10, 5), (6, 10), (12, 12)]:
            img[y:y + 2, x:x + 2] = TAN
            img[y, x] = FLAME
        return img

    def fdet(th, seed, face):  # gilt moulding and a sunburst
        img = face.copy()
        img[5, 1:15] = FLAME
        img[6, 1:15] = TAN
        img[12, 1:15] = TAN
        l = lay()
        ell(l, 8, 9, 2.8, 2.8, (BARK, TAN, FLAME))
        for (x0, y0, x1, y1) in [(8, 6, 8, 5), (5, 9, 4, 9), (11, 9, 12, 9)]:
            line(l, x0, y0, x1, y1, FLAME)
        return style.stamp(img, l)

    def c_gilt(th):
        l = lay()
        ell(l, 8, 11, 6.4, 3.4, (BARK, TAN, FLAME))
        ell(l, 8, 8, 4.0, 2.6, (BARK, TAN, FLAME))
        for (x, y) in [(4, 10), (7, 7), (11, 11), (9, 9)]:
            l[y, x] = FAIR
        l[7, 7] = WHITE
        return finish(l)

    def c_mirror(th):
        l = lay()
        l[2:14, 4:12] = BARK
        l[2:14, 4] = TAN
        l[3:13, 5:11] = ICE
        l[3:13, 5:7] = RIME
        l[3:6, 5:7] = WHITE
        for (x, y) in [(8, 7), (9, 10)]:
            l[y, x] = STEEL
        l[13, 4:12] = DEEP
        return finish(l)

    def c_urn(th):
        l = lay()
        body = polygon_mask(T, T, [(6, 3), (10, 3), (12, 7), (11, 12), (5, 12), (4, 7)], ss=4)
        vol(l, body, GD[:3])
        l[3:5, 5:11] = FLAME
        l[12:14, 4:12] = BARK
        l[7, 5:11] = FLAME
        px(l, [(6, 5), (6, 8)], FAIR)
        return finish(l)

    def c_coins(th):
        l = lay()
        for (cx, cy) in [(4, 11), (8, 12), (11, 10), (7, 8), (12, 13)]:
            ell(l, cx, cy, 1.8, 1.2, (BARK, TAN, FAIR))
        return finish(l)

    def pile(st):
        l = lay()
        n = (7, 3, 0)[st]
        if n == 0:
            for (x, y) in [(5, 12), (10, 13)]:
                l[y, x:x + 2] = TAN
            return finish(l)
        ell(l, 8, 11, 3 + n * 0.5, 2 + n * 0.3, (BARK, TAN, FLAME))
        if n > 3:
            ell(l, 8, 8, 4.0, 2.4, (BARK, TAN, FLAME))
        for (x, y) in [(6, 10), (9, 9), (10, 11)]:
            l[y, x] = FAIR
        return finish(l)

    def mirror(f):
        l = lay(16, 32)
        l[2:28, 3:13] = BARK
        l[2:28, 3] = TAN
        l[2:28, 12] = MAROON
        l[3:27, 4:12] = ICE
        l[3:27, 4:6] = RIME
        l[4:8, 4:6] = WHITE
        l[27:30, 2:14] = TAN
        l[1, 5:11] = FLAME
        d = 8 + 6 * f
        for k in range(5):
            y = 6 + k * 4 + f
            l[y, 6 + k % 3:8 + k % 3] = RIME if k % 2 else WHITE
        return finish(l)

    th = theme(key="gilded_ruin", label="Gilded Ruin", region="The Gilded Ruin", where="Floor 4 rift, the gold-leaf palace",
               seed=540000, fstyle="flag", fcell=7.0, seam=0.7, floor=[INK, BARK, MAROON, BRICK, TAN], fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, INK, BARK, LEATHER], tstyle="slab", face=[INK, MAROON, BARK, TAN], lip=FLAME, wstyle="slab",
               rock=GD, gate=("bars", (FLAME, TAN, BARK)), frame=(FLAME, TAN, BARK), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_gilt, "crystal_5": c_mirror, "spike": c_urn, "pebbles": c_coins},
               labels={"crystal_3": "gilt_pile", "crystal_5": "standing_mirror", "spike": "gilded_urn", "pebbles": "loose_coins",
                       "floor_detail_0": "gilt_inlay", "floor_detail_1": "flaking_slab", "wall_face_detail": "sunburst",
                       "wall_top_detail": "gilt_studs"},
               room="hall")
    strips = {"gilt_pile": states([pile(0), pile(1), pile(2)], ["full", "half", "taken"], kind="hazard",
                                  note="150 shards each; picking one up adds 1 Gilt stack (-2% move speed)"),
              "mirror": anim([mirror(0), mirror(1)], fps=2, names=["shimmer_0", "shimmer_1"], note="Mirrorwood mirror, 16x32; each delver faces a reflection here", solid=(10, 4))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 6, 3), ("spike", 9, 3), ("gilt_pile:0", 3, 6), ("gilt_pile:1", 5, 6), ("gilt_pile:2", 6, 6),
            ("mirror:0", 9, 6), ("floor_detail_0", 7, 4), ("pebbles", 2, 7), ("floor_detail_1", 8, 7)]
    return th, strips, spec


# =================================================================== Iron Barrow
@reg
def iron_barrow():
    IR = (DEEP, SLATE, STEEL, IRON)

    def d0(th, seed):  # rust stain
        img = floor_rgba(th, seed)
        l = lay()
        ell(l, 8, 8, 5.2, 3.6, (BARK, LEATHER, LEATHER))
        ell(l, 8, 8.5, 3.0, 2.0, (MAROON, BARK, LEATHER))
        px(l, [(5, 6), (11, 10), (9, 5)], TAN)
        return style.stamp(img, l)

    def d1(th, seed):  # drag marks toward a lodestone
        img = floor_rgba(th, seed)
        for k in range(3):
            line(img, 1, 4 + k * 4, 11, 4 + k * 4, DEEP)
            line(img, 2, 5 + k * 4, 12, 5 + k * 4, STEEL)
        px(img, [(13, 8), (14, 8), (14, 7), (14, 9)], IRON)
        return img

    def tdet(th, seed, top):
        img = top.copy()
        for (x, y) in [(3, 4), (11, 4), (3, 11), (11, 11)]:
            img[y:y + 2, x:x + 2] = BARK
            img[y, x] = TAN
        return img

    def fdet(th, seed, face):  # a rivet-seamed door plate with rust runs
        img = face.copy()
        for x in (4, 9):
            for y in range(5, 14):
                if (y + x) % 3 != 0:
                    img[y, x] = BARK
        px(img, [(4, 13), (9, 13)], LEATHER)
        return img

    def c_anvil(th):
        l = lay()
        l[11:14, 4:12] = SLATE
        l[11, 4:12] = STEEL
        l[8:11, 6:10] = IRON
        poly(l, [(2, 8), (14, 8), (12, 5), (4, 5)], IRON)
        l[5, 4:12] = RIME
        l[8, 2:14] = SLATE
        poly(l, [(13, 8), (15, 6), (14, 5)], IRON)
        return finish(l)

    def c_ingots(th):
        l = lay()
        for (x, y) in [(2, 11), (7, 11), (4, 8), (9, 8), (6, 5)]:
            l[y:y + 3, x:x + 5] = IRON
            l[y, x:x + 5] = RIME
            l[y + 2, x:x + 5] = SLATE
            l[y:y + 3, x + 4] = STEEL
        return finish(l)

    def c_chain(th):
        l = lay()
        pts = [(3, 12), (5, 10), (8, 9), (10, 11), (12, 9), (11, 6), (8, 5), (5, 6)]
        for (x, y) in pts:
            l[y:y + 2, x:x + 2] = IRON
            l[y, x] = RIME
        return finish(l)

    def c_slag(th):
        l = lay()
        ell(l, 8, 10, 6, 3.4, (INK, DEEP, SLATE))
        ell(l, 6, 8, 2.6, 1.8, (INK, DEEP, SLATE))
        px(l, [(10, 9), (4, 11)], EMBER)
        px(l, [(7, 8)], BARK)
        return finish(l)

    def lode(f):
        l = lay()
        K.rock(l, 8, 10, 5.8, 4.0, (DEEP, SLATE, STEEL, IRON))
        l[8:11, 5:11] = IRON
        l[8, 5:11] = RIME
        l[10, 5:11] = SLATE
        # magnetised horseshoe cap
        l[5:8, 4:7] = MAROON
        l[5:8, 9:12] = MAROON
        l[5:6, 4:7] = BRICK
        l[5:6, 9:12] = BRICK
        l[7, 4:7] = RIME
        l[7, 9:12] = RIME
        l[5, 7:9] = MAROON
        out = finish(l)
        if f:
            for k in range(f + 1):
                arcs(out, 8, 8, (6.5 + k * 1.5,), STEEL if k == 0 else IRON)
        return out

    def anvil_big(used):
        l = lay(24, 20)
        l[15:18, 6:18] = SLATE
        l[15, 6:18] = STEEL
        l[11:15, 9:15] = IRON
        poly(l, [(3, 11), (21, 11), (18, 6), (6, 6)], IRON)
        l[6, 6:18] = RIME
        l[11, 3:21] = SLATE
        poly(l, [(20, 11), (23, 8), (21, 6)], IRON)
        if not used:
            l[4:6, 10:14] = BARK
            l[2:5, 11:13] = IRON
        else:
            px(l, [(8, 5), (12, 4), (16, 5)], DEEP)
        return finish(l)

    def basin(full):
        l = lay()
        l[8:14, 2:14] = IRON
        l[8:14, 2:4] = RIME
        l[8:14, 12:14] = SLATE
        l[13, 2:14] = DEEP
        l[ellipse_mask(T, T, 8, 8.5, 5.4, 2.4)] = STEEL
        l[ellipse_mask(T, T, 8, 8.5, 4.2, 1.6)] = DEEP if not full else EMBER
        if full:
            px(l, [(7, 8), (9, 8)], FLAME)
        return finish(l)

    th = theme(key="iron_barrow", label="Iron Barrow", region="The Iron Barrow", where="Floor 1 rift, the foundry-tomb",
               seed=550000, fstyle="tile", panel=8, rivets=True, floor=[INK, DEEP, SLATE, STEEL, LEATHER], fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, INK, DEEP, MAROON], tstyle="metal", face=[INK, DEEP, BARK, LEATHER], lip=IRON, wstyle="metal",
               rock=IR, gate=("bars", (IRON, SLATE, DEEP)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_anvil, "crystal_5": c_ingots, "spike": c_chain, "pebbles": c_slag},
               labels={"crystal_3": "anvil", "crystal_5": "ingot_stack", "spike": "chain_coil", "pebbles": "slag",
                       "floor_detail_0": "rust_stain", "floor_detail_1": "drag_marks", "wall_face_detail": "rust_runs",
                       "wall_top_detail": "rusted_rivets"},
               room="hall")
    strips = {"lodestone": anim([lode(0), lode(1), lode(2)], fps=4, names=["idle", "hum_0", "hum_1"], kind="hazard",
                                note="drags every delver in the room 48 px every 450 ticks; hum frames play for the 30-tick warning", solid=(12, 8)),
              "anvil_rite": states([anvil_big(False), anvil_big(True)], ["ready", "struck"], note="the Anvil Rite: one-time, per character", solid=(20, 6)),
              "rite_basin": states([basin(False), basin(True)], ["dry", "filled"], note="the second rite; dry in a sealed rift")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 6, 3), ("spike", 9, 3), ("lodestone:1", 6, 5), ("anvil_rite:0", 2, 6), ("rite_basin:1", 9, 6),
            ("floor_detail_0", 4, 4), ("floor_detail_1", 8, 4), ("pebbles", 10, 7)]
    return th, strips, spec


# =================================================================== Pale Sanctum
@reg
def pale_sanctum():
    MB = (STEEL, IRON, ICE, RIME)

    def d0(th, seed):  # a faint Hush rune
        img = floor_rgba(th, seed)
        yy, xx = np.mgrid[0:T, 0:T]
        d = np.hypot(xx - 7.5, yy - 7.5)
        img[np.abs(d - 5.4) < 0.55] = STEEL
        img[(np.abs(d - 5.4) < 0.55) & (pixel.bayer(T, T) < 0.35)] = SOUL_DARK
        px(img, [(7, 6), (8, 6), (7, 9), (8, 9), (6, 7), (9, 8)], SOUL_DARK)
        return img

    def d1(th, seed):  # a cracked tile
        img = floor_rgba(th, seed)
        line(img, 2, 1, 7, 8, DEEP)
        line(img, 7, 8, 13, 14, DEEP)
        line(img, 7, 8, 12, 7, DEEP)
        px(img, [(3, 1), (8, 8), (14, 14)], WHITE)
        return img

    def tdet(th, seed, top):
        img = top.copy()
        img[7:9, 4:12] = DEEP
        img[5:11, 7:9] = DEEP
        img[7, 4:12] = STEEL
        return img

    def fdet(th, seed, face):  # a niche with a hooded silhouette
        img = face.copy()
        img[4:14, 4:12] = INK
        img[4, 5:11] = INK
        ell_l = lay()
        ell(ell_l, 8, 7, 2.0, 2.2, (DEEP, SLATE, STEEL))
        ell_l[8:14, 5:11] = SLATE
        ell_l[8:14, 5] = STEEL
        ell_l[8:14, 10] = DEEP
        return style.stamp(img, ell_l)

    def c_votives(th):
        l = lay()
        for (x, y, h_) in [(3, 10, 4), (7, 9, 5), (11, 10, 4), (5, 6, 3), (9, 6, 3)]:
            l[y:y + h_, x:x + 2] = RIME
            l[y, x] = WHITE
        l[13:15, 2:14] = SLATE
        l = finish(l)
        for (x, y) in [(3, 8), (7, 7), (11, 8), (5, 4), (9, 4)]:
            l[y, x] = FLAME
            l[y - 1, x] = LANTERN
        return l

    def c_angel(th):
        l = lay()
        l[11:14, 4:12] = STEEL
        l[11, 4:12] = RIME
        l[5:11, 6:10] = RIME
        l[5:11, 6] = WHITE
        l[5:11, 9] = ICE
        ell(l, 8, 3.8, 2.0, 2.0, (IRON, RIME, WHITE))
        poly(l, [(6, 6), (2, 4), (3, 9), (6, 10)], ICE)
        poly(l, [(10, 6), (14, 4), (13, 9), (10, 10)], IRON)
        return finish(l)

    def c_censer(th):
        l = lay()
        l[3:13, 7:9] = IRON
        l[12:14, 5:11] = SLATE
        ell(l, 8, 4, 3.4, 2.2, (SLATE, STEEL, ICE))
        l[3:5, 7:9] = DEEP
        px(l, [(8, 1), (7, 2)], ICE)
        return finish(l)

    def c_petals(th):
        l = lay()
        for (x, y) in [(3, 11), (6, 12), (10, 10), (12, 12), (8, 8), (5, 8), (11, 7)]:
            l[y, x:x + 2] = RIME
            l[y + 1, x + 1] = ICE
        return finish(l)

    def candle(st):
        l = lay()
        l[13:15, 5:11] = SLATE
        l[13, 5:11] = STEEL
        l[6 if st == 0 else 9:13, 7:9] = RIME
        l[6 if st == 0 else 9, 7] = WHITE
        out = finish(l)
        if st == 0:
            out[3:6, 7:9] = FLAME
            out[3, 7:9] = LANTERN
            out[4, 7] = WHITE
        else:
            px(out, [(7, 8), (8, 7)], STEEL)
        return out

    def reliquary(o):
        l = lay(16, 24)
        l[17:21, 2:14] = SLATE
        l[17, 2:14] = STEEL
        l[20, 2:14] = DEEP
        l[9:17, 3:13] = STEEL
        l[9:17, 3:5] = ICE
        l[9:17, 11:13] = SLATE
        l[7:9, 4:12] = RIME
        l[7, 4:12] = WHITE
        if o:
            l[9:16, 5:11] = INK
            l[4:7, 5:11] = STEEL
            l[4, 5:11] = RIME
            px(l, [(7, 12), (8, 13)], SOUL_LIGHT)
        else:
            l[11:15, 6:10] = DEEP
            l[12:14, 7:9] = IRON
        return finish(l)

    th = theme(key="pale_sanctum", label="Pale Sanctum", region="The Pale Sanctum", where="Floor 3 rift, the pale temple",
               seed=560000, fstyle="flag", fcell=7.0, seam=0.7, floor=[DEEP, STEEL, IRON, ICE, RIME], fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, INK, DEEP, SLATE], tstyle="slab", face=[INK, SLATE, STEEL, IRON], lip=RIME, wstyle="slab",
               rock=MB, gate=("slab", (RIME, ICE, STEEL)), frame=(WHITE, RIME, STEEL), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_votives, "crystal_5": c_angel, "spike": c_censer, "pebbles": c_petals},
               labels={"crystal_3": "votive_candles", "crystal_5": "winged_statue", "spike": "censer", "pebbles": "petals",
                       "floor_detail_0": "hush_rune", "floor_detail_1": "cracked_tile", "wall_face_detail": "statue_niche",
                       "wall_top_detail": "cross_inlay"},
               room="hall")
    strips = {"votive_candle": states([candle(0), candle(1)], ["lit", "spent"], note="the Hush: a 30-tick channel restores 15 soul power, then it is spent"),
              "reliquary": states([reliquary(False), reliquary(True)], ["sealed", "open"], note="opens for the first verified clear only", solid=(12, 6))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 6, 3), ("spike", 9, 3), ("votive_candle:0", 4, 6), ("reliquary:0", 8, 6), ("floor_detail_0", 6, 5),
            ("pebbles", 3, 7), ("floor_detail_1", 9, 7)]
    return th, strips, spec


# =================================================================== Verdigris Shaft
@reg
def verdigris_shaft():
    CU = (BRICK, EMBER, FLAME, FAIR)
    RK = (INK, DEEP, SLATE, STEEL)

    def d0(th, seed):  # copper flecks in the rock with verdigris bloom
        img = floor_rgba(th, seed)
        l = lay()
        ell(l, 8, 8, 4.6, 3.2, (PINE, GOBLIN, GOBLIN))
        px(l, [(5, 7), (8, 6), (10, 9), (7, 10)], EMBER)
        px(l, [(8, 6), (10, 9)], FLAME)
        px(l, [(6, 8), (9, 8)], VENOM)
        return style.stamp(img, l)

    def d1(th, seed):  # mine-cart rails
        img = floor_rgba(th, seed)
        for y in (6, 10):
            img[y, :] = IRON
            img[y + 1, :] = DEEP
        for x in range(1, 16, 4):
            img[4:13, x:x + 2] = BARK
            img[4, x:x + 2] = LEATHER
        for y in (6, 10):
            img[y, :] = IRON
            img[y, 0::4] = RIME
        return img

    def tdet(th, seed, top):
        img = top.copy()
        for (x, y, n) in [(2, 4, 6), (6, 10, 7)]:
            for i in range(n):
                img[y + (i % 3 == 2), x + i] = GOBLIN if i % 2 else EMBER
        return img

    def fdet(th, seed, face):  # a timber arch support
        img = face.copy()
        img[3:15, 2:5] = BARK
        img[3:15, 2] = LEATHER
        img[3:15, 11:14] = BARK
        img[3:15, 11] = LEATHER
        img[3:6, 2:14] = BARK
        img[3, 2:14] = LEATHER
        img[5, 5:11] = MAROON
        px(img, [(3, 8), (12, 10)], IRON)
        return img

    def c_ore(th):
        return prisms((BRICK, EMBER, FLAME, FAIR), [(4, 4, 6, 0), (12, 4, 8, 1), (8, 5, 11, 0)], base_ramp=RK)

    def c_keg(th):
        l = lay()
        body = ellipse_mask(T, T, 8, 9, 5.0, 5.2)
        vol(l, body, (MAROON, BARK, LEATHER))
        for y in (6, 11):
            l[y, 4:12] = IRON
        l[8:11, 6:10] = np.where(l[8:11, 6:10, 3:4] > 0, BARK, 0)
        l[3:5, 7:9] = IRON
        l[13:15, 4:12] = BARK
        return finish(l)

    def c_post(th):
        l = lay()
        l[2:14, 3:5] = BARK
        l[2:14, 11:13] = BARK
        l[2:14, 3] = LEATHER
        l[2:14, 11] = LEATHER
        l[2:5, 2:14] = BARK
        l[2, 2:14] = LEATHER
        l[13, 2:14] = MAROON
        return finish(l)

    def c_chips(th):
        l = lay()
        for (x, y) in [(3, 11), (6, 12), (10, 10), (12, 12), (8, 8)]:
            l[y, x:x + 2] = EMBER
            l[y + 1, x + 1] = BRICK
        px(l, [(6, 12)], FLAME)
        px(l, [(10, 10), (4, 9)], GOBLIN)
        return finish(l)

    def lamp_rack(n):
        l = lay()
        l[3:5, 2:14] = BARK
        l[3, 2:14] = LEATHER
        l[3:13, 2:4] = BARK
        l[3:13, 12:14] = BARK
        for i in range(3 if n else 0):
            x = 4 + i * 3
            l[6:11, x:x + 2] = IRON
            l[5, x:x + 2] = RIME
            l[7:9, x:x + 2] = FLAME
        l[12:14, 2:14] = MAROON
        return finish(l)

    def cart(st):
        l = lay(24, 16)
        poly(l, [(3, 5), (21, 5), (19, 12), (5, 12)], IRON)
        poly(l, [(3, 5), (21, 5), (20, 7), (4, 7)], RIME)
        l[11:13, 5:19] = SLATE
        for x in (6, 16):
            ell(l, x, 13, 2.2, 2.2, (DEEP, SLATE, STEEL))
        if st:
            for (x, y) in [(7, 3), (10, 2), (13, 3), (16, 2), (11, 4)]:
                ell(l, x, y + 1, 2.0, 1.5, (BRICK, EMBER, FLAME))
        return finish(l)

    def crack(st):
        img = K.face_raw(th_v, 9)
        if st == 0:
            line(img, 8, 3, 7, 6, INK)
            line(img, 7, 6, 9, 9, INK)
            line(img, 9, 9, 8, 13, INK)
            px(img, [(9, 5), (6, 8), (10, 11)], STEEL)
        else:
            img[4:14, 4:12] = INK
            img[4:6, 4:12] = DEEP
            px(img, [(5, 13), (9, 13), (11, 12), (7, 12)], SLATE)
            img[13, 4:12] = DEEP
        return img

    th_v = theme(key="verdigris_shaft", label="Verdigris Shaft", region="The Verdigris Shaft", where="Floor 1 rift, the copper mine",
                 seed=570000, fstyle="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0], fw=[.06, .48, .28, .12, .06],
                 floor=[DEEP, SLATE, STEEL, PINE, GOBLIN], fkinds=["plain", "pebbles", "crack", "patchy"],
                 top=[INK, INK, DEEP, SLATE], tstyle="strata", face=[INK, DEEP, SLATE, PINE], lip=GOBLIN, wstyle="strata",
                 rock=RK, gate=("planks", (LEATHER, BARK, MAROON)), frame=(LEATHER, BARK, MAROON), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
                 cellprops={"crystal_3": c_ore, "crystal_5": c_keg, "spike": c_post, "pebbles": c_chips},
                 labels={"crystal_3": "copper_ore", "crystal_5": "oil_keg", "spike": "timber_frame", "pebbles": "ore_chips",
                         "floor_detail_0": "verdigris_bloom", "floor_detail_1": "cart_rails", "wall_face_detail": "timber_arch",
                         "wall_top_detail": "ore_veins"},
                 room="cave")
    strips = {"lamp_rack": states([lamp_rack(1), lamp_rack(0)], ["full", "empty"], note="the rack in the adit: one miner's lamp for each delver"),
              "mine_cart": states([cart(0), cart(1)], ["empty", "loaded"], note="mine cart, 24x16", solid=(20, 6)),
              "cracked_wall": states([crack(0), crack(1)], ["cracked", "broken"], note="replaces a wall_face cell: the seam that leads to the side tunnel; breaks after 60 damage (blunt counts double)")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 3), ("spike", 9, 3), ("lamp_rack:0", 7, 3), ("mine_cart:1", 3, 5), ("pebbles", 9, 6),
            ("floor_detail_0", 6, 5), ("floor_detail_1", 4, 7)]
    return th_v, strips, spec


# =================================================================== Winter Court
@reg
def winter_court():
    WI = (DEEP, SLATE, STEEL, ICE)

    def d0(th, seed):  # frost bloom
        img = floor_rgba(th, seed)
        for a in range(8):
            ca, sa = math.cos(a * math.pi / 4), math.sin(a * math.pi / 4)
            for r in range(1, 6 if a % 2 == 0 else 4):
                img[int(round(7.5 + r * sa)), int(round(7.5 + r * ca))] = RIME if r < 4 else ICE
        img[7:9, 7:9] = WHITE
        return img

    def d1(th, seed):  # court carpet in the court colours
        img = floor_rgba(th, seed)
        img[:, 4:12] = SOUL_DARK
        img[:, 5:11] = DEEP
        img[:, 4] = ICE
        img[:, 11] = ICE
        for y in range(1, 16, 4):
            img[y:y + 2, 7:9] = SOUL_LIGHT
        return img

    def tdet(th, seed, top):
        img = top.copy()
        f = pixel.fbm(T, T, [8, 4], [1.0, 0.6], seed + 7)
        m = f > 0.7
        img[m] = STEEL
        img[m & ~shift(m, 1, 1)] = RIME
        return img

    def fdet(th, seed, face):  # a purple court banner with icicles
        img = face.copy()
        l = lay()
        l[3:13, 5:11] = SOUL_DARK
        l[3:13, 5] = SOUL_LIGHT
        l[3:5, 5:11] = DEEP
        l[12, 5:11] = 0
        for x in (5, 7, 9):
            l[12, x] = SOUL_DARK
        px(l, [(8, 7), (7, 8), (9, 8), (8, 9)], ICE)
        img = style.stamp(img, l)
        for (x, ln) in [(2, 4), (13, 5)]:
            for i in range(ln):
                img[3 + i, x] = RIME if i < ln - 1 else WHITE
        return img

    def c_cluster(th):
        return prisms((STEEL, ICE, RIME, WHITE), [(3, 4, 6, 0), (12, 4, 9, 1), (8, 5, 12, 0)], base_ramp=WI)

    def c_knight(th):  # frozen knight statue
        l = lay()
        l[12:14, 4:12] = SLATE
        l[12, 4:12] = STEEL
        l[7:12, 5:11] = STEEL
        l[7:12, 5:7] = ICE
        l[7:12, 9:11] = SLATE
        ell(l, 8, 5, 2.4, 2.4, (SLATE, STEEL, ICE))
        l[4:6, 7:9] = DEEP
        l[2:4, 7:9] = ICE
        l[8:13, 11:13] = IRON
        l[3:9, 12] = RIME
        px(l, [(6, 8), (8, 9)], WHITE)
        return finish(l)

    def c_spire(th):
        l = lay()
        poly(l, [(4, 14), (6, 7), (8, 1), (11, 7), (12, 14)], ICE)
        poly(l, [(4, 14), (6, 7), (8, 1), (8.5, 8), (8, 14)], RIME)
        poly(l, [(9.5, 8), (12, 14), (10, 14), (9, 10)], STEEL)
        l[13, 5:12] = STEEL
        px(l, [(7, 6), (7, 9)], WHITE)
        return finish(l)

    def c_snow(th):
        l = lay()
        ell(l, 8, 11, 7, 3.4, (STEEL, RIME, WHITE))
        ell(l, 5, 9, 3.4, 2.4, (STEEL, RIME, WHITE))
        px(l, [(4, 8), (10, 10)], WHITE)
        return finish(l)

    def altar(st, hue):
        l = lay(16, 24)
        l[17:21, 2:14] = SLATE
        l[17, 2:14] = STEEL
        l[20, 2:14] = DEEP
        l[9:17, 4:12] = STEEL
        l[9:17, 4:6] = ICE
        l[9:17, 10:12] = SLATE
        l[7:9, 3:13] = ICE
        l[7, 3:13] = RIME
        if st == 2:  # broken
            l[2:9, 3:13] = 0
            l[7:9, 3:13] = 0
            l[8, 4:7] = ICE
            l[8, 10:12] = STEEL
            l[9:12, 6:10] = DEEP
            px(l, [(5, 6), (11, 7), (7, 5)], ICE)
        else:
            mark = (SOUL_DARK, SOUL_LIGHT)[hue]
            l[11:15, 6:10] = DEEP
            px(l, [(7, 12), (8, 13)], mark)
            if st == 1:
                l[0:7, 7:9] = WHITE
                l[0:7, 7] = RIME
                px(l, [(6, 9), (9, 9)], WHITE)
        return finish(l)

    def lantern(f):
        l = lay(16, 24)
        l[1:3, 6:10] = IRON
        l[3:6, 7:9] = IRON
        body = polygon_mask(16, 24, [(4, 7), (12, 7), (13, 17), (3, 17)], ss=4)
        vol(l, body, (BARK, IRON, RIME))
        l[8:16, 5:11] = DEEP
        l[7, 3:13] = IRON
        l[17:19, 3:13] = IRON
        out = finish(l)
        out[9:15, 6:10] = FLAME
        out[10:14, 7:9] = LANTERN
        out[11:13, 7:9] = WHITE
        out[9, 6 + f % 2] = EMBER
        return out

    th = theme(key="winter_court", label="Winter Court", region="The Winter Court", where="Floor 8 rift, the frozen palace",
               seed=580000, fstyle="flag", fcell=7.0, seam=0.75, floor=[DEEP, SLATE, STEEL, ICE, RIME], fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, INK, DEEP, SLATE], tstyle="slab", face=[INK, DEEP, SLATE, STEEL], lip=RIME, wstyle="slab",
               rock=WI, gate=("bars", (ICE, STEEL, SLATE)), frame=(SOUL_LIGHT, SOUL_DARK, DEEP), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_cluster, "crystal_5": c_knight, "spike": c_spire, "pebbles": c_snow},
               labels={"crystal_3": "ice_cluster", "crystal_5": "frozen_knight", "spike": "ice_spire", "pebbles": "snow_drift",
                       "floor_detail_0": "frost_bloom", "floor_detail_1": "court_carpet", "wall_face_detail": "court_banner",
                       "wall_top_detail": "frost_cap"},
               room="hall")
    strips = {"altar_north": states([altar(0, 0), altar(1, 0), altar(2, 0)], ["dormant", "marked", "broken"], note="Court Summons altar; marked by a beam during the Lull", solid=(12, 6)),
              "altar_west": states([altar(0, 1), altar(1, 1), altar(2, 1)], ["dormant", "marked", "broken"], note="Wither altar", solid=(12, 6)),
              "altar_east": states([altar(0, 0), altar(1, 0), altar(2, 0)], ["dormant", "marked", "broken"], note="Last Winter altar", solid=(12, 6)),
              "court_lantern": anim([lantern(0), lantern(1)], fps=5, names=["lit_0", "lit_1"], note="the single lantern: warms everything within 64 px; set down it is a fixed fire")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 3), ("spike", 9, 3), ("altar_north:1", 3, 6), ("altar_west:0", 6, 6), ("court_lantern:0", 9, 6),
            ("floor_detail_1", 5, 4), ("floor_detail_0", 8, 4), ("pebbles", 2, 7)]
    return th, strips, spec


# =================================================================== build
def build_one(fam, name):
    th, strips, spec = REGISTRY[name]()
    cells = K.build_cells(th)
    K.write_atlas(fam, th, cells, strips)
    return K.contact(th, cells, strips, spec)


def build(only=None) -> None:
    import json
    fam = style.Family("fam_rifts")
    for n in (only or list(REGISTRY)):
        print(n, build_one(fam, n))
    frag = style.MANIFESTS / "fam_rifts.json"
    if only and frag.exists():
        old = json.loads(frag.read_text(encoding="utf-8"))
        old.update(fam.entries)
        fam.entries = old
    fam.write()


if __name__ == "__main__":
    build(sys.argv[1:] or None)
