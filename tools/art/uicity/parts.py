"""City and social UI pieces (ui/<id>.png). Panels are 9-slices (extra nine = [left, top, right, bottom] margins that
must not stretch); everything else is fixed size. Text baked into an image uses font.py. Light is top-left.

Families (id prefix): city_ (general, wards, facilities), market_, bank_, tithe_, temple_, guild_, clan_, renown_,
codex_, wall_ (heirs and epitaphs), bell_ (the Bell clock and the calendar).
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import font  # noqa: E402
import pixel  # noqa: E402
import ui  # noqa: E402
from iconset.kit import RAMPS, parse_legend  # noqa: E402
from pixel import canvas, disc_mask, polygon_mask, shift  # noqa: E402
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON,  # noqa: E402
                   PINE, RIME, SIGNAL, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

CLEAR = (0, 0, 0, 0)
PIECES: list[tuple[str, np.ndarray, dict]] = []
GROUPS: dict[str, list[str]] = {}
NINE: dict[str, list[int]] = {}

L = ("s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA h=BRASS z=IRONR "
     "e=@ink x=WHITER y=@white l=LAMP n=@lantern q=SKIN t=@tan m=@maroon k=SHADE")


def add(group: str, name: str, img: np.ndarray, nine: list[int] | None = None, frames: int = 1, extra: dict | None = None):
    e = dict(extra or {})
    if nine:
        e["nine"] = nine
        NINE[name] = nine
        if min(nine) < 0 or nine[0] + nine[2] >= img.shape[1] or nine[1] + nine[3] >= img.shape[0]:
            raise ValueError(f"{name}: bad nine {nine} for {img.shape}")
    if frames > 1:
        e["cell"] = [img.shape[1] // frames, img.shape[0]]
    PIECES.append((name, img, {"extra": e, "frames": frames}))
    GROUPS.setdefault(group, []).append(name)


def draw(rows: list[str], legend: str = L, w: int = 16, h: int = 16, ox: int = 2, oy: int = 2, outline: bool = True) -> np.ndarray:
    """ASCII rows to a w x h image; every character is a mask shaded by its legend ramp, then outlined."""
    leg = parse_legend(legend)
    img = canvas(w, h)
    masks: dict[str, np.ndarray] = {}
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                masks.setdefault(ch, np.zeros((h, w), bool))[oy + y, ox + x] = True
    for ch, m in masks.items():
        kind, spec = leg[ch]
        if kind == "solid":
            img[m] = spec
        else:
            ui.shade(img, m, spec)
    return pixel.outline(img, INK) if outline else img


def stamp_ascii(img: np.ndarray, rows: list[str], x: int, y: int, colours: dict[str, tuple]) -> None:
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch in colours:
                img[y + j, x + i] = colours[ch]


# ---------------------------------------------------------------- panels
def stone(w: int, h: int) -> np.ndarray:
    img = ui.raised(w, h, SLATE, STEEL, DEEP)
    pixel.rect(img, 3, 3, w - 3, 4, INK)
    pixel.rect(img, 3, 3, 4, h - 3, INK)
    pixel.rect(img, 3, h - 4, w - 3, h - 3, STEEL)
    pixel.rect(img, w - 4, 3, w - 3, h - 3, STEEL)
    img[3, w - 4] = INK
    img[h - 4, 3] = STEEL
    return img


def paper(w: int, h: int, rim=BARK) -> np.ndarray:
    img = ui.box(w, h, FAIR, RIME, TAN, rim=rim)
    pixel.rect(img, 3, 3, w - 3, 4, TAN)
    pixel.rect(img, 3, 3, 4, h - 3, TAN)
    pixel.rect(img, 3, h - 4, w - 3, h - 3, RIME)
    pixel.rect(img, w - 4, 3, w - 3, h - 3, RIME)
    img[3, w - 4] = TAN
    img[h - 4, 3] = RIME
    return img


def wood(w: int, h: int, inner=None) -> np.ndarray:
    img = ui.box(w, h, LEATHER, TAN, BARK)
    for y in range(4, h - 3, 5):
        pixel.rect(img, 2, y, w - 2, y + 1, BARK)
    if inner:
        pixel.rect(img, inner, inner, w - inner, h - inner, INK)
        pixel.rect(img, inner + 1, inner + 1, w - inner, h - inner, TAN)
        pixel.rect(img, inner + 1, inner + 1, w - inner - 1, h - inner - 1, INK)
        pixel.rect(img, inner + 1, inner + 1, w - inner - 1, h - inner - 1, TAN)
    return img


def cork(w: int, h: int, m: int, seed: int = 5) -> np.ndarray:
    """A wood frame round a cork field."""
    img = ui.box(w, h, LEATHER, TAN, BARK)
    pixel.rect(img, m, m, w - m, h - m, INK)
    pixel.rect(img, m + 1, m + 1, w - m, h - m, TAN)
    pixel.rect(img, m + 1, m + 1, w - m - 1, h - m - 1, LEATHER)
    g = pixel.rng(seed)
    for _ in range((w - 2 * m) * (h - 2 * m) // 9):
        x = int(g.integers(m + 1, w - m - 1))
        y = int(g.integers(m + 1, h - m - 1))
        img[y, x] = TAN if g.random() < 0.6 else BARK
    return img


def vault_plate(w: int, h: int) -> np.ndarray:
    img = ui.raised(w, h, STEEL, ICE, SLATE)
    pixel.rect(img, 3, 3, w - 3, h - 3, INK)
    pixel.rect(img, 4, 4, w - 3, h - 3, SLATE)
    pixel.rect(img, 4, 4, w - 4, h - 4, SLATE)
    for x, y in [(2, 2), (w - 3, 2), (2, h - 3), (w - 3, h - 3)]:
        img[y, x] = RIME
    return img


def banner_panel(w: int, h: int, col=BRICK, hi=EMBER, lo=MAROON) -> np.ndarray:
    img = ui.box(w, h, col, hi, lo)
    pixel.rect(img, 3, 3, w - 3, 4, lo)
    pixel.rect(img, 3, 3, 4, h - 3, lo)
    pixel.rect(img, 3, h - 4, w - 3, h - 3, hi)
    pixel.rect(img, w - 4, 3, w - 3, h - 3, hi)
    return img


def slot(w: int = 20, h: int = 20, rim=None, fill=DEEP) -> np.ndarray:
    img = ui.sunken(w, h, fill, INK, STEEL)
    if rim is not None:
        pixel.rect(img, 1, 1, w - 1, 2, rim)
        pixel.rect(img, 1, 1, 2, h - 1, rim)
        pixel.rect(img, 1, h - 2, w - 1, h - 1, rim)
        pixel.rect(img, w - 2, 1, w - 1, h - 1, rim)
    return img


# ---------------------------------------------------------------- general
def general() -> None:
    g = "city"
    add(g, "city_panel_stone", stone(24, 24), [6, 6, 6, 6])
    add(g, "city_panel_paper", paper(24, 24), [5, 5, 5, 5])
    add(g, "city_panel_wood", wood(24, 24), [4, 4, 4, 4])
    for st in ("normal", "active", "disabled"):
        w, h = 40, 14
        if st == "normal":
            img = ui.box(w, h, SLATE, STEEL, DEEP)
        elif st == "active":
            img = ui.box(w, h, STEEL, RIME, SLATE)
            pixel.rect(img, 1, h - 2, w - 1, h, STEEL)
        else:
            img = ui.box(w, h, DEEP, SLATE, INK)
        add(g, f"city_tab_{st}", img, [4, 4, 4, 3])
    add(g, "city_slot", slot(), [3, 3, 3, 3])
    add(g, "city_slot_selected", slot(rim=ICE), [3, 3, 3, 3])
    s = slot()
    pixel.rect(s, 3, 3, 17, 17, SLATE)
    for i in range(3, 17):
        s[i, i] = DEEP
        s[i, 19 - i] = DEEP
    add(g, "city_slot_locked", s, [3, 3, 3, 3])
    add(g, "city_row", ui.sunken(64, 16, DEEP, INK, SLATE), [3, 3, 3, 3])
    add(g, "city_row_selected", ui.sunken(64, 16, SLATE, INK, STEEL), [3, 3, 3, 3])
    row = ui.box(64, 16, SLATE, ICE, DEEP)
    add(g, "city_row_raised", row, [3, 3, 3, 3])
    # price well
    add(g, "city_price_well", ui.sunken(48, 12, INK, DEEP, SLATE), [3, 3, 3, 3])

    # wards (16x16)
    wards = {
        "crownward": ["o.o..oo..o.o", "oooooooooooo", "oxoooooooxoo", "oooooooooooo", ".oooooooooo.", ".oooooooooo."],
        "scales": ["....oo......", "..oooooooo..", ".o...oo...o.", ".o...oo...o.", "oooo.oo.oooo", "dddd.oo.dddd", ".....oo.....", "...oooooo..."],
        "greenward": ["......ggg...", "....ggggggg.", "..gggxgggggg", ".ggxgggggggg", "gggggggggg..", "ggggggggg...", ".gg.gg......", "..w.........", "..w........."],
        "gatewards": ["..dddddddd..", ".dzzzzzzzzd.", "dzzzddddzzzd", "dzzdeeeedzzd", "dzzdeeeedzzd", "dzzdeeeedzzd", "dzzdeeeedzzd", "dddddddddddd"],
        "ashlot": ["...k.k......", "....k.k.....", "...k.k......", "..f..f..f...", ".fff.ff.ff..", ".fofffffff..", "..kkkkkkk..."],
    }
    for k, rows in wards.items():
        add(g, f"city_ward_{k}", draw(rows))
    # facilities
    fac = {
        "guild": ["wwwwwwwwwwww", ".rrrrrrrrrr.", ".rrrrssrrrr.", ".rrrrssrrrr.", ".rrrssssrrr.", ".rrrrhhrrrr.", "..rrrrhrrr..", "...rrrhrr...", "....rrrr...."],
        "temple": ["....ll......", "...llll.....", "....ll......", "...hhhh.....", "..hhhhhh....", "...hhhh.....", "....hh......", "...hhhh.....", "..hhhhhh...."],
        "bank": ["..dddddddd..", ".dzzzzzzzzd.", "dzzzzzzzzzzd", "dzzzzoozzzzd", "dzzzoxxozzzd", "dzzzzoozzzzd", "dzzzzzzzzzzd", ".dddddddddd.", ".d........d."],
        "assay": ["....oo......", "..oooooooo..", ".o...oo...o.", ".o...oo...o.", "oooo.oo.oooo", "oxxo.oo.oxxo", "oooo.oo.oooo", "...oooooo..."],
        "auction": ["..hhhh......", ".hhhhhh.....", ".hhhhhhw....", "..hhhh.w....", "......w.....", ".....w......", "....w.......", "dddddddddd.."],
        "training": ["....hh......", "...hhhh.....", "....hh......", "wwwwwwwwwwww", "....ww......", "....ww......", "....ww......", "...wwww.....", "..dddddd...."],
        "library": ["ww.rr.gg.vv..", "ww.rr.gg.vv..", "ww.rr.gg.vv..", "ww.rr.gg.vv..", "ww.rr.gg.vv..", "wwwwwwwwwwww.", "dddddddddddd."],
        "spire": ["....ll......", "....ss......", "...ssss.....", "...ssss.....", "..zzzzzz....", "..zzzzzz....", "..zzdzzz....", "..zzdzzz....", ".dddddddd..."],
        # M4's race halls (C15 M4, T-137): the Barbarians' mark-house (a marked fist), the Beastfolk's pact-ring
        # (standing stones round a green), the Dragonkin's brood-house (a horned, soul-scaled hall)
        "mark_house": ["...wwww.....", "..wwwwww....", "..wrwrww....", "..wwwwww....", "...wrrw.....", "...wwww.....", "...wwww.....", "..dddddd....", ".dddddddd..."],
        "pact_ring": ["....zz......", ".zz....zz...", "z........z..", "z...gg...z..", "z..gggg..z..", "z...gg...z..", ".zz....zz...", "....zz......", "............"],
        "brood_house": ["..h......h..", "..hh....hh..", "...vvvvvv...", "..vvvvvvvv..", ".vvvoovvvvv.", ".vvvoovvvvv.", ".vvvvvvvvvv.", "..dddddddd..", ".dddddddddd."],
    }
    for k, rows in fac.items():
        add(g, f"city_facility_{k}", draw(rows))


# ---------------------------------------------------------------- market
def usdc_mark() -> np.ndarray:
    img = canvas(16, 16)
    ui.shade(img, disc_mask(16, 16, 8, 8, 7), (SLATE, STEEL, ICE))
    img = pixel.outline(img, INK)
    stamp_ascii(img, [".####.", "#.....", ".###..", "....#.", "#####.", "..#..."], 5, 4, {"#": WHITE})
    for y, r in enumerate([".####.", "#....#", ".##...", "...##.", "#....#", ".####."]):
        pass
    return img


def market() -> None:
    g = "market"
    add(g, "market_listing_row", ui.sunken(200, 20, DEEP, INK, SLATE), [4, 4, 4, 4])
    add(g, "market_listing_row_selected", ui.sunken(200, 20, SLATE, INK, STEEL), [4, 4, 4, 4])
    add(g, "market_usdc_mark", usdc_mark())
    for rail, icon in (("shards", ui.sol_mark()), ("wallet", usdc_mark())):
        for on in (True, False):
            w, h = 56, 16
            img = ui.box(w, h, STEEL if on else SLATE, RIME if on else STEEL, SLATE if on else DEEP)
            if not on:
                pixel.rect(img, 1, 1, w - 1, 3, SLATE)
            small = pixel.canvas(12, 12)
            small = icon[2:14, 2:14].copy()
            pixel.blend(img, small, 3, 2)
            add(g, f"market_rail_{rail}_{'on' if on else 'off'}", img, [16, 4, 4, 4])
    # the two fates of a fee: burnt, or paid to the treasury
    burn = draw(["...f..", "..ff.f", ".ffoff", ".ffoff", ".fffff", "..fff."], w=12, h=12, ox=2, oy=2)
    add(g, "market_fee_burnt", burn)
    treas = draw(["wwwwwwww", "whhhhhhw", "wwwooowww", "wwwwwwww", "wwwwwwww"], w=12, h=12, ox=1, oy=3)
    add(g, "market_fee_treasury", treas)
    add(g, "market_trade_window", ui.raised(160, 120, DEEP, STEEL, SLATE), [8, 8, 8, 8])
    # window chrome: a title strip and a centre divider that tile
    strip = ui.box(40, 14, SLATE, STEEL, DEEP)
    add(g, "market_trade_title", strip, [4, 4, 4, 4])
    div = canvas(4, 24)
    div[:, 1] = INK
    div[:, 2] = STEEL
    add(g, "market_trade_divider", div, [0, 2, 0, 2])
    add(g, "market_offer_well", ui.sunken(72, 72, INK, DEEP, SLATE), [4, 4, 4, 4])
    # lock and the trade arrows
    lock_c = draw(["..sss...", ".s...s..", ".s...s..", "hhhhhhhh", "hhhddhhh", "hhhddhhh", "hhhhhhhh"], w=16, h=16, ox=4, oy=3)
    lock_o = draw([".sss....", "s...s...", "s...s...", "hhhhhhhh", "hhhddhhh", "hhhddhhh", "hhhhhhhh"], w=16, h=16, ox=4, oy=3)
    add(g, "market_lock_closed", lock_c)
    add(g, "market_lock_open", lock_o)
    arrows = draw(["..........g", "........gggg", "gggggggggggg", "........gggg", "..........g", "", "g..........", "gggg........", "gggggggggggg", "gggg........", "g.........."],
                  w=16, h=16, ox=2, oy=2)
    add(g, "market_trade_arrows", arrows)
    add(g, "market_sold", ui.stamp_frames("SOLD", ICE, bright=WHITE), frames=6)
    hg = draw(["xxxxxxxx", ".xxxxxx.", "..xxxx..", "...xx...", "...xx...", "..xxxx..", ".xxvvxx.", "xxvvvvxx", "xxxxxxxx"], w=16, h=16, ox=4, oy=3)
    add(g, "market_gate_hourglass", hg)
    # a price tag
    tag = draw(["..hhhhhh", ".hxxxxxh", "hxxexxxh", "hxxxxxxh", ".hxxxxxh", "..hhhhhh"], w=16, h=16, ox=4, oy=5)
    add(g, "market_price_tag", tag)
    # the Blind Auction: a sealed bid
    env = canvas(24, 24)
    ui.shade(env, ui.ascii_mask(["############"] * 8, 24, 24, 6, 8), (TAN, FAIR, RIME))
    env = pixel.outline(env, INK)
    for i in range(6):
        env[9 + i, 7 + i] = TAN
        env[9 + i, 16 - i] = TAN
    seal = disc_mask(24, 24, 12, 14, 3.2)
    tmp = canvas(24, 24)
    ui.shade(tmp, seal, (MAROON, BRICK, EMBER))
    pixel.blend(env, pixel.outline(tmp, INK), 0, 0)
    add(g, "market_blind_seal", env)
    add(g, "market_gate_notice", paper(96, 40), [5, 5, 5, 5])


# ---------------------------------------------------------------- bank
def vault_door() -> np.ndarray:
    S = 48
    img = canvas(S, S)
    outer = disc_mask(S, S, 24, 24, 23)
    ui.shade(img, outer, (SLATE, STEEL, ICE))
    img = pixel.outline(img, INK)
    img[disc_mask(S, S, 24, 24, 19) & ~disc_mask(S, S, 24, 24, 17)] = INK
    ui.shade(img, disc_mask(S, S, 24, 24, 16), (DEEP, SLATE, STEEL))
    yy, xx = np.mgrid[0:S, 0:S]
    for i in range(8):  # bolts round the rim
        a = math.radians(i * 45 + 22.5)
        cx, cy = 24 + 20.5 * math.cos(a), 24 + 20.5 * math.sin(a)
        img[int(cy), int(cx)] = WHITE
        img[int(cy) + 1, int(cx) + 1] = SLATE
    # the wheel: a hub and four spokes
    for ang in (0, 90):
        a = math.radians(ang)
        for r in range(-13, 14):
            x = int(round(24 + r * math.cos(a)))
            y = int(round(24 + r * math.sin(a)))
            img[y:y + 2, x:x + 2] = BRICK if False else TAN
    hub = disc_mask(S, S, 24, 24, 5)
    ui.shade(img, hub, (LEATHER, TAN, FAIR))
    img[disc_mask(S, S, 24, 24, 2)] = INK
    return img


def wax_seal(col, dark, light, glyph: list[str] | None = None, size: int = 24) -> np.ndarray:
    img = canvas(size, size)
    c = size / 2
    m = disc_mask(size, size, c, c, size * 0.4) | disc_mask(size, size, c + 3, c + 3, size * 0.22) | disc_mask(size, size, c - 4, c - 2, size * 0.2)
    ui.shade(img, m, (dark, col, light))
    img = pixel.outline(img, INK)
    rim = disc_mask(size, size, c, c, size * 0.3) & ~disc_mask(size, size, c, c, size * 0.24)
    img[rim] = dark
    if glyph:
        stamp_ascii(img, glyph, size // 2 - len(glyph[0]) // 2, size // 2 - len(glyph) // 2, {"#": dark})
    return img


def bank() -> None:
    g = "bank"
    add(g, "bank_vault_door", vault_door())
    add(g, "bank_vault_plate", vault_plate(24, 24), [6, 6, 6, 6])
    add(g, "bank_heirloom_seal", wax_seal(EMBER, MAROON, FLAME, ["..#..", ".###.", "#####", ".#.#.", ".#.#."]))
    sl = slot(24, 24, rim=FLAME)
    add(g, "bank_heirloom_slot", sl, [4, 4, 4, 4])
    add(g, "bank_extend_slot", draw(["..hh..", "..hh..", "hhhhhh", "hhhhhh", "..hh..", "..hh.."], w=20, h=20, ox=7, oy=5) if False else
        ui.button("normal"), [4, 4, 4, 5])
    locker = draw(["dddddddddddd", "dzzzzzzzzzzd", "dzwwwwwwwwzd", "dzwwwwwwwwzd", "dzwwwwwhhwzd", "dzwwwwwhhwzd", "dzwwwwwwwwzd", "dzzzzzzzzzzd", "dddddddddddd"], w=16, h=16, ox=2, oy=3)
    add(g, "bank_locker", locker)
    duty = draw(["oooo.oo", "oxxo.oo", "oooo.oo", "..oo...", "oo.oooo", "oo.oxxo", "oo.oooo"], w=16, h=16, ox=4, oy=4)
    add(g, "bank_duty", duty)
    key = draw(["..hhhh......", ".hh..hh.....", ".h....h.....", ".hh..hh.....", "..hhhh......", "...hh.......", "...hhhhh....", "...hh.hh...."], w=16, h=16, ox=2, oy=3)
    add(g, "bank_key", key)


# ---------------------------------------------------------------- tithe
def tithe() -> None:
    g = "tithe"
    add(g, "tithe_notice", paper(40, 56), [6, 12, 6, 6])
    n = ui.banner("TITHE DUE", FLAME, EMBER, hazard=True, shadow=MAROON)
    add(g, "tithe_due", n)
    add(g, "tithe_condemned", ui.banner("CONDEMNED", SIGNAL, BRICK, shadow=MAROON))
    add(g, "tithe_paid", ui.stamp_frames("PAID", LANTERN, bright=WHITE), frames=6)
    add(g, "tithe_deferred", ui.stamp_frames("DEFERRED", ICE, frames=6, bright=WHITE), frames=6)
    for st, on in (("lit", True), ("dark", False)):
        img = draw(["..ll..", ".llll.", "..ll..", ".hhhh.", ".hhhh.", "..hh.."], legend=L if on else L.replace("l=LAMP", "l=!SLAB"), w=12, h=12, ox=2, oy=2)
        add(g, f"tithe_grace_{st}", img)
    add(g, "tithe_earned_chip", draw(["oooooo", "oxxxxo", "oxooxo", "oxooxo", "oxxxxo", "oooooo"], w=12, h=12, ox=2, oy=2) if False else
        draw([".oooo.", "oxxxxo", "oxooxo", "oxooxo", "oxxxxo", ".oooo."], w=12, h=12, ox=2, oy=2))
    marked = draw([".oooo.", "oxxxxo", "oxooxo", "oxooxo", "oxxxxo", ".oooo."], legend=L.replace("o=GOLD", "o=SLAB"), w=12, h=12, ox=2, oy=2)
    marked[2, 2:10] = BRICK
    add(g, "tithe_marked_chip", marked)
    add(g, "tithe_ledger", paper(64, 40), [5, 5, 5, 5])


# ---------------------------------------------------------------- temple
def orb_frames() -> np.ndarray:
    """An essence orb unmade: whole, cracked, split, then its soul rising away (6 cells, 28x28)."""
    S = 28
    cells = []
    for f in range(6):
        c = canvas(S, S)
        if f < 4:
            m = disc_mask(S, S, 14, 15, 8)
            ui.shade(c, m, (SOUL_DARK, SOUL_LIGHT, RIME))
            c = pixel.outline(c, INK)
            c[12, 10] = WHITE
            c[12, 11] = WHITE
            c[13, 10] = WHITE
            if f >= 1:
                for i, (dx, dy) in enumerate([(0, -7), (1, -5), (-1, -3), (1, -1), (0, 1), (2, 3)]):
                    c[15 + dy, 14 + dx] = INK
            if f >= 2:
                for dx, dy in [(0, 3), (-1, 4), (-2, 5), (2, 4), (3, 5)]:
                    c[15 + dy, 14 + dx] = INK
            if f == 3:
                c[:, 14][disc_mask(S, S, 14, 15, 8)[:, 14]] = CLEAR
                c[:, 15][disc_mask(S, S, 14, 15, 8)[:, 15]] = CLEAR
                c = np.roll(c, 0, axis=1)
        else:
            for i, (x, y) in enumerate([(8, 18), (12, 14), (17, 11), (20, 17), (14, 20)]):
                dy = (f - 4) * 5
                c[max(0, y - dy - 2):y - dy + 1, x:x + 2] = SOUL_LIGHT
                c[max(0, y - dy - 3), x] = RIME if f == 4 else SOUL_DARK
        cells.append(c)
    return np.concatenate(cells, axis=1)


def temple() -> None:
    g = "temple"
    lamp = draw(["..l.ll.l..", "..lllllll.", "...lllll..", "...nllln..", "..hhhhhh..", ".hhhhhhhh.", "..hhhhhh..", "...hhhh...", "....hh....", "...hhhh...", "..hhhhhh.."], w=24, h=24, ox=7, oy=5)
    add(g, "temple_lamp", lamp)
    sock = ui.sunken(28, 28, INK, DEEP, SLATE)
    ring = disc_mask(28, 28, 14, 14, 11) & ~disc_mask(28, 28, 14, 14, 8)
    ui.shade(sock, ring, (DEEP, SLATE, STEEL))
    sock[disc_mask(28, 28, 14, 14, 8)] = INK
    add(g, "temple_socket", sock)
    add(g, "temple_unmake", orb_frames(), frames=6)
    add(g, "temple_cost_plaque", ui.box(56, 16, SLATE, STEEL, DEEP), [4, 4, 4, 4])
    for st, col in (("on", (MAROON, BRICK, EMBER)), ("off", (INK, DEEP, SLATE))):
        img = draw([".vv.", "vvvv", "vvvv", ".vv."], legend=L.replace("v=SOULR", "v=" + "RED" if st == "on" else "v=STONE"), w=8, h=8, ox=2, oy=2)
        add(g, f"temple_curse_pip_{st}", img)
    add(g, "temple_vow_ring", draw(["..oooo..", ".oo..oo.", "oo....oo", "o..ll..o", "oo.ll.oo", ".oo..oo.", "..oooo.."], w=16, h=16, ox=4, oy=4))
    add(g, "temple_priest_badge", draw(["...ll...", "..llll..", "...ll...", "..xxxx..", ".xxxxxx.", ".xxxxxx.", "..xxxx.."], w=16, h=16, ox=4, oy=4))


# ---------------------------------------------------------------- guild
GRADE_RAMP = {
    9: (DEEP, SLATE, STEEL), 8: (SLATE, STEEL, ICE), 7: (STEEL, ICE, RIME), 6: (LEATHER, TAN, FAIR),
    5: (BRICK, EMBER, FLAME), 4: (EMBER, FLAME, FAIR), 3: (SOUL_DARK, SOUL_LIGHT, RIME), 2: (STEEL, RIME, WHITE), 1: (SOUL_LIGHT, RIME, WHITE),
}


def grade_badge(n: int) -> np.ndarray:
    W = 20
    img = canvas(W, W)
    shield = polygon_mask(W, W, [(3, 3), (17, 3), (17, 11), (10, 18), (3, 11)], ss=4)
    ui.shade(img, shield, GRADE_RAMP[n])
    img = pixel.outline(img, INK)
    t = ui.txt(str(n), INK if n in (8, 7, 6, 4, 2, 1) else WHITE)
    pixel.blend(img, t, 10 - t.shape[1] // 2, 5)
    if n <= 2:
        for x, y in [(9, 1), (10, 1)]:
            img[y, x] = WHITE
    return img


def guild() -> None:
    g = "guild"
    add(g, "guild_board", cork(64, 64, 8), [10, 10, 10, 10])
    card = paper(48, 32)
    nail = disc_mask(48, 32, 24, 4, 2.5)
    c2 = canvas(48, 32)
    ui.shade(c2, nail, (DEEP, SLATE, STEEL))
    pixel.blend(card, pixel.outline(c2, INK), 0, 0)
    add(g, "guild_request_card", card, [5, 8, 5, 5])
    for n in range(9, 0, -1):
        add(g, f"guild_grade_{n}", grade_badge(n))
    for st, col in (("on", (FLAME, FAIR, WHITE)), ("off", (DEEP, SLATE, STEEL))):
        m = draw([".##.", "####", "####", ".##."], legend=f"#={'FIRE' if st == 'on' else 'STONE'}", w=8, h=8, ox=2, oy=2) if False else None
    for st in ("on", "off"):
        img = canvas(8, 8)
        ui.shade(img, disc_mask(8, 8, 4, 4, 3), (EMBER, FLAME, FAIR) if st == "on" else (INK, DEEP, SLATE))
        add(g, f"guild_merit_{st}", pixel.outline(img, INK))
    kinds = {
        "hunt": ["s....s..", ".s..s...", "..ss....", "..ss....", ".s..s...", "w....w.."],
        "harvest": ["..gg..", ".gggg.", "gwwwwg", ".wwww.", ".wwww.", "..ww.."],
        "survey": [".dddddd.", "d.cccc.d", "d.c..c.d", "d.c..c.d", "d.cccc.d", ".dddddd."],
        "warden": ["b.bbbb.b", "bbbbbbbb", "bbebbebb", "bbbbbbbb", ".bbeebb.", "..b..b.."],
        "escort": ["..hh..hh", ".hhhh.hh", "..hh..hh", ".hhhhhhh", ".hh.hh.h", ".hh.hh.h"],
        "recovery": ["..bb....", ".bbbb.ww", "..bb.wwww", ".bbbb.ww", "bb..bb.w"],
    }
    for k, rows in kinds.items():
        add(g, f"guild_kind_{k}", draw(rows, w=16, h=16, ox=4 if len(rows[0]) <= 8 else 3, oy=5 - (1 if len(rows) > 5 else 0)))
    writ = draw(["..ppppppp...", ".pxxxxxxxp..", "..pxxxxxp...", "..pxxxxxp...", "..pxxxxxp...", ".pxxxxxxxp..", "..ppppppp..."], legend=L + " p=BRASS", w=16, h=16, ox=2, oy=3)
    stamp_ascii(writ, ["rr", "rr"], 11, 11, {"r": EMBER})
    add(g, "guild_writ", writ)
    add(g, "guild_graded", ui.stamp_frames("GRADED", LANTERN, bright=WHITE), frames=6)
    add(g, "guild_request_done", ui.stamp_frames("DONE", ICE, bright=WHITE), frames=6)


# ---------------------------------------------------------------- clans
def clan_banner() -> np.ndarray:
    w, h = 32, 48
    img = canvas(w, h)
    pole = np.zeros((h, w), bool)
    pole[1:3, 2:30] = True
    ui.shade(img, pole, (BARK, LEATHER, TAN))
    cloth = polygon_mask(w, h, [(4, 3), (28, 3), (28, 38), (16, 45), (4, 38)], ss=4)
    ui.shade(img, cloth, (MAROON, BRICK, EMBER))
    img = pixel.outline(img, INK)
    img[4, 5:28] = MAROON
    for i in range(8):
        img[4 + 4 + i, 14:18] = FLAME if i % 2 == 0 else EMBER
    em = ["..#..", ".###.", "#####", ".###.", "..#.."]
    stamp_ascii(img, em, 14, 18, {"#": FAIR})
    img[1, 1] = img[1, 30] = CLEAR
    return img


def clan_grade_strip() -> np.ndarray:
    cells = []
    for n in range(1, 6):
        c = canvas(16, 16)
        ui.shade(c, polygon_mask(16, 16, [(2, 2), (14, 2), (14, 9), (8, 15), (2, 9)], ss=4), (MAROON, BRICK, EMBER))
        c = pixel.outline(c, INK)
        pips = 6 - n  # grade 5 shows one pip, grade 1 five
        for i in range(pips):
            c[4 + (i // 3) * 3, 4 + (i % 3) * 3 + (1 if i // 3 else 0)] = FAIR
        cells.append(c)
    return np.concatenate(cells, axis=1)


def clan() -> None:
    g = "clan"
    add(g, "clan_panel", banner_panel(24, 24), [5, 5, 5, 5])
    add(g, "clan_banner", clan_banner())
    add(g, "clan_tag_frame", ui.box(32, 12, DEEP, STEEL, SLATE), [3, 3, 3, 3])
    add(g, "clan_grade", clan_grade_strip(), frames=5)
    flag = draw(["w.........", "wrrrr.....", "wrrrrrr...", "wrrrrr....", "w.........", "w.........", "w.........", "wwww......"], w=16, h=16, ox=3, oy=3)
    add(g, "clan_ground_flag", flag)
    add(g, "clan_merit", draw([".oo.", "oxxo", "oxxo", ".oo."], w=12, h=12, ox=4, oy=4))
    add(g, "clan_roster_row", ui.box(128, 16, DEEP, STEEL, INK), [18, 3, 3, 3])
    add(g, "clan_vault_chip", draw(["hhhhhhhh", "hwwwwwwh", "hwwhhwwh", "hwwwwwwh", "hhhhhhhh"], w=16, h=16, ox=4, oy=5))
    # a hunting ground: four fields as a small map plate
    plate = ui.sunken(48, 48, DEEP, INK, SLATE)
    for i, (x, y) in enumerate([(4, 4), (25, 4), (4, 25), (25, 25)]):
        pixel.rect(plate, x, y, x + 19, y + 19, SLATE)
        pixel.rect(plate, x, y, x + 19, y + 1, STEEL)
        pixel.rect(plate, x, y, x + 1, y + 19, STEEL)
    add(g, "clan_ground_plate", plate)


# ---------------------------------------------------------------- renown
def tier_badges() -> np.ndarray:
    names = ["shunned", "unknown", "known", "trusted", "honoured", "storied"]
    cells = []
    for i, n in enumerate(names):
        c = canvas(20, 20)
        base = disc_mask(20, 20, 10, 10, 8.5)
        ui.shade(c, base, [(DEEP, SLATE, STEEL), (SLATE, STEEL, ICE), (STEEL, ICE, RIME), (LEATHER, TAN, FAIR), (BRICK, EMBER, FLAME), (SOUL_DARK, SOUL_LIGHT, RIME)][i])
        c = pixel.outline(c, INK)
        # a lamp that grows with standing
        flame = [None, [(10, 8)], [(10, 7), (10, 8)], [(9, 6), (10, 6), (9, 7), (10, 7), (10, 8)],
                 [(10, 5), (9, 6), (10, 6), (11, 6), (9, 7), (10, 7), (11, 7), (10, 8)],
                 [(10, 4), (10, 5), (9, 6), (10, 6), (11, 6), (8, 7), (9, 7), (10, 7), (11, 7), (12, 7), (10, 8)]][i]
        if flame:
            for x, y in flame:
                c[y, x] = LANTERN if i >= 2 else FLAME
        stamp_ascii(c, ["#####", "#####", "..#.."], 8, 9 if False else 10, {"#": INK if i in (0, 1) else MAROON}) if False else None
        c[10:13, 8:13] = INK
        c[10, 8:13] = BARK if i else INK
        c[13:15, 9:12] = INK
        if i == 0:
            c[8:12, 7:13] = INK
            c[9, 9], c[10, 11] = SLATE, SLATE
        cells.append(c)
    return np.concatenate(cells, axis=1)


def renown() -> None:
    g = "renown"
    add(g, "renown_tier", tier_badges(), frames=6)
    add(g, "renown_meter_frame", ui.sunken(120, 12, DEEP, INK, STEEL), [3, 4, 3, 4])
    add(g, "renown_fill", ui.fill([WHITE, RIME, ICE, ICE, ICE, STEEL, STEEL, SLATE]))
    tick = canvas(3, 10)
    tick[:, 1] = STEEL
    add(g, "renown_tick", tick)
    toast = ui.raised(112, 20, DEEP, STEEL, SLATE)
    pixel.rect(toast, 3, 3, 109, 17, INK)
    pixel.rect(toast, 4, 4, 108, 16, DEEP)
    lamp = draw([".l.", "lll", ".l.", "hhh"], legend=L, w=16, h=16, ox=6, oy=5)
    pixel.blend(toast, lamp[2:14, 2:14], 4, 4)
    ui.centre_text(toast, "RENOWN", WHITE, 6)
    add(g, "renown_toast", toast)
    up = ui.stamp_frames("RISEN", LANTERN, bright=WHITE)
    add(g, "renown_risen", up, frames=6)


# ---------------------------------------------------------------- codex
def page(side: str) -> np.ndarray:
    w, h = 64, 80
    img = canvas(w, h, BARK)
    pixel.rect(img, 1, 1, w - 1, h - 1, FAIR)
    pixel.rect(img, 1, 1, w - 1, 2, RIME)
    pixel.rect(img, 1, 1, 2, h - 1, RIME)
    pixel.rect(img, 1, h - 3, w - 1, h - 1, TAN)
    pixel.rect(img, w - 3, 1, w - 1, h - 1, TAN)
    # page edges stacked on the outer side, shading toward the spine on the inner side
    for k in range(3):
        if side == "left":
            pixel.rect(img, 1 + k, 2 + k, 2 + k, h - 2 - k, TAN if k % 2 == 0 else FAIR)
            pixel.rect(img, w - 6 + k, 1, w - 5 + k, h - 1, FAIR if k == 0 else TAN)
        else:
            pixel.rect(img, w - 2 - k, 2 + k, w - 1 - k, h - 2 - k, TAN if k % 2 == 0 else FAIR)
            pixel.rect(img, 5 - k, 1, 6 - k, h - 1, FAIR if k == 0 else TAN)
    for x, y in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        img[y, x] = CLEAR
    return img


def codex() -> None:
    g = "codex"
    add(g, "codex_page_left", page("left"), [8, 6, 8, 6])
    add(g, "codex_page_right", page("right"), [8, 6, 8, 6])
    spine = canvas(8, 80)
    spine[:, :] = LEATHER
    spine[:, 0] = BARK
    spine[:, 7] = BARK
    spine[:, 1] = TAN
    spine[:, 4] = BARK
    for y in range(6, 74, 12):
        spine[y:y + 2, 1:7] = TAN
    add(g, "codex_spine", spine, [0, 4, 0, 4])
    cover = draw(["bbbbbbbbbbb", "bwwwwwwwwwb", "bwwhhhhhwwb", "bwwhooohwwb", "bwwhooohwwb", "bwwhhhhhwwb", "bwwwwwwwwwb", "bwwwwwwwwwb", "bbbbbbbbbbb"], legend=L.replace("b=BONE", "b=WOOD").replace("w=WOOD", "w=RED"), w=24, h=24, ox=6, oy=6)
    add(g, "codex_cover", cover)
    tabs = {
        "essences": ["..vvvv..", ".vvvvvv.", "vvxvvvvv", "vvxvvvvv", "vvvvvvvv", ".vvvvvv.", "..vvvv.."],
        "monsters": ["g....g..", "gg..gg..", ".gggg...", "gegeg...", ".gggg...", "g.gg.g.."],
        "floors": ["......zz", "....zzzz", "..zzzzdd", "zzzzdd..", "zzdd....", "dd......"],
        "rifts": ["..vvvv..", ".v....v.", "v..vv..v", "v.v..v.v", "v..vv..v", ".v....v.", "..vvvv.."],
        "races": ["..hh..hh", ".hhhh.hh", "..hh..hh", ".hhhhhhh", ".hh.hh.h", ".hh.hh.h"],
    }
    for k, rows in tabs.items():
        add(g, f"codex_tab_{k}", draw(rows, w=16, h=16, ox=4 if len(rows[0]) <= 8 else 2, oy=4))
    add(g, "codex_entry_plate", ui.sunken(40, 40, DEEP, INK, STEEL), [4, 4, 4, 4])
    unk = ui.sunken(40, 40, DEEP, INK, STEEL)
    for y in range(4, 36):
        for x in range(4, 36):
            if (x + y) % 2 == 0:
                unk[y, x] = INK
    q = ui.txt("?", STEEL, k=3)
    pixel.blend(unk, q, 20 - q.shape[1] // 2, 12)
    add(g, "codex_entry_unknown", unk, [4, 4, 4, 4])
    add(g, "codex_mark_met", draw(["..zzzz..", ".zxxxxz.", "zxeeeexz", ".zxxxxz.", "..zzzz.."], w=12, h=12, ox=2, oy=3))
    add(g, "codex_mark_killed", draw(["s....s", ".s..s.", "..ss..", "..ss..", ".s..s.", "h....h"], w=12, h=12, ox=3, oy=3))
    add(g, "codex_mark_first", draw(["..oo..", "..oo..", "oooooo", ".oooo.", ".oo.oo", "oo..oo"], w=12, h=12, ox=3, oy=3))
    add(g, "codex_bookmark", draw(["rrrr", "rrrr", "rrrr", "rrrr", "rrrr", "rrrr", "r..r"], legend=L, w=8, h=12, ox=2, oy=2) if False else
        draw(["rrrr", "rrrr", "rrrr", "rrrr", "rrrr", "r..r"], w=8, h=10, ox=2, oy=2))
    add(g, "codex_pattern_row", ui.sunken(72, 12, DEEP, INK, SLATE), [3, 3, 3, 3])
    add(g, "codex_new", ui.box(20, 9, EMBER, FLAME, BRICK))
    img = g_new = ui.box(20, 9, EMBER, FLAME, BRICK)
    font.draw(img, 3, 2, "NEW", FAIR, small=True)
    PIECES[-1] = ("codex_new", img, {"extra": {}, "frames": 1})


# ---------------------------------------------------------------- wall of epitaphs, heirs
def candle() -> np.ndarray:
    cells = []
    for f in range(2):
        c = canvas(8, 14)
        ui.shade(c, ui.ascii_mask(["###", "###", "###", "###", "###"], 8, 14, 3, 7), (TAN, FAIR, RIME))
        ui.shade(c, ui.ascii_mask(["#####"], 8, 14, 1, 12), (LEATHER, TAN, FAIR))
        c = pixel.outline(c, INK)
        fl = [[(4, 3), (4, 4), (4, 5), (3, 5), (5, 5), (4, 6)], [(4, 2), (4, 3), (4, 4), (4, 5), (3, 5), (5, 5), (4, 6)]][f]
        for x, y in fl:
            c[y, x] = LANTERN if (x, y) in [(4, 5), (4, 4)] else FLAME
        cells.append(c)
    return np.concatenate(cells, axis=1)


def wall() -> None:
    g = "wall"
    pl = ui.raised(64, 40, SLATE, STEEL, DEEP)
    pixel.rect(pl, 4, 4, 60, 36, INK)
    pixel.rect(pl, 5, 5, 60, 36, SLATE)
    pixel.rect(pl, 5, 5, 59, 35, SLATE)
    pixel.rect(pl, 5, 5, 59, 6, INK)
    pixel.rect(pl, 5, 5, 6, 35, INK)
    add(g, "wall_plaque", pl, [6, 6, 6, 6])
    add(g, "wall_candle", candle(), frames=2)
    add(g, "wall_cause_hollow", draw(["bbbbbb", "bebbeb", "bbbbbb", ".bbbb.", ".b.b.b"], w=12, h=12, ox=3, oy=3))
    add(g, "wall_cause_tithe", draw([".oooo.", "oxxxxo", "oxooxo", "oxooxo", "oxxxxo", ".oooo."], w=12, h=12, ox=3, oy=3))
    add(g, "wall_cause_gift", draw(["..hh..", ".hhhh.", ".hhhhh", ".hhhh.", "..rr..", ".rrrr."], w=12, h=12, ox=3, oy=3))
    sc = paper(64, 32)
    add(g, "wall_heir_scroll", sc, [5, 5, 5, 5])
    arrow = draw(["......hh....", "......hhh...", "hhhhhhhhhh..", "hhhhhhhhhhh.", "hhhhhhhhhh..", "......hhh...", "......hh...."], w=16, h=16, ox=2, oy=4)
    add(g, "wall_heir_arrow", arrow)
    add(g, "wall_heir_seal", wax_seal(EMBER, MAROON, FLAME, ["#.#", "###", "#.#"], size=20))
    add(g, "wall_wreath", draw(["..gg..gg..", ".gggggggg.", "gg......gg", "g........g", "g........g", "gg......gg", ".gggg.gggg", "..hhrrhh.."], w=16, h=16, ox=3, oy=4))


# ---------------------------------------------------------------- the Bell
def bell_frames() -> np.ndarray:
    cells = []
    # the bell swings: left, centre, right, centre; the clapper trails
    for f, (lean, clap) in enumerate([(-2, 2), (0, 0), (2, -2), (0, 0)]):
        S = 24
        c = canvas(S, S)
        body = polygon_mask(S, S, [(12 + lean * 0.4, 3), (16, 4), (17, 12), (20, 18), (4, 18), (7, 12), (8, 4)], ss=4)
        # shear the bell sideways with the swing
        sheared = np.zeros_like(body)
        for y in range(S):
            dx = int(round(lean * (S - 1 - y) / 12.0)) if lean else 0
            sheared[y] = np.roll(body[y], -dx * 0)
        ui.shade(c, body, (LEATHER, TAN, FAIR))
        ui.shade(c, ui.ascii_mask(["############"], S, S, 4, 17), (BARK, LEATHER, TAN))
        c = pixel.outline(c, INK)
        c[1:3, 11:14] = INK
        c[2, 12] = STEEL
        ui.shade(c, disc_mask(S, S, 12 + clap, 21, 1.8), (LEATHER, TAN, FAIR))
        c = np.roll(c, lean, axis=1)
        cells.append(c)
    return np.concatenate(cells, axis=1)


def year_ring() -> np.ndarray:
    """Twelve entered Bells make a character's year: a ring of twelve lamps, 0 to 12 lit (13 cells of 32x32)."""
    S = 32
    cells = []
    for n in range(13):
        c = canvas(S, S)
        ui.shade(c, disc_mask(S, S, 16, 16, 15) & ~disc_mask(S, S, 16, 16, 10), (DEEP, SLATE, STEEL))
        c = pixel.outline(c, INK)
        c[disc_mask(S, S, 16, 16, 10) & ~disc_mask(S, S, 16, 16, 9)] = INK
        for i in range(12):
            a = math.radians(i * 30)
            x = int(round(16 + 12.5 * math.sin(a))) - 1
            y = int(round(16 - 12.5 * math.cos(a))) - 1
            lit = i < n
            c[y:y + 3, x:x + 3] = DEEP if not lit else EMBER
            if lit:
                c[y, x] = LANTERN if i == n - 1 else FLAME
                c[y + 2, x + 2] = BRICK
            else:
                c[y, x] = SLATE
        # the Tithe falls at twelve: a coin at the top
        c[13:19, 13:19] = CLEAR
        coin = draw([".oo.", "oxxo", "oxxo", ".oo."], w=32, h=32, ox=14, oy=14)
        if n == 12:
            pixel.blend(c, coin, 0, 0)
        else:
            t = ui.txt(str(n), RIME if n else STEEL, small=True)
            pixel.blend(c, t, 16 - t.shape[1] // 2, 13)
        cells.append(c)
    return np.concatenate(cells, axis=1)


def bell() -> None:
    g = "bell"
    add(g, "bell_bell", bell_frames(), frames=4)
    add(g, "bell_gate_frame", ui.bar_frame(64, 10), [3, 4, 3, 4], extra={"fill_rect": [2, 2, -2, -2]})
    add(g, "bell_fill_open", ui.fill([LANTERN, LANTERN, LANTERN, FLAME, FLAME, EMBER]))
    add(g, "bell_fill_closing", ui.fill([FLAME, FLAME, FLAME, EMBER, EMBER, BRICK]))
    add(g, "bell_fill_last", ui.fill([SIGNAL, SIGNAL, SIGNAL, BRICK, BRICK, MAROON]))
    add(g, "bell_year_ring", year_ring(), frames=13)
    for st in ("lit", "dark"):
        w, h = 16, 14
        img = ui.box(w, h, DEEP if st == "dark" else BRICK, SLATE if st == "dark" else EMBER, INK if st == "dark" else MAROON)
        if st == "lit":
            pixel.rect(img, 4, 4, 12, 5, FLAME)
        add(g, f"bell_month_{st}", img, [3, 3, 3, 3])
    add(g, "bell_calendar_frame", paper(72, 64), [5, 5, 5, 5])
    add(g, "bell_tithe_mark", draw([".oo.", "oxxo", "oxxo", ".oo."], w=12, h=12, ox=4, oy=4))
    gate = draw(["..dddddddd..", ".dzzzzzzzzd.", "dzzzzzzzzzzd", "dzzzddddzzzd", "dzzdlllldzzd", "dzzdlllldzzd", "dzzdlllldzzd", "dddddddddddd"], w=16, h=16, ox=2, oy=4)
    add(g, "bell_gate_open", gate)
    gate_c = draw(["..dddddddd..", ".dzzzzzzzzd.", "dzzzzzzzzzzd", "dzzzddddzzzd", "dzzdddddzzzd"[:12], "dzzdddddzzzd"[:12], "dzzdddddzzzd"[:12], "dddddddddddd"], w=16, h=16, ox=2, oy=4)
    add(g, "bell_gate_shut", gate_c)


def build_pieces() -> None:
    if PIECES:
        return
    ui.pieces()  # fills ui.NINE for the slice pieces that other modules read
    for f in (general, market, bank, tithe, temple, guild, clan, renown, codex, wall, bell):
        f()
