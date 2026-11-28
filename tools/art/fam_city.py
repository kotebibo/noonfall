"""Dunmarrow, the walled city, as five ward atlases of 60 tiles (10 x 6, 16 x 16) with their own JSON.

    python tools/art/build_all.py fam_city          # all five
    python tools/art/fam_city.py ashlot             # from tools/art, just one

Wards (the 14 wards of Dunmarrow.md fall into five looks):
    crownward  the court, the Blind Auction, the cathedral of the Triune Lamp, the brood-house
    scales     the four Scales: bank, Assay House, Guild hall, Makers' Hall, market stalls, the Spire
    greenward  farms and resorts: library, grove, pact-ring, cottages
    gatewards  the seven Gatewards: portal plazas, temples, Guild desks, smithies, training grounds, the Noon Wall
    ashlot     the exile slum: the Lampless fence, black market, the way out of the walls

Output (game/assets/sprites/tiles/): <ward>_atlas.png + .json, plus prop strips <ward>_<prop>.png.
Atlas layout, same in all five (col, row); rows 0 to 3 are common, rows 4 and 5 are ward-specific (names in each JSON):
    row 0  street_0 street_1 street_2 street_3 street_worn street_detail_0 street_detail_1 kerb_n kerb_s kerb_e
    row 1  roof_0 roof_1 roof_2 roof_edge_n roof_edge_w roof_edge_e roof_corner_nw roof_corner_ne roof_ridge roof_detail
    row 2  facade_0 facade_1 facade_window facade_shutters facade_door facade_door_open facade_shopfront facade_end_w facade_end_e facade_sign
    row 3  wall_top_0 wall_top_1 wall_face_0 wall_face_1 wall_crenel gate_arch_l gate_arch_r gate_portcullis gate_floor kerb_w
View: three-quarter top-down. A building is rows of roof (roof_edge_n on its north row, roof_corner_* at its north corners,
roof_edge_w/e on its sides) with a facade row on its south side; facades are 16 px tall and tile along x.
Street tiles are opaque. Roofs, facades and the city wall are opaque; rows 4 and 5 are either opaque (facade-type) or props on
transparent (draw street_0 first): the JSON says which ('kind').
Lit windows and lamps use Lantern yellow because they are real light sources; nothing else does.
"""

from __future__ import annotations

import json
import math
import sys

import numpy as np

import pixel
import style
import tilekit as K
from fam_floors import lay, line, px
from pixel import blend, canvas, ellipse_mask, outline, polygon_mask, rng, shift
from sheet import Sheet
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON, PINE, RIME,
                   SHADOW, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, SPRITES)
from tilekit import T, anim, ell, finish, states, vol, poly, one, stone_up, bones

OUT = SPRITES / "tiles"
COMMON = [
    "street_0", "street_1", "street_2", "street_3", "street_worn", "street_detail_0", "street_detail_1", "kerb_n", "kerb_s", "kerb_e",
    "roof_0", "roof_1", "roof_2", "roof_edge_n", "roof_edge_w", "roof_edge_e", "roof_corner_nw", "roof_corner_ne", "roof_ridge", "roof_detail",
    "facade_0", "facade_1", "facade_window", "facade_shutters", "facade_door", "facade_door_open", "facade_shopfront", "facade_end_w", "facade_end_e", "facade_sign",
    "wall_top_0", "wall_top_1", "wall_face_0", "wall_face_1", "wall_crenel", "gate_arch_l", "gate_arch_r", "gate_portcullis", "gate_floor", "kerb_w",
]
ROLES = {
    "street_0": "street paving; seamless with all street tiles", "street_worn": "street, worn and darker", "street_detail_0": "street with a drain cover",
    "street_detail_1": "street with the ward's own inlay", "kerb_n": "street with a kerb along its north edge (below a facade)",
    "kerb_s": "street with a kerb along its south edge (above a roof)", "kerb_e": "kerb on the east edge", "kerb_w": "kerb on the west edge",
    "roof_0": "roof top, interior; seamless", "roof_edge_n": "roof, eave to the north", "roof_edge_w": "roof, eave to the west", "roof_edge_e": "roof, eave to the east",
    "roof_corner_nw": "roof corner, north-west", "roof_corner_ne": "roof corner, north-east", "roof_ridge": "roof with a ridge cap", "roof_detail": "roof with a chimney",
    "facade_0": "building wall face, 16 px tall, tiles along x", "facade_window": "wall with a window", "facade_shutters": "wall with a shuttered window",
    "facade_door": "wall with a closed door", "facade_door_open": "wall with an open door", "facade_shopfront": "wall with an awning and counter",
    "facade_end_w": "end of a facade run (west)", "facade_end_e": "end of a facade run (east)", "facade_sign": "wall with a hanging sign",
    "wall_top_0": "city wall top", "wall_face_0": "city wall face", "wall_crenel": "city wall top with battlements", "gate_arch_l": "gate arch, left half (facade height)",
    "gate_arch_r": "gate arch, right half", "gate_portcullis": "gate opening with portcullis (replaces arch interior)", "gate_floor": "gate threshold paving",
}


# ================================================================== themes
def ward(**kw):
    c = dict(seed=1, ground_style="flag", fcell=5.5, seam=0.8, ground=[DEEP, SLATE, STEEL, ICE, RIME], fw=[.06, .70, .2, .04, 0], fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0],
             kerb=(ICE, STEEL, SLATE), roof=[DEEP, SLATE, STEEL, ICE], face_style="stone", face=[INK, DEEP, SLATE, STEEL], timber=(LEATHER, BARK, MAROON),
             trim=(TAN, LEATHER, BARK), glass=(SLATE, DEEP, ICE), shutter=(PINE, GOBLIN, VENOM), awning=(BRICK, FAIR), sign=(BARK, TAN, FAIR), lit=True,
             door=(LEATHER, BARK, MAROON), wall=[INK, DEEP, SLATE, STEEL], wall_lip=ICE, detail1="star")
    c.update(kw)
    c["gth"] = K.theme(key=c["key"], label=c["label"], seed=c["seed"], fstyle=c["ground_style"], fcell=c["fcell"], seam=c["seam"], floor=c["ground"], fw=c["fw"],
                       fcells=c["fcells"], fwt=c["fwt"], top=c["roof"], face=c["face"], lip=c["roof"][2], wstyle="masonry", rock=c["roof"], tstyle="cobble",
                       d0=None, tdet=None, fdet=None, cellprops={})
    c["fth"] = K.theme(key=c["key"], label=c["label"], seed=c["seed"], fstyle="noise", floor=c["ground"], top=c["roof"], face=c["face"], lip=c["roof"][2],
                       wstyle={"stone": "brick", "plank": "plank", "marble": "slab", "plaster": "slab"}[c["face_style"]], rock=c["roof"], d0=None, tdet=None, fdet=None, cellprops={})
    c["wth"] = K.theme(key=c["key"], label=c["label"], seed=c["seed"], fstyle="noise", floor=c["ground"], top=c["wall"], face=c["wall"], lip=c["wall_lip"],
                       tstyle="cobble", wstyle="masonry", rock=c["wall"], d0=None, tdet=None, fdet=None, cellprops={})
    return c


# ================================================================== ground, kerbs, roofs
def street(c, seed, kind="plain"):
    return K.floor_rgba(c["gth"], seed, kind)


def kerb(c, base, side):
    img = base.copy()
    hi, mid, lo = c["kerb"]
    if side == "n":
        img[0, :], img[1, :], img[2, :] = INK, hi, mid
        img[3, :] = lo
        for x in range(0, 16, 5):
            img[1:3, x] = lo
    elif side == "s":
        img[13, :], img[14, :], img[15, :] = hi, mid, INK
        img[12, :] = np.where((np.arange(16) % 3 == 0)[:, None], lo, img[12, :]) if False else img[12, :]
        for x in range(2, 16, 5):
            img[13:15, x] = lo
    elif side == "w":
        img[:, 0], img[:, 1], img[:, 2] = INK, hi, mid
        img[:, 3] = lo
        for y in range(0, 16, 5):
            img[y, 1:3] = lo
    else:
        img[:, 13], img[:, 14], img[:, 15] = hi, mid, INK
        for y in range(2, 16, 5):
            img[y, 13:15] = lo
    return img


def roof_raw(c, seed, variant=0):
    g = rng(seed)
    r = c["roof"]
    idx = np.zeros((T, T), int)
    for y in range(T):
        row = y // 4
        for x in range(T):
            xs = (x + (row % 2) * 2) % 16
            sh = xs // 4
            lv = [1, 2, 2, 2, 3][int(rng(seed + row * 9 + sh * 5 + variant * 31).integers(0, 5))]
            if y % 4 == 3:
                idx[y, x] = 0
            elif xs % 4 == 3:
                idx[y, x] = 1 if lv > 1 else 0
            else:
                idx[y, x] = lv + (1 if y % 4 == 0 and lv < 3 else 0)
    idx = np.clip(idx, 0, 3)
    return pixel.palette_map(idx, list(r))


def roof_ridge(c, seed):
    img = roof_raw(c, seed)
    r = c["roof"]
    img[5, :] = r[3]
    img[6, :] = c["ridge"][2] if "ridge" in c else r[3]
    img[7, :] = c["ridge"][1] if "ridge" in c else r[2]
    img[8, :] = c["ridge"][0] if "ridge" in c else r[0]
    img[9, :] = r[0]
    for x in range(1, 16, 4):
        img[7, x] = (c["ridge"][2] if "ridge" in c else r[3])
    return img


def roof_chimney(c, seed):
    img = roof_raw(c, seed + 3)
    l = lay()
    l[4:11, 4:11] = SLATE
    l[4:11, 4:6] = STEEL
    l[4:11, 9:11] = DEEP
    for y in (6, 9):
        l[y, 4:11] = DEEP
    l[3:5, 3:12] = IRON
    l[3, 3:12] = RIME
    l[4, 5:10] = INK
    return style.stamp(img, K.outline(l, INK) if hasattr(K, "outline") else outline(l, INK))


# ================================================================== facades
def facade_raw(c, seed, crack=False):
    st = c["face_style"]
    fth = c["fth"]
    if st == "plaster":
        g = rng(seed)
        r = c["face"]
        img = np.zeros((T, T, 4), np.uint8)
        f = pixel.fbm(T, T, [8, 4], [1.0, 0.6], seed)
        idx = np.where(f < 0.25, 1, 2)
        idx = pixel.clean_orphans(idx, True, 2)
        img = pixel.palette_map(idx, list(r))
        img[:, 0] = c["timber"][1]
        img[:, 15] = c["timber"][2]
        img[:, 1] = np.where((idx[:, 1] == 2)[:, None], r[3], img[:, 1])
        img[8, :] = c["timber"][1]
        img[9, :] = c["timber"][2]
        img[13:15, :] = np.where((np.arange(16) % 2 == 0)[:, None], r[1], r[0]) if False else img[13:15, :]
        img[13, :] = r[1]
        img[14, :] = r[0]
        img[0, :] = INK
        img[1, :] = c["roof"][1]
        img[2, :] = c["roof"][2]
        img[3, :] = r[0]
        if crack:
            line(img, 7, 4, 6, 7, r[0])
            line(img, 6, 10, 9, 13, r[0])
        return img
    img = K.face_raw(fth, seed, crack)
    img[1, :] = c["roof"][1]
    img[2, :] = c["roof"][2]
    return img


def win(img, c, lit, x0=4, x1=12, y0=5, y1=12, shutters=False):
    tr = c["trim"]
    img[y0 - 1:y1 + 1, x0 - 1:x1 + 1] = tr[1]
    img[y0 - 1, x0 - 1:x1 + 1] = tr[0]
    img[y0 - 1:y1 + 1, x0 - 1] = tr[0]
    img[y1, x0 - 1:x1 + 1] = tr[2]
    g1, g2, g3 = c["glass"]
    img[y0:y1, x0:x1] = g2
    if lit:
        img[y0:y1, x0:x1] = FLAME
        img[y0 + 1:y1 - 1, x0 + 1:x1 - 1] = LANTERN
    else:
        img[y0:y1, x0:x1] = g1
        img[y0, x0:x1] = g2
        img[y0 + 1:y0 + 3, x0 + 1:x0 + 3] = g3
    mx = (x0 + x1) // 2
    img[y0:y1, mx] = tr[1]
    img[(y0 + y1) // 2, x0:x1] = tr[1]
    if shutters:
        sh = c["shutter"]
        for (a, b) in ((x0 - 3, x0 - 1), (x1 + 1, x1 + 3)):
            img[y0 - 1:y1 + 1, a:b] = sh[1]
            img[y0 - 1:y1 + 1, a] = sh[2]
            for y in range(y0, y1, 2):
                img[y, a + 1:b] = sh[0]
    return img


def door(img, c, openm=False, x0=5, x1=11, y0=5):
    tr = c["trim"]
    dl, db, dd = c["door"]
    img[y0 - 1:16, x0 - 1:x1 + 1] = tr[1]
    img[y0 - 1, x0:x1] = tr[0]
    img[y0 - 1:16, x0 - 1] = tr[0]
    img[y0:16, x0:x1] = db
    img[y0, x0] = tr[1]
    img[y0, x1 - 1] = tr[1]
    if openm:
        img[y0:15, x0:x1] = INK
        img[y0 + 2:15, x0 + 1:x1 - 1] = DEEP
        img[y0 + 5:15, x0 + 2:x1 - 2] = c["door"][2] if False else MAROON
        px(img, [(x0 + 2, y0 + 7), (x0 + 3, y0 + 7)], FLAME)
    else:
        img[y0:16, x0:x0 + 1] = dl
        img[y0 + 1:16, x0 + (x1 - x0) // 2] = dd
        for y in (y0 + 3, y0 + 8):
            if y < 15:
                img[y, x0:x1] = dd
        px(img, [(x1 - 2, min(y0 + 6, 14)), (x0 + (x1 - x0) // 2 - 1, min(y0 + 6, 14))], FLAME if c["lit"] and False else RIME)
    img[15, x0 - 1:x1 + 1] = INK
    img[14, x0 - 1:x1 + 1] = tr[2]
    return img


def shopfront(img, c):
    a, b = c["awning"]
    for x in range(16):
        col = a if (x // 2) % 2 == 0 else b
        img[3:7, x] = col
        img[3, x] = INK
    img[6, :] = np.where(((np.arange(16) // 2) % 2 == 0)[:, None], DEEP, img[6, :]) if False else img[6, :]
    for x in range(0, 16, 2):
        img[7, x] = a if (x // 2) % 2 == 0 else b
    img[8:15, 1:15] = DEEP
    img[8:15, 1] = INK
    img[8:10, 2:14] = INK
    tr = c["trim"]
    img[11:14, 1:15] = tr[1]
    img[11, 1:15] = tr[0]
    img[13, 1:15] = tr[2]
    for (x, col) in [(3, FAIR), (6, c["awning"][0]), (9, TAN), (12, RIME)]:
        img[9:11, x:x + 2] = col
    img[14, :] = DEEP
    img[15, :] = INK
    return img


def sign(img, c, icon="coin"):
    bk, bd, bg = c["sign"]
    img[4, 1:9] = IRON
    img[4:7, 1] = IRON
    img[5, 9] = IRON
    img[6:13, 4:13] = bd
    img[6, 4:13] = bk
    img[6:13, 4] = bk
    img[12, 4:13] = INK
    img[7:12, 5:12] = bg if False else bd
    if icon == "coin":
        for (x, y) in [(7, 8), (8, 8), (9, 8), (7, 9), (9, 9), (7, 10), (8, 10), (9, 10)]:
            img[y, x] = bg
    elif icon == "scales":
        img[8, 6:11] = bg
        img[7:11, 8] = bg
        img[9, 6:8] = bg
        img[9, 9:11] = bg
    elif icon == "lamp":
        img[7:11, 7:10] = bg
        img[8:10, 8] = FLAME
    elif icon == "book":
        img[8:11, 6:11] = bg
        img[8:11, 8] = bd
    elif icon == "anvil":
        img[8, 6:11] = bg
        img[9, 7:10] = bg
        img[10, 6:11] = bg
    elif icon == "unlit":
        img[7:11, 7:10] = bg
        img[8:10, 8] = INK
    return img


def vault_door(img, c):
    img[4:15, 2:14] = IRON
    img[4:15, 2:4] = RIME
    img[4:15, 12:14] = SLATE
    ell_ = lay()
    ell(ell_, 8, 10, 4.6, 4.6, (SLATE, STEEL, RIME))
    img = style.stamp(img, ell_)
    img[8:13, 7:10] = DEEP
    img[9:12, 8] = IRON
    for (x, y) in [(4, 5), (11, 5), (4, 13), (11, 13)]:
        img[y, x] = DEEP
    img[15, :] = INK
    return img


def church_window(img, c):
    img[3:15, 3:13] = c["trim"][1]
    img[3:15, 3] = c["trim"][0]
    img[3, 5:11] = c["trim"][0]
    panes = [(4, 4, SOUL_DARK), (7, 4, FLAME), (4, 8, FLAME), (7, 8, PINE), (4, 11, SOUL_LIGHT), (7, 11, SOUL_DARK)]
    img[4:14, 4:12] = DEEP
    for (x, y, col) in [(4, 4, SOUL_DARK), (8, 4, SOUL_LIGHT), (4, 7, SOUL_LIGHT), (8, 7, FLAME), (4, 10, FLAME), (8, 10, SOUL_DARK)]:
        img[y:y + 3, x:x + 3] = col
        img[y, x] = WHITE if col == FLAME else img[y, x]
    img[4, 4:12] = DEEP
    img[15, :] = INK
    return img


def forge_front(img, c):
    img[5:15, 2:14] = INK
    img[4, 3:13] = IRON
    img[6:15, 3:13] = MAROON
    for x in range(4, 12):
        h = 3 + (x * 5) % 4
        img[15 - h:15, x] = EMBER
        img[15 - h + 1:15, x] = FLAME if x % 2 else EMBER
    img[12:15, 6:10] = FLAME
    img[13:15, 7:9] = LANTERN
    img[10, 3:13] = IRON
    img[15, :] = INK
    return img


def columns_face(img, c):
    tr = c["trim"]
    for x in (1, 6, 11):
        img[3:15, x:x + 3] = c["face"][3]
        img[3:15, x] = WHITE if c["face"][3] != WHITE else RIME
        img[3:15, x + 2] = c["face"][1]
        img[3:5, x - 1:x + 4] = tr[0]
        img[13:15, x - 1:x + 4] = tr[1]
    img[8:11, 4:6] = DEEP
    img[8:11, 9:11] = DEEP
    return img


def gap_face(img, c):  # the way out of the walls: a broken wall with a dark gap
    img[4:15, 4:12] = INK
    img[4, 5:11] = DEEP
    for (x, y) in [(4, 4), (11, 4), (3, 6), (12, 7), (4, 10), (11, 11)]:
        img[y, x] = c["face"][0]
    img[10:14, 5:11] = DEEP
    px(img, [(6, 13), (9, 12), (8, 14)], SLATE)
    img[15, :] = INK
    return img


def boards(img, c):
    img[5:12, 3:13] = c["door"][1]
    for y in (6, 9):
        img[y, 3:13] = c["door"][2]
    for (x0, y0, x1, y1) in [(3, 5, 12, 11), (12, 5, 3, 11)]:
        line(img, x0, y0, x1, y1, c["door"][0])
    img[4:6, 2:14] = c["door"][2]
    img[11:13, 2:14] = c["door"][2]
    return img


def patch(img, c, k):
    cols = [c["awning"][0], c["awning"][1], c["sign"][1]]
    for (x, y, w_, h_) in [(2, 5, 6, 5), (8, 8, 6, 5)][:2]:
        col = cols[(k + x) % 3]
        img[y:y + h_, x:x + w_] = col
        img[y, x:x + w_] = col
        img[y + h_ - 1, x:x + w_] = c["face"][0]
        img[y:y + h_, x] = c["face"][0]
        for i in range(1, w_ - 1, 2):
            img[y + 1 + (i % 2), x + i] = c["face"][0]
    return img


def tower_slit(img, c):
    img[3:15, 6:10] = c["face"][2]
    img[4:13, 7:9] = INK
    img[7:9, 7:9] = DEEP
    for y in (3, 13):
        img[y, 5:11] = c["face"][3]
    px(img, [(7, 6), (8, 10)], SOUL_LIGHT if c.get("rune") else SLATE)
    img[15, :] = INK
    return img


def banner_face(img, c, cols=(MAROON, BRICK, EMBER), emblem=FLAME):
    img[3, 3:13] = IRON
    img[4:14, 4:12] = cols[1]
    img[4:14, 4] = cols[2]
    img[4:6, 4:12] = cols[0]
    for x in range(4, 12, 2):
        img[13, x] = cols[0]
    img[14, 5:11] = np.where((np.arange(5, 11) % 2 == 0)[:, None], np.array(cols[0], np.uint8), img[14, 5:11])
    px(img, [(7, 8), (8, 8), (7, 9), (8, 9), (7, 7), (8, 10)], emblem)
    return img


def notice_face(img, c):
    img[4:13, 3:13] = c["door"][1]
    img[4, 3:13] = c["door"][0]
    img[4:13, 3] = c["door"][0]
    img[12, 3:13] = c["door"][2]
    for (x, y, w_, h_) in [(4, 5, 3, 4), (8, 6, 4, 3), (5, 10, 5, 2)]:
        img[y:y + h_, x:x + w_] = FAIR
        img[y, x:x + w_] = RIME
        img[y + 1:y + h_:2, x + 1:x + w_ - 1] = TAN
    return img


def noon_wall(img, c):  # the Noon Wall: blank name plaques
    img[3:15, :] = c["face"][2]
    for y in (4, 8, 12):
        for x in (1, 6, 11):
            img[y:y + 3, x:x + 4] = c["face"][1]
            img[y, x:x + 4] = c["face"][0]
            img[y + 1, x + 1:x + 3] = c["face"][3]
    img[1, :] = c["roof"][1]
    img[2, :] = c["roof"][2]
    img[0, :] = INK
    return img


def arch_gate(img, c, left):
    base = K.face_raw(c["wth"], 33)
    wr = c["wall"]
    yy, xx = np.mgrid[0:T, 0:T]
    cx = 16 if left else -1
    d = np.hypot(xx + 0.5 - cx, (yy - 12) * 1.0)
    op = (d < 12.5) & (yy > 2)
    img[:] = base
    img[op] = INK
    ring = (d >= 12.5) & (d < 14.5) & (yy > 1)
    img[ring] = c["wall"][3]
    img[ring & (yy < 5)] = c["wall_lip"]
    img[op & (yy >= 13)] = DEEP
    img[15, :] = INK
    return img


def portcullis(img, c):
    img[:] = INK
    for x in range(1, 16, 3):
        img[:, x] = IRON
        img[:, x + 1] = SLATE if x + 1 < 16 else IRON
    for y in range(2, 16, 5):
        img[y, :] = STEEL
        img[y + 1, :] = DEEP
    img[0:2, :] = c["wall"][3]
    px(img, [(1, 15), (4, 15), (7, 15), (10, 15), (13, 15)], RIME)
    return img


def gate_floor(c, seed):
    img = street(c, seed + 9, "plain")
    for x in (0, 15):
        img[:, x] = INK
    for y in range(2, 16, 4):
        img[y:y + 2, 6:10] = c["wall"][2]
    for y in (3, 11):
        px(img, [(2, y), (13, y)], IRON)
    return img


def wall_crenel(c, seed):
    img = K.wall_top(c["wth"], seed)
    wr = c["wall"]
    img[0:5, :] = wr[1]
    for x in range(0, 16, 6):
        img[0:5, x:x + 3] = wr[3]
        img[0, x:x + 3] = wr[3]
        img[4, x:x + 3] = wr[0]
    img[5, :] = INK
    return img


# ================================================================== props
def fin(l):
    return finish(l)


def stall(c, a, b, goods=(FAIR, TAN, EMBER)):
    l = lay()
    l[8:14, 2:14] = c["trim"][1]
    l[8, 2:14] = c["trim"][0]
    l[13, 2:14] = c["trim"][2]
    for i, x in enumerate(range(2, 14, 2)):
        col = a if i % 2 == 0 else b
        l[2:7, x:x + 2] = col
        l[2, x:x + 2] = col
    l[6, 2:14] = np.where(np.arange(2, 14)[:, None] % 4 < 2, np.array(a, np.uint8), np.array(b, np.uint8))
    l[2:7, 2] = c["trim"][0]
    l[7:13, 2] = c["trim"][2]
    for k, x in enumerate((4, 7, 10)):
        l[8:10, x:x + 2] = goods[k % len(goods)]
    return fin(l)


def lamp(lit=True, post_col=(DEEP, SLATE, STEEL)):
    l = lay(16, 32)
    l[10:29, 7:9] = post_col[1]
    l[10:29, 7] = post_col[2]
    l[27:30, 5:11] = post_col[1]
    l[27, 5:11] = post_col[2]
    l[8:11, 4:12] = post_col[1]
    l[8, 4:12] = post_col[2]
    l[3:8, 5:11] = IRON
    l[2, 6:10] = IRON
    out = fin(l)
    if lit:
        out[4:8, 6:10] = FLAME
        out[5:7, 7:9] = LANTERN
    else:
        out[4:8, 6:10] = DEEP
        out[5:7, 7:9] = SLATE
        out[4, 6] = IRON
    return out


def barrel(c):
    l = lay()
    body = ellipse_mask(T, T, 8, 9, 4.8, 5.2)
    vol(l, body, (MAROON, BARK, LEATHER))
    for y in (6, 11):
        l[y, 4:12] = IRON
    l[13:15, 4:12] = np.where(l[13:15, 4:12, 3:4] > 0, l[13:15, 4:12], 0)
    ell(l, 8, 4.4, 3.4, 1.4, (BARK, LEATHER, TAN))
    return fin(l)


def crates(c):
    l = lay()
    for (x, y, s) in [(1, 8, 7), (8, 9, 6), (4, 2, 6)]:
        l[y:y + s, x:x + s] = c["trim"][1]
        l[y, x:x + s] = c["trim"][0]
        l[y + s - 1, x:x + s] = c["trim"][2]
        l[y:y + s, x] = c["trim"][0]
        line(l, x, y, x + s - 1, y + s - 1, c["trim"][2])
    return fin(l)


def bench(c, col=None):
    col = col or c["trim"]
    l = lay()
    l[7:9, 1:15] = col[0]
    l[9:11, 1:15] = col[1]
    l[10, 1:15] = col[2]
    l[11:14, 2:4] = col[2]
    l[11:14, 12:14] = col[2]
    return fin(l)


def planter(c, flowers=(EMBER, FAIR, SOUL_LIGHT)):
    l = lay()
    l[10:14, 2:14] = c["trim"][1]
    l[10, 2:14] = c["trim"][0]
    l[13, 2:14] = c["trim"][2]
    ell(l, 8, 8, 6.0, 3.0, (PINE, GOBLIN, VENOM))
    for k, (x, y) in enumerate([(4, 6), (7, 5), (10, 7), (12, 6), (6, 8)]):
        l[y, x] = flowers[k % len(flowers)]
    return fin(l)


def fountain(f, c):
    l = lay(16, 24)
    ell(l, 8, 18, 7.4, 3.6, (SLATE, STEEL, ICE))
    l[ellipse_mask(16, 24, 8, 17.5, 5.6, 2.2)] = DEEP if False else STEEL
    l[ellipse_mask(16, 24, 8, 17.5, 5.0, 1.8)] = ICE
    l[9:17, 7:9] = IRON
    l[9:17, 7] = RIME
    ell(l, 8, 10, 3.2, 1.2, (SLATE, STEEL, RIME))
    out = fin(l)
    for i in range(4):
        y = 2 + ((i * 3 + f * 2) % 8)
        out[y:y + 2, 8 + (i % 2) * 2 - 1] = WHITE if i % 2 else RIME
    px(out, [(5, 17), (11, 18), (8, 19)], WHITE if f % 2 else RIME)
    return out


def statue(c, ramp=(SLATE, STEEL, RIME)):
    l = lay()
    l[11:14, 3:13] = ramp[0]
    l[11, 3:13] = ramp[1]
    l[8:11, 5:11] = ramp[1]
    l[8:11, 5:7] = ramp[2]
    ell(l, 8, 3.5, 2.2, 2.4, ramp)
    l[5:8, 6:10] = ramp[1]
    l[5:8, 6] = ramp[2]
    l[6, 4:6] = ramp[1]
    l[6, 10:12] = ramp[0]
    return fin(l)


def hedge(c, topiary=False):
    l = lay()
    if topiary:
        ell(l, 8, 11, 4.6, 3.0, (PINE, GOBLIN, VENOM))
        ell(l, 8, 6, 3.4, 3.2, (PINE, GOBLIN, VENOM))
        l[12:14, 7:9] = BARK
    else:
        l[5:14, 1:15] = GOBLIN
        l[5:14, 1:3] = VENOM
        l[11:14, 1:15] = PINE
        for (x, y) in [(4, 7), (9, 6), (12, 9), (6, 10)]:
            l[y, x] = VENOM
            l[y + 1, x + 1] = PINE
    return fin(l)


def carpet(c):
    img = street(c, 5)
    img[:, 3:13] = MAROON
    img[:, 4:12] = BRICK
    img[:, 3] = FLAME
    img[:, 12] = FLAME
    for y in range(1, 16, 5):
        img[y:y + 2, 7:9] = FLAME
    return img


def banner_pole(c, cols=(MAROON, BRICK, EMBER), f=0, h=32):
    l = lay(16, h)
    l[2:h - 2, 3:5] = IRON
    l[2:h - 2, 3] = RIME
    l[1, 3:5] = FLAME if cols[1] != SLATE else IRON
    for x in range(5, 14):
        dy = int(round(math.sin((x + f * 2) * 0.8) * 1.2))
        l[3 + dy:14 + dy, x] = cols[1]
        l[3 + dy, x] = cols[2]
        l[13 + dy, x] = cols[0]
    px(l, [(9, 8), (10, 8), (9, 9), (10, 9)], FLAME)
    l[h - 4:h - 1, 1:7] = SLATE
    return fin(l)


def brazier_stand(c, f=0):
    l = lay(16, 24)
    l[14:21, 6:10] = IRON
    l[14:21, 6] = RIME
    l[20:22, 3:13] = SLATE
    bowl = polygon_mask(16, 24, [(2, 11), (14, 11), (12, 15), (4, 15)], ss=4)
    vol(l, bowl, (DEEP, SLATE, STEEL))
    out = fin(l)
    fl = canvas(16, 24)
    fl[3:12, :] = K.flame_rgba(16, 9, f * 2, 4, 2.6)
    return style.stamp(out, outline(fl, INK))


def cart(c):
    l = lay()
    l[5:11, 2:14] = c["trim"][1]
    l[5, 2:14] = c["trim"][0]
    l[10, 2:14] = c["trim"][2]
    for x in (4, 11):
        ell(l, x, 12, 2.2, 2.2, (BARK, LEATHER, TAN))
        l[12, x] = INK
    l[7:9, 3:13] = np.where(l[7:9, 3:13, 3:4] > 0, c["awning"][1], 0)
    l[3:5, 13:15] = c["trim"][2]
    return fin(l)


def tree(c, f=0, big=True):
    h = 32 if big else 24
    l = lay(16, h)
    l[h - 12:h - 2, 7:9] = BARK
    l[h - 12:h - 2, 7] = LEATHER
    l[h - 4:h - 2, 5:11] = BARK
    sway = (0, 1, 0, -1)[f % 4]
    for (cx, cy, rx, ry) in [(8, h - 14, 6.5, 5.2), (5 + sway, h - 18, 4.6, 4.2), (11 + sway, h - 18, 4.8, 4.4), (8 + sway, h - 22, 5.0, 4.4)]:
        ell(l, cx, cy, rx, ry, (PINE, GOBLIN, VENOM))
    return fin(l)


def fence(c):
    l = lay()
    for x in (2, 7, 12):
        l[4:14, x:x + 2] = c["trim"][1]
        l[4:14, x] = c["trim"][0]
        l[4, x:x + 2] = c["trim"][0]
    for y in (6, 10):
        l[y:y + 2, 1:15] = c["trim"][1]
        l[y, 1:15] = c["trim"][0]
    return fin(l)


def haystack(c):
    l = lay()
    ell(l, 8, 9, 6.4, 5.2, (LEATHER, TAN, FAIR))
    for (x, y) in [(5, 7), (8, 5), (10, 9), (6, 11)]:
        line(l, x, y, x + 2, y - 1, FAIR)
    l[13, 3:13] = LEATHER
    return fin(l)


def well(c):
    l = lay()
    ell(l, 8, 11, 6.0, 3.4, (SLATE, STEEL, ICE))
    l[ellipse_mask(T, T, 8, 10.5, 3.8, 1.8)] = DEEP
    l[3:10, 3:5] = c["trim"][1]
    l[3:10, 11:13] = c["trim"][1]
    l[2:4, 2:14] = c["trim"][0]
    l[4:8, 8] = LEATHER
    return fin(l)


def stones_ring(c):
    l = lay()
    for k in range(6):
        a = k * math.pi / 3
        x = int(round(8 + 5.2 * math.cos(a)))
        y = int(round(9 + 3.2 * math.sin(a)))
        K.rock(l, x, y, 1.9, 2.4, (DEEP, SLATE, STEEL, ICE))
        l[y - 2, x] = ICE
    px(l, [(8, 8), (7, 9), (9, 9)], PINE)
    return fin(l)


def flower_bed(c):
    img = street(c, 12)
    return planter(c)


def dummy(c):
    l = lay()
    l[3:13, 7:9] = BARK
    l[6:8, 3:13] = BARK
    ell(l, 8, 4, 2.6, 2.6, (BARK, LEATHER, TAN))
    ell(l, 8, 9, 3.4, 3.0, (BARK, LEATHER, TAN))
    l[12:14, 5:11] = SLATE
    px(l, [(7, 8), (8, 9), (9, 8)], MAROON)
    return fin(l)


def weapon_rack(c):
    l = lay()
    l[4:14, 2:4] = BARK
    l[4:14, 12:14] = BARK
    l[5, 2:14] = LEATHER
    l[9, 2:14] = LEATHER
    for x in (5, 7, 9, 11):
        l[1:5, x] = RIME
        l[4, x] = IRON
    l[6:10, 5:6] = IRON
    l[6:10, 9:10] = LEATHER
    return fin(l)


def trash_heap(c):
    l = lay()
    ell(l, 8, 10, 6.6, 3.8, (INK, DEEP, SLATE))
    for (x, y, col) in [(5, 8, TAN), (8, 6, FAIR), (10, 9, BRICK), (6, 11, IRON), (11, 11, LEATHER)]:
        l[y:y + 2, x:x + 2] = col
    return fin(l)


def ladder(c):
    l = lay()
    l[1:15, 4:6] = BARK
    l[1:15, 10:12] = BARK
    l[1:15, 4] = LEATHER
    l[1:15, 10] = LEATHER
    for y in range(3, 15, 3):
        l[y, 5:11] = LEATHER
    return fin(l)


def laundry(f, c):
    l = lay(16, 24)
    l[6:22, 1:3] = BARK
    l[6:22, 13:15] = BARK
    line(l, 2, 7, 14, 8 + (f % 2), IRON)
    for k, (x, col) in enumerate([(4, FAIR), (8, c["awning"][0]), (11, RIME)]):
        dy = (f + k) % 2
        l[8:15 + dy, x:x + 3] = col
        l[8, x:x + 3] = IRON
        l[14 + dy, x:x + 3] = SLATE if col != RIME else STEEL
    return fin(l)


def campfire(f, c):
    l = lay()
    for (x0, y0, x1, y1) in [(3, 12, 13, 10), (3, 10, 13, 12)]:
        line(l, x0, y0, x1, y1, BARK)
        line(l, x0, y0 + 1, x1, y1 + 1, MAROON)
    ell(l, 8, 11, 5.2, 2.4, (INK, DEEP, SLATE)) if False else None
    out = fin(l)
    fl = canvas(16, 16)
    fl[3:12, :] = K.flame_rgba(16, 9, f, 4, 2.6)
    return style.stamp(out, outline(fl, INK))


def portal_ring(f):
    l = canvas(32, 32)
    yy, xx = np.mgrid[0:32, 0:32]
    d = np.hypot(xx - 15.5, yy - 15.5)
    l[d < 15.5] = SLATE
    l[d < 14] = DEEP
    l[d < 11.5] = SOUL_DARK
    l[(d < 8.5)] = DEEP
    l[(d < 7)] = SOUL_DARK
    l[(d < 4.5) & ((xx + yy + f * 2) % 4 < 2)] = SOUL_LIGHT
    l[d < 2.2] = WHITE if f % 2 else SOUL_LIGHT
    for k in range(12):
        a = k * math.pi / 6
        x = int(round(15.5 + 12.8 * math.cos(a)))
        y = int(round(15.5 + 12.8 * math.sin(a)))
        l[y:y + 2, x:x + 2] = SOUL_LIGHT if (k + f) % 3 == 0 else STEEL
    return l


def portal_floor(c, f):
    img = street(c, 8)
    yy, xx = np.mgrid[0:T, 0:T]
    d = np.hypot(xx - 7.5, yy - 7.5)
    ring = (d >= 5.0) & (d < 7.4)
    img[ring] = SLATE
    img[(d >= 3.0) & (d < 5.0)] = SOUL_DARK
    img[d < 3.0] = SOUL_LIGHT if f else SOUL_DARK
    for k in range(8):
        a = k * math.pi / 4
        px(img, [(int(round(7.5 + 6.2 * math.cos(a))), int(round(7.5 + 6.2 * math.sin(a))))], STEEL if (k + f) % 2 else RIME)
    return img


def grass_tile(c, seed, flowers=False):
    g = K.theme(key="g", label="g", seed=seed, fstyle="grass", floor=[PINE, GOBLIN, GOBLIN, VENOM, VENOM], fw=[.06, .70, .20, .04, 0],
                tuft=6.5, tuft_lv=3, top=[PINE, GOBLIN, VENOM, VENOM], face=[PINE, GOBLIN, VENOM, VENOM], lip=VENOM, rock=[PINE, GOBLIN, VENOM, VENOM],
                d0=None, tdet=None, fdet=None, cellprops={})
    img = K.floor_rgba(g, seed)
    if flowers:
        for (x, y, col) in [(3, 4, FAIR), (10, 3, EMBER), (6, 10, SOUL_LIGHT), (12, 11, FAIR), (8, 7, EMBER)]:
            img[y, x] = col
    return img


def puddle(c, seed):
    img = street(c, seed)
    l = lay()
    ell(l, 8, 8.5, 5.4, 3.0, (DEEP, STEEL, ICE))
    px(l, [(6, 7), (7, 7)], RIME)
    return style.stamp(img, l)


def drain(c, seed):
    img = street(c, seed)
    l = lay()
    ell(l, 8, 8, 4.6, 4.6, (DEEP, SLATE, STEEL))
    l[ellipse_mask(T, T, 8, 8, 3.2, 3.2)] = INK
    for x in (6, 8, 10):
        l[5:11, x] = SLATE
    return style.stamp(img, outline(l, INK))


def inlay(c, seed, kind):
    img = street(c, seed)
    if kind == "star":
        for (x, y) in [(7, 3), (7, 12), (3, 7), (12, 7)]:
            img[y:y + 2, x:x + 2] = FLAME
        px(img, [(7, 7), (8, 8), (7, 8), (8, 7)], TAN)
        px(img, [(4, 4), (11, 11), (11, 4), (4, 11)], TAN)
    elif kind == "coins":
        for (x, y) in [(3, 4), (9, 6), (5, 11), (11, 12)]:
            img[y:y + 2, x:x + 2] = TAN
            img[y, x] = FAIR
    elif kind == "flowers":
        for (x, y, col) in [(3, 4, FAIR), (10, 3, EMBER), (6, 10, SOUL_LIGHT), (12, 11, FAIR)]:
            img[y, x] = col
            img[y + 1, x] = GOBLIN
    elif kind == "arrow":
        img[7:9, 3:13] = c["kerb"][1]
        poly(img, [(12, 5), (15, 8), (12, 11)], c["kerb"][1])
    elif kind == "puddle":
        return puddle(c, seed)
    return img


def lamp_strip(c, lit=True):
    return anim([lamp(True if lit else False)] if False else [lamp(lit), lamp(lit)], fps=2, names=["lit_0", "lit_1"])


# ================================================================== atlas builder
def build_common(c):
    s = c["seed"]
    d = {}
    for i, k in enumerate(["plain", "pebbles", "crack", "patchy"]):
        d[f"street_{i}"] = street(c, s + i * 17, k)
    d["street_worn"] = street(c, s + 70, "speck")
    d["street_detail_0"] = drain(c, s + 71)
    d["street_detail_1"] = inlay(c, s + 72, c["detail1"])
    base = d["street_0"]
    d["kerb_n"] = kerb(c, street(c, s + 80), "n")
    d["kerb_s"] = kerb(c, street(c, s + 81), "s")
    d["kerb_e"] = kerb(c, street(c, s + 82), "e")
    d["kerb_w"] = kerb(c, street(c, s + 83), "w")
    for i in range(3):
        d[f"roof_{i}"] = roof_raw(c, s + 100 + i * 7, i)
    r0 = d["roof_0"]
    hi, lo = c["roof"][3], c["roof"][0]
    d["roof_edge_n"] = K.piece(r0, ("N",), hi=hi, lo=lo)
    d["roof_edge_w"] = K.piece(r0, ("W",), hi=hi, lo=lo)
    d["roof_edge_e"] = K.piece(r0, ("E",), hi=hi, lo=lo)
    d["roof_corner_nw"] = K.piece(r0, ("N", "W"), rounds=("tl",), hi=hi, lo=lo)
    d["roof_corner_ne"] = K.piece(r0, ("N", "E"), rounds=("tr",), hi=hi, lo=lo)
    d["roof_ridge"] = roof_ridge(c, s + 120)
    d["roof_detail"] = roof_chimney(c, s + 130)
    fh, fl = c["face"][3], c["face"][0]
    f0, f1 = facade_raw(c, s + 200), facade_raw(c, s + 201)
    d["facade_0"] = K.piece(f0, ("S",), hi=fh, lo=fl)
    d["facade_1"] = K.piece(f1, ("S",), hi=fh, lo=fl)
    d["facade_window"] = K.piece(win(facade_raw(c, s + 202), c, c["lit"]), ("S",), hi=fh, lo=fl)
    d["facade_shutters"] = K.piece(win(facade_raw(c, s + 203), c, False, shutters=True), ("S",), hi=fh, lo=fl)
    d["facade_door"] = K.piece(door(facade_raw(c, s + 204), c, False), ("S",), hi=fh, lo=fl)
    d["facade_door_open"] = K.piece(door(facade_raw(c, s + 205), c, True), ("S",), hi=fh, lo=fl)
    d["facade_shopfront"] = K.piece(shopfront(facade_raw(c, s + 206), c), ("S",), hi=fh, lo=fl)
    d["facade_end_w"] = K.piece(f0, ("S", "W"), rounds=("bl",), hi=fh, lo=fl)
    d["facade_end_e"] = K.piece(f0, ("S", "E"), rounds=("br",), hi=fh, lo=fl)
    d["facade_sign"] = K.piece(sign(facade_raw(c, s + 207), c, c.get("icon", "coin")), ("S",), hi=fh, lo=fl)
    wh, wl = c["wall"][3], c["wall"][0]
    d["wall_top_0"] = K.wall_top(c["wth"], s + 300)
    d["wall_top_1"] = K.wall_top(c["wth"], s + 307)
    d["wall_face_0"] = K.piece(K.face_raw(c["wth"], s + 310), ("S",), hi=wh, lo=wl)
    d["wall_face_1"] = K.piece(K.face_raw(c["wth"], s + 311), ("S",), hi=wh, lo=wl)
    d["wall_crenel"] = K.piece(wall_crenel(c, s + 320), ("N",), hi=wh, lo=wl)
    d["gate_arch_l"] = arch_gate(np.zeros((T, T, 4), np.uint8), c, True)
    d["gate_arch_r"] = arch_gate(np.zeros((T, T, 4), np.uint8), c, False)
    d["gate_portcullis"] = portcullis(np.zeros((T, T, 4), np.uint8), c)
    d["gate_floor"] = gate_floor(c, s + 330)
    return d


def fx(c, s, fn, **kw):
    """A facade-type special: build a fresh facade and apply fn to it."""
    img = facade_raw(c, s)
    out = fn(img, c, **kw) if kw else fn(img, c)
    return K.piece(out, ("S",), hi=c["face"][3], lo=c["face"][0])


def assemble(c, specials):
    d = build_common(c)
    cells = {}
    names = list(COMMON)
    for (name, kind, img) in specials:
        names.append(name)
        d[name] = img
    kinds = {n: "opaque" for n in COMMON}
    for (name, kind, img) in specials:
        kinds[name] = kind
    assert len(names) == 60, (c["key"], len(names))
    return names, d, kinds


def atlas_img(names, d):
    img = canvas(10 * T, 6 * T)
    for i, n in enumerate(names):
        x, y = (i % 10) * T, (i // 10) * T
        t = d[n]
        if t.shape[:2] != (T, T):
            raise ValueError(n)
        img[y:y + T, x:x + T] = t
    return img


def write_city(fam, c, names, d, kinds, strips):
    OUT.mkdir(parents=True, exist_ok=True)
    img = atlas_img(names, d)
    name = f"{c['key']}_atlas"
    style.check(img, name)
    cellmap = {n: [i % 10, i // 10] for i, n in enumerate(names)}
    fam.sheet(img, "tiles", name, (T, T), 10, rows=6, fps=1, loop=False, pivot=(0, 0),
              extra={"atlas": True, "cols": 10, "tile_rows": 6, "cells": cellmap})
    meta = {"atlas": f"{name}.png", "tile": [T, T], "columns": 10, "rows": 6, "view": "three-quarter top-down", "label": c["label"],
            "wards": c["wards"], "layout": "rows 0 to 3 common to all five city atlases; rows 4 and 5 ward-specific",
            "cells": {}, "props": {}, "usage": [
                "Street tiles are opaque; draw roofs, facades and the city wall as opaque tiles too.",
                "A building: roof_corner_nw, roof_edge_n..., roof_corner_ne on its north row; roof_0..2 inside; roof_edge_w/e at its sides; a facade row below.",
                "Facade-type specials replace a facade tile; prop specials are transparent: draw street_0 first.",
                "kerb_n sits below a facade, kerb_s above a roof."]}
    for i, n in enumerate(names):
        e = {"col": i % 10, "row": i // 10, "kind": kinds[n]}
        if n in ROLES:
            e["role"] = ROLES[n]
        meta["cells"][n] = e
    for pname, s in strips.items():
        fn = f"{c['key']}_{pname}"
        style.check(s["img"], fn)
        pivot = s["pivot"] or (s["frame"][0] // 2, s["frame"][1] - 1)
        extra = {"frame_names": s["names"] or [], "kind": s["kind"]}
        if s["note"]:
            extra["note"] = s["note"]
        fam.sheet(s["img"], "tiles", fn, s["frame"], s["frames"], fps=s["fps"], loop=s["loop"], pivot=pivot, extra=extra)
        meta["props"][pname] = {"file": f"{fn}.png", "frame": list(s["frame"]), "frames": s["frames"], "fps": s["fps"], "loop": s["loop"],
                                "frame_names": s["names"] or [], "note": s["note"] or ""}
    (OUT / f"{name}.json").write_text(json.dumps(meta, indent=1) + "\n", encoding="utf-8")


# ================================================================== the scene and the sheet
def building(d, x0, y0, w, rows, facade_names, put):
    """Roof block with a facade row beneath: rows of roof, then facade tiles."""
    for r in range(rows):
        for i in range(w):
            if r == 0:
                n = "roof_corner_nw" if i == 0 else "roof_corner_ne" if i == w - 1 else "roof_edge_n"
            elif i == 0:
                n = "roof_edge_w"
            elif i == w - 1:
                n = "roof_edge_e"
            else:
                n = ["roof_0", "roof_1", "roof_ridge", "roof_2", "roof_detail"][(i + r) % 5] if r == rows // 2 else ["roof_0", "roof_1", "roof_2"][(i * 2 + r) % 3]
            put(n, x0 + i, y0 + r)
    for i in range(w):
        n = facade_names[i % len(facade_names)]
        if i == 0:
            n = "facade_end_w"
        if i == w - 1:
            n = "facade_end_e"
        if 0 < i < w - 1:
            n = facade_names[(i - 1) % len(facade_names)]
        put(n, x0 + i, y0 + rows)


def scene(c, names, d, props, facades_a, facades_b, special_facades, scene_props):
    W, H = 15, 10
    img = canvas(W * T, H * T, INK)
    g = rng(5)

    def put(n, x, y):
        if n not in d:
            n = "street_0"
        blend(img, d[n], x * T, y * T)

    for y in range(H):
        for x in range(W):
            put(f"street_{int(g.integers(0, 4))}", x, y)
    # north building: facade row at y = 3, roof rows 1-2, and a roof row 0
    building(d, 1, 0, 8, 3, facades_a, put)
    building(d, 10, 1, 5, 2, special_facades, put)
    for x in range(W):
        put("kerb_n", x, 4)
    for x in range(W):
        put("kerb_s", x, 7)
    building(d, 0, 7, 7, 3, ["roof_0"], put) if False else None
    # south roofs
    for x in range(0, 6):
        put("roof_corner_nw" if x == 0 else "roof_corner_ne" if x == 5 else "roof_edge_n", x, 8)
        put("roof_0" if 0 < x < 5 else ("roof_edge_w" if x == 0 else "roof_edge_e"), x, 9)
    for x in range(8, 15):
        put("roof_corner_nw" if x == 8 else "roof_corner_ne" if x == 14 else "roof_edge_n", x, 8)
        put("roof_ridge" if 8 < x < 14 else ("roof_edge_w" if x == 8 else "roof_edge_e"), x, 9)
    for (n, x, y) in scene_props:
        if n in d:
            put(n, x, y)
        else:
            f = props[n]
            frame = K.frames_of(f)[0]
            blend(img, frame, x * T, y * T + T - frame.shape[0])
    return img


def contact(c, names, d, strips, spec, facades_a, facades_b, special_facades):
    sh = Sheet(c["key"], width=1400)
    sh.title(f"{c['label']} atlas, 3x (rows 0-3 common, rows 4-5 ward-specific)")
    s0 = d["street_0"]
    for r in range(6):
        sh.newline()
        for col in range(10):
            n = names[r * 10 + col]
            t = d[n]
            disp = s0.copy()
            blend(disp, t)
            if t[..., 3].min() == 255:
                disp = t
            sh.add(disp, n.upper()[:15], k=3, bg=INK, gap=6)
    sh.title("street tiled 3x3 and a random mix")
    for i in range(4):
        sh.add_tiled(d[f"street_{i}"], f"street_{i}", n=3, k=2, bg=INK)
    sh.add_tiled(d["roof_0"], "roof_0 3x3", n=3, k=2, bg=INK)
    gg = rng(3)
    mix = np.concatenate([np.concatenate([d[f"street_{int(gg.integers(0, 4))}"] for _ in range(8)], axis=1) for _ in range(4)], axis=0)
    sh.add(mix, "random mix 8x4", k=2, bg=INK)
    if strips:
        sh.title("prop strips, 3x")
        for pn, s in strips.items():
            sh.add(s["img"], f"{pn} {s['frames']}f", k=3, bg=DEEP)
    sh.title(f"In context: a {c['label']} street")
    sh.add(scene(c, names, d, strips, facades_a, facades_b, special_facades, spec), f"{c['key']} street 15x10", k=3, bg=INK)
    return sh.save()


# ================================================================== the five wards
WARDS = {}


def regw(fn):
    WARDS[fn.__name__] = fn
    return fn


def S(name, kind, img):
    return (name, kind, img)


@regw
def crownward():
    c = ward(key="crownward", label="Crownward", seed=8100, wards=["Crownward"], ground_style="flag", fcell=6.5, seam=0.75,
             ground=[STEEL, IRON, ICE, RIME, WHITE], fw=[.04, .66, .22, .08, 0], kerb=(WHITE, RIME, STEEL), roof=[DEEP, SOUL_DARK, SOUL_DARK, SOUL_LIGHT],
             ridge=(BARK, TAN, FLAME), face_style="marble", face=[STEEL, IRON, ICE, RIME], trim=(FLAME, TAN, BARK), glass=(DEEP, SLATE, RIME), shutter=(DEEP, SOUL_DARK, SOUL_LIGHT),
             awning=(SOUL_DARK, FAIR), sign=(BARK, TAN, FAIR), door=(TAN, LEATHER, BARK), wall=[INK, SLATE, STEEL, RIME], wall_lip=WHITE, detail1="star", icon="lamp", rune=True)
    s = c["seed"]
    F = lambda off, fn, **kw: fx(c, s + off, fn, **kw)
    sp = [
        S("cathedral_window", "facade", F(400, church_window)),
        S("cathedral_door", "facade", F(401, lambda im, cc: door(church_window(im, cc), cc, False, x0=4, x1=12, y0=6))),
        S("auction_front", "facade", F(402, lambda im, cc: sign(shopfront(im, cc), cc, "coin"))),
        S("brood_gate", "facade", F(403, gap_face)),
        S("noble_door", "facade", F(404, lambda im, cc: door(im, cc, False, x0=4, x1=12, y0=4))),
        S("crown_banner", "facade", F(405, lambda im, cc: banner_face(im, cc, (DEEP, SOUL_DARK, SOUL_LIGHT), FLAME))),
        S("columns", "facade", F(406, columns_face)),
        S("gilt_window", "facade", F(407, lambda im, cc: win(im, cc, True, 3, 13, 4, 12))),
        S("tower_slit", "facade", F(408, tower_slit)),
        S("balustrade", "prop", fin(_baluster(c))),
        S("fountain", "prop", fountain(0, c)[8:24, :]),
        S("statue", "prop", statue(c)),
        S("gold_lamp_post", "prop", lamp(True, (BARK, TAN, FAIR))[16:32, :]),
        S("topiary", "prop", hedge(c, True)),
        S("red_carpet", "opaque", carpet(c)),
        S("planter", "prop", planter(c)),
        S("marble_bench", "prop", bench(c, (RIME, ICE, STEEL))),
        S("brazier_cold", "prop", _brazier_small(c, False)),
        S("auction_lectern", "prop", _lectern(c)),
        S("dragon_urn", "prop", _urn(c)),
    ]
    strips = {"fountain": anim([fountain(i, c) for i in range(4)], fps=4, names=[f"play_{i}" for i in range(4)], note="Crownward fountain, 16x24, solid"),
              "crown_banner_pole": anim([banner_pole(c, (DEEP, SOUL_DARK, SOUL_LIGHT), i) for i in range(4)], fps=4, names=[f"flap_{i}" for i in range(4)]),
              "street_lamp": anim([lamp(True, (BARK, TAN, FAIR)), lamp(True, (BARK, TAN, FAIR))], fps=2, names=["lit_0", "lit_1"], note="gold lamp, 16x32")}
    return c, sp, strips, ["facade_window", "facade_door", "columns", "facade_sign", "facade_window", "cathedral_window"], ["facade_0", "facade_1"], ["cathedral_window", "cathedral_door", "crown_banner"], [
        ("fountain", 6, 5), ("statue", 3, 6), ("topiary", 11, 6), ("red_carpet", 7, 6), ("marble_bench", 9, 5), ("street_lamp", 2, 5), ("crown_banner_pole", 13, 5)]


def _baluster(c):
    l = lay()
    l[5:7, 0:16] = RIME
    l[7:12, :] = 0
    for x in range(1, 16, 4):
        l[7:13, x:x + 2] = ICE
        l[7:13, x] = WHITE
    l[12:14, 0:16] = STEEL
    return l


def _brazier_small(c, lit):
    l = lay()
    l[8:14, 6:10] = IRON
    l[13:15, 4:12] = SLATE
    ell(l, 8, 7, 4.0, 2.0, (DEEP, SLATE, STEEL))
    out = fin(l)
    if lit:
        out[2:6, 6:10] = FLAME
        out[3:5, 7:9] = LANTERN
    return out


def _lectern(c):
    l = lay()
    l[8:14, 6:10] = c["trim"][1]
    l[8:14, 6] = c["trim"][0]
    poly(l, [(3, 5), (13, 5), (12, 9), (4, 9)], c["trim"][0])
    l[13, 5:11] = c["trim"][2]
    l[5:8, 5:11] = FAIR
    return fin(l)


def _urn(c):
    l = lay()
    body = polygon_mask(T, T, [(6, 3), (10, 3), (12, 8), (11, 13), (5, 13), (4, 8)], ss=4)
    vol(l, body, (SOUL_DARK, SOUL_LIGHT, WHITE) if False else (DEEP, SOUL_DARK, SOUL_LIGHT))
    l[3:5, 5:11] = FLAME
    l[13:15, 4:12] = BARK
    px(l, [(6, 6), (9, 8)], FLAME)
    return fin(l)


@regw
def scales():
    c = ward(key="scales", label="The Scales", seed=8200, wards=["First Scale", "Second Scale", "Third Scale", "Fourth Scale"], ground_style="flag", fcell=4.2, seam=0.85,
             ground=[BARK, LEATHER, TAN, FAIR, FAIR], fw=[.06, .70, .20, .04, 0], kerb=(FAIR, TAN, LEATHER), roof=[MAROON, BRICK, EMBER, FLAME], ridge=(MAROON, EMBER, FLAME),
             face_style="plaster", face=[BARK, TAN, FAIR, RIME], timber=(LEATHER, BARK, MAROON), trim=(TAN, LEATHER, BARK), glass=(SLATE, DEEP, ICE), shutter=(MAROON, BRICK, EMBER),
             awning=(BRICK, FAIR), sign=(BARK, TAN, FAIR), door=(LEATHER, BARK, MAROON), wall=[INK, DEEP, SLATE, STEEL], wall_lip=ICE, detail1="coins", icon="scales")
    s = c["seed"]
    F = lambda off, fn, **kw: fx(c, s + off, fn, **kw)
    sp = [
        S("bank_vault_door", "facade", F(400, vault_door)),
        S("bank_front", "facade", F(401, lambda im, cc: sign(columns_face(im, cc), cc, "coin"))),
        S("assay_front", "facade", F(402, lambda im, cc: sign(door(im, cc, False), cc, "scales"))),
        S("guild_hall_door", "facade", F(403, lambda im, cc: banner_face(door(im, cc, False, x0=5, x1=11, y0=8), cc, (MAROON, BRICK, EMBER), FLAME))),
        S("makers_forge_front", "facade", F(404, forge_front)),
        S("spire_wall", "facade", F(405, lambda im, cc: tower_slit(im, cc))),
        S("clan_banner", "facade", F(406, lambda im, cc: banner_face(im, cc, (DEEP, SLATE, STEEL), RIME))),
        S("wide_shopfront", "facade", F(407, lambda im, cc: sign(shopfront(im, cc), cc, "book"))),
        S("warehouse_door", "facade", F(408, lambda im, cc: door(im, cc, False, x0=3, x1=13, y0=4))),
        S("listing_board", "prop", _board(c)),
        S("stall_red", "prop", stall(c, BRICK, FAIR)),
        S("stall_green", "prop", stall(c, GOBLIN, FAIR, (VENOM, EMBER, FAIR))),
        S("stall_blue", "prop", stall(c, STEEL, RIME, (ICE, TAN, FAIR))),
        S("crates", "prop", crates(c)),
        S("barrels", "prop", barrel(c)),
        S("hand_cart", "prop", cart(c)),
        S("street_lamp_base", "prop", lamp(True)[16:32, :]),
        S("bench", "prop", bench(c)),
        S("well", "prop", well(c)),
        S("scales_sign", "prop", _scales_sign(c)),
    ]
    strips = {"street_lamp": anim([lamp(True), lamp(True)], fps=2, names=["lit_0", "lit_1"], note="iron lamp post, 16x32"),
              "forge_fire": anim([campfire(i, c) for i in range(4)], fps=6, names=[f"burn_{i}" for i in range(4)], note="open forge fire in front of the Makers' Hall"),
              "market_banner": anim([banner_pole(c, (MAROON, BRICK, EMBER), i, 24) for i in range(4)], fps=4, names=[f"flap_{i}" for i in range(4)])}
    return c, sp, strips, ["facade_window", "facade_shutters", "facade_door", "facade_sign", "facade_shopfront", "facade_window"], ["facade_0"], ["bank_front", "assay_front", "guild_hall_door"], [
        ("stall_red", 3, 5), ("stall_blue", 5, 5), ("crates", 8, 5), ("hand_cart", 10, 6), ("street_lamp", 2, 6), ("bench", 12, 6), ("barrels", 7, 6)]


def _board(c):
    l = lay()
    l[3:12, 2:14] = c["trim"][1]
    l[3:12, 2] = c["trim"][0]
    l[11, 2:14] = c["trim"][2]
    for (x, y, w_, h_) in [(3, 4, 3, 4), (7, 4, 3, 3), (11, 4, 2, 4), (4, 8, 4, 2), (9, 8, 3, 2)]:
        l[y:y + h_, x:x + w_] = FAIR
        l[y, x:x + w_] = RIME
    l[12:15, 4:6] = BARK
    l[12:15, 10:12] = BARK
    return fin(l)


def _scales_sign(c):
    l = lay()
    l[2:14, 7:9] = IRON
    l[2:14, 7] = RIME
    l[3, 2:14] = IRON
    for x0 in (2, 11):
        l[4:7, x0:x0 + 3] = TAN
        l[4, x0:x0 + 3] = FAIR
        l[3:5, x0 + 1] = IRON
    l[13:15, 5:11] = SLATE
    return fin(l)


@regw
def greenward():
    c = ward(key="greenward", label="Greenward", seed=8300, wards=["Greenward"], ground_style="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0],
             ground=[BARK, LEATHER, LEATHER, TAN, FAIR], fw=[.04, .68, .22, .06, 0], kerb=(TAN, LEATHER, BARK), roof=[BARK, LEATHER, TAN, FAIR], ridge=(BARK, LEATHER, TAN),
             face_style="plaster", face=[LEATHER, TAN, FAIR, RIME], timber=(LEATHER, BARK, MAROON), trim=(LEATHER, BARK, MAROON), glass=(SLATE, DEEP, ICE), shutter=(PINE, GOBLIN, VENOM),
             awning=(GOBLIN, FAIR), sign=(BARK, GOBLIN, FAIR), door=(LEATHER, BARK, MAROON), wall=[INK, PINE, DEEP, SLATE], wall_lip=GOBLIN, detail1="flowers", icon="book")
    s = c["seed"]
    F = lambda off, fn, **kw: fx(c, s + off, fn, **kw)
    sp = [
        S("library_door", "facade", F(400, lambda im, cc: sign(door(im, cc, False, x0=4, x1=12, y0=4), cc, "book"))),
        S("grove_arch", "facade", F(401, _grove_arch)),
        S("cottage_door", "facade", F(402, lambda im, cc: door(win(im, cc, True, 1, 4, 6, 11), cc, False, x0=7, x1=13, y0=5))),
        S("flower_window", "facade", F(403, _flower_window)),
        S("trellis", "facade", F(404, _trellis)),
        S("barn_door", "facade", F(405, lambda im, cc: door(im, cc, False, x0=2, x1=14, y0=4))),
        S("ration_stall_front", "facade", F(406, shopfront)),
        S("shuttered_green", "facade", F(407, lambda im, cc: win(im, cc, False, 4, 12, 5, 12, True))),
        S("thatch_eave", "opaque", roof_raw(_with(c, roof=[BARK, LEATHER, TAN, FAIR]), s + 450, 2)),
        S("pact_ring_stones", "prop", stones_ring(c)),
        S("grass_0", "opaque", grass_tile(c, s + 500)),
        S("grass_1", "opaque", grass_tile(c, s + 501, True)),
        S("tree_big", "prop", tree(c)[0:32, :][:, :] if False else _tree_tile(c)),
        S("hedge", "prop", hedge(c)),
        S("fence", "prop", fence(c)),
        S("flower_bed", "prop", planter(c)),
        S("well", "prop", well(c)),
        S("haystack", "prop", haystack(c)),
        S("bench", "prop", bench(c)),
        S("mushroom_ring", "prop", _mush_ring(c)),
    ]
    strips = {"tree_sway": anim([tree(c, i) for i in range(4)], fps=3, names=[f"sway_{i}" for i in range(4)], note="big tree, 16x32"),
              "small_tree_sway": anim([tree(c, i, False) for i in range(4)], fps=3, names=[f"sway_{i}" for i in range(4)], note="small tree, 16x24")}
    return c, sp, strips, ["facade_window", "facade_shutters", "facade_door", "flower_window", "facade_window"], ["facade_0"], ["library_door", "flower_window", "cottage_door"], [
        ("hedge", 1, 5), ("flower_bed", 4, 6), ("well", 6, 6), ("fence", 9, 6), ("haystack", 11, 6), ("tree_sway", 13, 5), ("tree_sway", 0, 6), ("bench", 3, 5)]


def _with(c, **kw):
    d = dict(c)
    d.update(kw)
    return d


def _tree_tile(c):
    return tree(c)[16:32, :]


def _grove_arch(img, c):
    for x in (2, 11):
        img[2:15, x:x + 3] = PINE
        img[2:15, x] = GOBLIN
    for (cx, cy, r_) in [(8, 4, 5.0)]:
        yy, xx = np.mgrid[0:16, 0:16]
        d = np.hypot(xx + 0.5 - 8, (yy - 12) * 1.0)
        ring = (d > 7.0) & (d < 9.5) & (yy < 9)
        img[ring] = GOBLIN
        img[ring & (pixel.bayer(16, 16) < 0.4)] = VENOM
    img[5:15, 5:11] = INK
    img[8:15, 6:10] = DEEP
    px(img, [(6, 13), (9, 12)], VENOM)
    img[15, :] = INK
    return img


def _flower_window(img, c):
    win(img, c, False, 4, 12, 4, 10)
    img[11:14, 3:13] = c["trim"][1]
    img[11, 3:13] = c["trim"][0]
    for k, x in enumerate(range(4, 12, 2)):
        img[10, x] = [EMBER, FAIR, SOUL_LIGHT, EMBER][k % 4]
        img[9, x] = GOBLIN
    return img


def _trellis(img, c):
    for x in range(1, 16, 3):
        img[3:15, x] = c["trim"][1]
    for y in range(4, 15, 3):
        img[y, :] = c["trim"][1]
    for (x, y) in [(2, 5), (5, 8), (8, 6), (11, 10), (13, 7), (4, 12)]:
        img[y, x] = GOBLIN
        img[y - 1, x + 1] = VENOM
    px(img, [(8, 6), (5, 8)], FAIR)
    return img


def _mush_ring(c):
    l = lay()
    for k in range(7):
        a = k * 2 * math.pi / 7
        x, y = 8 + 5 * math.cos(a), 9 + 3 * math.sin(a)
        l[int(y) - 1:int(y) + 1, int(x) - 1:int(x) + 1] = EMBER
        l[int(y) - 1, int(x) - 1] = FAIR
        l[int(y) + 1, int(x)] = FAIR
    return fin(l)


@regw
def gatewards():
    c = ward(key="gatewards", label="The Gatewards", seed=8400, wards=["First to Seventh Gateward"], ground_style="flag", fcell=6.0, seam=0.75,
             ground=[DEEP, SLATE, STEEL, ICE, RIME], fw=[.06, .70, .20, .04, 0], kerb=(ICE, STEEL, SLATE), roof=[DEEP, SLATE, STEEL, IRON], ridge=(DEEP, STEEL, IRON),
             face_style="stone", face=[INK, DEEP, SLATE, STEEL], trim=(TAN, LEATHER, BARK), glass=(SLATE, DEEP, ICE), shutter=(BRICK, MAROON, EMBER),
             awning=(STEEL, RIME), sign=(BARK, TAN, FAIR), door=(LEATHER, BARK, MAROON), wall=[INK, DEEP, SLATE, IRON], wall_lip=RIME, detail1="arrow", icon="lamp", lit=True)
    s = c["seed"]
    F = lambda off, fn, **kw: fx(c, s + off, fn, **kw)
    sp = [
        S("temple_front", "facade", F(400, lambda im, cc: sign(door(im, cc, False, x0=5, x1=11, y0=7), cc, "lamp"))),
        S("temple_window", "facade", F(401, church_window)),
        S("guild_desk_front", "facade", F(402, lambda im, cc: sign(shopfront(im, cc), cc, "scales"))),
        S("smithy_front", "facade", F(403, forge_front)),
        S("lodging_front", "facade", F(404, lambda im, cc: sign(door(im, cc, True), cc, "coin"))),
        S("training_gate", "facade", F(405, lambda im, cc: door(im, cc, False, x0=2, x1=14, y0=4))),
        S("chapter_house", "facade", F(406, lambda im, cc: banner_face(im, cc, (DEEP, STEEL, ICE), FAIR))),
        S("mark_house", "facade", F(407, lambda im, cc: banner_face(im, cc, (BARK, BRICK, EMBER), TAN))),
        S("noon_wall", "facade", F(408, noon_wall)),
        S("notice_board", "facade", F(409, notice_face)),
        S("portal_floor_0", "opaque", portal_floor(c, 0)),
        S("portal_floor_1", "opaque", portal_floor(c, 1)),
        S("training_dummy", "prop", dummy(c)),
        S("weapon_rack", "prop", weapon_rack(c)),
        S("banner_pole", "prop", banner_pole(c, (DEEP, STEEL, ICE), 0)[16:32, :]),
        S("street_lamp_base", "prop", lamp(True)[16:32, :]),
        S("bench", "prop", bench(c)),
        S("hand_cart", "prop", cart(c)),
        S("barrels", "prop", barrel(c)),
        S("crates", "prop", crates(c)),
    ]
    strips = {"portal_ring": anim([portal_ring(i) for i in range(4)], fps=4, names=[f"turn_{i}" for i in range(4)], note="the portal at the heart of each Gateward plaza, 32x32, opens together at each Bell"),
              "street_lamp": anim([lamp(True), lamp(True)], fps=2, names=["lit_0", "lit_1"], note="iron lamp post, 16x32"),
              "gate_banner": anim([banner_pole(c, (DEEP, STEEL, ICE), i) for i in range(4)], fps=4, names=[f"flap_{i}" for i in range(4)])}
    return c, sp, strips, ["facade_window", "facade_door", "facade_window", "facade_sign", "facade_shutters"], ["facade_0"], ["temple_front", "temple_window", "noon_wall"], [
        ("portal_ring", 6, 5), ("training_dummy", 2, 5), ("weapon_rack", 3, 6), ("street_lamp", 10, 5), ("gate_banner", 12, 5), ("bench", 9, 6), ("crates", 11, 6)]


@regw
def ashlot():
    c = ward(key="ashlot", label="The Ashlot", seed=8500, wards=["The Ashlot"], ground_style="noise", fcells=[8, 4, 2], fwt=[0.5, 0.6, 1.0],
             ground=[INK, DEEP, SLATE, STEEL, IRON], fw=[.10, .68, .17, .05, 0], kerb=(STEEL, SLATE, DEEP), roof=[INK, BARK, MAROON, BRICK], ridge=(INK, MAROON, BRICK),
             face_style="plank", face=[INK, DEEP, BARK, LEATHER], trim=(LEATHER, BARK, MAROON), glass=(DEEP, INK, SLATE), shutter=(MAROON, BARK, LEATHER),
             awning=(MAROON, SLATE), sign=(DEEP, SLATE, STEEL), door=(BARK, MAROON, INK), wall=[INK, INK, DEEP, SLATE], wall_lip=STEEL, detail1="puddle", icon="unlit", lit=False)
    s = c["seed"]
    F = lambda off, fn, **kw: fx(c, s + off, fn, **kw)
    sp = [
        S("shanty_door", "facade", F(400, lambda im, cc: door(im, cc, False, x0=5, x1=11, y0=6))),
        S("patched_wall_a", "facade", F(401, lambda im, cc: patch(im, cc, 0))),
        S("patched_wall_b", "facade", F(402, lambda im, cc: patch(im, cc, 1))),
        S("black_market_front", "facade", F(403, lambda im, cc: sign(shopfront(im, cc), cc, "unlit"))),
        S("lampless_sign", "facade", F(404, lambda im, cc: sign(im, cc, "unlit"))),
        S("no_questions_inn", "facade", F(405, lambda im, cc: sign(door(im, cc, True), cc, "unlit"))),
        S("loan_front", "facade", F(406, lambda im, cc: sign(boards(im, cc), cc, "coin"))),
        S("way_out_gap", "facade", F(407, gap_face)),
        S("boarded_window", "facade", F(408, boards)),
        S("rag_awning", "facade", F(409, shopfront)),
        S("campfire", "prop", campfire(0, c)),
        S("barrel", "prop", barrel(c)),
        S("crates", "prop", crates(c)),
        S("lamp_unlit", "prop", lamp(False)[16:32, :]),
        S("trash_heap", "prop", trash_heap(c)),
        S("ladder", "prop", ladder(c)),
        S("laundry_line", "prop", laundry(0, c)[8:24, :]),
        S("dim_stall", "prop", stall(c, MAROON, SLATE, (TAN, IRON, BRICK))),
        S("broken_bench", "prop", bench(c, (BARK, MAROON, INK))),
        S("puddle", "opaque", puddle(c, s + 600)),
    ]
    strips = {"campfire": anim([campfire(i, c) for i in range(4)], fps=6, names=[f"burn_{i}" for i in range(4)], note="the Ashlot's few fires: the only warm light in the ward"),
              "laundry": anim([laundry(i, c) for i in range(2)], fps=2, names=["sway_0", "sway_1"], note="laundry line, 16x24"),
              "lampless_lamp": anim([lamp(False), lamp(False)], fps=1, names=["dark_0", "dark_1"], note="a lamp left unlit: the Lampless do not take the Lamp")}
    return c, sp, strips, ["facade_window", "patched_wall_a", "facade_door", "patched_wall_b", "boarded_window", "facade_shutters"], ["facade_0"], ["black_market_front", "lampless_sign", "way_out_gap"], [
        ("campfire", 6, 5), ("trash_heap", 3, 6), ("barrel", 9, 5), ("dim_stall", 11, 5), ("lampless_lamp", 2, 5), ("laundry", 13, 5), ("broken_bench", 8, 6)]


def build_ward(fam, name):
    c, sp, strips, fa, fb, sf, scene_props = WARDS[name]()
    names, d, kinds = assemble(c, sp)
    write_city(fam, c, names, d, kinds, strips)
    return contact(c, names, d, strips, scene_props, fa, fb, sf)


def build(only=None) -> None:
    fam = style.Family("fam_city")
    for n in (only or list(WARDS)):
        print(n, build_ward(fam, n))
    frag = style.MANIFESTS / "fam_city.json"
    if only and frag.exists():
        old = json.loads(frag.read_text(encoding="utf-8"))
        old.update(fam.entries)
        fam.entries = old
    fam.write()


if __name__ == "__main__":
    build(sys.argv[1:] or None)
