"""UI art: HUD, lobby, pool screens, end screens and the character screen.

Panels, buttons and frames are 9-slices: the manifest entry carries extra={"nine": [left, top, right, bottom]},
the margins in pixels that must not stretch. Everything else is fixed size. Text baked into an image uses
tools/art/font.py's glyphs. The light is always top-left: raised things have a light top-left bevel and a dark
bottom-right one, sunken things the other way round.

    python tools/art/build_all.py ui
"""

from __future__ import annotations

import numpy as np

import font
import icons as icons_mod
import pixel
from pixel import blend, canvas, disc_mask, polygon_mask, scale, shift
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON,
                   PINE, RIME, SHADOW, SIGNAL, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, Family)

CLEAR = (0, 0, 0, 0)
NINE: dict[str, list[int]] = {}


# ---------------------------------------------------------------- building blocks
def box(w: int, h: int, fill, tl, br, rim=INK, inset: bool = False, corners: bool = True) -> np.ndarray:
    """A bevelled box: 1 px rim, 1 px bevel (light top-left, dark bottom-right; swapped when inset), fill."""
    img = canvas(w, h, rim)
    pixel.rect(img, 1, 1, w - 1, h - 1, fill)
    pixel.rect(img, 1, h - 2, w - 1, h - 1, br)
    pixel.rect(img, w - 2, 1, w - 1, h - 1, br)
    pixel.rect(img, 1, 1, w - 1, 2, tl)
    pixel.rect(img, 1, 1, 2, h - 1, tl)
    if corners:
        for x, y in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
            img[y, x] = CLEAR
    return img


def raised(w, h, fill=DEEP, hi=STEEL, lo=SLATE):
    return box(w, h, fill, hi, lo)


def sunken(w, h, fill=DEEP, shade=INK, lit=SLATE):
    return box(w, h, fill, shade, lit)


def nine(img: np.ndarray, m: list[int], w: int, h: int) -> np.ndarray:
    """Stretch a 9-slice to w x h. m = [left, top, right, bottom] margins."""
    l, t, r, b = m
    sh, sw = img.shape[:2]

    def axis(n_out: int, a: int, z: int, n_in: int) -> np.ndarray:
        idx = np.zeros(n_out, int)
        mid_in, mid_out = n_in - a - z, n_out - a - z
        for i in range(n_out):
            if i < a:
                idx[i] = i
            elif i >= n_out - z:
                idx[i] = n_in - (n_out - i)
            else:
                idx[i] = a + (i - a) * mid_in // mid_out
        return idx

    return img[np.ix_(axis(h, t, b, sh), axis(w, l, r, sw))]


def shade(img: np.ndarray, mask: np.ndarray, ramp) -> None:
    """Fill a mask: light on the top-left edge, dark on the bottom-right edge, mid elsewhere."""
    tl = mask & (~shift(mask, 1, 0) | ~shift(mask, 0, 1))
    br = mask & (~shift(mask, -1, 0) | ~shift(mask, 0, -1))
    dark, mid, light = ramp
    img[mask] = mid
    img[br & ~tl] = dark
    img[tl & ~br] = light


def ascii_mask(rows: list[str], w: int, h: int, ox: int = 0, oy: int = 0, ch: str = "#") -> np.ndarray:
    m = np.zeros((h, w), bool)
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c == ch:
                m[oy + y, ox + x] = True
    return m


def txt(s: str, colour, small: bool = False, k: int = 1, shadow=None) -> np.ndarray:
    img = font.text_img(s, colour, small, shadow)
    return scale(img, k) if k > 1 else img


def put(dst, src, x, y):
    blend(dst, src, x, y)


def centre_text(dst, s, colour, cy, cx=None, small=False, shadow=None, k=1):
    t = txt(s, colour, small, k, shadow)
    cx = dst.shape[1] // 2 if cx is None else cx
    put(dst, t, cx - (t.shape[1] - (1 if shadow else 0)) // 2, cy)


# ---------------------------------------------------------------- HUD
def bar_frame(w: int = 24, h: int = 8) -> np.ndarray:
    """Raised frame round a sunken track. The track is the (2,2) to (w-2,h-2) area, h-4 px tall."""
    img = raised(w, h)
    pixel.rect(img, 2, 2, w - 2, h - 2, DEEP)
    pixel.rect(img, 2, 2, w - 2, 3, INK)
    pixel.rect(img, 2, 2, 3, h - 2, INK)
    return img


def fill(rows_) -> np.ndarray:
    img = canvas(16, len(rows_))
    for y, c in enumerate(rows_):
        img[y, :] = c
    return img


def cold_meter() -> np.ndarray:
    w, h = 40, 12
    img = raised(w, h)
    pixel.rect(img, 2, 2, 11, h - 2, INK)
    pixel.rect(img, 11, 2, 12, h - 2, SLATE)
    # snowflake in the cap
    flake = ["..#..", "#.#.#", ".###.", "#.#.#", "..#.."]
    for y, r in enumerate(flake):
        for x, c in enumerate(r):
            if c == "#":
                img[3 + y, 3 + x] = FROST
    pixel.rect(img, 12, 4, w - 3, h - 4, DEEP)
    pixel.rect(img, 12, 4, w - 3, 5, INK)
    return img


def hotbar_slot() -> np.ndarray:
    return sunken(20, 20, DEEP, INK, STEEL)


def cooldown_mask() -> np.ndarray:
    img = canvas(16, 16, SHADOW)
    for y in range(16):
        for x in range(16):
            if (x + y) % 2 == 0:
                img[y, x] = INK
    return img


def party_frame() -> np.ndarray:
    w, h = 72, 28
    img = raised(w, h)
    well = sunken(24, 24, DEEP, INK, STEEL)
    for x, y in [(0, 0), (23, 0), (0, 23), (23, 23)]:
        well[y, x] = INK
    pixel.blend(img, well, 2, 2)
    pixel.rect(img, 27, 2, 28, h - 2, INK)
    pixel.rect(img, 28, 2, w - 2, 3, INK)
    return img


def rift_clock() -> tuple[np.ndarray, np.ndarray]:
    S = 32
    img = canvas(S, S)
    c = 16.0
    outer = disc_mask(S, S, c, c, 15.8)
    face = disc_mask(S, S, c, c, 12.6)
    yy, xx = np.mgrid[0:S, 0:S]
    t = (xx + 0.5 - c) + (yy + 0.5 - c)
    img[outer] = INK
    rim = disc_mask(S, S, c, c, 14.8)
    img[rim & (t < -5)] = STEEL
    img[rim & (t >= -5) & (t < 6)] = SLATE
    img[rim & (t >= 6)] = DEEP
    img[disc_mask(S, S, c, c, 13.6) & ~face] = INK
    img[face] = DEEP
    img[face & (t < -14)] = INK  # inner shadow on the lit side of a recessed dial
    import math
    for i in range(12):
        a = math.radians(i * 30)
        r0, r1 = (8.4, 11.6) if i % 3 == 0 else (10.0, 11.6)
        n = 7
        for k in range(n + 1):
            r = r0 + (r1 - r0) * k / n
            x = int(math.floor(c + r * math.sin(a)))
            y = int(math.floor(c - r * math.cos(a)))
            img[y, x] = RIME if i % 3 == 0 else ICE
    # noon: the lantern mark at twelve o'clock
    for (x, y) in [(15, 3), (16, 3), (14, 4), (15, 4), (16, 4), (17, 4), (15, 5), (16, 5)]:
        img[y, x] = LANTERN
    # hub
    img[disc_mask(S, S, c, c, 2.2)] = STEEL
    img[15, 15] = RIME
    hand = canvas(S, S)
    for y in range(6, 18):
        hand[y, 15] = RIME
        hand[y, 16] = ICE
    hand[5, 15] = RIME
    hand[5, 16] = RIME
    hand = pixel.outline(hand, INK)
    hand[disc_mask(S, S, c, c, 2.2)] = STEEL
    hand[15, 15] = RIME
    return img, hand


def boss_frame() -> np.ndarray:
    w, h = 96, 14
    img = raised(w, h)
    pixel.rect(img, 9, 3, w - 9, h - 3, INK)
    pixel.rect(img, 9, 3, w - 9, 4, INK)
    pixel.rect(img, 9, 4, w - 9, h - 4 + 0, DEEP)
    pixel.rect(img, 9, 3, w - 9, 4, INK)
    pixel.rect(img, 9, h - 4, w - 9, h - 3, SLATE)
    # horn caps: a diamond of ice at each end
    for cx in (4, w - 5):
        for (dx, dy, c) in [(0, -2, ICE), (-1, -1, ICE), (0, -1, RIME), (1, -1, STEEL), (-2, 0, ICE), (-1, 0, RIME),
                            (0, 0, RIME), (1, 0, ICE), (2, 0, STEEL), (-1, 1, ICE), (0, 1, STEEL), (1, 1, STEEL), (0, 2, STEEL)]:
            img[7 + dy, cx + dx] = c
    return img


def phase_mark() -> np.ndarray:
    m = np.zeros((14, 5), bool)
    m[1, 1:4] = True
    m[2, 2] = True
    m[3:11, 2] = True
    m[11, 2] = True
    m[12, 1:4] = True
    img = canvas(5, 14)
    img[m] = RIME
    img[1, 1] = WHITE
    img[12, 3] = ICE
    out = pixel.outline(img, INK)
    out[0, :] = CLEAR
    return out[:14, :5]


def reticle() -> np.ndarray:
    img = canvas(16, 16)
    for (x0, y0, x1, y1) in [(7, 2, 9, 5), (7, 11, 9, 14), (2, 7, 5, 9), (11, 7, 14, 9)]:
        img[y0:y1, x0:x1] = RIME
    img[7:9, 7:9] = RIME
    img[2, 7] = WHITE
    img[7, 2] = WHITE
    return pixel.outline(img, INK)


def ping() -> np.ndarray:
    img = canvas(16, 16)
    m = disc_mask(16, 16, 8, 6, 5) | polygon_mask(16, 16, [(3.6, 8.5), (12.4, 8.5), (8, 14.4)], ss=4)
    m &= ~disc_mask(16, 16, 8, 6, 2)
    shade(img, m, (ICE, RIME, WHITE))
    return pixel.outline(img, INK)


def first_kill() -> np.ndarray:
    w, h = 112, 20
    img = raised(w, h, DEEP, STEEL, SLATE)
    pixel.rect(img, 3, 3, w - 3, h - 3, INK)
    pixel.rect(img, 4, 4, w - 4, h - 4, DEEP)
    sword = icons_mod.attack()
    put(img, sword, 3, 2)
    put(img, sword[:, ::-1].copy(), w - 19, 2)
    centre_text(img, "FIRST KILL", WHITE, 6)
    return img


# ---------------------------------------------------------------- lobby
def panel() -> np.ndarray:
    w = h = 16
    img = raised(w, h)
    # an engraved line 3 px in, dark on the lit side and light on the other
    pixel.rect(img, 3, 3, w - 3, 4, INK)
    pixel.rect(img, 3, 3, 4, h - 3, INK)
    pixel.rect(img, 3, h - 4, w - 3, h - 3, SLATE)
    pixel.rect(img, w - 4, 3, w - 3, h - 3, SLATE)
    for x, y in [(3, 3), (w - 4, h - 4)]:
        img[y, x] = INK if (x, y) == (3, 3) else SLATE
    img[3, w - 4] = INK
    img[h - 4, 3] = SLATE
    return img


def button(state: str) -> np.ndarray:
    w, h = 24, 16
    if state == "normal":
        img = box(w, h, SLATE, STEEL, DEEP)
        pixel.rect(img, 1, h - 3, w - 1, h - 1, DEEP)
        pixel.rect(img, 2, h - 3, w - 2, h - 2, DEEP)
    elif state == "hover":
        img = box(w, h, STEEL, ICE, SLATE)
        pixel.rect(img, 1, h - 3, w - 1, h - 1, SLATE)
        pixel.rect(img, 1, 1, w - 1, 2, RIME)
        pixel.rect(img, 1, 1, 2, h - 3, RIME)
    elif state == "pressed":
        img = box(w, h, SLATE, DEEP, STEEL)
        pixel.rect(img, 1, 1, w - 1, 3, DEEP)
    else:  # disabled
        img = box(w, h, DEEP, SLATE, INK)
        pixel.rect(img, 1, h - 3, w - 1, h - 1, INK)
        pixel.rect(img, 2, 2, w - 2, 3, INK)
    return img


def code_field() -> np.ndarray:
    return sunken(40, 16, INK, DEEP, SLATE)


def ready_tick() -> np.ndarray:
    img = canvas(16, 16)
    m = ascii_mask([
        "..........##",
        ".........###",
        "........###.",
        "##.....###..",
        "###...###...",
        ".###.###....",
        "..#####.....",
        "...###......",
        "....#.......",
    ], 16, 16, 2, 3)
    shade(img, m, (FLAME, LANTERN, FAIR))
    return pixel.outline(img, INK)


def wallet_chip() -> np.ndarray:
    w, h = 56, 14
    img = raised(w, h, DEEP, STEEL, SLATE)
    pixel.rect(img, 12, 3, w - 3, h - 3, INK)
    pixel.rect(img, 11, 2, 12, h - 2, SLATE)
    body = ascii_mask(["#######", "#######", "#######", "#######", "#######"], 56, 14, 3, 4)
    shade(img, body, WOODISH)
    img[6, 8:10] = SOUL_LIGHT
    img[7, 8:10] = SOUL_DARK
    img[4, 3:10] = FAIR
    return img


WOODISH = (LEATHER, TAN, FAIR)


# ---------------------------------------------------------------- pool
def pool_card() -> np.ndarray:
    w, h = 40, 40
    img = raised(w, h)
    pixel.rect(img, 2, 2, w - 2, 12, SLATE)
    pixel.rect(img, 2, 2, w - 2, 3, STEEL)
    pixel.rect(img, 2, 11, w - 2, 12, INK)
    pixel.rect(img, 2, 12, w - 2, 13, STEEL)
    pixel.rect(img, 4, 15, w - 4, h - 4, INK)
    pixel.rect(img, 5, 16, w - 4, h - 4, DEEP)
    pixel.rect(img, 4, h - 5, w - 3, h - 4, SLATE)
    pixel.rect(img, w - 5, 15, w - 4, h - 4, SLATE)
    return img


def sol_mark() -> np.ndarray:
    img = canvas(16, 16)
    coin = disc_mask(16, 16, 8, 8, 7)
    shade(img, coin, (DEEP, SLATE, STEEL))
    img = pixel.outline(img, INK)
    bars = [(4, SOUL_LIGHT, 1), (7, ICE, -1), (10, VENOM, 1)]
    for y, col, lean in bars:
        for dy in range(2):
            for x in range(4, 12):
                img[y + dy, x + (lean if dy == 0 else 0) * 0] = col
        # slanted ends: nibble the corners so the bars lean
        if lean > 0:
            img[y + 1, 4] = SLATE
            img[y, 11] = SLATE
        else:
            img[y, 4] = SLATE
            img[y + 1, 11] = SLATE
    return img


def stake_row() -> np.ndarray:
    w, h = 40, 16
    img = canvas(w, h, INK)
    pixel.rect(img, 1, 1, w - 1, h - 1, DEEP)
    pixel.rect(img, 1, h - 2, w - 1, h - 1, SLATE)
    pixel.rect(img, 1, 1, w - 1, 2, INK)
    for x, y in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        img[y, x] = CLEAR
    return img


def payout_row() -> np.ndarray:
    img = stake_row()
    h = img.shape[0]
    # a lantern plus sign: winnings are warmth
    m = ascii_mask(["..#..", "..#..", "#####", "..#..", "..#.."], img.shape[1], h, 4, 5)
    shade(img, m, (FLAME, LANTERN, FAIR))
    return img


def bot_badge() -> np.ndarray:
    w, h = 24, 10
    img = raised(w, h, SLATE, STEEL, DEEP)
    font.draw(img, 4, 1, "BOT", RIME, small=True)
    return img


def link_icon() -> np.ndarray:
    img = canvas(16, 16)
    a = disc_mask(16, 16, 5.5, 5.5, 4.2) & ~disc_mask(16, 16, 5.5, 5.5, 2.2)
    b = disc_mask(16, 16, 10.5, 10.5, 4.2) & ~disc_mask(16, 16, 10.5, 10.5, 2.2)
    shade(img, a, (STEEL, ICE, RIME))
    shade(img, b & ~a, (STEEL, ICE, RIME))
    # the bar that joins the two links
    m = np.zeros((16, 16), bool)
    for i in range(6, 10):
        m[i, i] = True
        m[i, i + 1] = True
    shade(img, m, (STEEL, ICE, RIME))
    img = pixel.outline(img, INK)
    img[7:9, 7:9] = RIME
    return img


def _stamp_base(text: str, colour, w: int = 60, h: int = 20) -> np.ndarray:
    img = canvas(w, h, INK)
    pixel.rect(img, 1, 1, w - 1, h - 1, colour)
    pixel.rect(img, 2, 2, w - 2, h - 2, INK)
    pixel.rect(img, 3, 3, w - 3, h - 3, colour)
    pixel.rect(img, 4, 4, w - 4, h - 4, INK)
    for x, y in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        img[y, x] = CLEAR
    t = txt(text, colour)
    put(img, t, (w - t.shape[1]) // 2, 6)
    return img


def stamp_frames(text: str, colour, bright=None, frames: int = 6) -> np.ndarray:
    cw, ch = 72, 30
    base = _stamp_base(text, colour)
    bh, bw = base.shape[:2]
    cells = []
    ox, oy = (cw - bw) // 2, (ch - bh) // 2
    yy, xx = np.mgrid[0:bh, 0:bw]
    checker = ((xx + yy) % 2 == 0)
    for f in range(frames):
        cell = canvas(cw, ch)
        if f in (0, 1):
            d = (-4, -7) if f == 0 else (-1, -3)
            ghost = base.copy()
            ghost[~checker] = CLEAR
            put(cell, ghost, ox + d[0], oy + d[1])
        else:
            dy = 1 if f == 3 else 0
            put(cell, base, ox, oy + dy)
            if f in (2, 3):
                r = 5 if f == 2 else 3
                for k in range(1, 4):
                    for (sx, sy, px_, py_) in [(-1, -1, ox, oy), (1, -1, ox + bw - 1, oy),
                                               (-1, 1, ox, oy + bh - 1), (1, 1, ox + bw - 1, oy + bh - 1)]:
                        pixel.px(cell, px_ + sx * (k + r // 2), py_ + sy * (k + r // 2), colour)
                for (px_, py_, sx, sy) in [(ox + bw // 2, oy, 0, -1), (ox + bw // 2, oy + bh - 1, 0, 1),
                                           (ox, oy + bh // 2, -1, 0), (ox + bw - 1, oy + bh // 2, 1, 0)]:
                    for k in range(2, 4):
                        pixel.px(cell, px_ + sx * k, py_ + sy * k, colour)
            if f == 5 and bright is not None:
                for k in range(0, 4):
                    pixel.px(cell, ox + 6 + k, oy + 1 + 1 + 0, bright)
                pixel.px(cell, ox + 6, oy + 3, bright)
                pixel.px(cell, ox + bw - 8, oy + bh - 3, bright)
        cells.append(cell)
    return np.concatenate(cells, axis=1)


# ---------------------------------------------------------------- end screens
def banner(text: str, colour, dark, hazard: bool = False, shadow=None) -> np.ndarray:
    w, h = 208, 32
    img = canvas(w, h, INK)
    for y in range(2):
        img[y, :] = dark
        img[h - 1 - y, :] = dark
    if hazard:
        for y in range(4):
            for x in range(w):
                if ((x + y) // 4) % 2 == 0:
                    img[y, x] = colour
                    img[h - 1 - y, x] = colour
    else:
        img[2, :] = colour
        img[h - 3, :] = colour
    t = txt(text, colour, k=2, shadow=None)
    sh = scale(font.text_img(text, shadow if shadow is not None else dark), 2)
    put(img, sh, (w - t.shape[1]) // 2 + 2, 8 + 2)
    put(img, t, (w - t.shape[1]) // 2, 8)
    return img


def reconnecting() -> np.ndarray:
    w, h = 144, 32
    img = raised(w, h)
    pixel.rect(img, 3, 3, w - 3, h - 3, INK)
    pixel.rect(img, 4, 4, w - 4, h - 4, DEEP)
    centre_text(img, "RECONNECTING", WHITE, 7)
    for i in range(3):
        img[21:23, 62 + i * 8: 64 + i * 8] = ICE if i != 1 else STEEL
    return img


def controls_card() -> np.ndarray:
    """The keyboard and mouse map, in the order of the game's InputCapture.CARD (the title draws
    the same rows from the bindings; keep the two in step)."""
    w, h = 148, 120
    img = raised(w, h)
    pixel.rect(img, 3, 3, w - 3, h - 3, INK)
    pixel.rect(img, 4, 4, w - 4, h - 4, DEEP)
    centre_text(img, "CONTROLS", ICE, 7)
    pixel.rect(img, 8, 19, w - 8, 20, SLATE)
    rows = [("MOVE", "W A S D"), ("AIM", "MOUSE"), ("ATTACK", "LEFT CLICK"), ("HEAVY / GUARD", "RIGHT CLICK"),
            ("ROLL", "SPACE"), ("ESSENCES", "Q E C"), ("CLASS ACTIVE", "R"), ("INTERACT", "F"),
            ("PAGE", "SHIFT"), ("ITEMS", "1 2"), ("PING", "MIDDLE CLICK")]
    for i, (a, b) in enumerate(rows):
        y = 24 + i * 8
        font.draw(img, 10, y, a, ICE, small=True)
        t = txt(b, RIME, small=True)
        put(img, t, w - 10 - t.shape[1], y)
    return img


def spoils() -> np.ndarray:
    w, h = 144, 30
    img = canvas(w, h)
    tail = np.zeros((h, w), bool)
    tail[9:25, 0:18] = True
    tail[9:25, w - 18:w] = True
    for i in range(6):  # swallow-tail notches on the outer ends
        tail[16 - i:18 + i, 0:1 + i] = False
        tail[16 - i:18 + i, w - 1 - i:w] = False
    shade(img, tail, (BARK, LEATHER, TAN))
    band = np.zeros((h, w), bool)
    band[2:21, 12:w - 12] = True
    shade(img, band, (BARK, LEATHER, TAN))
    img[3, 13:w - 13] = FAIR
    body = img.copy()
    img = pixel.outline(img, INK)
    img = np.where(body[..., 3:4] > 0, body, img)
    centre_text(img, "SPOILS", FAIR, 7, shadow=BARK)
    return img


def written_frames() -> np.ndarray:
    return stamp_frames("WRITTEN", ICE, bright=WHITE)


# ---------------------------------------------------------------- character screen
def stat_bar_frame() -> np.ndarray:
    return sunken(24, 8, DEEP, INK, STEEL)


def epitaph_stone() -> np.ndarray:
    w, h = 48, 56
    img = canvas(w, h)
    arch = disc_mask(w, h, 24, 14, 14)
    body = np.zeros((h, w), bool)
    body[14:h, 10:38] = True
    body[0:14, :] = False
    m = arch | body
    # widen to the full width below the arch shoulders
    m[14:h, 2:46] = True
    stone = canvas(w, h)
    shade(stone, m, (DEEP, SLATE, STEEL))
    # chiselled border, dark on the lit side
    inner = np.zeros((h, w), bool)
    inner |= disc_mask(w, h, 24, 14, 11)
    inner[14:h - 6, 6:42] = True
    edge = inner & ~pixel.erode(inner)
    stone[edge] = INK
    lit = inner & ~shift(inner, -1, 0) | inner & ~shift(inner, 0, -1)
    stone[edge & lit] = STEEL
    stone[inner & ~edge] = SLATE
    img = pixel.outline(stone, INK)
    # a plinth
    pixel.rect(img, 0, h - 5, w, h, INK)
    pixel.rect(img, 1, h - 4, w - 1, h - 1, STEEL)
    pixel.rect(img, 1, h - 4, w - 1, h - 3, ICE)
    pixel.rect(img, 1, h - 2, w - 1, h - 1, DEEP)
    for x, y in [(0, h - 5), (w - 1, h - 5), (0, h - 1), (w - 1, h - 1)]:
        img[y, x] = CLEAR
    return img


def _seal_emblem(img: np.ndarray, cx: int, cy: int, col) -> None:
    for (x, y) in [(0, -4), (0, 4), (-4, 0), (4, 0), (-1, -1), (0, -1), (-1, 0), (0, 0), (1, 1), (1, 0), (0, 1), (-1, 1), (1, -1),
                   (-3, -3), (3, -3), (-3, 3), (3, 3), (0, -3), (0, 3), (-3, 0), (3, 0)]:
        pixel.px(img, cx + x, cy + y, col)


def roll_seal_frames() -> np.ndarray:
    S = 24
    cells = []
    c = 12.0
    for f in range(6):
        cell = canvas(S, S)
        r = [2.5, 5.5, 8.2, 9.4, 9.4, 9.4][f]
        if f == 2:
            blob = disc_mask(S, S, c, c, r)
            blob |= disc_mask(S, S, c + 5, c + 4, 3.5) | disc_mask(S, S, c - 4, c - 5, 3)
            m = blob
        elif f >= 3:
            m = disc_mask(S, S, c, c, r) | disc_mask(S, S, c + 7.5, c + 2, 2.4) | disc_mask(S, S, c - 3, c + 8, 2.3) | disc_mask(S, S, c - 8, c - 2, 2.2)
        else:
            m = disc_mask(S, S, c, c, r)
        shade(cell, m, (MAROON, BRICK, EMBER))
        if f >= 3:
            # the pressed rim: a darker ring inside the edge
            inner = disc_mask(S, S, c, c, 7.2) & ~disc_mask(S, S, c, c, 5.4)
            cell[inner] = BRICK
            cell[inner & ((np.mgrid[0:S, 0:S][1] + np.mgrid[0:S, 0:S][0]) < 22)] = EMBER
            cell[disc_mask(S, S, c, c, 5.4)] = BRICK
        if f >= 4:
            _seal_emblem(cell, 12, 12, MAROON)
        if f == 5:
            for x, y in [(6, 5), (7, 4), (5, 7)]:
                cell[y, x] = FLAME
        cells.append(pixel.outline(cell, INK))
    return np.concatenate(cells, axis=1)


# ---------------------------------------------------------------- the logo
def logo() -> np.ndarray:
    import math

    word = "NOONFALL"
    k = 4
    t = font.text_img(word, WHITE)[:7]
    big = scale(t, k)
    m = big[..., 3] > 0
    # chamfer the convex corners so the letters look cut, not blocky
    up, dn = shift(m, 0, 1), shift(m, 0, -1)
    lf, rt = shift(m, 1, 0), shift(m, -1, 0)
    corner = m & ((~up & ~lf) | (~up & ~rt) | (~dn & ~lf) | (~dn & ~rt))
    m = m & ~corner
    h, w = m.shape
    ox, oy = 3, 17
    W, H = w + ox + 8, h + oy + 7
    word_m = np.zeros((H, W), bool)
    word_m[oy:oy + h, ox:ox + w] = m
    img = canvas(W, H)
    # the noon sun rises behind the join of NOON and FALL
    cx = ox + k * sum(font.advance("big", c) for c in "NOON") - 2
    cy = oy + 3
    yy, xx = np.mgrid[0:H, 0:W]
    sun = disc_mask(W, H, cx, cy, 11)
    shade(img, sun, (FLAME, LANTERN, LANTERN))
    img[disc_mask(W, H, cx, cy, 8) & ((xx + yy) % 4 == 0)] = FLAME
    for i in range(7):
        a = math.radians(-90 + (i - 3) * 24)
        for r in (13.5, 14.5, 15.5):
            x = int(round(cx + r * math.cos(a)))
            y = int(round(cy + r * math.sin(a)))
            if i % 2 == 0 or r < 15:
                pixel.px(img, x, y, LANTERN)
    # extrusion down-right in a cool shadow, then the frosted face lit from the top-left
    ext = np.zeros((H, W), bool)
    for d in (1, 2, 3):
        ext |= shift(word_m, d, d)
    ext &= ~word_m
    img[ext] = DEEP
    img[ext & ~shift(word_m, 1, 1)] = SLATE
    for y in range(h):
        c = RIME if y < 9 else ICE if y < 20 else STEEL
        row = word_m[oy + y]
        img[oy + y][row] = c
    top = word_m & ~shift(word_m, 0, 1)
    img[top] = WHITE
    img[word_m & ~shift(word_m, 1, 0) & ~top & (yy < oy + 20)] = WHITE
    bottom = word_m & ~shift(word_m, 0, -1)
    img[bottom] = SLATE
    return pixel.outline(img, INK)


# ---------------------------------------------------------------- registry
def pieces() -> list[tuple[str, np.ndarray, dict]]:
    out: list[tuple[str, np.ndarray, dict]] = []

    def add(name: str, img: np.ndarray, nine_: list[int] | None = None, frames: int = 1, extra: dict | None = None):
        e = dict(extra or {})
        if nine_:
            e["nine"] = nine_
            NINE[name] = nine_
        out.append((name, img, {"extra": e, "frames": frames}))

    add("hud_bar_frame", bar_frame(), [3, 4, 3, 4], extra={"fill_rect": [2, 2, -2, -2]})
    add("hud_fill_health", fill([SIGNAL, SIGNAL, BRICK, MAROON]))
    add("hud_fill_stamina", fill([VENOM, VENOM, GOBLIN, PINE]))
    add("hud_fill_soul", fill([SOUL_LIGHT, SOUL_LIGHT, SOUL_DARK, DEEP]))
    add("hud_fill_xp", fill([RIME, ICE, ICE, STEEL]))
    add("hud_fill_cold", fill([FROST, FROST, STEEL, SLATE]))
    add("hud_cold_meter", cold_meter(), [12, 6, 3, 6])
    add("hud_hotbar_slot", hotbar_slot(), [3, 3, 3, 3])
    add("hud_cooldown_mask", cooldown_mask())
    add("hud_party_frame", party_frame(), [28, 14, 3, 14])
    clock, hand = rift_clock()
    add("hud_rift_clock", clock)
    add("hud_rift_clock_hand", hand, extra={"pivot_note": "rotate about the centre (16, 16); points up at noon"})
    add("hud_boss_frame", boss_frame(), [10, 7, 10, 7])
    add("hud_boss_fill", fill([SIGNAL, SIGNAL, SIGNAL, BRICK, BRICK, MAROON])[:6])
    add("hud_phase_mark", phase_mark())
    add("hud_reticle", reticle())
    add("hud_ping", ping())
    add("hud_first_kill", first_kill())
    add("lobby_logo", logo())
    add("lobby_panel", panel(), [5, 5, 5, 5])
    for st in ("normal", "hover", "pressed", "disabled"):
        add(f"lobby_button_{st}", button(st), [4, 4, 4, 5])
    add("lobby_code_field", code_field(), [4, 4, 4, 4])
    add("lobby_ready_tick", ready_tick())
    add("lobby_wallet_chip", wallet_chip(), [13, 7, 4, 7])
    add("pool_card", pool_card(), [5, 14, 5, 5])
    add("pool_sol_mark", sol_mark())
    add("pool_stake_row", stake_row(), [3, 3, 3, 3])
    add("pool_verified", stamp_frames("VERIFIED", LANTERN, bright=WHITE), frames=6, extra={"cell": [72, 30]})
    add("pool_rejected", stamp_frames("REJECTED", SIGNAL, frames=5)[:, 72 * 4:72 * 5])
    add("pool_payout_row", payout_row(), [3, 3, 3, 3])
    add("pool_bot_badge", bot_badge(), [3, 5, 3, 5])
    add("pool_link_icon", link_icon())
    add("end_death", banner("YOU DIED", SIGNAL, BRICK, shadow=MAROON))
    add("end_clear", banner("RIFT CLEARED", LANTERN, FLAME, shadow=EMBER))
    add("end_wipe", banner("PARTY WIPED", SIGNAL, BRICK, shadow=MAROON))
    add("end_enrage", banner("ENRAGED", SIGNAL, MAROON, hazard=True, shadow=MAROON))
    add("end_reconnecting", reconnecting())
    add("end_controls_card", controls_card())
    add("end_spoils", spoils())
    add("end_written", written_frames(), frames=6, extra={"cell": [72, 30]})
    add("char_stat_bar_frame", stat_bar_frame(), [3, 4, 3, 4])
    add("char_epitaph_stone", epitaph_stone(), [12, 15, 12, 6])
    add("char_roll_seal", roll_seal_frames(), frames=6, extra={"cell": [24, 24]})
    return out


# ---------------------------------------------------------------- contact sheet and mocks
def _floor(w: int, h: int, seed: int = 7) -> np.ndarray:
    """A stand-in for the cave floor: Deep with sparse Slate flecks and Ink cracks."""
    img = canvas(w, h, DEEP)
    g = pixel.rng(seed)
    for _ in range(w * h // 70):
        x, y = int(g.integers(0, w)), int(g.integers(0, h))
        img[y, x] = SLATE
        if g.random() < 0.4:
            img[y, min(w - 1, x + 1)] = SLATE
    for _ in range(w * h // 400):
        x, y = int(g.integers(0, w - 3)), int(g.integers(0, h))
        img[y, x:x + 3] = INK
    return img


def _bar(dst, x, y, w, h, frame, fill_img, frac):
    put(dst, nine(frame, NINE["hud_bar_frame"], w, h), x, y)
    fw = int((w - 4) * frac)
    if fw > 0:
        rows_ = np.arange(h - 4) * fill_img.shape[0] // (h - 4)
        cols = np.arange(fw) % fill_img.shape[1]
        dst[y + 2:y + h - 2, x + 2:x + 2 + fw] = fill_img[np.ix_(rows_, cols)]


def _head(col, hair) -> np.ndarray:
    img = canvas(22, 22, SLATE)
    m = disc_mask(22, 22, 11, 12, 6.5)
    img[m] = col
    img[disc_mask(22, 22, 11, 9, 7) & ~disc_mask(22, 22, 11, 12.5, 6.5)] = hair
    img[10:12, 8:10] = INK
    img[10:12, 13:15] = INK
    shoulders = np.zeros((22, 22), bool)
    shoulders[18:, 3:19] = True
    img[shoulders] = hair
    return img


def mock_hud() -> np.ndarray:
    img = _floor(640, 360)
    ic = icons_mod.make_all()
    frame = bar_frame()
    hp = fill([SIGNAL, SIGNAL, BRICK, MAROON])
    st = fill([VENOM, VENOM, GOBLIN, PINE])
    so = fill([SOUL_LIGHT, SOUL_LIGHT, SOUL_DARK, DEEP])
    xp = fill([RIME, ICE, ICE, STEEL])
    cold = fill([FROST, FROST, STEEL, SLATE])
    # party, top left
    for i, (nm, f, skin, hair) in enumerate([("BRANN", 0.9, TAN, BARK), ("ISOLDE", 0.55, FAIR, ICE), ("KAEL", 0.15, SOUL_LIGHT, DEEP)]):
        y = 6 + i * 31
        put(img, party_frame(), 6, y)
        put(img, _head(skin, hair), 9, y + 3)
        font.draw(img, 34, y + 4, nm, WHITE, small=True)
        _bar(img, 34, y + 13, 38, 8, frame, hp, f)
    # vitals, bottom left
    _bar(img, 8, 318, 128, 8, frame, hp, 0.82)
    font.draw(img, 140, 318, "115/140", WHITE, small=True)
    _bar(img, 8, 329, 104, 8, frame, st, 0.6)
    font.draw(img, 116, 329, "72/120", ICE, small=True)
    _bar(img, 8, 340, 104, 8, frame, so, 0.35)
    font.draw(img, 116, 340, "SOUL", SOUL_LIGHT, small=True)
    # hotbar and xp, bottom centre
    keys = ["1", "2", "3", "Q", "E", "R"]
    icons_row = ["attack", "heavy", "roll", "shield_bash", "snare_trap", "torch"]
    for i, (k, n) in enumerate(zip(keys, icons_row)):
        x = 252 + i * 22
        put(img, hotbar_slot(), x, 322)
        put(img, ic[n], x + 2, 324)
        font.draw(img, x + 8, 313, k, ICE, small=True)
    put(img, cooldown_mask(), 252 + 3 * 22 + 2, 324)
    _bar(img, 245, 348, 150, 8, frame, xp, 0.62)
    # cold meter, right of the vitals
    put(img, nine(cold_meter(), NINE["hud_cold_meter"], 80, 12), 500, 340)
    img[344:348, 513:513 + 40] = cold[np.ix_(np.arange(4), np.arange(40) % 16)]
    # rift clock, top right
    clock, hand = rift_clock()
    put(img, clock, 602, 6)
    put(img, hand, 602, 6)
    font.draw(img, 604, 40, "08:42", WHITE, small=True)
    # boss bar, top centre
    bw = 240
    put(img, nine(boss_frame(), NINE["hud_boss_frame"], bw, 14), 200, 8)
    inner = bw - 18
    fw = int(inner * 0.7)
    bf = fill([SIGNAL, SIGNAL, SIGNAL, BRICK, BRICK, MAROON])
    img[8 + 4:8 + 10, 200 + 9:200 + 9 + fw] = bf[np.ix_(np.arange(6), np.arange(fw) % 16)]
    for frac in (0.66, 0.33):
        put(img, phase_mark(), 200 + 9 + int(inner * frac) - 2, 8)
    centre_text(img, "HOARFANG THE TYRANT", WHITE, 25, cx=320, shadow=INK)
    # toast, ping, reticle
    put(img, first_kill(), 264, 56)
    put(img, ping(), 420, 150)
    put(img, reticle(), 346, 214)
    return img


def mock_char() -> np.ndarray:
    img = _floor(640, 360, seed=11)
    put(img, nine(panel(), NINE["lobby_panel"], 380, 320), 14, 20)
    put(img, nine(panel(), NINE["lobby_panel"], 214, 320), 410, 20)
    put(img, nine(hotbar_slot(), NINE["hud_hotbar_slot"], 72, 72), 30, 36)
    face = np.kron(_head(TAN, BARK), np.ones((3, 3, 1), np.uint8))[:66, :66]
    put(img, face, 33, 39)
    font.draw(img, 116, 40, "Brann Ironhand", WHITE)
    font.draw(img, 116, 54, "DWARF VANGUARD", ICE, small=True)
    font.draw(img, 116, 64, "LEVEL 7", LANTERN, small=True)
    stats = [("STR", 14, 0.7), ("AGI", 8, 0.4), ("BON", 12, 0.6), ("END", 10, 0.5), ("MEN", 9, 0.45), ("ADP", 11, 0.55)]
    for i, (n, v, f) in enumerate(stats):
        y = 88 + i * 14
        font.draw(img, 34, y + 1, n, ICE, small=True)
        put(img, nine(stat_bar_frame(), NINE["char_stat_bar_frame"], 140, 8), 62, y)
        fw = int(136 * f)
        img[y + 2:y + 6, 64:64 + fw] = fill([RIME, ICE, ICE, STEEL])[np.ix_(np.arange(4), np.arange(fw) % 16)]
        font.draw(img, 210, y + 1, str(v), WHITE, small=True)
    seal = roll_seal_frames()
    put(img, seal[:, 24 * 5:24 * 6], 34, 186)
    font.draw(img, 64, 192, "ROLL SEALED ON CHAIN", ICE, small=True)
    for i, st_ in enumerate(("normal", "hover", "pressed", "disabled")):
        x = 34 + i * 88
        put(img, nine(button(st_), NINE[f"lobby_button_{st_}"], 80, 20), x, 226)
        centre_text(img, st_.upper(), WHITE if st_ != "disabled" else STEEL, 231 + (1 if st_ == "pressed" else 0), cx=x + 40, small=True)
    put(img, nine(code_field(), NINE["lobby_code_field"], 96, 16), 34, 262)
    font.draw(img, 40, 267, "K7QX-92MD", RIME, small=True)
    put(img, ready_tick(), 136, 262)
    put(img, nine(wallet_chip(), NINE["lobby_wallet_chip"], 110, 14), 160, 263)
    font.draw(img, 176, 267, "7xKp..3fQa", ICE, small=True)
    put(img, nine(epitaph_stone(), NINE["char_epitaph_stone"], 130, 180), 452, 40)
    for i, line in enumerate(["HERE FELL", "BRANN", "IRONHAND", "", "DEPTH 7", "TO A YETI"]):
        if line:
            centre_text(img, line, ICE if i != 1 else WHITE, 76 + i * 12, cx=517, small=True)
    put(img, written_frames()[:, 72 * 5:72 * 6], 481, 232)
    put(img, link_icon(), 452, 270)
    put(img, sol_mark(), 474, 270)
    put(img, bot_badge(), 496, 273)
    return img


def make_sheet(made) -> list[str]:
    from sheet import Sheet
    from style import SLATE as PANEL, SHEETS

    s = Sheet("ui", width=1500)
    groups = {"hud": "HUD", "lobby": "Lobby", "pool": "Pool screens", "end": "End screens", "char": "Character screen"}
    cur = None
    for name, img, meta in made:
        g = name.split("_")[0]
        if g != cur:
            cur = g
            s.title(groups[g])
        k = 3 if img.shape[1] * 3 < 700 else 2 if img.shape[1] * 2 < 700 else 1
        s.add(img, name, k=k, bg=PANEL)
        s.add(img, None, k=k)
        s.add(img, None, k=1, bg=PANEL, gap=4)
        s.add(img, None, k=1, gap=24)
        if name in NINE:
            m = NINE[name]
            h0, w0 = img.shape[:2]
            for (sw_, sh_) in ((w0 * 2, h0 * 2), (w0 * 4 if w0 < 60 else w0 * 2, h0 * 3)):
                if m[1] + m[3] >= h0:
                    sh_ = h0
                s.add(nine(img, m, sw_, sh_), None, k=2 if sw_ < 200 else 1, gap=10)
        s.newline()
    hud, chars = mock_hud(), mock_char()
    s.title("Mock HUD at 2x")
    s.add(hud, None, k=2)
    s.newline()
    s.title("Mock character screen at 2x")
    s.add(chars, None, k=2)
    s.newline()
    out = [s.save()]
    pixel.save(hud, SHEETS / "ui_mock_hud.png")
    pixel.save(chars, SHEETS / "ui_mock_char.png")
    return out + [str(SHEETS / "ui_mock_hud.png"), str(SHEETS / "ui_mock_char.png")]


def build() -> dict:
    fam = Family("ui")
    made = pieces()
    for name, img, meta in made:
        frames = meta["frames"]
        e = meta["extra"]
        if frames > 1:
            fam.sheet(img, "ui", name, (img.shape[1] // frames, img.shape[0]), frames, fps=10, loop=False,
                      pivot=(img.shape[1] // frames // 2, img.shape[0] // 2), extra=e)
        else:
            fam.single(img, "ui", name, extra=e)
    fam.write()
    return {"files": make_sheet(made)}


if __name__ == "__main__":
    print(build())
