"""Floors 2 to 10 and B1: one 8 x 5 atlas per floor region (18 regions) plus each region's signature props and hazards.

    python tools/art/build_all.py fam_floors              # all 18
    python tools/art/fam_floors.py kennel_wilds sump      # just these (from tools/art)

Output (game/assets/sprites/tiles/), the atlas key is the region:
    <key>_atlas.png + .json      40 tiles of 16x16, 8 x 5, the cell names and layout of lantern_caves_atlas
    <key>_<prop>.png             prop strips: signature props and hazards (frame size in the manifest)

The JSON beside each atlas says what the four prop cells (crystal_3, crystal_5, spike, pebbles) are in that
region, lists the prop strips, and marks hazards. Contact sheets: tools/art/sheets/<key>.png.

Regions (18): floor 2 kennel_wilds barrowfields shale_waste sump; floor 3 long_roads hagwood; floor 4 the_stair;
floor 5 scorch_gorge ashfall_range slagmere; floor 6 saltdeep; floor 7 gloomwold rimerock engine_ruins;
floor 8 first_light; floor 9 star_cairns; floor 10 last_door; floor B1 undercroft.
Not separate: the Shelf Coast (Floor 7) uses the saltdeep atlas, Rime Gorge (Floor 5) uses the rimerock atlas,
and the Salt, Ash and Thorn roads (Floor 3) share long_roads, which carries all three in its details and props.
"""

from __future__ import annotations

import math
import sys

import numpy as np

import pixel
import style
import tilekit as K
from pixel import canvas, ellipse_mask, outline, polygon_mask, rng, shift
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON, PINE, RIME,
                   SHADOW, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)
from tilekit import (T, anim, ell, finish, floor_rgba, mound, one, poly, prisms, stamp_layer, states, stone_up, theme, vol,
                     bones, tree_dead, blob_bush, mushroom, chest, gear, flame_at)

REGISTRY: dict = {}


def reg(fn):
    REGISTRY[fn.__name__] = fn
    return fn


def lay(w=T, h=T):
    return canvas(w, h)


def px(img, pts, col):
    for (x, y) in pts:
        if 0 <= y < img.shape[0] and 0 <= x < img.shape[1]:
            img[y, x] = col
    return img


def line(img, x0, y0, x1, y1, col):
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(n + 1):
        x = round(x0 + (x1 - x0) * i / n)
        y = round(y0 + (y1 - y0) * i / n)
        if 0 <= y < img.shape[0] and 0 <= x < img.shape[1]:
            img[y, x] = col
    return img


def with_layer(base, layer):
    return stamp_layer(base, layer)


def paw(img, x, y, col):
    px(img, [(x, y + 1), (x + 1, y), (x + 3, y), (x + 4, y + 1), (x + 1, y + 2), (x + 2, y + 2), (x + 3, y + 2), (x + 2, y + 3)], col)


def post(layer, x, y0, y1, ramp, w=2):
    layer[y0:y1, x:x + w] = ramp[1]
    layer[y0:y1, x] = ramp[2]
    layer[y0:y1, x + w - 1] = ramp[0]


def horn_shape(layer, ramp, bell_left=True):
    m = polygon_mask(T, T, [(2, 7), (5, 4), (12, 5), (13, 7), (12, 9), (5, 9)], ss=4)
    vol(layer, m, ramp)
    layer[6:8, 2:4] = INK
    return layer


# =================================================================== FLOOR 2
@reg
def kennel_wilds():
    EARTH = (MAROON, BARK, LEATHER, TAN)

    def d0(th, seed):
        img = floor_rgba(th, seed)
        for (x, y) in [(1, 2), (8, 5), (3, 9), (10, 11)]:
            paw(img, x, y, BARK)
        return img

    def d1(th, seed):
        img = floor_rgba(th, seed)
        for k in range(3):
            line(img, 2 + k * 4, 1, 6 + k * 4, 14, MAROON)
            line(img, 3 + k * 4, 1, 7 + k * 4, 14, TAN) if k == 1 else None
        return img

    def tdet(th, seed, top):
        img = top.copy()
        for x in range(T):
            img[6, x] = TAN if x % 2 else LEATHER
            img[7, x] = BARK
            img[8, x] = MAROON if x % 4 == 1 else img[8, x]
        px(img, [(3, 5), (11, 9), (7, 9)], FAIR)
        return img

    def fdet(th, seed, face):
        img = face.copy()
        l = lay()
        m = ellipse_mask(T, T, 6.5, 8.5, 3.4, 2.9)
        vol(l, m, (SLATE, ICE, RIME))
        l[10:12, 5:9] = STEEL
        px(l, [(5, 8), (8, 8)], INK)
        px(l, [(6, 11), (8, 11)], DEEP)
        line(l, 2, 5, 4, 7, TAN)
        line(l, 10, 5, 8, 7, TAN)
        img = with_layer(img, l)
        for k in range(3):
            line(img, 11 + k, 4, 12 + k, 12, MAROON)
        return img

    def c_bone(th):
        return finish(bones(seed=4))

    def c_post(th):
        l = lay()
        post(l, 7, 3, 14, EARTH)
        l[4:6, 5:10] = TAN
        l[5, 6:9] = BARK
        for i, (x, y) in enumerate([(5, 6), (4, 8), (5, 10), (4, 12), (6, 13)]):
            l[y, x] = IRON if i % 2 == 0 else SLATE
        l[12:14, 9:11] = LEATHER
        return finish(l)

    def c_stake(th):
        l = lay()
        m = polygon_mask(T, T, [(4.5, 14), (5.5, 6), (8, 1), (10.5, 6), (11.5, 14)], ss=4)
        vol(l, m, EARTH)
        l[13, 5:12] = EARTH[0]
        l[7:14, 8] = EARTH[2] if False else l[7:14, 8]
        return finish(l)

    def c_hay(th):
        l = lay()
        for i, x in enumerate(range(3, 14, 2)):
            ht = 5 + (i * 3) % 5
            lean = -1 if i % 2 else 1
            for y in range(ht):
                xx = x + (lean if y > ht // 2 else 0)
                l[14 - y, xx] = TAN if y < ht - 1 else FAIR
        l[13:15, 2:14] = np.where(l[13:15, 2:14, 3:4] > 0, l[13:15, 2:14], np.array(LEATHER, np.uint8))
        l[14, 2:14] = BARK
        return finish(l)

    def horn_frames():
        fr = []
        for st in range(3):
            l = lay()
            post(l, 12, 4, 14, EARTH)
            horn_shape(l, (TAN, FAIR, RIME))
            l[7:9, 11:13] = BARK
            l[14, 2:12] = TAN if st == 0 else l[14, 2:12]
            if st == 0:
                px(l, [(4, 14), (7, 14), (10, 14)], LEATHER)
            if st:
                for k in range(2 + st):
                    arc_x = 1 - k
                    px(l, [(max(0, 1 - k * 1) , 6 - k), (max(0, 1 - k), 7), (max(0, 1 - k), 8 + k)], WHITE if k == 0 else RIME)
            fr.append(finish(l))
        return fr

    th = theme(key="kennel_wilds", label="Kennel Wilds", region="The Kennel Wilds", where="Floor 2, east", seed=21000,
               fstyle="grass", floor=[MAROON, BARK, LEATHER, TAN, FAIR], fw=[.04, .70, .23, .03, 0], tuft=6.5, tuft_lv=2,
               fkinds=["plain", "pebbles", "crack", "patchy"],
               top=[MAROON, BARK, LEATHER, TAN], tstyle="plank", face=[INK, MAROON, BARK, LEATHER], lip=TAN, wstyle="plank",
               rock=EARTH, gate=("planks", (TAN, LEATHER, BARK)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_bone, "crystal_5": c_post, "spike": c_stake, "pebbles": c_hay},
               labels={"crystal_3": "bone_pile", "crystal_5": "kennel_post", "spike": "stake", "pebbles": "dry_grass",
                       "floor_detail_0": "pawprints", "floor_detail_1": "claw_marks", "wall_face_detail": "skull_trophy",
                       "wall_top_detail": "lashing"},
               room="hall")
    strips = {"kennel_horn": states(horn_frames(), ["armed", "sounding_0", "sounding_1"], kind="hazard",
                                    note="alarm trap: a tripwire along the floor; sounding frames play when it is crossed")}
    spec = [("crystal_5", 2, 3), ("crystal_3", 6, 4), ("kennel_horn", 8, 3), ("crystal_3", 10, 7), ("pebbles", 3, 6),
            ("spike", 5, 7), ("floor_detail_0", 8, 6), ("floor_detail_1", 1, 4), ("doorway_closed", 3, 2)]
    return th, strips, spec


@reg
def barrowfields():
    TURF = (INK, DEEP, PINE, SLATE)
    GRAVE = (DEEP, SLATE, STEEL, ICE)

    def rune(layer_or_img, cx, cy, frame):
        pass

    def d0(th, seed):
        img = floor_rgba(th, seed)
        yy, xx = np.mgrid[0:T, 0:T]
        d = np.hypot(xx - 7.5, yy - 7.5)
        ring = (d >= 5.0) & (d < 6.3)
        img[ring] = SOUL_DARK
        img[ring & (pixel.bayer(T, T) < 0.5)] = SOUL_LIGHT
        px(img, [(7, 4), (8, 4), (7, 5), (8, 11), (7, 11), (8, 10), (5, 7), (5, 8), (6, 8), (10, 7), (11, 8), (10, 8)], SOUL_LIGHT)
        px(img, [(7, 7), (8, 8)], SOUL_DARK)
        return img

    def d1(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        line(l, 3, 11, 10, 8, BARK)
        line(l, 4, 9, 11, 12, BARK)
        px(l, [(3, 11), (4, 9), (11, 12), (10, 8)], LEATHER)
        return with_layer(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        l = lay()
        stone_ = ell(l, 8, 8, 4.5, 3.5, (DEEP, SLATE, STEEL))
        px(l, [(6, 7), (7, 7)], ICE)
        return with_layer(img, l)

    def fdet(th, seed, face):
        img = face.copy()
        l = lay()
        l[4:13, 4:12] = DEEP
        l[4:13, 4] = SLATE
        l[13, 3:13] = SLATE
        px(l, [(4, 4), (11, 4)], 0 * np.array([0, 0, 0, 0]))
        img = with_layer(img, l)
        px(img, [(7, 6), (8, 6), (7, 7), (8, 8), (6, 9), (9, 9), (7, 10), (8, 10)], SOUL_LIGHT)
        img[8, 6:8] = SOUL_DARK
        return img

    def c_grave(th):
        l = stone_up(GRAVE, 4, 12, 3, 14, "round", mark="cross")
        px(l, [(3, 14), (4, 14), (11, 14), (12, 14)], PINE)
        return finish(l)

    def c_menhirs(th):
        l = lay()
        s1 = stone_up(GRAVE, 2, 6, 6, 14, "point")
        s2 = stone_up(GRAVE, 6, 11, 2, 14, "flat", mark="rune")
        s3 = stone_up(GRAVE, 11, 14, 8, 14, "round")
        out = finish(s1)
        for s in (s3, s2):
            out = style.stamp(out, outline(s, INK))
        return out

    def c_sapling(th):
        return finish(tree_dead(ramp=(INK, DEEP, SLATE, STEEL)))

    def c_skull(th):
        return finish(bones(tone=(SLATE, ICE, RIME, WHITE), seed=9))

    def rune_frames():
        fr = []
        for f in range(4):
            l = lay()
            yy, xx = np.mgrid[0:T, 0:T]
            d = np.hypot(xx - 7.5, yy - 7.5)
            ring = (d >= 5.4) & (d < 6.8)
            l[ring] = SOUL_DARK
            if f % 2:
                l[ring & (pixel.bayer(T, T) < 0.5)] = SOUL_LIGHT
            core = [(7, 4), (8, 4), (7, 5), (8, 11), (7, 11), (8, 10), (5, 7), (5, 8), (6, 8), (10, 7), (11, 8), (10, 8)]
            px(l, core, SOUL_LIGHT if f in (1, 2) else SOUL_DARK)
            l[7:9, 7:9] = WHITE if f == 2 else SOUL_LIGHT if f else SOUL_DARK
            fr.append(l)
        return fr

    def bchest(open_):
        l = chest(body=(DEEP, SLATE, STEEL), trim=(SOUL_DARK, SOUL_LIGHT, RIME), open_=open_, lockc=SOUL_LIGHT)
        return finish(l)

    th = theme(key="barrowfields", label="Barrowfields", region="The Barrowfields", where="Floor 2, west", seed=22000,
               fstyle="grass", floor=[INK, DEEP, PINE, SLATE, STEEL], fw=[.10, .70, .20, 0, 0], tuft=6.5, tuft_lv=2,
               top=[INK, DEEP, PINE, GOBLIN], tstyle="hedge", face=[INK, DEEP, SLATE, STEEL], lip=GOBLIN, wstyle="slab",
               rock=GRAVE, gate=("slab", (STEEL, SLATE, DEEP)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_grave, "crystal_5": c_menhirs, "spike": c_sapling, "pebbles": c_skull},
               labels={"crystal_3": "gravestone", "crystal_5": "barrow_stones", "spike": "dead_sapling", "pebbles": "bones",
                       "floor_detail_0": "curse_rune", "floor_detail_1": "scratched_earth", "wall_face_detail": "rune_slab",
                       "wall_top_detail": "cairn_stone"},
               room="open")
    strips = {"curse_rune": anim(rune_frames(), fps=4, names=[f"pulse_{i}" for i in range(4)], kind="hazard",
                                 note="curse rune: floor glyph; code draws the telegraph, this is the carved sigil"),
              "barrow_chest": states([bchest(False), bchest(True)], ["closed", "open"], kind="prop",
                                     note="cursed barrow chest: +5 curse stacks, double shards")}
    spec = [("crystal_3", 2, 3), ("crystal_3", 4, 3), ("crystal_5", 9, 3), ("spike", 2, 6), ("pebbles", 6, 6), ("floor_detail_0", 7, 4),
            ("barrow_chest", 10, 6), ("curse_rune:1", 4, 7), ("crystal_3", 8, 7), ("doorway_open", 5, 2)]
    return th, strips, spec


@reg
def shale_waste():
    SH = (DEEP, SLATE, STEEL, IRON)

    def d0(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        m = ellipse_mask(T, T, 8, 8.5, 5.6, 3.6)
        l[m] = INK
        l[ellipse_mask(T, T, 8, 8.5, 4.4, 2.6)] = DEEP
        l[ellipse_mask(T, T, 8, 9.5, 2.6, 1.4)] = INK
        px(l, [(2, 10), (13, 7), (3, 5), (12, 11), (6, 13)], IRON)
        px(l, [(2, 9), (13, 6), (4, 5)], SLATE)
        # crumbled lip, lit on the top-left
        out = style.stamp(img.copy(), l)
        px(out, [(4, 6), (5, 5), (6, 5), (7, 5)], ICE)
        px(out, [(11, 11), (10, 12), (9, 12)], DEEP)
        return out

    def d1(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        for (x, y, w_) in [(2, 3, 6), (7, 8, 7), (1, 12, 5)]:
            l[y, x:x + w_] = SLATE
            l[y + 1, x + 1:x + w_] = STEEL
            l[y + 1, x] = DEEP
        return with_layer(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        l = lay()
        prisms_l = tiles_cryst(l)
        return img

    def tiles_cryst(l):
        return l

    def tdet2(th, seed, top):
        img = top.copy()
        for y in (4, 9, 13):
            img[y, 2:14] = IRON
            img[y + 1, 3:12] = DEEP if y < 13 else img[y + 1, 3:12]
        return img

    def fdet(th, seed, face):
        img = face.copy()
        # a drilled warding glyph from the orc camps: three notches over a bar
        l = lay()
        l[5:7, 3:13] = DEEP
        l[7, 3:13] = IRON
        for x in (4, 8, 11):
            l[9:12, x] = DEEP
            l[12, x] = IRON
        return with_layer(img, l)

    def c_slabs(th):
        l = lay()
        for (x0, x1, y, c) in [(2, 14, 12, 0), (3, 13, 9, 1), (4, 11, 6, 2)]:
            l[y:y + 3, x0:x1] = SH[1 + (c == 1)]
            l[y, x0:x1] = SH[3] if c != 1 else IRON
            l[y + 2, x0:x1] = SH[0]
        return finish(l)

    def c_spire(th):
        return prisms((DEEP, SLATE, STEEL, ICE), [(4, 4, 7, 0), (12, 4, 9, 1), (8, 5, 12, 0)], base_ramp=SH)

    def c_cairn(th):
        l = lay()
        for (cx, cy, rx, ry) in [(8, 12.2, 5.6, 2.0), (8, 9.2, 4.3, 1.8), (8, 6.4, 3.0, 1.6), (8, 4.2, 1.6, 1.2)]:
            K.rock(l, cx, cy, rx, ry, SH)
        return finish(l)

    def c_chips(th):
        l = lay()
        for (x, y) in [(3, 11), (6, 12), (10, 10), (12, 12), (8, 8), (5, 8)]:
            l[y, x:x + 2] = IRON
            l[y + 1, x + 1] = SLATE
        return finish(l)

    def tent():
        l = lay(32, 24)
        poly(l, [(2, 22), (16, 3), (30, 22)], LEATHER)
        poly(l, [(2, 22), (16, 3), (16, 22)], TAN)
        poly(l, [(16, 3), (30, 22), (16, 22)], BARK)
        l[21:23, 2:30] = BARK
        # hide stitching and a bone ridge pole
        for y in range(6, 22, 3):
            l[y, 16] = MAROON
        poly(l, [(13, 22), (16, 13), (19, 22)], INK)
        poly(l, [(14, 22), (16, 15), (18, 22)], MAROON)
        l[2:4, 15:18] = RIME
        l[3, 14] = WHITE
        px(l, [(7, 16), (24, 17)], GOBLIN)
        return finish(l)

    def drum(hit):
        l = lay(24, 24)
        h = 4 if hit else 3
        yb = 20
        l[yb - 8:yb, 5:19] = LEATHER
        l[yb - 8:yb, 5] = TAN
        l[yb - 8:yb, 18] = BARK
        for x in (8, 11, 14):
            line(l, x, yb - 8, x + 2, yb, BARK)
        ell(l, 12, yb - 8, 7, 2.6, (BARK, FAIR, RIME))
        ell(l, 12, yb - 8, 5, 1.6, (LEATHER, TAN, FAIR))
        l[yb - 1, 5:19] = BARK
        for (x, y) in [(6, yb - 7), (17, yb - 7)]:
            l[y, x] = IRON
        for k in (-1, 1):
            line(l, 12 + k * 5, yb, 12 + k * 7, yb + 2, BARK)
        if hit:
            px(l, [(2, 5), (21, 5), (3, 8), (20, 8), (12, 1)], RIME)
            px(l, [(1, 6), (22, 6), (12, 0)], WHITE)
        # drumsticks
        line(l, 9, 5 if not hit else 7, 11, 8 if not hit else 10, TAN)
        return finish(l)

    def burrow(st):
        l = lay(32, 16)
        base = [(16, 9, 12, 4.4), (16, 9, 9.5, 3.4), (16, 9.5, 7, 2.4)]
        K.rock(l, 16, 9.5, 12.5 if st else 9, 4.6 if st else 3.6, (DEEP, SLATE, STEEL, IRON)) if st != 0 else K.rock(l, 16, 9.5, 8, 3.2, (DEEP, SLATE, STEEL, IRON))
        hole = ellipse_mask(32, 16, 16, 9.5, 7 if st != 0 else 4, 2.8 if st != 0 else 1.6)
        l[hole] = INK
        if st == 1:
            px(l, [(5, 5), (27, 6), (8, 12), (23, 13), (3, 9), (29, 10)], IRON)
            px(l, [(7, 3), (24, 4)], STEEL)
        if st == 2:
            px(l, [(12, 5), (20, 5), (16, 3)], RIME)
            l[hole & (np.mgrid[0:16, 0:32][0] > 9)] = DEEP
        return finish(l, shadow=False)

    th = theme(key="shale_waste", label="Shale Waste", region="The Shale Waste", where="Floor 2, south", seed=23000,
               fstyle="flag", fcell=5.5, seam=0.75, floor=[DEEP, SLATE, STEEL, IRON, ICE], spark=TAN,
               fkinds=["plain", "speck", "crack", "pebbles"],
               top=[INK, DEEP, SLATE, STEEL], tstyle="strata", face=[INK, DEEP, SLATE, STEEL], lip=IRON, wstyle="strata",
               rock=SH, gate=("slab", (IRON, STEEL, SLATE)), d0=d0, d1=d1, tdet=tdet2, fdet=fdet,
               cellprops={"crystal_3": c_slabs, "crystal_5": c_spire, "spike": c_cairn, "pebbles": c_chips},
               labels={"crystal_3": "shale_slabs", "crystal_5": "shale_spires", "spike": "cairn_stack", "pebbles": "shale_chips",
                       "floor_detail_0": "wyrm_burrow_scar", "floor_detail_1": "shale_ledges", "wall_face_detail": "ward_notches",
                       "wall_top_detail": "strata_bands"},
               room="open")
    strips = {"orc_tent": one(tent(), "tent", note="orc camp tent, 32x24, solid", solid=(28, 12)),
              "war_drum": states([drum(False), drum(True)], ["still", "struck"], note="war drum of the largest camp; strike frame on the beat", fps=2),
              "wyrm_burrow": states([burrow(0), burrow(1), burrow(2)], ["sealed", "rumbling", "open"], kind="hazard",
                                    note="Shale Wyrm burrow mouth, 32x16; the burrow line itself is a code-drawn telegraph")}
    spec = [("crystal_5", 2, 3), ("crystal_3", 5, 4), ("spike", 9, 3), ("pebbles", 3, 7), ("orc_tent", 6, 6), ("war_drum", 9, 6),
            ("wyrm_burrow", 0, 7), ("floor_detail_0", 8, 4), ("doorway_open", 10, 2)]
    return th, strips, spec


@reg
def sump():
    def d0(th, seed):
        img = floor_rgba(th, seed)
        m = ellipse_mask(T, T, 8, 8, 6.6, 5.0)
        img[m] = DEEP
        img[ellipse_mask(T, T, 8, 8, 5.4, 4.0)] = PINE
        img[ellipse_mask(T, T, 8, 8, 4.0, 2.8)] = INK
        img[ellipse_mask(T, T, 8.5, 8.5, 3.0, 1.8)] = DEEP
        px(img, [(5, 6), (6, 6), (10, 10), (9, 10)], GOBLIN)
        px(img, [(5, 6)], VENOM)
        return img

    def d1(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        for (x, y) in [(2, 4), (10, 9)]:
            ell(l, x + 2.5, y + 1.5, 3.0, 1.6, (PINE, GOBLIN, VENOM))
        l[8, 4] = 0
        return with_layer(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        for (x, y) in [(3, 4), (11, 10)]:
            px(img, [(x, y), (x + 1, y), (x, y + 1)], VENOM)
            px(img, [(x + 1, y + 1)], PINE)
        return img

    def fdet(th, seed, face):
        img = face.copy()
        l = lay()
        for (x, ln) in [(2, 7), (5, 10), (9, 8), (12, 6)]:
            for i in range(ln):
                l[3 + i, x] = GOBLIN if i % 3 else VENOM
                if i % 4 == 3:
                    l[3 + i, x + 1] = PINE
        return with_layer(img, l)

    def c_reeds(th):
        l = lay()
        for i, x in enumerate((3, 5, 7, 9, 11, 13)):
            ht = 7 + (i * 5) % 6
            for y in range(ht):
                xx = x + (1 if y > ht - 3 and i % 2 else 0)
                l[14 - y, xx] = GOBLIN if y % 3 else PINE
            l[14 - ht, x] = VENOM
            if i % 2 == 0:
                l[14 - ht - 1:14 - ht + 1, x] = TAN
                l[14 - ht, x] = LEATHER
        l[14, 2:14] = PINE
        return finish(l)

    def c_fungus(th):
        l = lay()
        ell(l, 5, 11, 3.0, 2.0, (PINE, GOBLIN, VENOM))
        ell(l, 11, 9, 3.6, 2.5, (PINE, GOBLIN, VENOM))
        ell(l, 8, 6, 2.5, 1.8, (DEEP, PINE, GOBLIN))
        px(l, [(5, 11), (10, 8), (8, 6)], WHITE)
        l[12:14, 5] = BARK
        l[11:14, 11] = BARK
        l[8:10, 8] = BARK
        return finish(l)

    def c_log(th):
        l = lay()
        l[8:12, 1:14] = BARK
        l[8, 1:14] = LEATHER
        l[11, 1:14] = MAROON
        ell(l, 13, 9.5, 1.6, 2.2, (BARK, LEATHER, TAN))
        px(l, [(4, 9), (8, 10)], MAROON)
        px(l, [(3, 7), (4, 7), (4, 6), (9, 7), (10, 7), (10, 6)], GOBLIN)
        return finish(l)

    def c_slime(th):
        l = lay()
        ell(l, 8, 11, 6.2, 3.2, (PINE, GOBLIN, VENOM))
        ell(l, 6, 8.5, 3.0, 2.4, (PINE, GOBLIN, VENOM))
        px(l, [(5, 8), (6, 8), (10, 10)], WHITE)
        return finish(l, shadow=False)

    def bog(f):
        img = canvas(T, T, DEEP)
        yy, xx = np.mgrid[0:T, 0:T]
        img[:, :] = PINE
        img[(yy + xx // 3) % 5 == 0] = DEEP
        # expanding ripple rings (shape, not brightness)
        for (cx, cy, ph) in [(5.0, 9.0, 0), (11.0, 5.0, 2)]:
            r = 1.2 + ((f + ph) % 4) * 1.5
            d = np.hypot((xx + 0.5 - cx) * 1.0, (yy + 0.5 - cy) * 1.5)
            img[(np.abs(d - r) < 0.55)] = GOBLIN if (f + ph) % 4 < 3 else PINE
        # a bubble that rises and pops
        bx, by = 11, 12 - (f % 4) * 2
        if f % 4 < 3:
            img[by:by + 3, bx:bx + 3] = DEEP
            img[by, bx + 1] = GOBLIN
            img[by + 1, bx] = GOBLIN
            img[by + 1, bx + 1] = INK
            img[by + 1, bx + 2] = GOBLIN
            img[by + 2, bx + 1] = GOBLIN
            img[by, bx] = VENOM
        else:
            img[bx - 8 + 8, bx - 1:bx + 3] = img[bx - 8 + 8, bx - 1:bx + 3]
            px(img, [(bx - 1, 3), (bx + 3, 3), (bx + 1, 2)], VENOM)
        # dark rim so it reads as a hole in the ground
        img[0, :] = INK
        img[15, :] = INK
        img[:, 0] = INK
        img[:, 15] = INK
        return img

    th = theme(key="sump", label="The Sump", region="The Sump", where="Floor 2, north", seed=24000,
               fstyle="noise", fw=[.04, .70, .22, .04, 0], floor=[DEEP, PINE, GOBLIN, GOBLIN, VENOM],
               fkinds=["plain", "pebbles", "patchy", "crack"],
               top=[INK, INK, DEEP, SLATE], tstyle="hedge", face=[INK, MAROON, BARK, LEATHER], lip=PINE, wstyle="plank",
               rock=(INK, DEEP, PINE, GOBLIN), gate=("planks", (LEATHER, BARK, MAROON)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_reeds, "crystal_5": c_fungus, "spike": c_log, "pebbles": c_slime},
               labels={"crystal_3": "reeds", "crystal_5": "bog_fungus", "spike": "drift_log", "pebbles": "slime_puddle",
                       "floor_detail_0": "bog_pool", "floor_detail_1": "lily_pads", "wall_face_detail": "hanging_moss",
                       "wall_top_detail": "spore_cluster"},
               room="yard")
    strips = {"bog_tile": anim([bog(i) for i in range(4)], fps=3, names=[f"ripple_{i}" for i in range(4)], kind="hazard",
                               note="bog tile: -30% move speed, dodge rolls cover half their distance; animated floor tile, replaces the floor cell")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 9, 4), ("spike", 5, 4), ("bog_tile:0", 4, 5), ("bog_tile:1", 5, 5), ("bog_tile:2", 4, 6), ("bog_tile:3", 5, 6),
            ("pebbles", 8, 6), ("floor_detail_0", 7, 4), ("crystal_3", 9, 6)]
    return th, strips, spec


# =================================================================== FLOOR 3
@reg
def long_roads():
    RD = (DEEP, SLATE, STEEL, ICE)

    def d0(th, seed):  # salt crust
        img = floor_rgba(th, seed)
        l = lay()
        for (cx, cy, rx, ry) in [(5, 6, 3.6, 2.4), (11, 10, 3.2, 2.2), (9, 4, 2.0, 1.4)]:
            ell(l, cx, cy, rx, ry, (STEEL, RIME, WHITE))
        px(l, [(4, 5), (10, 9)], WHITE)
        return with_layer(img, l)

    def d1(th, seed):  # thorn briar
        img = floor_rgba(th, seed)
        l = lay()
        line(l, 0, 12, 5, 9, BARK)
        line(l, 5, 9, 10, 10, BARK)
        line(l, 10, 10, 15, 5, BARK)
        line(l, 5, 9, 7, 4, BARK)
        for (x, y) in [(2, 11), (7, 9), (5, 8), (12, 9), (13, 7), (7, 5), (6, 6)]:
            l[y, x] = PINE
        px(l, [(3, 10), (9, 9), (11, 9), (6, 7)], LEATHER)
        return with_layer(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        px(img, [(3, 4), (4, 4), (9, 9), (10, 9), (10, 10), (2, 12), (13, 3)], RIME)
        px(img, [(5, 5), (6, 5), (11, 11)], PINE)
        return img

    def fdet(th, seed, face):
        img = face.copy()
        l = lay()
        for (x, y, ln) in [(2, 4, 8), (6, 4, 5), (11, 4, 9)]:
            for i in range(ln):
                l[y + i, x + (i % 3 == 2)] = PINE if i % 2 else BARK
        px(l, [(3, 8), (7, 7), (12, 9)], LEATHER)
        return with_layer(img, l)

    def c_mile(th):
        l = stone_up(RD, 4, 12, 2, 14, "flat", mark="line")
        l[2, 4:12] = ICE
        return finish(l)

    def c_salt(th):
        return prisms((STEEL, ICE, RIME, WHITE), [(3, 4, 6, 0), (12, 4, 8, 1), (8, 5, 11, 0)], base_ramp=(STEEL, ICE, RIME, WHITE))

    def c_thorn(th):
        l = blob_bush((PINE, GOBLIN, GOBLIN, VENOM))
        for (x, y) in [(2, 9), (13, 8), (8, 3), (5, 5), (11, 5), (3, 12), (12, 12)]:
            l[y, x] = BARK
            l[y - 1 if y > 4 else y + 1, x] = TAN
        return finish(l)

    def c_ash(th):
        l = lay()
        ell(l, 8, 11, 6.5, 3.2, (SLATE, STEEL, ICE))
        ell(l, 6, 9, 3.2, 2.0, (SLATE, STEEL, ICE))
        px(l, [(11, 10), (4, 12)], EMBER)
        return finish(l)

    def pit(open_):
        l = lay()
        if not open_:
            l[3:14, 2:14] = SLATE
            l[3:14, 2] = STEEL
            for y in (6, 10):
                l[y, 2:14] = STEEL
            px(l, [(4, 4), (9, 8), (12, 12), (6, 12), (11, 5)], DEEP)
            px(l, [(3, 5), (5, 11), (10, 7), (12, 10)], PINE)
            l[3, 2:14] = ICE
            l[13, 2:14] = DEEP
        else:
            l[3:14, 2:14] = INK
            l[3, 2:14] = STEEL
            l[3:6, 2] = STEEL
            for i in range(5):
                l[13, 2 + i * 3] = SLATE
            for (x, y) in [(3, 4), (12, 5), (7, 3), (2, 8), (13, 9)]:
                l[y, x] = PINE
            l[12:14, 3:13] = np.where(l[12:14, 3:13, 3:4] > 0, DEEP, 0)
            px(l, [(5, 11), (7, 12), (9, 11), (11, 12)], BARK)
            px(l, [(5, 10), (9, 10)], RIME)
        return finish(l, shadow=False, ink=True)

    def shrine(lit):
        l = lay(16, 24)
        l[17:21, 2:14] = SLATE
        l[17, 2:14] = STEEL
        l[20, 2:14] = DEEP
        l[7:17, 4:12] = STEEL
        l[7:17, 4:6] = ICE
        l[7:17, 10:12] = SLATE
        l[7, 4:12] = RIME
        l[9:13, 6:10] = DEEP
        if lit:
            l[9:13, 6:10] = MAROON
            px(l, [(7, 10), (8, 10), (7, 11), (8, 11)], FLAME)
            px(l, [(7, 9), (8, 9)], LANTERN)
            px(l, [(7, 10)], WHITE)
        else:
            px(l, [(6, 9), (9, 12)], SLATE)
        l[4:7, 6:10] = STEEL
        l[4, 7:9] = ICE
        return finish(l)

    th = theme(key="long_roads", label="Long Roads", region="The Salt, Ash and Thorn Roads", where="Floor 3, the three roads (shared atlas)",
               seed=31000, fstyle="flag", fcell=7.0, seam=0.7, floor=[DEEP, SLATE, STEEL, IRON, ICE], spark=RIME,
               fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, DEEP, SLATE, STEEL], tstyle="cobble", face=[INK, DEEP, SLATE, STEEL], lip=ICE, wstyle="masonry",
               rock=RD, gate=("bars", (IRON, SLATE, DEEP)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_mile, "crystal_5": c_salt, "spike": c_thorn, "pebbles": c_ash},
               labels={"crystal_3": "milestone", "crystal_5": "salt_crystals", "spike": "thorn_bush", "pebbles": "ash_heap",
                       "floor_detail_0": "salt_crust", "floor_detail_1": "thorn_briar", "wall_face_detail": "briar_growth",
                       "wall_top_detail": "salt_frost"},
               room="hall")
    strips = {"pitfall": states([pit(False), pit(True)], ["covered", "open"], kind="hazard",
                                note="Thorn Road pitfall: a rotten plank cover; 'open' shows after it gives way"),
              "fragment_shrine": states([shrine(False), shrine(True)], ["dormant", "lit"],
                                        note="the three fragment shrines, one on each road; 16x24, solid")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 9, 3), ("spike", 4, 6), ("pebbles", 7, 6), ("pitfall:0", 5, 4), ("pitfall:1", 6, 4),
            ("fragment_shrine:1", 9, 6), ("floor_detail_0", 3, 4), ("floor_detail_1", 8, 7), ("doorway_open", 7, 2)]
    return th, strips, spec


@reg
def hagwood():
    def d0(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        for (cx, cy, r_) in [(4, 5, 1.8), (10, 4, 1.4), (12, 10, 2.0), (5, 11, 1.4), (8, 8, 1.2)]:
            ell(l, cx, cy, r_ * 1.4, r_, (MAROON, EMBER, FLAME) if False else (PINE, GOBLIN, VENOM))
        px(l, [(4, 5), (12, 10)], WHITE)
        return with_layer(img, l)

    def d1(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        for (x0, y0, x1, y1) in [(0, 4, 8, 8), (8, 8, 15, 5), (3, 13, 11, 10)]:
            line(l, x0, y0, x1, y1, BARK)
            line(l, x0, y0 + 1, x1, y1 + 1, MAROON)
        return with_layer(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        l = lay()
        line(l, 2, 12, 8, 4, BARK)
        line(l, 8, 4, 14, 6, BARK)
        line(l, 6, 7, 3, 3, MAROON)
        px(l, [(8, 4), (9, 4)], LEATHER)
        return with_layer(img, l)

    def fdet(th, seed, face):
        img = face.copy()
        # a weaver's knot of white thread tied to the bark at knee height
        l = lay()
        line(l, 5, 9, 10, 9, RIME)
        line(l, 6, 8, 9, 11, WHITE)
        line(l, 6, 11, 9, 8, RIME)
        l[9, 7:9] = WHITE
        return with_layer(img, l)

    def c_toad(th):
        l = lay()
        for (cx, cy, r_, col) in [(5, 10, 3.2, (MAROON, BRICK, EMBER)), (11, 9, 3.6, (DEEP, SOUL_DARK, SOUL_LIGHT)), (8, 6, 2.2, (MAROON, BRICK, EMBER))]:
            l[cy + 1:14, cx - 1:cx + 1] = FAIR
            ell(l, cx, cy, r_, r_ * 0.62, col)
            px(l, [(cx - 1, cy - 1)], WHITE)
        return finish(l)

    def c_stump(th):
        l = lay()
        ell(l, 8, 9, 5.6, 3.4, (BARK, LEATHER, TAN))
        l[9:13, 3:13] = np.where(l[9:13, 3:13, 3:4] > 0, l[9:13, 3:13], np.array(BARK, np.uint8))
        ell(l, 8, 8, 4.4, 2.5, (LEATHER, TAN, FAIR))
        ell(l, 8, 8, 2.4, 1.2, (BARK, LEATHER, TAN))
        for (x0, x1, y) in [(2, 0, 12), (13, 15, 12), (4, 3, 13), (11, 12, 13)]:
            line(l, x0, 10, x1, y + 1, BARK)
        l[12, 4:12] = MAROON
        return finish(l)

    def c_dead(th):
        return finish(tree_dead(ramp=(INK, MAROON, BARK, LEATHER), lean=1))

    def c_charm(th):
        l = lay()
        l[2:4, 3:13] = BARK
        for (x, ln, col) in [(4, 6, RIME), (7, 8, TAN), (10, 5, FAIR), (12, 7, GOBLIN)]:
            l[4:4 + ln, x] = col if False else BARK
            l[4 + ln, x - 1:x + 2] = col
            l[5 + ln, x] = col
        return finish(l, shadow=False)

    def lantern(f):
        l = lay(16, 24)
        l[1:3, 6:10] = IRON
        l[3:11, 7:9] = DEEP
        l[3:7, 8] = SLATE
        # lamp body: a skull-shaped cage of bone
        m = ellipse_mask(16, 24, 8, 14, 4.2, 4.6)
        vol(l, m, (BARK, TAN, FAIR))
        l[16:18, 6:10] = BARK
        glow = VENOM if f % 2 == 0 else WHITE
        l[12:16, 6:10] = DEEP
        l[12:15, 6:10] = GOBLIN
        l[13:15, 7:9] = glow
        l[14, 7 + f % 2] = WHITE
        px(l, [(6, 12), (9, 12)], INK)
        out = finish(l)
        # soft light dither under it, VENOM only on the lamp's own light
        if f % 2:
            px(out, [(3, 15), (12, 14), (4, 19), (11, 19)], GOBLIN)
        return out

    def knot():
        l = lay()
        l[2:14, 7:9] = BARK
        l[2:14, 7] = LEATHER
        l[8:10, 4:12] = RIME
        l[7, 5:11] = WHITE
        l[10, 5:11] = RIME
        px(l, [(4, 11), (4, 12), (11, 11), (12, 12), (12, 13)], WHITE)
        return finish(l)

    def idol(awake):
        l = lay(16, 24)
        l[16:21, 3:13] = SLATE
        l[16, 3:13] = STEEL
        l[20, 3:13] = DEEP
        body = polygon_mask(16, 24, [(5, 17), (4, 8), (6, 3), (10, 3), (12, 8), (11, 17)], ss=4)
        vol(l, body, (DEEP, SLATE, STEEL))
        l[3, 6:10] = STEEL
        # blank face: smooth, no features; when awake a seam splits it
        if awake:
            l[5:12, 8] = INK
            px(l, [(7, 7), (9, 8)], SOUL_LIGHT)
            l[6, 7] = SOUL_LIGHT
            l[6, 9] = SOUL_LIGHT
        else:
            l[9, 7:9] = STEEL
        return finish(l)

    th = theme(key="hagwood", label="The Hagwood", region="The Hagwood", where="Floor 3, between the Convergence and the Stair's Foot",
               seed=32000, fstyle="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0], fw=[.10, .70, .17, .03, 0],
               floor=[INK, DEEP, PINE, GOBLIN, VENOM], fkinds=["plain", "pebbles", "crack", "patchy"],
               top=[INK, DEEP, PINE, GOBLIN], tstyle="hedge", face=[INK, DEEP, BARK, LEATHER], lip=PINE, wstyle="plank",
               rock=(DEEP, SLATE, PINE, GOBLIN), gate=("planks", (LEATHER, BARK, MAROON)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_toad, "crystal_5": c_stump, "spike": c_dead, "pebbles": c_charm},
               labels={"crystal_3": "toadstools", "crystal_5": "rooted_stump", "spike": "twisted_snag", "pebbles": "hag_charms",
                       "floor_detail_0": "fairy_ring", "floor_detail_1": "roots", "wall_face_detail": "weavers_knot",
                       "wall_top_detail": "bramble"},
               room="yard")
    strips = {"hag_lantern": anim([lantern(i) for i in range(4)], fps=4, names=[f"flicker_{i}" for i in range(4)], kind="hazard",
                                  note="false-exit marker: hangs over exits that lead to ambushes; gaze adds +2 curse; light radius 32 px"),
              "weavers_knot": one(knot(), "knot", note="marks the true exit: white thread at knee height on a post"),
              "blank_idol": states([idol(False), idol(True)], ["blank", "awake"], kind="hazard", note="wakes when touched", solid=(10, 6))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 4), ("spike", 9, 3), ("hag_lantern:0", 3, 5), ("hag_lantern:2", 8, 4),
            ("blank_idol:0", 6, 6), ("weavers_knot", 10, 6), ("pebbles", 2, 7), ("floor_detail_0", 7, 7)]
    return th, strips, spec


# =================================================================== FLOOR 4
@reg
def the_stair():
    ST = (DEEP, SLATE, STEEL, ICE)

    def d0(th, seed):  # a stair tread: three steps going up
        img = floor_rgba(th, seed)
        for i in range(3):
            y = 2 + i * 4
            img[y:y + 1, 1:15] = RIME
            img[y + 1:y + 3, 1:15] = ICE if i != 1 else STEEL
            img[y + 3:y + 4, 1:15] = SLATE
            img[y + 1:y + 4, 1] = STEEL
            img[y + 1:y + 4, 14] = DEEP
        img[1, 1:15] = INK
        return img

    def d1(th, seed):  # a worn carpet runner with a brick-red border
        img = floor_rgba(th, seed)
        img[:, 4:12] = BRICK
        img[:, 5:11] = MAROON
        img[:, 4] = EMBER
        img[:, 11] = MAROON
        img[::4, 6:10] = BRICK
        for y in range(1, 15, 4):
            px(img, [(7, y), (8, y)], TAN)
        return img

    def tdet(th, seed, top):
        img = top.copy()
        img[7:9, :] = BRICK
        img[7, :] = EMBER
        for x in range(1, 15, 3):
            img[8, x] = TAN
        return img

    def fdet(th, seed, face):
        img = face.copy()
        l = lay()
        l[3:15, 5:11] = MAROON
        l[3:15, 5] = BRICK
        l[3:5, 5:11] = BRICK
        for x in range(5, 11, 2):
            l[14, x] = MAROON
            l[15 - 1, x + 1] = 0
        l[6:10, 7:9] = TAN
        l[7:9, 7] = FAIR
        # banner hangs from a rod
        l[3, 4:12] = BARK
        return with_layer(img, l)

    def c_steps(th):
        l = lay()
        for i in range(4):
            y = 12 - i * 3
            l[y:y + 3, 2 + i:14] = ST[2] if i % 2 else ST[3]
            l[y, 2 + i:14] = RIME
            l[y + 2, 2 + i:14] = ST[0]
        return finish(l)

    def c_drums(th):
        l = lay()
        for (cx, cy) in [(5, 11), (11, 11), (8, 7)]:
            l[cy - 1:cy + 4, cx - 3:cx + 3] = ST[2]
            l[cy - 1:cy + 4, cx - 3] = ST[3]
            l[cy - 1:cy + 4, cx + 2] = ST[1]
            ell(l, cx, cy - 1, 3.2, 1.3, (ST[1], ST[3], RIME))
        return finish(l)

    def c_stand(th):
        l = lay()
        l[2:14, 7:9] = IRON
        l[3:6, 5:11] = BRICK
        l[3, 5:11] = EMBER
        l[6, 5:11] = MAROON
        l[12:14, 5:11] = SLATE
        l[12, 5:11] = STEEL
        return finish(l)

    def c_rubble(th):
        l = lay()
        for (cx, cy, rx, ry) in [(5, 11, 3, 2), (11, 12, 3.4, 1.8), (9, 8, 2.2, 1.6), (4, 7, 1.6, 1.3)]:
            K.rock(l, cx, cy, rx, ry, ST)
        return finish(l)

    def plate(st):
        l = lay()
        l[1:15, 1:15] = SLATE
        l[1:15, 1] = STEEL
        l[1, 1:15] = STEEL
        l[14, 1:15] = DEEP
        l[1:15, 14] = DEEP
        l[3:13, 3:13] = DEEP
        if st == 0:
            for x in (5, 8, 11):
                px(l, [(x, 5), (x, 8), (x, 11)], INK)
                px(l, [(x - 1, 5), (x - 1, 8), (x - 1, 11)], STEEL)
        elif st == 1:
            for x in (5, 8, 11):
                for y in (5, 8, 11):
                    l[y:y + 2, x] = IRON
        else:
            for x in (4, 7, 10):
                for y in (4, 7, 10):
                    poly(l, [(x, y + 3), (x + 1, y - 1), (x + 2, y + 3)], RIME)
                    l[y + 2, x:x + 3] = IRON
        return l

    def dart(st):
        l = lay()
        img = K.face_raw(th_stair, 7)
        l = img.copy()
        l[5:12, 3:13] = DEEP
        l[5, 3:13] = IRON
        for x in (5, 8, 11):
            l[7:10, x] = INK
            l[7, x] = SLATE
        if st:
            for x in (5, 8, 11):
                l[8, x - 3:x] = IRON if x == 5 else TAN if False else IRON
                l[8, x - 3] = RIME
        return l

    def brazier(st):
        l = lay(16, 24)
        for y in range(15, 22):
            l[y, 4:12] = STEEL
            l[y, 4:6] = ICE
            l[y, 10:12] = SLATE
        l[21, 2:14] = SLATE
        l[16:20, 6:10] = DEEP
        bowl = polygon_mask(16, 24, [(1.5, 12), (14.5, 12), (12, 17), (4, 17)], ss=4)
        l[bowl] = IRON
        l[bowl & (np.mgrid[0:24, 0:16][1] >= 8)] = SLATE
        l[12, 2:14] = RIME
        l[16, 5:11] = DEEP
        l[ellipse_mask(16, 24, 8, 12, 5.8, 1.9)] = MAROON if st < 2 else DEEP
        base = finish(l)
        if st < 2:
            fl = canvas(16, 24)
            fl[2:13, :] = flame_rgba(16, 11, st * 2, 4, 3.0)
            base = style.stamp(base, outline(fl, INK))
        else:
            # the barter-maze tell: a pale, cold-looking flame, white and ice, no warm colour
            f = K.flame_rgba(16, 11, (st - 2) * 2, 4, 3.0)
            m = f[..., 3] > 0
            f[m] = ICE
            core = m & shift(m, 1, 1) & shift(m, -1, 0)
            f[core] = RIME
            f[m & shift(core, 0, 1) & shift(core, 0, 2)] = WHITE
            fl = canvas(16, 24)
            fl[2:13, :] = f
            base = style.stamp(base, outline(fl, INK))
        return base

    from tilekit import flame_rgba
    th_stair = theme(key="the_stair", label="The Stair", region="The Stair", where="Floor 4, the thirty stages",
               seed=41000, fstyle="tile", panel=8, floor=[DEEP, SLATE, STEEL, ICE, RIME], fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, DEEP, DEEP, SLATE], tstyle="slab", face=[INK, DEEP, SLATE, STEEL], lip=ICE, wstyle="brick",
               rock=ST, gate=("bars", (TAN, IRON, DEEP)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_steps, "crystal_5": c_drums, "spike": c_stand, "pebbles": c_rubble},
               labels={"crystal_3": "stair_up", "crystal_5": "column_drums", "spike": "banner_stand", "pebbles": "fallen_masonry",
                       "floor_detail_0": "stair_tread", "floor_detail_1": "carpet_runner", "wall_face_detail": "banner",
                       "wall_top_detail": "red_band"},
               room="hall")
    # dart_wall needs the face style: build it after the theme exists
    strips = {"spike_plate": states([plate(0), plate(1), plate(2)], ["retracted", "primed", "extended"], kind="hazard",
                                    note="one spike plate or dart wall on every third stage; primed frame is the visual tell"),
              "dart_wall": states([dart(0), dart(1)], ["idle", "firing"], kind="hazard", note="replaces a wall_face cell"),
              "landing_brazier": anim([brazier(0), brazier(1), brazier(2), brazier(3)], fps=6,
                                      names=["lit_0", "lit_1", "tell_0", "tell_1"], note="landing brazier; tell_* (pale flame) marks the landing of the Barter Maze. Play 0-1 normally, 2-3 on the tell landing",
                                      solid=(12, 8))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 9, 3), ("spike", 4, 6), ("pebbles", 6, 7), ("spike_plate:2", 6, 4), ("spike_plate:0", 7, 4),
            ("landing_brazier:0", 10, 6), ("floor_detail_0", 3, 5), ("floor_detail_1", 7, 6), ("doorway_closed", 8, 2)]
    return th_stair, strips, spec


# =================================================================== FLOOR 5
@reg
def scorch_gorge():
    RED = (MAROON, BRICK, EMBER, FLAME)

    def d0(th, seed):  # lava crack glowing
        img = floor_rgba(th, seed)
        g = rng(seed)
        idx = np.zeros((T, T), bool)
        x, y = 0, 5
        pts = []
        for _ in range(26):
            pts.append((x % T, y % T))
            r = g.random()
            x += 1
            y += 1 if r < 0.35 else (-1 if r > 0.85 else 0)
        for (x, y) in pts:
            img[y, x] = EMBER
            if y + 1 < T:
                img[y + 1, x] = MAROON
        for (x, y) in pts[::4]:
            img[y, x] = FLAME
        img[pts[10][1], pts[10][0]] = LANTERN
        return img

    def d1(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        ell(l, 8, 8, 5.2, 4.0, (INK, MAROON, BRICK))
        ell(l, 8, 8.5, 3.4, 2.4, (MAROON, BRICK, EMBER))
        px(l, [(7, 8), (8, 8), (9, 9)], FLAME)
        return with_layer(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        for (x, y, n) in [(2, 4, 6), (5, 11, 8)]:
            for i in range(n):
                img[y + (i % 3 == 2), x + i] = EMBER if i % 2 else MAROON
        px(img, [(4, 4), (8, 11)], FLAME)
        return img

    def fdet(th, seed, face):
        img = face.copy()
        for x in (3, 8, 12):
            for y in range(4, 15):
                if (y + x) % 5 < 3:
                    img[y, x] = EMBER if y > 9 else MAROON
        px(img, [(3, 13), (8, 13), (12, 13)], FLAME)
        return img

    def c_obs(th):
        return prisms((INK, DEEP, SLATE, STEEL), [(4, 4, 8, 0), (11, 4, 10, 1), (8, 4, 13, 0)], base_ramp=(INK, DEEP, SLATE, STEEL))

    def c_vent(th):
        l = lay()
        poly(l, [(2, 14), (6, 5), (10, 5), (14, 14)], BRICK)
        poly(l, [(2, 14), (6, 5), (8, 5), (8, 14)], EMBER)
        poly(l, [(10, 5), (14, 14), (11, 14)], MAROON)
        l[4:6, 6:10] = INK
        l[4, 7:9] = FLAME
        px(l, [(7, 3), (8, 3), (7, 2)], EMBER)
        px(l, [(7, 3)], FLAME)
        return finish(l)

    def c_fang(th):
        l = lay()
        poly(l, [(3, 14), (6, 7), (8, 1), (12, 8), (13, 14)], BRICK)
        poly(l, [(3, 14), (6, 7), (8, 1), (8.5, 8), (8, 14)], EMBER)
        poly(l, [(10, 9), (13, 14), (10, 14), (9, 10)], MAROON)
        l[13, 4:13] = MAROON
        return finish(l)

    def c_cinder(th):
        l = lay()
        for (x, y) in [(3, 11), (6, 12), (10, 10), (12, 12), (8, 8), (5, 8)]:
            l[y, x:x + 2] = MAROON
            l[y + 1, x + 1] = INK
        px(l, [(6, 12), (10, 10), (5, 8)], EMBER)
        return finish(l)

    def lava(f):
        img = canvas(T, T, EMBER)
        yy, xx = np.mgrid[0:T, 0:T]
        v = np.sin((xx + yy) / T * 2 * np.pi + f * np.pi / 2) + 0.7 * np.sin((xx * 2 - yy) / T * 2 * np.pi - f * np.pi / 2)
        img[v > 0.4] = FLAME
        img[v > 1.35] = LANTERN
        img[v < -0.6] = BRICK
        img[v < -1.4] = MAROON
        return img

    def altar(lit):
        l = lay(16, 24)
        l[17:21, 2:14] = BRICK
        l[17, 2:14] = EMBER
        l[20, 2:14] = MAROON
        l[8:17, 4:12] = BRICK
        l[8:17, 4:6] = EMBER
        l[8:17, 10:12] = MAROON
        l[8, 4:12] = FLAME
        l[10:14, 6:10] = INK
        if lit:
            l[10:14, 6:10] = MAROON
            px(l, [(7, 11), (8, 11), (7, 12), (8, 12)], FLAME)
            px(l, [(7, 10)], LANTERN)
            px(l, [(7, 4), (8, 5), (7, 6), (8, 3)], EMBER)
            px(l, [(7, 5)], FLAME)
        return finish(l)

    th = theme(key="scorch_gorge", label="Scorch Gorge", region="Scorch Gorge", where="Floor 5, field",
               seed=51000, fstyle="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0], fw=[.08, .70, .20, .02, 0],
               floor=[INK, MAROON, BRICK, LEATHER, TAN], fkinds=["plain", "pebbles", "crack", "patchy"],
               top=[INK, MAROON, BRICK, EMBER], tstyle="strata", face=[INK, MAROON, BRICK, EMBER], lip=FLAME, wstyle="strata",
               rock=(INK, MAROON, BRICK, EMBER), gate=("slab", (EMBER, BRICK, MAROON)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_obs, "crystal_5": c_vent, "spike": c_fang, "pebbles": c_cinder},
               labels={"crystal_3": "obsidian_shards", "crystal_5": "cinder_vent", "spike": "rock_fang", "pebbles": "cinders",
                       "floor_detail_0": "lava_crack", "floor_detail_1": "scorch_ring", "wall_face_detail": "lava_seams",
                       "wall_top_detail": "ember_streaks"},
               portal=(SOUL_DARK, SOUL_LIGHT), room="hall")
    strips = {"lava_pool": anim([lava(i) for i in range(4)], fps=4, names=[f"flow_{i}" for i in range(4)], kind="hazard",
                                note="lava: 8 fixed damage per 15 ticks; lights 48 px around itself; animated floor tile"),
              "cinder_brand_altar": states([altar(False), altar(True)], ["cold", "burning"], note="the Cinder Brand rite", solid=(12, 8))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 8, 3), ("spike", 10, 4), ("lava_pool:0", 4, 5), ("lava_pool:1", 5, 5), ("lava_pool:2", 4, 6),
            ("lava_pool:3", 5, 6), ("cinder_brand_altar:1", 8, 6), ("pebbles", 2, 7), ("floor_detail_0", 7, 4), ("doorway_open", 6, 2)]
    return th, strips, spec


@reg
def ashfall_range():
    AS = (DEEP, SLATE, STEEL, IRON)

    def d0(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        ell(l, 8, 9, 4.6, 3.0, (SLATE, STEEL, ICE))
        px(l, [(6, 9), (8, 10), (10, 8), (7, 7)], EMBER)
        px(l, [(8, 10)], FLAME)
        return with_layer(img, l)

    def d1(th, seed):
        img = floor_rgba(th, seed)
        for k in range(2):
            line(img, 1, 5 + k * 6, 14, 5 + k * 6 + 1, DEEP)
        for (x, y) in [(3, 4), (4, 4), (10, 11), (11, 11), (7, 9), (13, 6)]:
            img[y, x] = RIME
        return img

    def tdet(th, seed, top):
        img = top.copy()
        for y in range(2, 14, 4):
            img[y, 1:15] = ICE
            img[y + 1, 2:14] = SLATE
        return img

    def fdet(th, seed, face):
        img = face.copy()
        l = lay()
        for (x, ln) in [(3, 9), (8, 6), (12, 10)]:
            for i in range(ln):
                l[4 + i, x + (i // 3) % 2] = ICE if i % 3 else RIME
        return with_layer(img, l)

    def c_snag(th):
        return finish(tree_dead(ramp=(INK, DEEP, SLATE, STEEL)))

    def c_drift(th):
        l = lay()
        ell(l, 8, 11, 7, 3.4, (SLATE, STEEL, ICE))
        ell(l, 5, 9, 3.6, 2.4, (SLATE, STEEL, ICE))
        px(l, [(5, 8), (6, 8)], RIME)
        return finish(l)

    def c_pumice(th):
        l = lay()
        for (cx, cy, rx, ry) in [(5, 11, 3.2, 2.4), (11, 11, 3.6, 2.6), (8, 7, 2.6, 2.2)]:
            K.rock(l, cx, cy, rx, ry, (SLATE, IRON, ICE, RIME))
        px(l, [(5, 11), (11, 12), (8, 7)], DEEP)
        return finish(l)

    def c_cone(th):
        l = lay()
        poly(l, [(1, 14), (6, 6), (10, 6), (15, 14)], SLATE)
        poly(l, [(1, 14), (6, 6), (8, 6), (8, 14)], STEEL)
        l[5:7, 6:10] = INK
        px(l, [(7, 5), (8, 5)], EMBER)
        px(l, [(7, 4)], MAROON)
        return finish(l)

    def plume(f):
        l = lay(16, 24)
        poly(l, [(2, 22), (6, 18), (10, 18), (14, 22)], SLATE)
        poly(l, [(2, 22), (6, 18), (8, 18), (8, 22)], STEEL)
        l[17:19, 6:10] = INK
        for i, (cx, r_) in enumerate([(8, 2.0), (8, 2.6), (7, 3.0), (9, 3.4)]):
            cy = 15 - i * 3.6 - (f * 1.2) % 3.6
            if cy > 1:
                ell(l, cx + math.sin(f + i) * 1.5, cy, r_, r_ * 0.8, (SLATE, STEEL, ICE))
        px(l, [(7, 17), (8, 17)], EMBER)
        return finish(l)

    def banner(f):
        l = lay(16, 32)
        l[2:30, 3:5] = BARK
        l[2:30, 3] = LEATHER
        l[1, 3:5] = TAN
        wave = [0, 1, 0, -1][f]
        for x in range(5, 14):
            dy = int(round(math.sin((x + f * 2) * 0.9) * 1.2))
            l[3 + dy:12 + dy, x] = BRICK
            l[3 + dy, x] = EMBER
            l[11 + dy, x] = MAROON
        l[28:31, 1:7] = SLATE
        return finish(l)

    th = theme(key="ashfall_range", label="Ashfall Range", region="The Ashfall Range", where="Floor 5, field",
               seed=52000, fstyle="sand", ripple=(1, 2), warp=3.0, ripple_cuts=(-1.1, 0.7, 1.3, 1.8), floor=[DEEP, SLATE, STEEL, IRON, ICE],
               spark=RIME, fkinds=["plain", "speck", "crack", "pebbles"],
               top=[INK, DEEP, SLATE, STEEL], tstyle="strata", face=[INK, DEEP, SLATE, STEEL], lip=IRON, wstyle="strata",
               rock=(DEEP, SLATE, IRON, ICE), gate=("slab", (IRON, STEEL, SLATE)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_snag, "crystal_5": c_drift, "spike": c_cone, "pebbles": c_pumice},
               labels={"crystal_3": "charred_snag", "crystal_5": "ash_drift", "spike": "cinder_cone", "pebbles": "pumice",
                       "floor_detail_0": "smouldering_patch", "floor_detail_1": "wind_streaks", "wall_face_detail": "ash_fall",
                       "wall_top_detail": "ridge_ledges"},
               room="open")
    strips = {"ash_plume": anim([plume(i) for i in range(4)], fps=4, names=[f"rise_{i}" for i in range(4)], note="smoking vent, 16x24", solid=(12, 6)),
              "banner_site": anim([banner(i) for i in range(4)], fps=4, names=[f"flap_{i}" for i in range(4)],
                                  note="the field's banner site: a bare pole and plain cloth; a clan's own cloth is drawn over it at run time",
                                  solid=(6, 4))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 3), ("spike", 9, 3), ("pebbles", 3, 7), ("ash_plume:1", 6, 6), ("banner_site:0", 10, 7),
            ("floor_detail_0", 8, 4), ("floor_detail_1", 4, 5), ("doorway_open", 3, 2)]
    return th, strips, spec


@reg
def slagmere():
    SL = (INK, DEEP, SLATE, STEEL)

    def d0(th, seed):
        img = floor_rgba(th, seed)
        g = rng(seed + 1)
        x, y = 2, 0
        for i in range(18):
            img[y % T, x % T] = EMBER
            if i % 3 == 0:
                img[y % T, (x + 1) % T] = MAROON
            y += 1
            x += int(g.integers(-1, 2))
        for i in (3, 9, 14):
            img[i % T, 2] = img[i % T, 2]
        px(img, [(x, 14)], FLAME)
        return img

    def d1(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        for (cx, cy, r_) in [(5, 5, 2.4), (11, 10, 3.0), (4, 12, 1.6)]:
            ell(l, cx, cy, r_ * 1.2, r_, (DEEP, SLATE, STEEL))
            px(l, [(int(cx - 1), int(cy - 1))], ICE)
        return with_layer(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        for (x, y) in [(4, 4), (9, 8), (12, 12)]:
            px(img, [(x, y), (x + 1, y)], MAROON)
            px(img, [(x, y)], EMBER)
        return img

    def fdet(th, seed, face):
        img = face.copy()
        for x in (4, 9):
            for y in range(4, 15):
                if y % 4 != 0:
                    img[y, x] = MAROON if y < 11 else EMBER
        px(img, [(4, 13), (9, 13)], FLAME)
        return img

    def c_spire(th):
        return prisms((INK, DEEP, SLATE, STEEL), [(4, 4, 7, 0), (11, 4, 11, 1), (8, 3, 9, 0)], base_ramp=SL)

    def c_crust(th):
        l = lay()
        ell(l, 8, 10, 6.5, 3.6, (INK, DEEP, SLATE))
        ell(l, 8, 9, 4.0, 2.0, (MAROON, BRICK, EMBER))
        px(l, [(7, 9), (9, 9)], FLAME)
        return finish(l)

    def c_pillar(th):
        l = lay()
        l[3:14, 5:11] = SLATE
        l[3:14, 5:7] = STEEL
        l[3:14, 9:11] = DEEP
        for y in (6, 9, 12):
            l[y, 5:11] = DEEP
        l[2, 6:10] = STEEL
        l[13, 4:12] = DEEP
        px(l, [(8, 7), (8, 10)], EMBER)
        return finish(l)

    def c_chips(th):
        l = lay()
        for (x, y) in [(3, 11), (6, 12), (10, 10), (12, 12), (8, 8)]:
            l[y, x:x + 2] = STEEL
            l[y + 1, x + 1] = INK
        px(l, [(10, 10)], EMBER)
        return finish(l)

    def mere(f):
        img = canvas(T, T, MAROON)
        yy, xx = np.mgrid[0:T, 0:T]
        v = np.sin((xx * 2 + yy) / T * 2 * np.pi + f * np.pi / 2) + 0.8 * np.sin((yy * 2) / T * 2 * np.pi - f * np.pi / 2)
        img[v > 0.0] = EMBER
        img[v > 0.9] = FLAME
        img[v > 1.55] = LANTERN
        img[v < -1.2] = INK
        return img

    def causeway(low):
        if not low:
            return mere(0)
        img = mere(1)
        img[1:15, 2:14] = SLATE
        img[1:15, 2] = STEEL
        img[1:15, 13] = DEEP
        img[1:15, 7:9] = STEEL
        for y in (4, 8, 12):
            img[y, 3:13] = DEEP
        px(img, [(4, 2), (10, 6), (5, 10), (11, 13)], ICE)
        img[0, 2:14] = INK
        img[15, 2:14] = INK
        return img

    th = theme(key="slagmere", label="Slagmere", region="The Slagmere", where="Floor 5, field",
               seed=53000, fstyle="flag", fcell=6.0, seam=0.8, floor=[INK, DEEP, SLATE, STEEL, IRON], spark=EMBER,
               fkinds=["plain", "speck", "crack", "pebbles"],
               top=[INK, INK, DEEP, SLATE], tstyle="cobble", face=[INK, MAROON, DEEP, SLATE], lip=STEEL, wstyle="masonry",
               rock=SL, gate=("slab", (STEEL, SLATE, DEEP)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_spire, "crystal_5": c_crust, "spike": c_pillar, "pebbles": c_chips},
               labels={"crystal_3": "slag_spires", "crystal_5": "lava_crust", "spike": "slag_pillar", "pebbles": "slag_chips",
                       "floor_detail_0": "lava_seam", "floor_detail_1": "slag_bubbles", "wall_face_detail": "lava_drip",
                       "wall_top_detail": "ember_flecks"},
               room="hall")
    strips = {"lava_sea": anim([mere(i) for i in range(4)], fps=4, names=[f"flow_{i}" for i in range(4)], kind="hazard",
                               note="the Slagmere's lava: 8 fixed damage per 15 ticks, lights 48 px"),
              "causeway": states([causeway(False), causeway(True)], ["high_tide", "low_tide"], kind="hazard",
                                 note="the 40-tile causeway to the Black Islet: under lava at high tide, stone at low tide (last 900 of every 3,600 ticks)")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 4), ("spike", 9, 3), ("lava_sea:0", 3, 5), ("lava_sea:1", 4, 5), ("causeway:1", 5, 5),
            ("causeway:1", 6, 5), ("causeway:1", 7, 5), ("lava_sea:2", 8, 5), ("pebbles", 3, 7), ("floor_detail_0", 8, 7)]
    return th, strips, spec


# =================================================================== FLOOR 6 and 7
def water_tile(f, ramp, foam=None, cuts=(-0.7, 0.5, 1.2), seed_off=0):
    img = canvas(T, T, ramp[0])
    yy, xx = np.mgrid[0:T, 0:T]
    v = np.sin((xx + yy * 2) / T * 2 * np.pi + f * np.pi / 2) + 0.8 * np.sin((xx * 2 - yy) / T * 2 * np.pi - f * np.pi / 2 + seed_off)
    img[v > cuts[0]] = ramp[1]
    img[v > cuts[1]] = ramp[2]
    if foam is not None:
        img[v > cuts[2]] = foam
    return img


@reg
def saltdeep():
    SALT = (SLATE, STEEL, ICE, RIME)

    def d0(th, seed):  # tide pool
        img = floor_rgba(th, seed)
        l = lay()
        ell(l, 8, 8.5, 5.4, 3.6, (DEEP, STEEL, ICE))
        l[7:9, 5:8] = ICE
        px(l, [(6, 7), (7, 7)], RIME)
        px(l, [(10, 10)], RIME)
        return with_layer(img, l)

    def d1(th, seed):  # wrack line
        img = floor_rgba(th, seed)
        for k, y0 in enumerate((4, 10)):
            for x in range(0, 16):
                y = y0 + int(round(math.sin((x + k * 3) / 2.2)))
                img[y, x] = PINE if x % 3 else GOBLIN
                if x % 4 == 1:
                    img[y + 1, x] = DEEP
        px(img, [(4, 3), (11, 9)], FAIR)
        return img

    def tdet(th, seed, top):
        img = top.copy()
        for (x, y, n) in [(2, 3, 5), (8, 8, 6), (4, 12, 4)]:
            img[y, x:x + n] = RIME
            img[y + 1, x + 1:x + n - 1] = WHITE
        return img

    def fdet(th, seed, face):
        img = face.copy()
        for (x, y) in [(3, 7), (4, 8), (9, 6), (10, 9), (6, 11), (12, 12), (2, 12)]:
            img[y, x] = RIME
            img[y + 1, x] = STEEL
        for x in (5, 11):
            for y in range(3, 9):
                img[y, x] = WHITE if y % 2 else RIME
        return img

    def c_rock(th):
        l = lay()
        K.rock(l, 8, 10, 6.4, 4.0, (DEEP, SLATE, STEEL, ICE))
        K.rock(l, 5, 8, 3.2, 2.6, (DEEP, SLATE, STEEL, ICE))
        for (x, y) in [(7, 7), (9, 10), (11, 9), (4, 12), (6, 5)]:
            l[y, x] = RIME
        l[12, 3:13] = DEEP
        px(l, [(11, 12), (12, 12)], GOBLIN)
        return finish(l)

    def c_rib(th):
        l = lay()
        for (x0, xt) in [(3, 6), (12, 9)]:
            for i in range(12):
                x = x0 + int(round((xt - x0) * (i / 11.0) ** 2)) if i > 6 else x0
                l[13 - i, x] = RIME if i % 4 else WHITE
                l[13 - i, x + 1 if x0 < 8 else x - 1] = ICE if i % 3 else TAN
        l[12:15, 2:5] = ICE
        l[12:15, 11:14] = ICE
        l[2, 6:10] = RIME
        return finish(l)

    def c_mast(th):
        l = lay()
        l[2:14, 7:9] = LEATHER
        l[2:14, 7] = TAN
        l[3, 3:13] = BARK
        l[3, 3:5] = TAN
        l[4:7, 9:12] = FAIR
        l[4:7, 9] = RIME
        l[5, 10:12] = TAN
        l[12:15, 4:12] = TAN
        l[12, 4:12] = FAIR
        l[14, 4:12] = LEATHER
        return finish(l)

    def c_shell(th):
        l = lay()
        for (cx, cy, r_) in [(5, 11, 2.4), (11, 10, 3.0), (8, 6, 1.8)]:
            ell(l, cx, cy, r_, r_ * 0.8, (LEATHER, FAIR, RIME))
            px(l, [(int(cx), int(cy) - 1), (int(cx), int(cy))], TAN)
        return finish(l)

    def skiff(f):
        l = lay(32, 28)
        dy = 1 if f else 0
        poly(l, [(2, 18 + dy), (30, 18 + dy), (25, 25 + dy), (7, 25 + dy)], LEATHER)
        poly(l, [(2, 18 + dy), (30, 18 + dy), (29, 20 + dy), (3, 20 + dy)], TAN)
        l[24 + dy, 8:25] = BARK
        l[22 + dy, 5:27] = BARK
        l[2 + dy:19 + dy, 15:17] = BARK
        l[2 + dy:19 + dy, 15] = LEATHER
        poly(l, [(17, 3 + dy), (28, 15 + dy), (17, 15 + dy)], FAIR)
        poly(l, [(17, 3 + dy), (17, 15 + dy), (19, 15 + dy)], RIME)
        l[15 + dy, 17:28] = TAN
        px(l, [(3, 17 + dy), (4, 16 + dy), (29, 17 + dy)], BARK)
        return finish(l, shadow=False)

    th = theme(key="saltdeep", label="Saltdeep", region="The Saltdeep (islands, and the Shelf Coast of Floor 7)", where="Floor 6; also Floor 7 Shelf Coast",
               seed=61000, fstyle="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0], fw=[.02, .20, .72, .06, 0],
               floor=[LEATHER, TAN, FAIR, RIME, WHITE], fkinds=["plain", "pebbles", "patchy", "crack"],
               top=[INK, DEEP, SLATE, STEEL], tstyle="strata", face=[INK, DEEP, SLATE, STEEL], lip=RIME, wstyle="strata",
               rock=(DEEP, SLATE, STEEL, ICE), gate=("slab", (ICE, STEEL, SLATE)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_rock, "crystal_5": c_rib, "spike": c_mast, "pebbles": c_shell},
               labels={"crystal_3": "barnacle_rock", "crystal_5": "whale_ribs", "spike": "wreck_mast", "pebbles": "shells",
                       "floor_detail_0": "tide_pool", "floor_detail_1": "wrack_line", "wall_face_detail": "salt_streaks",
                       "wall_top_detail": "salt_crust"},
               room="open")
    strips = {"shallows": anim([water_tile(i, (STEEL, ICE, ICE), RIME) for i in range(4)], fps=3, names=[f"wave_{i}" for i in range(4)], kind="hazard",
                               note="shallows: slow; animated water tile"),
              "deep_water": anim([water_tile(i, (INK, DEEP, SLATE), STEEL, cuts=(-0.6, 0.6, 1.4)) for i in range(4)], fps=3,
                                 names=[f"wave_{i}" for i in range(4)], kind="hazard", note="deep water: drains stamina, then drowns"),
              "skiff": states([skiff(0), skiff(1)], ["bob_0", "bob_1"], fps=2, note="the party's skiff, 32x28, bobs at 2 fps")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 8, 3), ("spike", 5, 4), ("deep_water:0", 3, 5), ("deep_water:1", 4, 5), ("shallows:0", 3, 6),
            ("shallows:1", 4, 6), ("skiff:0", 4, 5), ("pebbles", 8, 6), ("floor_detail_0", 7, 4), ("floor_detail_1", 9, 7)]
    return th, strips, spec


@reg
def gloomwold():
    DEAD = (INK, MAROON, BARK, LEATHER)

    def d0(th, seed):  # blight patch
        img = floor_rgba(th, seed)
        l = lay()
        ell(l, 8, 8, 6.0, 4.4, (INK, SOUL_DARK, SOUL_DARK))
        ell(l, 8.5, 8.5, 4.0, 2.8, (SOUL_DARK, PINE, PINE))
        px(l, [(5, 6), (11, 10), (9, 6), (6, 10)], SOUL_LIGHT)
        px(l, [(8, 8), (9, 8)], GOBLIN)
        return with_layer(img, l)

    def d1(th, seed):
        img = floor_rgba(th, seed)
        l = lay()
        for (x0, y0, x1, y1) in [(0, 6, 7, 9), (7, 9, 15, 7), (7, 9, 9, 15), (3, 7, 3, 2)]:
            line(l, x0, y0, x1, y1, BARK)
            line(l, x0, y0 + 1, x1, y1 + 1, MAROON)
        return with_layer(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        l = lay()
        line(l, 2, 13, 7, 6, BARK)
        line(l, 7, 6, 13, 3, BARK)
        line(l, 7, 6, 8, 12, BARK)
        px(l, [(7, 6), (8, 6)], LEATHER)
        return with_layer(img, l)

    def fdet(th, seed, face):
        img = face.copy()
        l = lay()
        # a hollow in the trunk with two pale fungus shelves
        ell(l, 8, 9, 3.2, 4.2, (INK, INK, INK))
        l[5:13, 6:11] = INK
        for (x, y) in [(3, 6), (12, 9)]:
            ell(l, x, y, 2.4, 1.3, (SLATE, ICE, RIME))
        return with_layer(img, l)

    def c_fungus(th):
        l = lay()
        for (cx, cy, r_) in [(5, 10, 3.0), (11, 9, 3.4), (8, 5, 2.2)]:
            l[cy:14, cx] = ICE
            ell(l, cx, cy, r_, r_ * 0.55, (SLATE, ICE, RIME))
            px(l, [(cx - 1, cy - 1)], WHITE)
        return finish(l)

    def c_root(th):
        l = lay()
        ell(l, 8, 10, 4.2, 3.0, (INK, MAROON, BARK))
        for (x0, y0, x1, y1) in [(5, 9, 1, 13), (11, 9, 15, 13), (8, 12, 8, 15), (6, 11, 3, 14), (10, 11, 13, 14)]:
            line(l, x0, y0, x1, y1, BARK)
            line(l, x0 + 1, y0, x1 + 1, y1, MAROON)
        l[7:10, 6:10] = BARK
        return finish(l)

    def c_sap(th):
        return finish(tree_dead(ramp=(INK, MAROON, BARK, LEATHER), lean=0))

    def c_bone(th):
        return finish(bones(tone=(DEEP, SLATE, ICE, RIME), seed=14))

    def dead_tree():
        l = lay(16, 32)
        l[10:29, 6:10] = BARK
        l[10:29, 6] = LEATHER
        l[10:29, 9] = MAROON
        l[27:30, 4:12] = BARK
        l[27:30, 4] = LEATHER
        l[28:30, 11] = MAROON
        for (x0, y0, x1, y1) in [(7, 12, 2, 5), (8, 10, 8, 1), (9, 13, 14, 7), (4, 8, 1, 6), (12, 9, 14, 4), (7, 17, 3, 15), (9, 18, 13, 15)]:
            line(l, x0, y0, x1, y1, BARK)
            line(l, x0 + 1, y0, x1 + 1, y1, MAROON) if x1 not in (1, 2) else None
        px(l, [(8, 18), (8, 22)], INK)
        return finish(l)

    def blight(f):
        img = canvas(T, T)
        yy, xx = np.mgrid[0:T, 0:T]
        d = np.hypot(xx - 7.5 + np.sin(f * 1.6) * 0.8, yy - 7.5)
        wob = 6.2 + np.sin(np.arctan2(yy - 7.5, xx - 7.5) * 3 + f * 1.57) * 0.9
        m = d < wob
        img[m] = SOUL_DARK
        img[d < wob - 2.0] = PINE
        img[d < wob - 3.5] = SOUL_DARK
        for (x, y) in [(5, 5), (10, 9), (7, 11), (11, 5)]:
            if (x + y + f) % 3:
                img[y, x] = SOUL_LIGHT
        img = outline(img, INK)
        return img

    def gloom(f):
        l = lay(16, 24)
        l[10:21, 4:12] = SLATE
        l[10:21, 4:6] = STEEL
        l[10:21, 10:12] = DEEP
        l[10, 5:11] = STEEL
        l[8:10, 6:10] = DEEP
        l[17:19, 6:10] = INK
        l = finish(l)
        # dark smoke curls (Ink and Deep) rising off the stone
        for i in range(3):
            cy = 7 - i * 3 - (f % 3)
            cx = 8 + int(round(math.sin(f + i * 1.7) * 2))
            if cy >= 0:
                l[cy:cy + 2, cx:cx + 2] = DEEP
                l[cy, cx] = SLATE
        return l

    th = theme(key="gloomwold", label="Gloomwold", region="The Gloomwold", where="Floor 7, centre",
               seed=71000, fstyle="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0], fw=[.10, .66, .16, .06, .02],
               floor=[INK, DEEP, SLATE, MAROON, BARK], fkinds=["plain", "pebbles", "crack", "patchy"],
               top=[INK, INK, DEEP, MAROON], tstyle="hedge", face=[INK, DEEP, MAROON, BARK], lip=BARK, wstyle="plank",
               rock=(INK, DEEP, SLATE, STEEL), gate=("planks", (BARK, MAROON, INK)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_fungus, "crystal_5": c_root, "spike": c_sap, "pebbles": c_bone},
               labels={"crystal_3": "pale_fungus", "crystal_5": "root_knot", "spike": "dead_sapling", "pebbles": "bones",
                       "floor_detail_0": "blight_patch", "floor_detail_1": "roots", "wall_face_detail": "hollow_trunk",
                       "wall_top_detail": "dead_branches"},
               room="yard")
    strips = {"dead_tree": one(dead_tree(), "tree", note="tall dead tree, 16x32, solid at the foot", solid=(8, 6)),
              "blight": anim([blight(i) for i in range(4)], fps=3, names=[f"pulse_{i}" for i in range(4)], kind="hazard",
                             note="Blight on the forest floor; transparent patch to lay over floor cells"),
              "gloom_stone": anim([gloom(i) for i in range(3)], fps=3, names=[f"smoke_{i}" for i in range(3)], kind="hazard",
                                  note="marks a Gloom zone: all light halved inside")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 4), ("spike", 9, 3), ("dead_tree", 3, 6), ("dead_tree", 9, 7), ("blight:0", 5, 6), ("blight:2", 6, 6),
            ("gloom_stone:1", 7, 4), ("pebbles", 10, 5), ("floor_detail_0", 4, 4)]
    return th, strips, spec


@reg
def rimerock():
    RK = (DEEP, SLATE, STEEL, ICE)

    def d0(th, seed):  # old fire-pit ring: ash and scorched stones
        img = floor_rgba(th, seed)
        yy, xx = np.mgrid[0:T, 0:T]
        d = np.hypot(xx - 7.5, yy - 7.5)
        img[d < 5.4] = DEEP
        img[d < 4.0] = INK
        for a in range(8):
            x = int(round(7.5 + 5.6 * math.cos(a * math.pi / 4)))
            y = int(round(7.5 + 5.6 * math.sin(a * math.pi / 4)))
            img[y, x] = STEEL
            img[y, x + 1 if x < 15 else x] = SLATE
        px(img, [(7, 7), (9, 8)], MAROON)
        return img

    def d1(th, seed):  # frozen crack with rime
        img = floor_rgba(th, seed)
        g = rng(seed)
        x, y = 0, 3
        for _ in range(18):
            img[y % T, x % T] = DEEP
            img[(y + 1) % T, x % T] = RIME
            x += 1
            y += int(g.choice([0, 1, 1]))
        return img

    def tdet(th, seed, top):
        img = top.copy()  # a thin dusting of frost, not a white cap: Steel with Ice on its lit edge
        m = fbm_mask(seed)
        img[m] = STEEL
        img[m & ~shift(m, 1, 1)] = ICE
        return img

    def fbm_mask(seed):
        f = pixel.fbm(T, T, [8, 4, 2], [1.0, 0.6, 0.3], seed + 5)
        m = f > 0.72
        return ~pixel.clean_orphans((~m).astype(int), True, 2).astype(bool)

    def fdet(th, seed, face):
        img = face.copy()
        l = lay()
        for (x, ln) in [(2, 5), (6, 7), (10, 6), (13, 4)]:
            for i in range(ln):
                l[3 + i, x] = ICE if i < ln - 1 else WHITE
                if i < ln - 3:
                    l[3 + i, x + 1] = RIME
        l = outline(l, INK)
        l[0:3, :] = 0
        return style.stamp(img, l)

    def c_boulder(th):
        l = lay()
        K.rock(l, 8, 10, 6.6, 4.2, RK)
        K.rock(l, 5, 8, 3.0, 2.2, RK)
        ell(l, 9, 7, 4.2, 2.0, (STEEL, RIME, WHITE))
        px(l, [(7, 6), (8, 6)], WHITE)
        return finish(l)

    def c_shards(th):
        return prisms((STEEL, ICE, RIME, WHITE), [(4, 4, 7, 0), (11, 4, 10, 1), (8, 4, 12, 0)], base_ramp=RK)

    def c_cairn(th):
        l = lay()
        for (cx, cy, rx, ry) in [(8, 12.2, 5.6, 2.0), (8, 9.2, 4.2, 1.8), (8, 6.6, 2.8, 1.5)]:
            K.rock(l, cx, cy, rx, ry, RK)
        ell(l, 8, 5.2, 2.4, 1.2, (STEEL, RIME, WHITE))
        return finish(l)

    def c_drift(th):
        l = lay()
        ell(l, 8, 11, 7, 3.4, (STEEL, RIME, WHITE))
        ell(l, 5, 9, 3.4, 2.4, (STEEL, RIME, WHITE))
        px(l, [(4, 8), (5, 8), (10, 10)], WHITE)
        return finish(l)

    def pit(st):
        l = lay()
        for (cx, cy, rx, ry) in [(8, 11, 6.2, 3.0)]:
            ell(l, cx, cy, rx, ry, (DEEP, SLATE, STEEL))
        l[ellipse_mask(T, T, 8, 11, 4.2, 1.8)] = INK
        for a in range(10):
            x = int(round(8 + 5.6 * math.cos(a * math.pi / 5)))
            y = int(round(11 + 2.6 * math.sin(a * math.pi / 5)))
            l[y, x] = STEEL
        if st < 2:
            for (x, y) in [(6, 11), (8, 12), (10, 11)]:
                l[y, x] = BRICK
            lay_f = canvas(T, T)
            lay_f[3:13, :] = flame_rgba_(10, st)
            out = finish(l)
            return style.stamp(out, outline(lay_f, INK))
        px(l, [(6, 11), (9, 11), (8, 12)], MAROON)
        px(l, [(7, 11)], BRICK)
        return finish(l)

    def flame_rgba_(h, st):
        return K.flame_rgba(16, h, st * 2, 4, 2.6)

    def windstone():
        l = lay(16, 24)
        l[4:21, 5:11] = STEEL
        l[4:21, 5:7] = ICE
        l[4:21, 9:11] = SLATE
        l[3, 6:10] = ICE
        l[18:21, 4:12] = SLATE
        l[16:18, 6:10] = DEEP
        ell(l, 8, 4, 3.4, 1.8, (STEEL, RIME, WHITE))
        px(l, [(7, 8), (8, 9), (7, 10), (8, 12)], DEEP)
        return finish(l)

    th = theme(key="rimerock", label="Rimerock", region="Rimerock (also Rime Gorge, Floor 5)", where="Floor 7 upland; Floor 5 Rime Gorge",
               seed=72000, fstyle="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0], fw=[.04, .66, .20, .08, .02],
               floor=[SLATE, STEEL, ICE, RIME, WHITE], fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, DEEP, DEEP, SLATE], tstyle="slab", face=[INK, INK, DEEP, SLATE], lip=ICE, wstyle="masonry",
               rock=RK, gate=("slab", (ICE, STEEL, SLATE)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_boulder, "crystal_5": c_shards, "spike": c_cairn, "pebbles": c_drift},
               labels={"crystal_3": "snowy_boulder", "crystal_5": "ice_shards", "spike": "frozen_cairn", "pebbles": "snow_drift",
                       "floor_detail_0": "old_fire_ring", "floor_detail_1": "frozen_crack", "wall_face_detail": "icicles",
                       "wall_top_detail": "snow_cap"},
               room="open")
    strips = {"fire_pit": states([pit(0), pit(1), pit(2)], ["lit_0", "lit_1", "spent"], fps=6,
                                 note="warmth source: hypothermia stops near it; play lit_0/lit_1 at fps while burning", solid=(10, 6)),
              "wind_stone": one(windstone(), "stone", note="snow-capped standing stone, 16x24", solid=(6, 4))}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 3), ("spike", 9, 3), ("fire_pit:0", 6, 5), ("wind_stone", 9, 6), ("pebbles", 2, 7),
            ("floor_detail_0", 3, 5), ("floor_detail_1", 7, 7), ("doorway_open", 11, 2)]
    return th, strips, spec


@reg
def engine_ruins():
    BR = (BARK, LEATHER, TAN, FAIR)
    MT = (DEEP, SLATE, STEEL, IRON)

    def d0(th, seed):  # floor grate
        img = floor_rgba(th, seed)
        img[2:14, 2:14] = INK
        for x in range(3, 14, 3):
            img[2:14, x] = SLATE
            img[2:14, x - 1] = STEEL if False else img[2:14, x - 1]
        for y in range(4, 14, 3):
            img[y, 2:14] = SLATE
        img[2, 2:14] = IRON
        img[2:14, 2] = IRON
        img[13, 2:14] = DEEP
        px(img, [(1, 1), (14, 1), (1, 14), (14, 14)], IRON)
        return img

    def d1(th, seed):  # brass cog inlay
        img = floor_rgba(th, seed)
        g = gear(8, 8, 5.2, (BARK, LEATHER, TAN), teeth=8, hole=1.8)
        return style.stamp(img, outline(g, INK))

    def tdet(th, seed, top):
        img = top.copy()
        img[5:11, 4:12] = DEEP
        img[5, 4:12] = IRON
        img[5:11, 4] = IRON
        img[10, 4:12] = INK
        img[7:9, 7:9] = STEEL
        img[7, 7] = RIME
        return img

    def fdet(th, seed, face):
        img = face.copy()
        img[6:10, :] = DEEP
        img[6, :] = STEEL
        img[7, :] = IRON
        img[9, :] = INK
        for x in (3, 11):
            img[5:11, x:x + 2] = BARK
            img[5:11, x] = TAN
            img[5, x:x + 2] = FAIR
        return img

    def c_gear(th):
        l = gear(8, 9, 5.6, BR[:3], teeth=8, hole=1.8)
        return finish(l)

    def c_pipes(th):
        l = lay()
        for (x0, x1) in [(2, 7), (8, 13)]:
            l[3:14, x0:x1] = STEEL
            l[3:14, x0] = IRON
            l[3:14, x1 - 1] = DEEP
            l[3, x0:x1] = RIME
        for y in (6, 11):
            l[y:y + 1, 2:14] = BARK
            l[y, 2:14] = TAN
        return finish(l)

    def c_piston(th):
        l = lay()
        l[9:14, 4:12] = STEEL
        l[9:14, 4:6] = IRON
        l[9:14, 10:12] = DEEP
        l[3:9, 7:9] = IRON
        l[3:9, 7] = RIME
        l[2:4, 5:11] = BARK
        l[2, 5:11] = TAN
        l[11, 4:12] = BARK
        return finish(l)

    def c_scrap(th):
        l = lay()
        for (x, y, w_, h_, c) in [(2, 10, 6, 3, STEEL), (7, 8, 6, 4, IRON), (4, 6, 4, 3, SLATE), (10, 11, 4, 3, BARK)]:
            l[y:y + h_, x:x + w_] = c
            l[y, x:x + w_] = RIME if c != BARK else TAN
            l[y + h_ - 1, x:x + w_] = DEEP
        px(l, [(8, 9), (5, 7), (11, 12)], DEEP)
        return finish(l)

    def vent(st):
        l = lay(16, 24)
        l[14:21, 3:13] = STEEL
        l[14:21, 3:5] = IRON
        l[14:21, 11:13] = DEEP
        l[14, 3:13] = RIME
        l[16:19, 5:11] = INK
        for x in (6, 8, 10):
            l[16:19, x] = SLATE
        l[19, 3:13] = BARK
        out = finish(l)
        if st:
            n = {1: 1, 2: 2, 3: 3}[st]
            for i in range(n):
                cy = 12 - i * 4
                if cy > 0:
                    e = canvas(16, 24)
                    ell(e, 8 + (i % 2) * 1.5 - 0.7, cy, 2.6 + i * 0.8, 2.0 + i * 0.4, (STEEL, RIME, WHITE))
                    out = style.stamp(out, outline(e, INK) if i == 0 else e)
        return out

    def pylon(lit):
        l = lay(16, 32)
        l[26:30, 2:14] = SLATE
        l[26, 2:14] = STEEL
        l[29, 2:14] = DEEP
        l[8:26, 5:11] = STEEL
        l[8:26, 5:7] = IRON
        l[8:26, 9:11] = DEEP
        for y in (12, 18, 23):
            l[y, 5:11] = BARK
            l[y, 5] = TAN
        l[6:9, 4:12] = DEEP
        l[6, 4:12] = IRON
        if lit:
            ell(l, 8, 4, 3.4, 3.0, (BRICK, FLAME, LANTERN))
            px(l, [(7, 3), (8, 3)], WHITE)
            l[10:12, 7:9] = FLAME
        else:
            ell(l, 8, 4, 3.4, 3.0, (DEEP, SLATE, STEEL))
        return finish(l)

    def cog(f):
        l = gear(8, 8, 5.6, BR[:3], teeth=8, hole=1.8, phase=f * math.pi / 16)
        return finish(l, shadow=False)

    th = theme(key="engine_ruins", label="Engine Ruins", region="The Engine Ruins", where="Floor 7, far end",
               seed=73000, fstyle="tile", panel=8, rivets=True, floor=[INK, DEEP, SLATE, STEEL, IRON],
               fkinds=["plain", "pebbles", "crack", "patchy"],
               top=[INK, DEEP, DEEP, SLATE], tstyle="metal", face=[INK, DEEP, SLATE, STEEL], lip=TAN, wstyle="metal",
               rock=MT, gate=("bars", (TAN, IRON, DEEP)), frame=(TAN, LEATHER, BARK), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_gear, "crystal_5": c_pipes, "spike": c_piston, "pebbles": c_scrap},
               labels={"crystal_3": "brass_gear", "crystal_5": "pipe_stack", "spike": "piston", "pebbles": "scrap",
                       "floor_detail_0": "floor_grate", "floor_detail_1": "cog_inlay", "wall_face_detail": "pipe_run",
                       "wall_top_detail": "hatch"},
               room="hall")
    strips = {"steam_vent": anim([vent(i) for i in range(4)], fps=6, names=["idle", "hiss", "puff", "burst"], kind="hazard",
                                 note="steam vent: 36-tick ground telegraph (code-drawn), 60 fire damage; burst frame on the hit"),
              "dawn_pylon": states([pylon(False), pylon(True)], ["dark", "lit"], note="one of three pylons of the Dawn Gate; lit after 150 ticks", solid=(8, 6)),
              "turning_cog": anim([cog(i) for i in range(4)], fps=5, names=[f"turn_{i}" for i in range(4)], note="decorative cog for machine walls")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 3), ("spike", 9, 3), ("steam_vent:3", 6, 5), ("dawn_pylon:1", 10, 6), ("pebbles", 3, 7),
            ("floor_detail_0", 3, 5), ("floor_detail_1", 8, 7), ("turning_cog:1", 7, 3)]
    return th, strips, spec


# =================================================================== FLOOR 8, 9, 10 and B1
@reg
def first_light():
    SUN = (BARK, LEATHER, TAN, FAIR)

    def d0(th, seed):  # sunstone inlay
        img = floor_rgba(th, seed)
        img[7:9, :] = TAN
        for x in range(1, 16, 4):
            img[7:9, x:x + 2] = FLAME
        img[6, 7:9] = LEATHER
        img[9, 7:9] = LEATHER
        return img

    def d1(th, seed):  # dew puddle
        img = floor_rgba(th, seed)
        l = lay()
        ell(l, 8, 8.5, 5.0, 3.2, (TAN, ICE, RIME))
        l[7:9, 6:9] = WHITE
        px(l, [(10, 10)], WHITE)
        return style.stamp(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        img[7:9, :] = TAN
        img[7, :] = FLAME
        for x in range(0, 16, 4):
            img[8, x] = LEATHER
        return img

    def fdet(th, seed, face):
        img = face.copy()
        l = lay()
        ell(l, 8, 9, 3.4, 3.4, (LEATHER, TAN, FAIR))
        for (x0, y0, x1, y1) in [(8, 3, 8, 4), (3, 9, 4, 9), (12, 9, 13, 9), (5, 5, 6, 6), (11, 5, 10, 6)]:
            line(l, x0, y0, x1, y1, FLAME)
        img = style.stamp(img, l)
        px(img, [(7, 8), (8, 8)], WHITE)
        return img

    def c_column(th):
        l = stone_up((TAN, FAIR, RIME), 5, 11, 4, 14, "flat")
        l[3:5, 4:12] = FAIR
        l[3, 4:12] = RIME
        l[13:15, 4:12] = TAN
        for x in (7, 9):
            l[6:13, x] = TAN
        return finish(l)

    def c_sunstones(th):
        return prisms((EMBER, FLAME, FAIR, WHITE), [(4, 4, 6, 0), (12, 4, 8, 1), (8, 5, 11, 0)], base_ramp=SUN)

    def c_obelisk(th):
        l = lay()
        poly(l, [(5, 14), (6, 4), (8, 1), (10, 4), (11, 14)], FAIR)
        poly(l, [(5, 14), (6, 4), (8, 1), (8, 14)], RIME)
        poly(l, [(9.5, 6), (11, 14), (9.5, 14)], TAN)
        l[13:15, 4:12] = TAN
        px(l, [(7, 6), (7, 8), (7, 10)], FLAME)
        return finish(l)

    def c_grass(th):
        l = lay()
        for i, x in enumerate(range(3, 14, 2)):
            ht = 4 + (i * 3) % 5
            for y in range(ht):
                l[14 - y, x + (1 if y > ht - 2 and i % 2 else 0)] = GOBLIN if y < ht - 1 else VENOM
        l[14, 2:14] = PINE
        return finish(l)

    def sunwell(f):
        l = canvas(32, 32)
        yy, xx = np.mgrid[0:32, 0:32]
        d = np.hypot(xx - 15.5, (yy - 15.5) * 1.0)
        l[d < 15.5] = TAN
        l[d < 14.5] = FAIR
        l[(d < 14.5) & (d >= 13)] = RIME
        l[(d < 13) & (d >= 11.5)] = LEATHER
        l[d < 11.5] = TAN
        l[d < 10.5] = FAIR
        l[d < 9.5] = RIME
        # shimmer: light bands moving
        v = np.sin((xx + yy) / 3.0 + f * math.pi / 2)
        m = d < 9.5
        l[m & (v > 0.6)] = WHITE
        l[m & (v < -0.8)] = FAIR
        for k, (x, y) in enumerate([(12, 11), (19, 14), (15, 20), (22, 19)]):
            if (k + f) % 2 == 0:
                l[y, x] = LANTERN
        for a in range(8):
            x = int(round(15.5 + 13.8 * math.cos(a * math.pi / 4)))
            y = int(round(15.5 + 13.8 * math.sin(a * math.pi / 4)))
            l[y, x] = FLAME
        return finish(l, shadow=False)

    def lshadow(k):
        l = lay()
        w_ = (6, 8, 5)[k]
        for y in range(2, 14):
            x1 = 15 - (y - 2) // (3 if k != 1 else 2)
            l[y, max(0, x1 - w_):x1] = SHADOW
        return l

    th = theme(key="first_light", label="First Light", region="First Light", where="Floor 8, the dawn plateau",
               seed=81000, fstyle="flag", fcell=7.0, seam=0.7, floor=[LEATHER, TAN, FAIR, RIME, WHITE], spark=WHITE,
               fkinds=["plain", "speck", "crack", "pebbles"],
               top=[MAROON, BARK, BARK, LEATHER], tstyle="slab", face=[INK, MAROON, BARK, LEATHER], lip=TAN, wstyle="slab",
               rock=SUN, gate=("slab", (TAN, LEATHER, BARK)), frame=(FLAME, TAN, LEATHER), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_column, "crystal_5": c_sunstones, "spike": c_obelisk, "pebbles": c_grass},
               labels={"crystal_3": "fluted_column", "crystal_5": "sunstones", "spike": "obelisk", "pebbles": "dawn_grass",
                       "floor_detail_0": "sunstone_inlay", "floor_detail_1": "dew_puddle", "wall_face_detail": "sun_relief",
                       "wall_top_detail": "gold_band"},
               room="hall")
    strips = {"sunwell": anim([sunwell(i) for i in range(4)], fps=4, names=[f"shimmer_{i}" for i in range(4)],
                              note="the Sunwell, 32x32 (2x2 tiles), solid ring; refills soul power within 48 px", solid=(28, 28)),
              "long_shadow": states([lshadow(0), lshadow(1), lshadow(2)], ["west_a", "west_b", "west_c"],
                                    note="overlay for the dawn shadows cast west (left) by walls and pillars; the sun is low in the east. Drawn in the one shadow tone")}
    spec = [("crystal_3", 2, 4), ("long_shadow:0", 1, 4), ("crystal_5", 8, 3), ("sunwell", 4, 5), ("spike", 10, 6), ("long_shadow:2", 9, 6),
            ("pebbles", 3, 7), ("floor_detail_0", 7, 4), ("floor_detail_1", 7, 7), ("doorway_open", 6, 2)]
    return th, strips, spec


@reg
def star_cairns():
    GR = (DEEP, SLATE, STEEL, ICE)

    def d0(th, seed):  # golden-era mosaic
        img = floor_rgba(th, seed)
        for (x, y) in [(3, 3), (7, 3), (11, 3), (5, 7), (9, 7), (3, 11), (7, 11), (11, 11)]:
            img[y:y + 2, x:x + 2] = BARK
            img[y, x] = TAN
        img[7:9, 7:9] = FLAME
        img[7, 7] = FAIR
        return img

    def d1(th, seed):  # star sigil
        img = floor_rgba(th, seed)
        for (x, y) in [(7, 3), (7, 12), (3, 7), (12, 7)]:
            img[y:y + 2, x:x + 2] = STEEL
        px(img, [(7, 7), (8, 8), (4, 4), (11, 11), (11, 4), (4, 11)], ICE)
        px(img, [(7, 7)], WHITE)
        return img

    def tdet(th, seed, top):
        img = top.copy()
        l = lay()
        K.rock(l, 5, 9, 3.4, 2.4, GR)
        K.rock(l, 11, 6, 2.6, 2.0, GR)
        return style.stamp(img, outline(l, INK))

    def fdet(th, seed, face):
        img = face.copy()
        img[5:7, 2:14] = BARK
        img[5, 2:14] = TAN
        for x in (4, 8, 12):
            img[8:13, x] = BARK
            img[8, x] = TAN
        px(img, [(6, 9), (10, 9)], FLAME)
        return img

    def c_cairn(th):
        l = lay()
        for (cx, cy, rx, ry) in [(8, 12.2, 5.6, 2.0), (8, 9.4, 4.2, 1.8), (8, 7, 2.8, 1.5), (8, 5, 1.6, 1.1)]:
            K.rock(l, cx, cy, rx, ry, GR)
        return finish(l)

    def c_column(th):
        l = lay()
        l[7:14, 5:11] = STEEL
        l[7:14, 5:7] = ICE
        l[7:14, 9:11] = SLATE
        for (x, y) in [(5, 7), (6, 6), (8, 6), (9, 7), (10, 8)]:
            l[y, x] = 0
        l[13, 4:12] = DEEP
        K.rock(l, 12, 13, 2.0, 1.4, GR)
        px(l, [(7, 9), (8, 10)], DEEP)
        return finish(l)

    def c_marker(th):
        l = lay()
        l[3:14, 7:9] = BARK
        l[3:14, 7] = LEATHER
        l[4:9, 9:12] = FLAME
        l[4:9, 9] = TAN
        l[8, 10:12] = EMBER
        l[12:14, 5:11] = SLATE
        l[12, 5:11] = STEEL
        return finish(l)

    def c_bowl(th):
        l = lay()
        ell(l, 8, 11, 5.4, 2.8, (BARK, TAN, FAIR))
        l[ellipse_mask(T, T, 8, 10.5, 3.8, 1.5)] = BARK
        px(l, [(7, 10), (9, 10), (8, 11)], FLAME)
        px(l, [(7, 10)], TAN)
        return finish(l)

    def gcairn(opened):
        l = lay(16, 24)
        for (cx, cy, rx, ry) in [(8, 20, 7, 2.6), (8, 15.5, 5.6, 2.8), (8, 11, 4.0, 2.4)]:
            K.rock(l, cx, cy, rx, ry, GR)
        if opened:
            l[5:9, 6:10] = INK
            l[8, 5:11] = TAN
            l[2:5, 5:11] = STEEL
            l[2, 5:11] = ICE
            px(l, [(7, 6), (8, 6)], FLAME)
        else:
            ell(l, 8, 8, 2.6, 2.2, GR[:3])
            px(l, [(7, 7), (8, 8)], FLAME)
            px(l, [(7, 7)], TAN)
        return finish(l)

    def epitaph(k):
        l = lay(16, 24)
        h = (14, 16, 12)[k]
        top = 21 - h
        body = np.zeros((24, 16), bool)
        body[top:21, 3:13] = True
        if k == 0:
            body[top, 3] = body[top, 12] = False
        elif k == 1:
            for i in range(3):
                body[top + i, 3:4 + i] = False
                body[top + i, 12 - i:13] = False
        vol(l, body, GR[:3])
        l[19:21, 2:14] = SLATE
        l[19, 2:14] = STEEL
        l[top + 3, 5:11] = DEEP
        l[top + 5, 5:10] = DEEP
        l[top + 7, 5:11] = DEEP
        l[top + 9, 6:9] = DEEP
        px(l, [(8, top + 1)], FLAME)
        return finish(l)

    def scar(kind):
        l = lay()
        g = rng(77)
        jag = [int(g.integers(0, 2)) for _ in range(T)]
        yy, xx = np.mgrid[0:T, 0:T]
        if kind == "void":
            m = np.ones((T, T), bool)
        elif kind in ("n", "s", "e", "w"):
            m = np.zeros((T, T), bool)
            for i in range(T):
                d = 4 + jag[i] + (i % 5 == 2)
                if kind == "n":
                    m[:d, i] = True
                elif kind == "s":
                    m[T - d:, i] = True
                elif kind == "w":
                    m[i, :d] = True
                else:
                    m[i, T - d:] = True
        else:
            m = np.zeros((T, T), bool)
            cx = 0 if "w" in kind else T
            cy = 0 if "n" in kind else T
            d = np.hypot(xx + 0.5 - cx, yy + 0.5 - cy)
            m = d < 6.5 + (np.array(jag)[xx] % 2) * 1.0
        l[m] = INK
        px(l, [(x, y) for (x, y) in zip(*np.nonzero(m)[::-1]) if (x * 7 + y * 3) % 11 == 0 and kind == "void"], DEEP)
        if kind == "void":
            px(l, [(3, 4), (11, 9), (7, 13)], SLATE)
        ring = pixel.dilate(m) & ~m
        l[ring] = STEEL
        ring2 = pixel.dilate(ring | m) & ~(ring | m)
        l[ring2 & (shift(m, -1, -1) | shift(m, 0, -1))] = ICE if False else l[ring2 & (shift(m, -1, -1) | shift(m, 0, -1))]
        return l

    th = theme(key="star_cairns", label="Star Cairns", region="The Star Cairns", where="Floor 9, the ruined camp-city",
               seed=91000, fstyle="flag", fcell=7.0, seam=0.7, floor=[INK, DEEP, SLATE, STEEL, ICE], spark=ICE,
               fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, INK, DEEP, SLATE], tstyle="cobble", face=[INK, DEEP, SLATE, STEEL], lip=TAN, wstyle="masonry",
               rock=GR, gate=("bars", (TAN, IRON, DEEP)), frame=(TAN, LEATHER, BARK), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_cairn, "crystal_5": c_column, "spike": c_marker, "pebbles": c_bowl},
               labels={"crystal_3": "cairn", "crystal_5": "broken_column", "spike": "ribbon_marker", "pebbles": "offering_bowl",
                       "floor_detail_0": "golden_mosaic", "floor_detail_1": "star_sigil", "wall_face_detail": "gilt_frieze",
                       "wall_top_detail": "fallen_stones"},
               room="open")
    scars = [scar(k) for k in ("void", "n", "e", "s", "w", "nw", "ne", "sw", "se")]
    strips = {"golden_cairn": states([gcairn(False), gcairn(True)], ["sealed", "opened"], note="golden-era cairn with a cache; opens once per 12 entered Bells", solid=(14, 8)),
              "epitaph_stone": states([epitaph(0), epitaph(1), epitaph(2)], ["round", "pointed", "low"],
                                      note="player cairn: the epitaph text is drawn over the blank face at run time", solid=(10, 6)),
              "eclipse_scar": states(scars, ["void", "edge_n", "edge_e", "edge_s", "edge_w", "corner_nw", "corner_ne", "corner_sw", "corner_se"],
                                     kind="hazard", note="eclipse scar: a void that cannot be entered (no damage). edge_x = void on that side of the tile; overlays on floor")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 4), ("spike", 9, 3), ("golden_cairn:0", 4, 6), ("epitaph_stone:1", 7, 6), ("epitaph_stone:0", 8, 6),
            ("eclipse_scar:0", 10, 6), ("eclipse_scar:4", 9, 6), ("eclipse_scar:0", 10, 7), ("eclipse_scar:4", 9, 7), ("pebbles", 2, 7), ("floor_detail_0", 3, 5)]
    return th, strips, spec


@reg
def last_door():
    OB = (INK, DEEP, SLATE, STEEL)

    def d0(th, seed):  # ring arc segment
        img = floor_rgba(th, seed)
        yy, xx = np.mgrid[0:T, 0:T]
        d = np.hypot(xx - 7.5, yy + 4.5)
        arc = (d > 11.0) & (d < 12.6)
        img[arc] = SOUL_DARK
        img[arc & (pixel.bayer(T, T) < 0.35)] = SOUL_LIGHT
        return img

    def d1(th, seed):  # six-pointed sigil
        img = floor_rgba(th, seed)
        for k in range(6):
            a = k * math.pi / 3
            line(img, 8, 8, int(round(8 + 6 * math.cos(a))), int(round(8 + 6 * math.sin(a))), STEEL)
        px(img, [(8, 8), (7, 8), (8, 7)], ICE)
        for k in range(6):
            a = k * math.pi / 3
            px(img, [(int(round(8 + 6 * math.cos(a))), int(round(8 + 6 * math.sin(a))))], SOUL_LIGHT)
        return img

    def tdet(th, seed, top):
        img = top.copy()
        img[7:9, 3:13] = DEEP
        img[7, 3:13] = SLATE
        img[5:11, 7:9] = DEEP
        img[5, 7:9] = SLATE
        return img

    def fdet(th, seed, face):
        img = face.copy()
        for (x, y0, y1) in [(5, 5, 12), (8, 4, 13), (11, 5, 12)]:
            img[y0:y1, x] = STEEL
            img[y0:y1, x + 1] = DEEP
        px(img, [(8, 4), (8, 8)], ICE)
        px(img, [(5, 6), (11, 9)], SOUL_LIGHT)
        return img

    def c_pillar(th):
        l = stone_up(OB, 5, 11, 2, 14, "flat", mark="rune")
        l[2:14, 5] = STEEL
        px(l, [(7, 6), (8, 6), (7, 9), (8, 9)], SOUL_LIGHT)
        px(l, [(7, 7)], SOUL_DARK)
        return finish(l)

    def c_plinth(th):
        l = lay()
        l[9:14, 3:13] = SLATE
        l[9:14, 3:5] = STEEL
        l[9, 3:13] = ICE
        l[12:14, 3:13] = DEEP
        l[6:9, 5:11] = STEEL
        l[6, 5:11] = ICE
        ell(l, 8, 5, 1.8, 1.8, (SOUL_DARK, SOUL_LIGHT, WHITE))
        return finish(l)

    def c_obelisk(th):
        l = lay()
        poly(l, [(5, 14), (6, 4), (8, 1), (10, 4), (11, 14)], SLATE)
        poly(l, [(5, 14), (6, 4), (8, 1), (8, 14)], STEEL)
        poly(l, [(9.5, 6), (11, 14), (9.5, 14)], DEEP)
        l[13:15, 4:12] = DEEP
        px(l, [(7, 8)], SOUL_LIGHT)
        return finish(l)

    def c_dust(th):
        l = lay()
        ell(l, 8, 12, 6, 2.4, (DEEP, SLATE, STEEL))
        ell(l, 6, 10.5, 3, 1.6, (DEEP, SLATE, STEEL))
        px(l, [(10, 11), (5, 10)], ICE)
        return finish(l)

    def door(st):
        l = lay(32, 40)
        l[4:36, 2:6] = DEEP
        l[4:36, 26:30] = DEEP
        l[4:36, 2] = STEEL
        l[4:36, 26] = STEEL
        l[2:6, 0:32] = STEEL
        l[2, 0:32] = ICE
        l[3:5, 2:30] = SLATE
        l[36:39, 0:32] = SLATE
        l[36, 0:32] = STEEL
        gap = (0, 4, 14)[st]
        l[6:36, 6:26] = INK
        if gap:
            l[6:36, 16 - gap // 2:16 + gap // 2] = WHITE
            l[6:36, 16 - gap // 2 - (1 if gap else 0)] = RIME
            l[6:36, 16 + gap // 2] = RIME
        for side in (0, 1):
            x0, x1 = (6, 16 - gap // 2) if side == 0 else (16 + gap // 2, 26)
            if x1 - x0 <= 0:
                continue
            l[6:36, x0:x1] = SLATE
            l[6:36, x0] = STEEL if side == 0 else SLATE
            l[6:36, x1 - 1] = DEEP
            for y in (12, 20, 28):
                l[y, x0:x1] = DEEP
            if x1 - x0 > 3:
                px(l, [(x0 + 2, 16), (x1 - 3, 16), (x0 + 2, 24), (x1 - 3, 24)], SOUL_LIGHT if st else SOUL_DARK)
        return finish(l, shadow=False)

    def ring(f):
        l = canvas(32, 32)
        yy, xx = np.mgrid[0:32, 0:32]
        d = np.hypot(xx - 15.5, (yy - 15.5))
        r1 = (d >= 12.5) & (d < 15)
        l[r1] = SOUL_DARK
        l[(d >= 10.5) & (d < 11.5)] = SLATE
        for k in range(12):
            a = k * math.pi / 6
            x = int(round(15.5 + 13.6 * math.cos(a)))
            y = int(round(15.5 + 13.6 * math.sin(a)))
            l[y:y + 2, x:x + 2] = SOUL_LIGHT if (k + f) % 4 == 0 else (SOUL_DARK if (k + f) % 4 else SOUL_LIGHT)
            if (k + f) % 4 == 0:
                l[y, x] = WHITE
        return l

    def socket(k):
        cols = [(BARK, TAN, FAIR), (MAROON, BRICK, EMBER), (BARK, EMBER, FLAME), (SLATE, STEEL, IRON), (STEEL, RIME, WHITE), (SOUL_DARK, SOUL_LIGHT, WHITE)][k]
        l = lay()
        l[6:14, 3:13] = SLATE
        l[6:14, 3:5] = STEEL
        l[6, 3:13] = ICE
        l[12:14, 3:13] = DEEP
        ell(l, 8, 9, 2.6, 2.4, cols)
        return finish(l)

    th = theme(key="last_door", label="The Last Door", region="The Threshold", where="Floor 10, one room and the Door",
               seed=101000, fstyle="tile", panel=8, deep_seam=True, floor=[INK, DEEP, DEEP, SLATE, STEEL],
               fkinds=["plain", "speck", "crack", "patchy"],
               top=[INK, INK, INK, DEEP], tstyle="slab", face=[INK, DEEP, SLATE, STEEL], lip=STEEL, wstyle="slab",
               rock=OB, gate=("slab", (STEEL, SLATE, DEEP)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
               cellprops={"crystal_3": c_pillar, "crystal_5": c_plinth, "spike": c_obelisk, "pebbles": c_dust},
               labels={"crystal_3": "rune_pillar", "crystal_5": "key_plinth", "spike": "black_obelisk", "pebbles": "dust",
                       "floor_detail_0": "ring_arc", "floor_detail_1": "six_point_sigil", "wall_face_detail": "carved_pillars",
                       "wall_top_detail": "inlay"},
               room="open")
    strips = {"the_door": states([door(0), door(1), door(2)], ["shut", "opening", "open"], kind="hazard",
                                 note="the Last Door, 32x40; opens when every living member stands in the ring for 90 ticks with the Six Keys", solid=(32, 8)),
              "threshold_ring": anim([ring(i) for i in range(4)], fps=4, names=[f"turn_{i}" for i in range(4)],
                                     note="the ring the party stands in, 32x32, drawn flat on the floor"),
              "key_socket": states([socket(i) for i in range(6)], ["human", "barbarian", "dwarf", "beastfolk", "elf", "dragonkin"],
                                   note="one socket per race's key; the gem colour is the race's")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 5, 4), ("spike", 10, 3), ("key_socket:0", 3, 6), ("key_socket:3", 4, 6), ("key_socket:5", 5, 6),
            ("threshold_ring", 6, 5), ("the_door", 7, 1), ("pebbles", 2, 7), ("floor_detail_1", 9, 6)]
    return th, strips, spec


@reg
def undercroft():
    PAPER = (FAIR, RIME)
    BOOKS = [(MAROON, BRICK, EMBER), (DEEP, SLATE, STEEL), (PINE, GOBLIN, VENOM), (BARK, LEATHER, TAN), (SOUL_DARK, SOUL_DARK, SOUL_LIGHT),
             (BRICK, EMBER, FLAME), (SLATE, STEEL, ICE), (MAROON, BARK, LEATHER)]

    def d0(th, seed):  # carpet
        img = floor_rgba(th, seed)
        img[:, 3:13] = BRICK
        img[:, 4:12] = MAROON
        img[:, 3] = TAN
        img[:, 12] = TAN
        for y in range(1, 16, 4):
            img[y:y + 2, 7:9] = BRICK
            img[y, 7] = EMBER
        return img

    def d1(th, seed):  # spilled books
        img = floor_rgba(th, seed)
        l = lay()
        for (x, y, w_, h_, c) in [(2, 3, 5, 3, BOOKS[0]), (8, 8, 5, 3, BOOKS[1]), (4, 11, 4, 3, BOOKS[3])]:
            l[y:y + h_, x:x + w_] = c[1]
            l[y, x:x + w_] = c[2]
            l[y + h_ - 1, x:x + w_] = c[0]
            l[y + 1, x + 1:x + w_ - 1] = FAIR
        px(l, [(11, 4), (12, 5), (12, 4)], FAIR)
        return with_layer(img, l)

    def tdet(th, seed, top):
        img = top.copy()
        for (x, y) in [(3, 4), (4, 4), (9, 10), (10, 10), (10, 11)]:
            img[y, x] = FAIR
        img[3, 12] = RIME
        return img

    def fdet(th, seed, face):
        img = K.shelf_face(th, seed + 3)
        # a curse rune glowing on three spines
        px(img, [(5, 5), (6, 5), (6, 10), (7, 10), (10, 4)], SOUL_LIGHT)
        px(img, [(5, 4), (7, 11)], SOUL_DARK)
        return img

    def c_books(th):
        l = lay()
        for (x, y, w_, c) in [(2, 11, 10, BOOKS[0]), (3, 8, 9, BOOKS[3]), (4, 5, 7, BOOKS[1])]:
            l[y:y + 3, x:x + w_] = c[1]
            l[y, x:x + w_] = c[2]
            l[y + 2, x:x + w_] = c[0]
            l[y + 1, x + w_ - 3:x + w_] = FAIR
        return finish(l)

    def c_rack(th):
        l = lay()
        l[3:14, 3:13] = BARK
        l[3:14, 3] = LEATHER
        l[3:14, 12] = MAROON
        for y in (5, 8, 11):
            l[y:y + 2, 3:13] = MAROON
            for x in (4, 6, 8, 10):
                l[y - 2:y, x:x + 2] = FAIR
                l[y - 2, x] = RIME
        return finish(l)

    def c_candle(th):
        l = lay()
        l[12:14, 5:11] = IRON
        l[12, 5:11] = RIME
        l[7:12, 7:9] = IRON
        l[6:7, 5:11] = IRON
        l[3:6, 5:7] = FAIR
        l[3:6, 9:11] = FAIR
        l = finish(l)
        px(l, [(5, 2), (9, 2)], FLAME)
        px(l, [(5, 1), (9, 1)], LANTERN)
        return l

    def c_scrap(th):
        l = lay()
        for (x, y, w_, h_) in [(2, 10, 5, 3), (8, 9, 5, 4), (5, 6, 4, 3)]:
            l[y:y + h_, x:x + w_] = FAIR
            l[y, x:x + w_] = RIME
            l[y + h_ - 1, x:x + w_] = TAN
            l[y + 1, x + 1:x + w_ - 1] = TAN if (x + y) % 2 else FAIR
        return finish(l)

    def lamp(st):
        l = lay(16, 24)
        l[17:21, 4:12] = DEEP
        l[17, 4:12] = STEEL
        l[9:17, 7:9] = IRON
        l[9:17, 7] = RIME
        shade = polygon_mask(16, 24, [(3, 9), (13, 9), (11, 3), (5, 3)], ss=4)
        vol(l, shade, (BRICK, EMBER, FLAME) if st < 2 else (DEEP, SLATE, STEEL))
        l[3, 5:11] = BRICK if st < 2 else DEEP
        out = finish(l)
        if st < 2:
            out[5:8, 7:9] = LANTERN if True else out[5:8, 7:9]
            out[6, 7 + st] = WHITE
        return out

    def bench(st):
        l = lay(32, 20)
        l[9:17, 2:30] = BARK
        l[9:17, 2:4] = LEATHER
        l[9, 2:30] = TAN
        l[16, 2:30] = MAROON
        l[17:19, 4:7] = BARK
        l[17:19, 25:28] = BARK
        for (x0, c) in [(5, SOUL_DARK), (14, SOUL_DARK), (23, SOUL_DARK)]:
            l[6:9, x0:x0 + 4] = SLATE
            l[6, x0:x0 + 4] = STEEL
            if st:
                l[5, x0 + 1:x0 + 3] = SOUL_LIGHT if (st + x0) % 2 else WHITE
                l[4, x0 + 1] = SOUL_DARK
        l[11:14, 6:26] = DEEP
        l[11, 6:26] = SLATE
        if st:
            for x in range(8, 24, 4):
                l[12, x:x + 2] = SOUL_LIGHT if (x // 4 + st) % 2 else SOUL_DARK
        return finish(l)

    def dart(st):
        img = K.face_raw(th_u, 7)
        l = lay()
        img[5:12, 3:13] = DEEP
        img[5, 3:13] = IRON
        for x in (5, 8, 11):
            img[7:10, x] = INK
            img[7, x] = SLATE
        if st:
            for x in (5, 8, 11):
                img[8, x - 3] = RIME
                img[8, x - 2] = IRON
        return img

    th_u = theme(key="undercroft", label="The Undercroft", region="The Undercroft", where="Floor B1, the archive",
                 seed=111000, fstyle="plank", floor=[INK, MAROON, BARK, LEATHER, TAN], fkinds=["plain", "speck", "crack", "patchy"],
                 top=[INK, INK, MAROON, BARK], tstyle="plank", face=[INK, MAROON, BARK, LEATHER], lip=LEATHER, wstyle="shelf",
                 books=BOOKS, rock=(MAROON, BARK, LEATHER, TAN), gate=("planks", (TAN, LEATHER, BARK)), d0=d0, d1=d1, tdet=tdet, fdet=fdet,
                 cellprops={"crystal_3": c_books, "crystal_5": c_rack, "spike": c_candle, "pebbles": c_scrap},
                 labels={"crystal_3": "book_stack", "crystal_5": "scroll_rack", "spike": "candle_stand", "pebbles": "paper_scraps",
                         "floor_detail_0": "carpet_runner", "floor_detail_1": "spilled_books", "wall_face_detail": "rune_spines",
                         "wall_top_detail": "shelf_top"},
                 room="hall")
    strips = {"reading_lamp": states([lamp(0), lamp(1), lamp(2)], ["lit_0", "lit_1", "out"], fps=4,
                                     note="reading lamp: a 96 px light, in one room in three; play lit_0/lit_1 slowly", solid=(8, 6)),
              "splicing_bench": states([bench(0), bench(1), bench(2)], ["idle", "working_0", "working_1"], fps=4,
                                       note="the Splicing Bench, 32x20; three slots; soul-coloured glow while it works", solid=(28, 8)),
              "dart_wall": states([dart(0), dart(1)], ["idle", "firing"], kind="hazard", note="replaces a wall_face cell; dart walls between stacks")}
    spec = [("crystal_3", 2, 3), ("crystal_5", 6, 3), ("spike", 9, 4), ("reading_lamp:0", 4, 5), ("splicing_bench", 6, 5),
            ("pebbles", 2, 7), ("floor_detail_0", 8, 6), ("floor_detail_1", 4, 7), ("doorway_closed", 3, 2)]
    return th_u, strips, spec


# =================================================================== build
def build_one(fam, name):
    th, strips, spec = REGISTRY[name]()
    cells = K.build_cells(th)
    K.write_atlas(fam, th, cells, strips)
    path = K.contact(th, cells, strips, spec)
    return path


def build(only=None) -> None:
    fam = style.Family("fam_floors")
    names = only or list(REGISTRY)
    for n in names:
        print(n, build_one(fam, n))
    import json
    frag = style.MANIFESTS / "fam_floors.json"
    if only and frag.exists():
        old = json.loads(frag.read_text(encoding="utf-8"))
        old.update(fam.entries)
        fam.entries = old
    fam.write()


if __name__ == "__main__":
    build(sys.argv[1:] or None)
