"""Delver layers: one shared body, six race heads, five class gear sets (each at equipment tiers 1 to 5)
and the portrait busts.

    python tools/art/build_all.py layers bake_delvers

Writes tools/art/layers/*.png and tools/art/layers/manifest.json. bake_delvers.py reads them and
writes the 210 game sheets, 30 portraits and 140 tier overlays (see tools/art/layers/README.md).
Nothing here is random, so a rebuild gives the same bytes.

Frames are 32x32, three-quarter top-down, light from the top-left, a 1 px Ink outline. Three rows per
strip (down, side facing right, up); death has one row. The character stands with the soles on row 30
and the outline on row 31, centred on the pixel corner x = 16: the pivot is (16, 31).

Layer pixels carry their role in the alpha channel (all of them look opaque):

    255 plain            254 hair key (look)     253 cloth key (look)    252 skin key (race)
    gear only: 247 sleeve (cloth, or bare skin for the Barbarian: the bake decides per race);
    250 plain, 249 cloth, 248 skin, 246 sleeve = "worn" (drawn between the body and the head)

The body and heads are painted with the Human skin ramp (Leather, Tan, Fair) as the skin key; hair is
painted Bark and Leather and cloth Leather and Tan (look 0). The bake swaps the skin per race and keeps
the hair and cloth keys for the game's look shader.

Gear is split by depth because worn armour and held weapons sit at different places in the stack:
  down and side rows: race back, body, worn gear, race front, head, held gear
  up row:             race back, held gear, body, worn gear, race front, head
(race back and race front are a race's own layers, the tails: see race_cells.)
Held gear is what the brief calls "gear" (on top facing the camera, hidden behind the body facing
away); worn gear (mail, jerkin, cloak, quiver, the far arm in the side view) sits under the head so a
beard or a mane lies over it.

Each body frame records where the head goes: "head" is the body-frame pixel that the head frame's neck
point lands on (the neck points are in the manifest, (16, 20) for down, side and up; (20, 16) for the
fallen head, which is the down head transposed), and "head_frame" is 0 down, 1 side, 2 up, 3 fallen,
4 tucked (empty: the roll's upside-down frame hides the head).
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np

import pixel
import style
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE,
                   RIME, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

LAYERS = Path(__file__).resolve().parent / "layers"
LYING_NECK = (18, 21)       # where the fallen head's neck point lands in death's last frame
F = 32
ANIMS = [("idle", 2), ("walk", 4), ("attack", 4), ("heavy", 4), ("roll", 4), ("cast", 2), ("death", 4)]
VIEWS = ["down", "side", "up"]
HEAD_FRAMES = ["down", "side", "up", "fallen", "tucked"]
NECK = {0: (16, 20), 1: (16, 20), 2: (16, 20), 3: (20, 16), 4: (16, 20)}
PIVOT = (16, 31)

A_PLAIN, A_HAIR, A_CLOTH, A_SKIN = 255, 254, 253, 252
A_SLEEVE = 247       # a cloth sleeve: cloth for most races, bare skin for the Barbarian (the bake decides)
WORN = {255: 250, 253: 249, 252: 248, 247: 246}
UNWORN = {v: k for k, v in WORN.items()}


def views_of(anim: str) -> list[str]:
    return ["down"] if anim == "death" else VIEWS


# =====================================================================================
# Hand-painted grids
# =====================================================================================

PAINT = {
    "#": (INK, A_PLAIN),
    "1": (LEATHER, A_SKIN), "2": (TAN, A_SKIN), "3": (FAIR, A_SKIN),
    "h": (BARK, A_HAIR), "H": (LEATHER, A_HAIR),
    "k": (LEATHER, A_CLOTH), "K": (TAN, A_CLOTH),
    "d": (DEEP, A_PLAIN), "s": (SLATE, A_PLAIN), "S": (STEEL, A_PLAIN), "c": (ICE, A_PLAIN),
    "r": (RIME, A_PLAIN), "W": (WHITE, A_PLAIN), "i": (IRON, A_PLAIN), "m": (MAROON, A_PLAIN),
    "B": (BRICK, A_PLAIN), "e": (EMBER, A_PLAIN), "f": (FLAME, A_PLAIN), "b": (BARK, A_PLAIN),
    "l": (LEATHER, A_PLAIN), "t": (TAN, A_PLAIN), "a": (FAIR, A_PLAIN), "n": (PINE, A_PLAIN),
    "g": (GOBLIN, A_PLAIN), "v": (VENOM, A_PLAIN), "u": (SOUL_DARK, A_PLAIN), "U": (SOUL_LIGHT, A_PLAIN),
}


def paint(rows: list[str], x0: int = 0, y0: int = 0, w: int = F, h: int = F, cmap=PAINT,
          name: str = "", width: int | None = None) -> np.ndarray:
    img = pixel.canvas(w, h)
    for y, row in enumerate(rows):
        if width is not None and len(row) != width:
            raise ValueError(f"{name}: row {y} is {len(row)} wide, not {width}: {row!r}")
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            c, a = cmap[ch]
            X, Y = x0 + x, y0 + y
            if 0 <= X < w and 0 <= Y < h:
                img[Y, X] = (c[0], c[1], c[2], a)
    return img


def outlined(img: np.ndarray) -> np.ndarray:
    return pixel.outline(img, INK)


def shifted(img: np.ndarray, dx: int, dy: int) -> np.ndarray:
    out = pixel.canvas(img.shape[1], img.shape[0])
    style.stamp(out, img, dx, dy)
    return out


def transposed(img: np.ndarray) -> np.ndarray:
    """Swap x and y. Keeps the top-left light (top and left edges trade places)."""
    return np.ascontiguousarray(np.transpose(img, (1, 0, 2)))


# =====================================================================================
# Heads. Grids are 20 columns wide, placed at cell x 6..25; the first row is at cell y `top`.
# The face block is columns 4..15 (cell x 10..21), centred on the pixel corner x = 16.
# The chin's last row is cell y 19, so the neck point (16, 20) sits under it.
# =====================================================================================

HEADS: dict[str, dict[str, tuple[int, list[str]]]] = {
    "human": {
        "down": (9, [
            "......HHHHHHHh......",
            ".....HHHHHHHHHh.....",
            "....HHHHHHHHHHhh....",
            "....HHHHHHHHHHhh....",
            "....HHH3HH33HHhh....",
            "...3H3333333333h1...",
            "...2h33#3333#32h1...",
            "....233#3333#322....",
            "....233333233221....",
            ".....2333113221.....",
            "......22222211......",
        ]),
        "side": (9, [
            "......HHHHHHh.......",
            "....HHHHHHHHHh......",
            "...HHHHHHHHHHHh.....",
            "...HHHHHHHHHHHHh....",
            "...HHHHHHHHHH333....",
            "...hHHHHHH333333....",
            "...hhHHH12333#33....",
            "...hhhH212333#332...",
            "....hhh1233333321...",
            ".....hh23333312.....",
            ".......2222221......",
        ]),
        "up": (9, [
            "......HHHHHHHh......",
            ".....HHHHHHHHHh.....",
            "....HHHHHHHHHHhh....",
            "....HHHHHHHHHHhh....",
            "....HHHHHHHHHhhh....",
            "...3HHHHHHHHHhhh1...",
            "...2hHHHHHHHhhhh1...",
            "....hhHHHHHhhhhh....",
            "....hhhhhhhhhhhh....",
            ".....1222222221.....",
            "......22222211......",
        ]),
    },
    # The Barbarian: a mohawk crest over a shaved scalp (the tallest head), a pale war-paint band
    # across the eyes and a stripe down the chin, a heavy jaw, and a white wolf pelt over both shoulders
    # that widens the silhouette past the arms and covers the back.
    "barbarian": {
        "down": (5, [
            "..........H.........",
            ".........HH.........",
            "........HHh.........",
            ".........HHh........",
            "....3333HHh22221....",
            "...h3333HHh22221h...",
            "...h333333333221h...",
            "...3rrr#rrrr#rrr1...",
            "...23333333333221...",
            "...23333311333221...",
            "...23333111133321...",
            "...h223333333221h...",
            "....h2222222221h....",
            ".....h22222221h.....",
            "..rrWrr......rWrrc..",
            ".rrrrrrc....crrrrrc.",
            "rrWrrrcc....crrWrrcc",
            "rcrrrcc......ccrrrc.",
            ".c.cc..........cc.c.",
        ]),
        "side": (5, [
            "....................",
            ".....H..H..H........",
            "....HH.HH.HHh.......",
            "...hHHHHHHHHHh......",
            "...3333333333333....",
            "...23333333333333...",
            "...22233333333333...",
            "...2221232rrr#rr3...",
            "...22222123333333...",
            "...222222333333322..",
            "....22222333311121..",
            ".....1122333r3321...",
            "......1122rr2221....",
            ".......12222221.....",
            "...rrWrrr...........",
            ".rrrrrrrrc..........",
            "rrWrrrrrcc..........",
            "rcrrrcc.............",
            ".c.c................",
        ]),
        "up": (5, [
            "..........H.........",
            ".........HH.........",
            "........HHh.........",
            ".........HHh........",
            "....3333HHhh2221....",
            "....3333HHhh2221....",
            "....3333HHhh2221....",
            "...33333HHhh22221...",
            "...23333HHhh22211...",
            "....3332HHhh2211....",
            "....2222Hhhh2211....",
            "....1222hhhh2211....",
            ".....1222hh2221.....",
            "...rrrrrrrrrrrrrr...",
            ".rrrWrrrrrrrrWrrrc..",
            "rrrrrrrrrrrrrrrrrrcc",
            "rWrrrrrWrrrrrWrrrrcc",
            ".rrrrrrrrrrrrrrrrcc.",
            "..rcrrcrrcrrcrrcrc..",
            "...c..c..c..c..c....",
        ]),
    },
    # The Dwarf: a broad head set two pixels lower than the Human's (so the whole dwarf stands shorter),
    # a red nose and cheeks, braids with iron beads hanging out past the cheeks, and a beard that fans
    # out wider than the shoulders and falls to the belt.
    "dwarf": {
        "down": (11, [
            "......HHHHHHHh......",
            "....HHHHHHHHHHhh....",
            "...HHHHHHHHHHHhhh...",
            "..3H333333333333h1..",
            "..2hhhhhh33hhhhhh1..",
            "..23333#3333#33321..",
            ".HHH3e333ee333e2hhh.",
            "HHHHHHHHHeehhhhhhhhh",
            "HHHHHHHHHHHhhhhhhhhh",
            "Hi.HHHHHHHHhhhhhh.ih",
            "HH.HHHHHHHHhhhhhh.hh",
            "H..HHHHHHHHhhhhhh..h",
            "i..HHHHHhHHhhhhhh..i",
            "...HHHHhHHHhhhhhh...",
            "....HHHhHHhhhhhh....",
            "....HHhHHHhhhhhh....",
            ".....HiHHhhhhih.....",
            "......HH....hh......",
        ]),
        "side": (11, [
            "......HHHHHHh.......",
            "....HHHHHHHHHh......",
            "...HHHHHHHHHHHh.....",
            "...HHHHHHHHHH333....",
            "...hHHHHHHhhhhh3....",
            "...hhHHH12333#33....",
            "...hhhH21233e333ee..",
            "....hhhHHHHHHHHHee..",
            "....hhHHHHHHHHHHHHh.",
            "....hihHHHHHHHHHHHh.",
            "....hhhHHHHiHHHHHHh.",
            "....hh.HHHHHHHHHHHh.",
            "....i..hHHHHHHHHHh..",
            ".......HHHHHHHHHHh..",
            "........HHHHHHHHh...",
            "........HHHiHHHh....",
            ".........HHHHHh.....",
            "..........hhh.......",
        ]),
        "up": (11, [
            "......HHHHHHHh......",
            "....HHHHHHHHHHhh....",
            "...HHHHHHHHHHHhhh...",
            "...HHHHHHHHHHHhhh...",
            "..2HHHHHHHHHHhhhh1..",
            "..2hHHHHHHHHhhhhh1..",
            ".HHHhhHHHHHHhhhhhhh.",
            "HHHHHhhhhhhhhhhhhhhh",
            "HHHHH1222222221hhhhh",
            "Hi.HH.22222211.hh.ih",
            "HH.HH..........hh.hh",
            "H..HH..........hh..h",
            "i...H..........h...i",
        ]),
    },
    "beastfolk": {
        "down": (3, [
            "....3..........1....",
            "....33........21....",
            "....3B3......2B1....",
            "....3B2......2B1....",
            "....3B2..HH..2B1....",
            "....32HHHHHHHh21....",
            "....33HHHHHHhh21....",
            "....3333HHhh2221....",
            "....333333332221....",
            "....333333322221....",
            "...333#333333#221...",
            "...233#333333#221...",
            "..32333rr##rc22211..",
            "...2332rrcccc2211...",
            "....232r#cc#c221....",
            ".....22rrccc221.....",
            "......22222211......",
        ]),
        "side": (3, [
            ".......3............",
            ".......33...........",
            "......3B3...........",
            "......3B2..2........",
            "......3B2.22........",
            ".....33B2HH21.......",
            "....333HHHHH21......",
            "...3333HHHh2221.....",
            "...333333332221.....",
            "...3333333#33221....",
            "...2333333#33rrr#...",
            "...22333333rrrcc#...",
            "..3122333rcccc#.....",
            "..31222333cccc......",
            "...112222ccc........",
            "....1122222.........",
            "......112221........",
        ]),
        "up": (3, [
            "....3..........1....",
            "....33........21....",
            "....322......221....",
            "....332......221....",
            "....332..HH..221....",
            "....32HHHHHHHh21....",
            "....33HHHHHHhh21....",
            "....3333HHhh2221....",
            "....333333322221....",
            "....333333322221....",
            "...33333333222221...",
            "...23333332222221...",
            "..3233333222222211..",
            "...2332222222211....",
            "....222222222221....",
            ".....2222222221.....",
            "......22222211......",
        ]),
    },
    # The Elf: a head one pixel taller than the Human's, long ears swept up past the crown, a leaf
    # circlet (Goblin, a Venom bud) and long straight hair to the shoulders. Pale, cool skin (style.RACE_SKIN).
    "elf": {
        "down": (8, [
            ".......HHHHHHh......",
            ".....HHHHHHHHHh.....",
            "3...HHHHHHhHHHhh...1",
            "32..HHHHHhhHHHhh..21",
            ".32.HggggvvggggH.21.",
            "..32H3333333332h21..",
            "...2H33#3333#32h1...",
            "...hH33#3333#32hh...",
            "...hH3333323321hh...",
            "...hHh33332221hhh...",
            "...hHh.233221..hh...",
            "...hHh..2221...hh...",
            "...hHh.........hh...",
            "...hh..........hh...",
            "....h..........h....",
        ]),
        "side": (8, [
            "......HHHHHHh.......",
            "....HHHHHHHHHh......",
            "3..HHHHHHHHHHHh.....",
            "32.HHHHHHHHHHHHh....",
            ".32HHHHHHHHggggv....",
            "..32HHHHHH333333....",
            "...32HHH333333#3....",
            "...h232H233333#32...",
            "...hhH223333333321..",
            "...hhHh2333333221...",
            "...hhHh.2333221.....",
            "...hhHh..22221......",
            "...hhHh.............",
            "...hhh..............",
            "....h...............",
        ]),
        "up": (8, [
            ".......HHHHHHh......",
            ".....HHHHHHHHHh.....",
            "3...HHHHHHHHHHhh...1",
            "32..HHHHHHHHHHhh..21",
            ".32.HggggggggggH.21.",
            "..32HHHHHHHHHhhh21..",
            "...2HHHHHHHHhhhh1...",
            "....HHHHHHHhhhhh....",
            "....HHHHHHhhhhhh....",
            "....HHHHHhhhhhhh....",
            "....HHHHhhhhhhhh....",
            "....HHHHhhhhhhhh....",
            ".....HHHhhhhhhh.....",
            ".....HHhhhhhhhh.....",
            "......Hhhhhhhh......",
            ".......hh..hh.......",
        ]),
    },
    "dragonkin": {
        "down": (4, [
            "..ri............is..",
            "...ri..........is...",
            "...rri........iis...",
            "....rri..HH..iis....",
            ".....ri.HHHh.is.....",
            "....3ri2HHHh2is1....",
            "....3332HHhh2221....",
            "....332333223221....",
            "...23323332332221...",
            "...23111333311121...",
            "...233f#3333#f221...",
            "....332323233221....",
            "....223232323221....",
            ".....23#3333#21.....",
            ".....2########1.....",
            "......22222211......",
        ]),
        "side": (4, [
            "ri..................",
            ".ri.................",
            ".rri................",
            "..rri...............",
            "...rriHH............",
            "....rHHHh...........",
            "....HH3333h.........",
            "...hH3323333........",
            "...hH33233333.......",
            "...hh23333f#3.......",
            "...h2213333333322...",
            "....221333333333#2..",
            "....22213333333332..",
            ".....222333111111...",
            "......2222222221....",
            ".......22222221.....",
        ]),
        "up": (4, [
            "..ri............is..",
            "...ri..........is...",
            "...rri........iis...",
            "....rri..HH..iis....",
            ".....ri.HHHh.is.....",
            "....3ri3HHHh2is1....",
            "....3333HHhh2221....",
            "....33233HHh2221....",
            "...2333233Hh32221...",
            "...2333323Hh32221...",
            "...2333332hh22221...",
            "....233332h22221....",
            "....223333222221....",
            "....222223222221....",
            ".....2222222221.....",
            ".....1222222211.....",
        ]),
    },
}


def head_cells(race: str) -> list[np.ndarray]:
    """down, side, up and fallen head frames (32x32 each, outlined)."""
    cells = []
    for view in ("down", "side", "up"):
        top, rows = HEADS[race][view]
        cells.append(outlined(paint(rows, 6, top, name=f"{race} {view}", width=20)))
    cells.append(transposed(cells[0]))
    cells.append(pixel.canvas(F, F))          # tucked under the body in the roll's upside-down frame
    return cells


# =====================================================================================
# Race layers: what a race has outside the head (the Beastfolk's bushy tail, the Dragonkin's long
# scaled tail). Each is painted in the skin key, so it takes the race's ramp, and placed per body
# frame from the pose: under everything facing down or sideways (the tail is behind the body), at
# the head's depth facing away (the tail hangs over the legs, towards the camera). Grids are in
# body-frame pixels for a pose with no lean or drop, origin first.
# =====================================================================================

TAILS: dict[str, dict[str, tuple[tuple[int, int], list[str]]]] = {
    "beastfolk": {        # a wolf's brush, carried low, with a pale tip
        "down": ((3, 21), [
            "..rr......",
            ".rr33.....",
            ".r333222..",
            "..3322222.",
            "...2222222",
            "....111222",
            "......111.",
        ]),
        "side": ((2, 19), [
            ".rr.......",
            "rr33......",
            "r3332.....",
            ".33222222.",
            "..22222222",
            "...1112222",
            ".....111..",
        ]),
        "up": ((13, 25), [
            "..222.....",
            "..2222....",
            "...2222...",
            "...122222.",
            "....11223r",
            ".....11rr.",
        ]),
        "lying": ((22, 24), [
            "22.......",
            "2222.....",
            ".22222...",
            "..12223r.",
            "...1113rr",
        ]),
    },
    "dragonkin": {        # thick at the root, lying along the floor, a spade at the tip
        "down": ((19, 24), [
            "222..........",
            "22222........",
            "1222222......",
            ".112222222...",
            "...11222222..",
            ".....1112233.",
            "..........3..",
        ]),
        "side": ((0, 22), [
            "........222.",
            "......22222.",
            "....222221..",
            "..2222211...",
            ".322111.....",
            "3321........",
            ".3..........",
        ]),
        "up": ((8, 25), [
            ".......222",
            "......2222",
            ".....22221",
            "...222211.",
            ".32221....",
            "331.......",
        ]),
        "lying": ((22, 24), [
            "222.......",
            "22222.....",
            ".1122222..",
            "...112223.",
            ".....11333",
            "........3.",
        ]),
    },
}
RACE_LAYER_RACES = list(TAILS)


def race_cells(race: str, anim: str, view: str, f: int, pose: Pose) -> tuple[np.ndarray, np.ndarray]:
    """(back, front) for one body frame: the race's layers under the body and at the head's depth."""
    back, front = pixel.canvas(F, F), pixel.canvas(F, F)
    if race not in TAILS or pose.kind == "inv":          # upside down: the tail is out of sight
        return back, front
    if pose.kind == "lying":
        key, sx, sy = "lying", 0, 0
    else:
        key, sx, sy = view, pose.dx, pose.dy
        if pose.kind in ("kneel", "slump"):
            sy = 3
        elif pose.kind == "ball":
            sy = 2
        if anim == "walk" and view != "side":
            sx += [0, 1, 0, -1][f]                       # the tail swings with the stride
    (ox, oy), rows = TAILS[race][key]
    img = outlined(paint(rows, ox + sx, oy + sy, name=f"{race} tail {key}", width=len(rows[0])))
    if key == "up":
        front = img
    else:
        back = img
    return back, front


def build_race_layers(race: str) -> dict:
    """{anim: (back strip, front strip)} for a race with layers, in the body sheets' layout."""
    out = {}
    for anim, n in ANIMS:
        brows, frows = [], []
        for view in views_of(anim):
            bc, fc = [], []
            for f in range(n):
                b, fr = race_cells(race, anim, view, f, body_pose(anim, view, f))
                bc.append(b)
                fc.append(fr)
            brows.append(style.strip(bc))
            frows.append(style.strip(fc))
        out[anim] = (style.rows(brows), style.rows(frows))
    return out


# =====================================================================================
# Auto-shaded pieces (body, arms, weapons). A piece is a grid of material characters; each
# pixel's ramp level comes from its edges against the top-left light: an edge facing up or
# left goes one level lighter, an edge facing down or right one darker, and an edge under a
# part with a higher z gets a contact shadow (the race.py recipe from Pit Wall).
# =====================================================================================

@dataclass(frozen=True)
class Mat:
    ramp: tuple
    base: int
    alpha: int = A_PLAIN
    z: int = 1
    auto: bool = True


MATS: dict[str, Mat] = {
    # body
    "K": Mat((LEATHER, TAN), 1, A_CLOTH, 1),            # tunic, look-0 cloth
    "k": Mat((LEATHER, TAN), 0, A_CLOTH, 1, False),     # tunic in shadow (painted)
    "T": Mat((SLATE, STEEL), 1, A_PLAIN, 0),            # trousers
    "t": Mat((DEEP, SLATE), 1, A_PLAIN, 0),             # far leg trousers
    "O": Mat((BARK, LEATHER), 0, A_PLAIN, 0),           # boots
    "o": Mat((MAROON, BARK), 1, A_PLAIN, 0),            # far boot
    "L": Mat((BARK, LEATHER), 1, A_PLAIN, 2),           # belt
    "Y": Mat((STEEL, IRON), 1, A_PLAIN, 3),             # buckle
    # arms
    "c": Mat((LEATHER, TAN), 1, A_SLEEVE, 2),           # cloth sleeve (bare arm for the Barbarian)
    "a": Mat((SLATE, STEEL, IRON), 1, A_PLAIN, 2),      # mail sleeve
    "x": Mat((BARK, LEATHER), 0, A_PLAIN, 2),           # leather bracer
    "s": Mat((LEATHER, TAN, FAIR), 1, A_SKIN, 3),       # hand
    "p": Mat((SLATE, STEEL, IRON, RIME), 2, A_PLAIN, 3),  # pauldron
    # weapons
    "M": Mat((SLATE, IRON, RIME), 1, A_PLAIN, 2),       # blade metal
    "E": Mat((IRON, RIME, WHITE), 1, A_PLAIN, 2),       # sharpened edge
    "w": Mat((BARK, LEATHER, TAN), 1, A_PLAIN, 1),      # wood
    "g": Mat((MAROON, BARK, LEATHER), 1, A_PLAIN, 1),   # leather grip, straps
    "G": Mat((BRICK, EMBER, FLAME), 1, A_PLAIN, 2),     # copper guard
    "R": Mat((SLATE, STEEL, IRON, RIME), 2, A_PLAIN, 2),  # shield rim
    "Q": Mat((STEEL, IRON, RIME), 1, A_PLAIN, 3),       # shield boss
    "F": Mat((LEATHER, TAN), 1, A_CLOTH, 1, False),     # shield paint, lit half
    "f": Mat((LEATHER, TAN), 0, A_CLOTH, 1, False),     # shield paint, shaded half
    "W": Mat((BARK, LEATHER, TAN), 1, A_PLAIN, 1),      # shield back planks
    "q": Mat((ICE, RIME), 1, A_PLAIN, 3, False),        # bow string
    "q2": Mat((ICE, RIME), 0, A_PLAIN, 3, False),       # bow string seen flat: quieter
    "A": Mat((BARK, TAN), 1, A_PLAIN, 2, False),        # arrow shaft
    "P": Mat((SLATE, IRON, RIME), 1, A_PLAIN, 3),       # arrow head
    "V": Mat((BRICK, RIME, WHITE), 1, A_PLAIN, 3),      # fletching
    "C": Mat((LEATHER, TAN), 1, A_CLOTH, 1),            # cloak
    "c2": Mat((LEATHER, TAN), 0, A_CLOTH, 1, False),
    "J": Mat((MAROON, BARK, LEATHER), 1, A_PLAIN, 1),   # jerkin leather
    "j": Mat((MAROON, BARK, LEATHER), 0, A_PLAIN, 1, False),
    "N": Mat((MAROON, BRICK, EMBER), 1, A_PLAIN, 2),    # sash
    "Z": Mat((STEEL, IRON, RIME), 1, A_PLAIN, 3, False),  # studs, clasp
    "U": Mat((BARK, LEATHER, TAN), 1, A_PLAIN, 1),      # quiver
    # Mender: maul, lamp, stole
    "H": Mat((DEEP, SLATE, IRON, RIME), 2, A_PLAIN, 2),  # maul head (iron)
    "h": Mat((SLATE, STEEL, ICE), 1, A_PLAIN, 2),        # maul haft, steel-shod (light against the sleeves)
    "I": Mat((WHITE,), 0, A_PLAIN, 4, False),           # a fixed glint
    "lg": Mat((DEEP, SLATE, ICE), 1, A_PLAIN, 3),       # lamp glass (unlit: the game draws the light)
    "sl": Mat((ICE, RIME, WHITE), 1, A_PLAIN, 2),       # stole
    "ma": Mat((SLATE, STEEL, IRON), 1, A_PLAIN, 2),     # mail capelet
    "K2": Mat((LEATHER, TAN), 1, A_CLOTH, 2, False),    # vestment, lit
    "k2": Mat((LEATHER, TAN), 0, A_CLOTH, 2, False),    # vestment, shaded
    # Caster: focus, robe, soul trim
    "X": Mat((SOUL_DARK, SOUL_LIGHT, WHITE), 1, A_PLAIN, 3),   # focus crystal
    "y": Mat((SOUL_DARK, SOUL_LIGHT, WHITE), 2, A_PLAIN, 3),   # focus crystal, flaring
    "ut": Mat((DEEP, SOUL_DARK, SOUL_LIGHT), 1, A_PLAIN, 3),   # soul trim
    "uT": Mat((DEEP, SOUL_DARK, SOUL_LIGHT), 1, A_PLAIN, 2),   # soul sleeve cuff
    "mt": Mat((DEEP, SOUL_DARK, SOUL_LIGHT), 1, A_PLAIN, 3),   # Caster's mantle and front panel
}


def grid(w: int = F, h: int = F) -> np.ndarray:
    return np.full((h, w), ".", dtype="<U2")


def put(g: np.ndarray, x: int, y: int, ch: str) -> None:
    if 0 <= x < g.shape[1] and 0 <= y < g.shape[0]:
        g[y, x] = ch


def put_rows(g: np.ndarray, rows: list[str], x0: int, y0: int) -> None:
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                put(g, x0 + x, y0 + y, ch)


def shade(g: np.ndarray) -> np.ndarray:
    h, w = g.shape
    out = pixel.canvas(w, h)
    z = np.full((h, w), -1, int)
    for y in range(h):
        for x in range(w):
            if g[y, x] != ".":
                z[y, x] = MATS[tmat(g[y, x])].z
    for y in range(h):
        for x in range(w):
            ch = g[y, x]
            if ch == ".":
                continue
            m = MATS[tmat(ch)]
            lvl = m.base
            if m.auto:
                score = 0
                for dx, dy, lit in ((0, -1, 1), (-1, 0, 1), (0, 1, -1), (1, 0, -1)):
                    nx, ny = x + dx, y + dy
                    inside = 0 <= nx < w and 0 <= ny < h
                    if inside and g[ny, nx] == ch:
                        continue
                    nz = z[ny, nx] if inside else -1
                    if nz > m.z:
                        if lit > 0:
                            score -= 1
                    elif nz < m.z:
                        score += lit
                lvl = m.base + max(-1, min(1, score))
            c = m.ramp[max(0, min(len(m.ramp) - 1, lvl))]
            out[y, x] = (c[0], c[1], c[2], m.alpha)
    return out


def piece(g: np.ndarray) -> np.ndarray:
    return outlined(shade(g))


def line_pts(x0: int, y0: int, x1: int, y1: int) -> list[tuple[int, int]]:
    pts = []
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx + dy
    while True:
        pts.append((x0, y0))
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy
    return pts


# =====================================================================================
# Body: torso, belt and legs. Arms belong to the gear (each class swings differently and
# dresses its arms), so the body is the same for every class.
# =====================================================================================

@dataclass
class Pose:
    view: str
    dy: int = 0                    # torso drop (bob, crouch)
    dx: int = 0                    # torso lean (side view: + is forward)
    lift: tuple = (0, 0)           # feet raised (character's right, left)
    step: tuple = (0, 0)           # feet forward (side view), px
    kind: str = "std"              # std, ball (curled), inv (curled upside down), kneel, slump, lying
    head: tuple | None = None
    head_frame: int | None = None

    def anchor(self) -> tuple[int, int]:
        if self.head is not None:
            return self.head
        return (16 + self.dx, 18 + self.dy)

    def hframe(self) -> int:
        if self.head_frame is not None:
            return self.head_frame
        return VIEWS.index(self.view)


TORSO = {
    "down": [
        "KKKKKKKk",
        "KKKKKKKk",
        "KKKKKKkk",
        "KKKKKKkk",
        "kKKKKkkk",
        "LLLYYLLL",
    ],
    "up": [
        "KKKKKKKk",
        "KKKKKKKk",
        "KKKKKKkk",
        "KKKkKKkk",
        "kKKkKkkk",
        "LLLLLLLL",
    ],
    "side": [
        ".KKKKk.",
        ".KKKKk.",
        ".KKKKkk",
        ".KKKKkk",
        ".kKKKk.",
        ".LLLLL.",
    ],
}
SKIRT = {"down": "KKKKkKKkkk", "up": "KKKKKKKkkk", "side": "KKKKKkk"}


def legs_front(g: np.ndarray, pose: Pose, right_first: bool) -> None:
    """Down and up views: two 3 px legs at x 12..14 and 17..19, boots on rows 28..30."""
    hip = 25 + pose.dy
    xs = (12, 17) if right_first else (17, 12)   # character's right leg is on the screen left facing down
    for leg, x in enumerate(xs):
        bottom = 30 - pose.lift[leg]
        top = min(hip, bottom - 2)
        for y in range(top, bottom + 1):
            ch = "O" if y >= bottom - 2 else "T"
            for k in range(3):
                put(g, x + k, y, ch)


def legs_side(g_far: np.ndarray, g_near: np.ndarray, pose: Pose) -> None:
    """Side view: near leg (character's right) over the far leg, stepping along +x."""
    hip = 25 + pose.dy
    for leg, (gg, hx, tr, bt) in enumerate(((g_near, 15 + pose.dx, "T", "O"), (g_far, 14 + pose.dx, "t", "o"))):
        fx = hx + pose.step[leg]
        bottom = 30 - pose.lift[leg]
        top = min(hip, bottom - 2)
        n = bottom - top
        for i, y in enumerate(range(top, bottom + 1)):
            t = i / max(1, n)
            x = int(round(hx + (fx - hx) * t))
            ch = bt if y >= bottom - 1 else tr
            for k in range(3):
                put(gg, x + k, y, ch)
            if y >= bottom - 1:
                put(gg, x + 3, y, bt)       # toe


def torso(g: np.ndarray, view: str, dx: int, dy: int) -> None:
    rows = TORSO[view]
    x0 = (12 if view != "side" else 12) + dx
    put_rows(g, rows, x0, 18 + dy)
    sk = SKIRT[view]
    put_rows(g, [sk], 11 + dx if view != "side" else 11 + dx, 24 + dy)


BALL = {
    "down": [
        "....KKKKKk....",
        "...KKKKKKKk...",
        "..KKKKKKKKkk..",
        "..KKKKKKKKkk..",
        "..KKKKKKKkkk..",
        "..kKKKKKKkkk..",
        "..LLLLLLLLLL..",
        "..TTTTTTTTTT..",
        "..OOOO..OOOO..",
        "...OOO..OOO...",
    ],
    "up": [
        "....KKKKKk....",
        "...KKKKKKKk...",
        "..KKKKKKKKkk..",
        "..KKKKkKKKkk..",
        "..KKKKkKKkkk..",
        "..kKKKkKKkkk..",
        "..LLLLLLLLLL..",
        "..TTTTTTTTTT..",
        "..OOOO..OOOO..",
        "...OOO..OOO...",
    ],
    "side": [
        "...KKKKk......",
        "..KKKKKKk.....",
        ".KKKKKKKKk....",
        ".KKKKKKKKk....",
        ".KKKKKKKkkTT..",
        ".kKKKKKkkTTT..",
        "..LLLLLLTTTO..",
        "..KKKkkTTOOOO.",
        "...kk...OOOO..",
    ],
}


# The roll's over frame: the body upside down mid-somersault, boots over the top and the head tucked
# out of sight under the shoulders. Drawn as material grids, so the light still comes from the top-left.
BALL_INV = {
    "down": [            # seen from the front: the back faces us, soles up
        "...OOO..OOO...",
        "...OOO..OOO...",
        "...TTT..TTT...",
        "..TTTTTTTTTT..",
        "..LLLLLLLLLL..",
        ".KKKKKKKKKKKk.",
        ".KKKKKKKKKKkk.",
        ".KKKKKKKKKKkk.",
        ".KKKKKKKKKkkk.",
        ".kKKKKKKKkkkk.",
        "..KKKKKKKkkk..",
        "...kKKKKKkk...",
    ],
    "side": [            # facing right: shoulders down at the front, hips up, boots over the back
        ".oOOO.......",
        "ooOOOO......",
        ".tTTTT......",
        "..tTTTT.....",
        "...TTTTT....",
        "...LLLLLL...",
        "..KKKKKKKk..",
        ".KKKKKKKKKk.",
        ".KKKKKKKKKk.",
        ".kKKKKKKKKk.",
        "..kKKKKKKk..",
        "...kkkkkk...",
    ],
}
BALL_INV["up"] = BALL_INV["down"]
BALL_INV_AT = {"down": (9, 17), "up": (9, 17), "side": (10, 17)}


def lying_grid() -> np.ndarray:
    """Death's last frame: the delver fallen on its back, head on the left, seen from above. The torso
    lies across the frame, the far leg kicked up and out, the near leg straight, toes up."""
    g = grid()
    for x in range(LYING_NECK[0], LYING_NECK[0] + 5):          # chest and belly, shoulders rounded
        for y in range(17, 25):
            if x == LYING_NECK[0] and y in (17, 24):
                continue
            put(g, x, y, "k" if y >= 23 else "K")
    for y in range(17, 25):                                     # belt with its buckle
        put(g, 23, y, "Y" if y in (20, 21) else "L")
    for y in range(16, 26):                                     # the tunic's skirt
        put(g, 24, y, "k" if y >= 23 else "K")
    put_rows(g, ["..tt", "tttt", "tttt", "tt.."], 25, 15)      # far leg, fallen open
    put_rows(g, [".o", "oo", "oo", "oo"], 29, 13)              # its boot, toe up
    put_rows(g, ["TTTT", "TTTT", "TTTT"], 25, 22)              # near leg, straight
    put_rows(g, [".O", "OO", "OO", "OO"], 29, 21)
    return g


def body_cell(pose: Pose) -> np.ndarray:
    v = pose.view
    if pose.kind == "ball":
        g = grid()
        put_rows(g, BALL[v], 9 if v != "side" else 10, 20)
        return piece(g)
    if pose.kind == "inv":
        g = grid()
        put_rows(g, BALL_INV[v], *BALL_INV_AT[v])
        return piece(g)
    if pose.kind == "lying":
        return piece(lying_grid())
    if pose.kind == "kneel":
        g = grid()
        torso(g, "down", 0, pose.dy)
        # thighs to the knees, shins folded back under, boots out to the sides
        put_rows(g, ["TTT..TTT", "TTT..TTT"], 12, 25 + pose.dy)
        put_rows(g, ["OOO......OOO"], 10, 27 + pose.dy)
        return piece(g)
    if pose.kind == "slump":
        g = grid()
        put_rows(g, ["..KKKKKk..", ".KKKKKKKk.", "KKKKKKKKkk", "KKKKKKKkkk", "kKKKKKkkkk",
                     "LLLLLLLLLL", "TTTT..TTTT", "OOO....OOO"], 11, 23)
        return piece(g)
    if v == "side":
        far, near = grid(), grid()
        legs_side(far, near, pose)
        torso(near, v, pose.dx, pose.dy)
        out = piece(far)
        style.stamp(out, piece(near))
        return out
    g = grid()
    torso(g, v, pose.dx, pose.dy)
    legs_front(g, pose, right_first=(v == "down"))
    return piece(g)


# ---------------------------------------------------------------------------------- poses

def walk_pose(view: str, f: int) -> Pose:
    if view == "side":
        steps = [((3, -3), (0, 0), 1), ((0, 0), (0, 2), 0), ((-3, 3), (0, 0), 1), ((0, 0), (2, 0), 0)]
        st, lf, dy = steps[f]
        return Pose(view, dy=dy, step=st, lift=lf)
    lifts = [((0, 1), 1), ((0, 2), 0), ((1, 0), 1), ((2, 0), 0)]
    lf, dy = lifts[f]
    return Pose(view, dy=dy, lift=lf)


def body_pose(anim: str, view: str, f: int) -> Pose:
    if anim == "idle":
        return Pose(view, dy=f)
    if anim == "walk":
        return walk_pose(view, f)
    if anim == "attack":
        lean = [(0, 0), (1, 1), (1, 1), (0, 0)][f]
        if view == "side":
            return Pose(view, dx=lean[0], dy=lean[1], step=(2, -2))
        return Pose(view, dy=lean[1])
    if anim == "heavy":
        dy = [0, 1, 1, 1][f]
        if view == "side":
            return Pose(view, dy=dy, step=(2, -2))
        return Pose(view, dy=dy)
    if anim == "roll":
        # dive, over (upside down, boots over the top, the head bowed under), curl (coming up), rise
        if f == 0:
            if view == "side":
                return Pose(view, dy=3, dx=2, step=(3, -3))
            return Pose(view, dy=3)
        if f == 3:
            return Pose(view, dy=1, step=(1, -1) if view == "side" else (0, 0))
        over = f == (2 if view == "up" else 1)
        if over:
            return Pose(view, kind="inv", head=(16, 28), head_frame=4)
        head = {"down": (16, 21), "up": (16, 23), "side": (19, 21)}[view]
        return Pose(view, kind="ball", head=head, head_frame=VIEWS.index(view))
    if anim == "cast":
        return Pose(view, dy=0)
    if anim == "death":
        if f == 0:
            return Pose("down", dy=0, head=(16, 17))
        if f == 1:
            return Pose("down", dy=3, kind="kneel", head=(16, 21))
        if f == 2:
            return Pose("down", kind="slump", head=(16, 24))
        return Pose("down", kind="lying", head=LYING_NECK, head_frame=3)
    raise KeyError(anim)


# lying (death frame 3): the fallen head (the down head transposed, crown to the left) meets the body
# at the shoulders. Its far (top) and near (bottom) shoulders, for the arms:
LYING_SHOULDER = {"L": (19, 17), "R": (19, 23)}


# =====================================================================================
# Gear: arms, weapons, armour. Built per frame as pieces composited back to front, each
# with its own outline (that is where the inner outlines between parts come from).
# =====================================================================================

class GearCell:
    def __init__(self, view: str, body: np.ndarray):
        self.view = view
        self.body_mask = body[..., 3] > 0
        self.pieces: list[tuple[np.ndarray, str]] = []

    def add(self, img: np.ndarray, depth: str = "held", behind: bool = False) -> None:
        if behind:
            img = img.copy()
            img[self.body_mask] = 0
        self.pieces.append((img, depth))

    def render(self) -> np.ndarray:
        out = pixel.canvas(F, F)
        order = ["held", "worn"] if self.view == "up" else ["worn", "held"]
        for d in order:
            for img, depth in self.pieces:
                if depth != d:
                    continue
                src = img.copy()
                if d == "worn":
                    a = src[..., 3]
                    for k, v in WORN.items():
                        a[img[..., 3] == k] = v
                style.stamp(out, src)
        return out


# ---------------------------------------------------------------------------------- weapons

AXE0 = [            # pointing up, bearded blade on the left; grip (4, 9)
    "..MMw",
    ".EMMw",
    "EEMMw",
    "EMMMw",
    "EMM.w",
    ".E..w",
    "....w",
    "....w",
    "....w",
    "....g",
    "....g",
    "....w",
]
AXE45 = [           # pointing up-right, blade towards the upper left; grip (2, 7)
    "...EE....",
    "..EMMM...",
    ".EEMMMMw.",
    "..EMMMw..",
    "...MMw...",
    "....w....",
    "...w.....",
    "..g......",
    ".g.......",
    "w........",
]
SWORD0 = [          # pointing up; grip (1, 7)
    ".E..",
    ".EM.",
    ".EM.",
    ".EM.",
    ".EM.",
    ".EM.",
    "GGGG",
    ".gg.",
    ".gg.",
    ".GG.",
]
SWORD45 = [         # pointing up-right; grip (1, 6)
    "......E",
    ".....EM",
    "....EM.",
    "...EM..",
    ".G.M...",
    "..G....",
    ".g.G...",
    "g......",
]


@dataclass(frozen=True)
class Weapon:
    g0: list
    g45: list
    grip0: tuple
    grip45: tuple


AXE = Weapon(AXE0, AXE45, (4, 9), (2, 7))
SWORD = Weapon(SWORD0, SWORD45, (1, 7), (1, 6))

MAUL0 = [           # the Mender's two-handed maul, pointing up; lower hand (3, 8), upper hand 3 up the haft
    ".HHGHH.",
    "HHHGHHH",
    "HHHGHHH",
    ".HHGHH.",
    "...h...",
    "...h...",
    "...h...",
    "...g...",
    "...g...",
    "...g...",
    "...G...",
]
MAUL45 = [          # pointing up-right: the 7 x 4 head turned 45 degrees; lower hand (3, 8)
    ".......HH.....",
    "......HHHH....",
    ".....HHHHHG...",
    "......HHHGHH..",
    ".......HGHHHH.",
    "......h.HHHH..",
    ".....h...HH...",
    "....h.........",
    "...g..........",
    "..g...........",
    ".G............",
]
FOCUS0 = [          # the Caster's focus: a faceted soul crystal on a short brass-bound rod; grip (2, 7)
    "..X..",
    ".IXX.",
    "XXXXX",
    ".XXX.",
    "..X..",
    ".GGG.",
    "..g..",
    "..g..",
    "..G..",
]
FOCUS45 = [         # pointing up-right; grip (2, 6)
    ".....XX.",
    "....IXXX",
    "....XXXX",
    ".....XX.",
    "....G...",
    "...G....",
    "..g.....",
    ".G......",
]

MAUL = Weapon(MAUL0, MAUL45, (3, 8), (3, 8))
FOCUS = Weapon(FOCUS0, FOCUS45, (2, 7), (2, 6))
DIR8 = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]


def up_haft(hand: tuple, angle: int, n: int) -> tuple:
    """The point n haft steps from `hand` towards the head of a weapon held at `angle` (second hand)."""
    dx, dy = DIR8[angle % 8]
    return (hand[0] + dx * n, hand[1] + dy * n)


def _as_arr(rows: list[str]) -> np.ndarray:
    h, w = len(rows), max(len(r) for r in rows)
    a = np.full((h, w), ".", dtype="<U1")
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            a[y, x] = ch
    return a


def _rot_cw(a: np.ndarray, p: tuple) -> tuple[np.ndarray, tuple]:
    h = a.shape[0]
    return np.rot90(a, -1).copy(), (h - 1 - p[1], p[0])


def oriented(wp: Weapon, angle: int, mirror: bool = False) -> tuple[np.ndarray, tuple]:
    """angle 0..7 clockwise from up (0 up, 2 right, 4 down, 6 left); mirror flips the blade side."""
    if angle % 2 == 0:
        a, p = _as_arr(wp.g0), wp.grip0
        if mirror:
            a, p = a[:, ::-1].copy(), (a.shape[1] - 1 - p[0], p[1])
    else:
        a, p = _as_arr(wp.g45), wp.grip45
        n = max(a.shape)
        sq = np.full((n, n), ".", dtype="<U1")
        sq[:a.shape[0], :a.shape[1]] = a
        a = sq
        if mirror:
            a, p = a[::-1, ::-1].T.copy(), (n - 1 - p[1], n - 1 - p[0])
    for _ in range(angle // 2):
        a, p = _rot_cw(a, p)
    return a, p


def weapon_piece(wp: Weapon, angle: int, hand: tuple, mirror: bool = False) -> np.ndarray:
    a, (gx, gy) = oriented(tiered(wp), angle, mirror)
    g = grid()
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            if a[y, x] != ".":
                put(g, hand[0] - gx + x, hand[1] - gy + y, a[y, x])
    return piece(g)


SHIELDS = {
    "front": [
        "..RRRRR..",
        ".RFFFFFR.",
        "RFFFFFFfR",
        "RFFFFFffR",
        "RFFFQFffR",
        "RFFFFfffR",
        "RFFfffffR",
        ".RfffffR.",
        "..RRRRR..",
    ],
    "tilt": [
        "..RRR..",
        ".RFFFR.",
        "RFFFFfR",
        "RFFFffR",
        "RFFQffR",
        "RFFfffR",
        "RFffffR",
        ".RfffR.",
        "..RRR..",
    ],
    "edge": [
        ".R.",
        "RFR",
        "RFR",
        "RFR",
        "RQR",
        "RfR",
        "RfR",
        "RfR",
        ".R.",
    ],
    "back": [
        ".RRR.",
        "RWWWR",
        "RWWWR",
        "RgggR",
        "RWgWR",
        "RgggR",
        "RWWWR",
        "RWWWR",
        ".RRR.",
    ],
}


def shield_piece(kind: str, cx: int, cy: int) -> np.ndarray:
    rows = tier_shield_rows(kind)
    g = grid()
    put_rows(g, rows, cx - len(rows[0]) // 2, cy - len(rows) // 2)
    return piece(g)


def bow_piece(view: str, grip: tuple, draw: int = 0, aim: bool = False, arrow: bool = False,
              face: int = 1) -> np.ndarray:
    """A recurve bow held at `grip` (the bow hand's pixel). Carried upright, or held out to shoot
    (`aim`): upright and canted in the side view, flat in the down and up views. `face` is the
    direction the belly of the arc points (+1 right or down, -1 left or up); the string sits three
    pixels the other way and `draw` pulls its middle back by that many pixels."""
    g = grid()
    gx, gy = grip
    half = 6 if (aim and view == "side") else 7
    bend = 1 if draw >= 3 else 0
    arc = [3, 3, 3, 2, 2, 1, 1, 0]          # belly offset by distance from the grip

    def free(p: tuple) -> bool:
        return 0 <= p[0] < F and 0 <= p[1] < F and g[p[1], p[0]] == "."

    flat = aim and view != "side"
    if flat:
        half = 6
    cant = 3 if (aim and view == "side") else 0
    pts = []
    for i in range(-half, half + 1):
        b = arc[abs(i)] + (bend if abs(i) < 5 else 0) - 3 - bend
        lean = int(-i / cant) if cant else 0
        if flat:
            pts.append((gx + i, gy + face * b))
        else:
            pts.append((gx + face * b + lean * face, gy + i))
    for x, y in pts:
        put(g, x, y, "w")
    for k in (0, 1):
        put(g, gx + (k if flat else 0), gy + (0 if flat else k), "g")
    tips = (pts[0], pts[-1])
    if TIER >= 2:
        for tip, sgn in ((tips[0], -1), (tips[1], 1)):
            if flat:
                hooks = [(tip[0] + sgn, tip[1] - face)] + ([(tip[0] + sgn, tip[1] - 2 * face)] if TIER >= 4 else [])
            else:    # the tips curl away from the belly, so a carried bow's hook turns from the face
                hooks = [(tip[0] - face, tip[1] + sgn)] + ([(tip[0] - 2 * face, tip[1] + sgn)] if TIER >= 4 else [])
            for hx_, hy_ in hooks:
                put(g, hx_, hy_, "G" if TIER >= 5 else "w")
            if TIER >= 3:
                put(g, tip[0], tip[1], "P")
    if flat:
        nock = (gx, tips[0][1] - face * draw)
        a, b = (tips[0][0] + 1, tips[0][1]), (tips[1][0] - 1, tips[1][1])
    else:
        mid = (tips[0][0] + tips[1][0]) // 2
        nock = (mid - face * draw, gy)
        a, b = (tips[0][0], tips[0][1] + 1), (tips[1][0], tips[1][1] - 1)
    for p in line_pts(*a, *nock) + line_pts(*nock, *b):
        if free(p):
            put(g, p[0], p[1], "q2" if flat else "q")
    if arrow:
        if flat:
            end = gy + (2 if face > 0 else -4)
            for y in range(nock[1], end, face):
                put(g, gx, y, "A")
            put(g, gx, end, "P")
            put(g, gx - 1, nock[1] - face, "V")
            put(g, gx + 1, nock[1] - face, "V")
        else:
            end = gx + face * 4
            for x in range(nock[0], end, face):
                put(g, x, gy, "A")
            put(g, end, gy, "P")
            put(g, nock[0] - face, gy - 1, "V")
            put(g, nock[0] - face, gy + 1, "V")
    return piece(g), nock


# ---------------------------------------------------------------------------------- arms

SHOULDER = {
    "down": {"R": (9, 19), "L": (21, 19)},
    "up": {"R": (21, 19), "L": (9, 19)},
    "side": {"R": (15, 19), "L": (14, 19)},
}
REST = {
    "down": {"R": (9, 23), "L": (21, 23)},
    "up": {"R": (21, 23), "L": (9, 23)},
    "side": {"R": (15, 23), "L": (14, 23)},
}


@dataclass
class Arm:
    hand: tuple
    elbow: tuple | None = None


def arm_grid(shoulder: tuple, arm: Arm, sleeve: str, cuff: str | None = None, cuff_len: int = 1) -> np.ndarray:
    g = grid()
    path = [shoulder] + ([arm.elbow] if arm.elbow else []) + [arm.hand]
    pts: list[tuple[int, int]] = []
    for a, b in zip(path, path[1:]):
        seg = line_pts(a[0], a[1], b[0], b[1])
        pts += seg if not pts else seg[1:]
    body_pts, hand = pts[:-1], pts[-1]
    for i, (x, y) in enumerate(body_pts):
        ch = cuff if (cuff and i >= len(body_pts) - cuff_len) else sleeve
        for dx in (0, 1):
            for dy in (0, 1):
                put(g, x + dx, y + dy, ch)
    for dx in (0, 1):
        for dy in (0, 1):
            put(g, hand[0] + dx, hand[1] + dy, "s")
    return g


def hand_grid(hand: tuple) -> np.ndarray:
    g = grid()
    for dx in (0, 1):
        for dy in (0, 1):
            put(g, hand[0] + dx, hand[1] + dy, "s")
    return g


def off(p: tuple, dx: int, dy: int) -> tuple:
    return (p[0] + dx, p[1] + dy)


# =====================================================================================
# Class gear. Each class function returns, for one frame, the list of gear pieces.
# =====================================================================================

@dataclass
class Frame:
    """What a class holds in one frame: arm targets plus the class's own pieces."""
    R: Arm
    L: Arm
    extras: list = field(default_factory=list)   # (callable(cell, pose), when) hooks


def swing_hands(view: str, pose: Pose, anim: str, f: int) -> tuple[Arm, Arm]:
    """Generic arm motion for idle, walk, cast, roll and death (attack and heavy are per class)."""
    r, l = REST[view]["R"], REST[view]["L"]
    r, l = off(r, pose.dx, pose.dy), off(l, pose.dx, pose.dy)
    if anim == "walk":
        sw = [1, 0, -1, 0][f]
        if view == "side":
            return Arm(off(r, 2 * sw, 0)), Arm(off(l, -2 * sw, 0))
        sgn = 1 if view == "down" else -1
        return Arm(off(r, 0, -sgn * sw)), Arm(off(l, 0, sgn * sw))
    if anim == "cast":
        hy = 15 if f == 0 else 12
        if view == "down":
            return Arm((6, hy)), Arm((24, hy))
        if view == "up":
            return Arm((24, hy)), Arm((6, hy))
        # side: both arms thrust forward at chest height, under the chin
        return (Arm((20, 20)), Arm((19, 21))) if f == 0 else (Arm((22, 19)), Arm((21, 20)))
    if anim == "roll":
        if pose.kind == "ball":          # hugging the knees
            if view == "side":
                return Arm((18, 26)), Arm((17, 25))
            return Arm((11, 26)), Arm((19, 26))
        if pose.kind == "inv":           # gripping the shins, which are over the top
            if view == "side":
                return Arm((14, 20)), Arm((13, 21))
            return Arm((10, 20)), Arm((21, 20))
        if f == 0:                       # reaching into the dive
            if view == "side":
                return Arm((23, 25)), Arm((22, 26))
            if view == "down":
                return Arm((10, 28)), Arm((20, 28))
            return Arm((22, 18)), Arm((8, 18))
        # landing: arms out for balance
        if view == "side":
            return Arm((21, 21)), Arm((11, 22))
        return (Arm((6, 22)), Arm((25, 22))) if view == "down" else (Arm((25, 22)), Arm((6, 22)))
    if anim == "death":
        return [(Arm((7, 20)), Arm((23, 20))), (Arm((9, 27)), Arm((21, 27))),
                (Arm((8, 28)), Arm((22, 28))), (Arm((16, 28)), Arm((17, 11)))][f]
    return Arm(r), Arm(l)


def is_near(view: str, side: str) -> bool:
    return not (view == "side" and side == "L")


def shoulder(view: str, pose: Pose, side: str) -> tuple:
    if pose.kind == "lying":
        return LYING_SHOULDER[side]
    sh = off(SHOULDER[view][side], pose.dx, pose.dy)
    if pose.kind == "ball":
        sh = off(sh, 0, 2)
    if pose.kind == "inv":                      # the shoulders are at the bottom, by the floor
        sh = off(sh, 1 if view == "side" else 0, 7)
    if pose.kind == "slump":
        sh = off(sh, 0, 5)
    return sh


def add_arm(cell: GearCell, view: str, pose: Pose, side: str, arm: Arm, sleeve: str, cuff: str | None = None,
            cuff_len: int = 1) -> None:
    g = arm_grid(shoulder(view, pose, side), arm, sleeve, cuff, cuff_len)
    if is_near(view, side):
        cell.add(piece(g), "held")
    else:
        cell.add(piece(g), "worn", behind=True)


def add_hand(cell: GearCell, view: str, side: str, arm: Arm) -> None:
    img = piece(hand_grid(arm.hand))
    if is_near(view, side):
        cell.add(img, "held")
    else:
        cell.add(img, "worn", behind=True)


def armour_from_tunic(body: np.ndarray, kind: str, view: str) -> np.ndarray:
    """Re-dress the body's tunic: every tunic pixel above the hem becomes mail or jerkin leather,
    so the armour fits every pose of the shared body (crouch, ball, kneel) without redrawing."""
    if TIER > 1:
        return tier_armour(body, kind)
    out = pixel.canvas(F, F)
    cloth = body[..., 3] == A_CLOTH
    ys, xs = np.nonzero(cloth)
    if len(ys) == 0:
        return out
    hem = ys.max()
    for y, x in zip(ys, xs):
        light = tuple(body[y, x, :3]) == TAN[:3]
        if y == hem:
            continue
        if kind == "mail":
            ring = y % 2 == 0 and (x + y // 2) % 2 == 0
            c = (STEEL if ring else IRON) if light else (SLATE if ring else STEEL)
        else:
            c = LEATHER if light else BARK
        out[y, x] = (*c[:3], A_PLAIN)
    return out


def lying_armour(body: np.ndarray, kind: str) -> np.ndarray:
    """armour_from_tunic for the fallen body: the torso is re-dressed, the skirt column stays cloth."""
    out = armour_from_tunic(body, kind, "down")
    out[:, LYING_NECK[0] + 6:] = 0
    return out


def tucked(pose: Pose) -> bool:
    return pose.kind in ("ball", "inv")


def pick(table: list, f: int):
    return table[min(f, len(table) - 1)]


# ---- Vanguard: axe, round shield, mail ----------------------------------------------------
# Attack doubles as Shield Bash: wind up, shove the shield, chop, recover. Heavy is Guard.

def vanguard(anim: str, view: str, f: int, pose: Pose, body: np.ndarray) -> GearCell:
    cell = GearCell(view, body)
    d, x = pose.dy, pose.dx
    if pose.kind == "lying":
        cell.add(lying_armour(body, "mail"), "worn")
        tab = grid()
        put_rows(tab, ["KKKKKKK", "kkkkkkk"], LYING_NECK[0] + 1, 20)
        cell.add(shade(tab), "worn")
        R, L = swing_hands(view, pose, anim, f)
        cell.add(shield_piece("front", 25, 8), "held")                  # rolled away from the far hand
        cell.add(weapon_piece(AXE, 2, R.hand), "held")                   # dropped by the near hand
        for side, arm in (("R", R), ("L", L)):
            add_arm(cell, view, pose, side, arm, "a")
            add_hand(cell, view, side, arm)
        return cell
    cell.add(armour_from_tunic(body, "mail", view), "worn")
    if pose.kind == "std":
        tab = grid()
        if view == "side":
            put_rows(tab, ["K", "K", "k", "k", ".", "k", "k"], 18 + x, 19 + d)
        else:
            put_rows(tab, ["KK", "Kk", "Kk", "Kk", "..", "Kk", "Kk"], 15, 19 + d)
        cell.add(shade(tab), "worn")

    R, L = swing_hands(view, pose, anim, f)
    if view == "down":
        axe = (0, False)
        if anim in ("idle", "walk"):
            L = Arm(off(REST[view]["L"], 0, d))
        shield = ("tilt", L.hand[0] + 2, L.hand[1] - 2)
    elif view == "up":
        axe = (0, True)
        if anim in ("idle", "walk"):
            L = Arm(off(REST[view]["L"], 0, d))
        shield = ("back", L.hand[0] - 1, L.hand[1] - 2)
    else:
        axe = (3, False)
        if anim in ("idle", "walk", "roll"):
            L = Arm(off((18, 22), x, d))
        shield = ("tilt", L.hand[0] + 3, L.hand[1] + 1)     # low enough to clear a heavy jaw or a snout

    if anim == "cast":
        if view == "down":
            shield = ("tilt", L.hand[0] + 2, L.hand[1] + 1)
        elif view == "up":
            axe = (0, True)
            shield = ("back", L.hand[0] - 1, L.hand[1] + 1)
        else:
            axe = (2, False)
            shield = ("edge", L.hand[0] + 3, L.hand[1] + 1)
    elif anim == "roll":
        if pose.kind == "ball":
            shield = ("front", 16, 26) if view != "side" else ("tilt", 21, 26)
            axe = (3, False) if view == "down" else (2, False) if view == "side" else (1, True)
        elif pose.kind == "inv":           # the shield rides on the back, the axe swings out behind
            shield = ("back", 16, 24) if view != "side" else ("tilt", 17, 24)
            axe = (6, False) if view != "side" else (7, False)
        elif f == 0:
            axe = {"down": (4, False), "up": (0, True), "side": (2, False)}[view]
            shield = {"down": ("front", 20, 27), "up": ("back", 9, 17), "side": ("tilt", 25, 26)}[view]
        else:
            axe = {"down": (6, False), "up": (2, True), "side": (3, False)}[view]
            shield = {"down": ("tilt", 26, 21), "up": ("back", 5, 21), "side": ("tilt", 9, 21)}[view]
    elif anim == "attack":
        if view == "down":
            R, axe = pick([(Arm((7, 13), (7, 17)), (0, False)), (Arm((7, 14), (7, 17)), (0, False)),
                           (Arm((11, 24)), (3, False)), (Arm((9, 22)), (7, False))], f)
            L, shield = pick([(Arm((20, 22)), ("tilt", 22, 21)), (Arm((19, 25)), ("front", 20, 25)),
                              (Arm((21, 23)), ("tilt", 23, 22)), (Arm((21, 23)), ("tilt", 23, 21))], f)
        elif view == "up":
            R, axe = pick([(Arm((22, 13), (22, 17)), (0, True)), (Arm((22, 14), (22, 17)), (0, True)),
                           (Arm((19, 14)), (0, True)), (Arm((21, 22)), (1, True))], f)
            L, shield = pick([(Arm((10, 21)), ("back", 8, 20)), (Arm((11, 16)), ("back", 10, 14)),
                              (Arm((9, 22)), ("back", 8, 21)), (Arm((9, 23)), ("back", 8, 21))], f)
        else:
            R, axe = pick([(Arm((12, 15), (13, 18)), (7, False)), (Arm((12, 15), (13, 18)), (7, False)),
                           (Arm((20, 23)), (3, False)), (Arm((16, 23)), (2, False))], f)
            R = Arm(off(R.hand, x, 0), R.elbow and off(R.elbow, x, 0))
            L, shield = pick([(Arm((18, 22)), ("tilt", 21, 23)), (Arm((20, 23)), ("tilt", 23, 24)),
                              (Arm((18, 22)), ("tilt", 21, 24)), (Arm((18, 22)), ("tilt", 21, 23))], f)
    elif anim == "heavy":
        b = 1 if f > 1 else 0
        if view == "down":
            shield = pick([("tilt", 20, 23), ("front", 16, 24), ("front", 16, 25)], f)
            L = Arm((18 if f else 20, 22 + b))
            R = Arm((9, 22 + b))
            axe = (0, False)
        elif view == "up":
            shield = pick([("back", 8, 20), ("back", 9, 16), ("back", 9, 17)], f)
            L = Arm((10, 18 + b))
            R = Arm((21, 22 + b))
            axe = (0, True)
        else:
            shield = pick([("tilt", 21, 23), ("front", 22, 24), ("front", 22, 24)], f)
            L = Arm((19, 22 + b))
            R = Arm((14, 22 + b))
            axe = (5, False)
    elif anim == "death":
        axe = pick([(0, False), (5, False), (6, False)], f)
        shield = pick([("tilt", 25, 18), ("tilt", 23, 26), ("front", 23, 27)], f)

    def axe_piece():
        at = R.hand
        if view == "down" and axe[0] == 0:
            at = off(at, -1, 0)      # haft just outside the fist, clear of the face
        return weapon_piece(AXE, axe[0], at, axe[1])

    if view == "side":
        add_arm(cell, view, pose, "L", L, "a")
        cell.add(shield_piece(*shield), "held")
        cell.add(axe_piece(), "held")
        add_arm(cell, view, pose, "R", R, "a")
        add_hand(cell, view, "R", R)
    else:
        cell.add(axe_piece(), "held")
        add_arm(cell, view, pose, "R", R, "a")
        add_hand(cell, view, "R", R)
        add_arm(cell, view, pose, "L", L, "a")
        cell.add(shield_piece(*shield), "held")
    return cell


# ---- Striker: twin blades, leather jerkin ---------------------------------------------------
# Roll doubles as Sidestep. Heavy is a crossed guard, a lunge and an outward double cut.

def striker(anim: str, view: str, f: int, pose: Pose, body: np.ndarray) -> GearCell:
    cell = GearCell(view, body)
    d, x = pose.dy, pose.dx
    if pose.kind == "lying":
        cell.add(lying_armour(body, "jerkin"), "worn")
        sg = grid()
        for y in range(17, 25):
            put(sg, LYING_NECK[0] + 5, y, "N")
        put_rows(sg, ["NN", "N.", "N."], LYING_NECK[0] + 6, 25)        # the sash's tail on the floor
        cell.add(piece(sg), "worn")
        R, L = swing_hands(view, pose, anim, f)
        cell.add(weapon_piece(SWORD, 2, R.hand), "held")
        cell.add(weapon_piece(SWORD, 2, (21, 9)), "held")               # the second blade fell clear
        for side, arm in (("R", R), ("L", L)):
            add_arm(cell, view, pose, side, arm, "c", "x")
            add_hand(cell, view, side, arm)
        return cell
    cell.add(armour_from_tunic(body, "jerkin", view), "worn")
    if pose.kind == "std":
        sg = grid()
        if view == "side":
            put_rows(sg, ["NNNNNN"], 12 + x, 23 + d)
            put_rows(sg, ["N", "N"], 12 + x, 24 + d)
        else:
            put_rows(sg, ["NNNNNNNN"], 12, 23 + d)
            put_rows(sg, ["N", "N"], 18 if view == "down" else 13, 24 + d)
        cell.add(piece(sg), "worn")
    R, L = swing_hands(view, pose, anim, f)
    if view == "down":
        ra, la = 5, 3
    elif view == "up":
        ra, la = 3, 5
    else:
        ra, la = 3, 3
        if anim in ("idle", "walk", "roll"):
            L = Arm(off((17, 22), x, d) if anim != "walk" else off(L.hand, 3, -1))
    if anim == "cast":
        ra, la = (7, 1) if view == "down" else (1, 7) if view == "up" else (2, 2)
    elif anim == "roll":
        if pose.kind == "inv":
            ra, la = (6, 2) if view != "side" else (1, 1)
        elif f == 0:
            ra, la = (4, 4) if view == "down" else (0, 0) if view == "up" else (2, 2)
        elif f == 3:
            ra, la = (6, 2) if view == "down" else (2, 6) if view == "up" else (3, 5)
        else:
            ra, la = (5, 3) if view == "down" else (3, 5) if view == "up" else (3, 3)
    elif anim == "attack":
        if view == "down":
            R, ra = pick([(Arm((7, 14), (8, 18)), 7), (Arm((14, 24)), 2), (Arm((8, 21)), 5), (Arm((9, 22)), 5)], f)
            L, la = pick([(Arm((21, 23)), 3), (Arm((22, 22)), 3), (Arm((18, 23)), 4), (Arm((21, 23)), 3)], f)
        elif view == "up":
            R, ra = pick([(Arm((23, 14), (22, 18)), 1), (Arm((16, 17)), 6), (Arm((22, 21)), 3), (Arm((21, 22)), 3)], f)
            L, la = pick([(Arm((9, 23)), 5), (Arm((8, 22)), 5), (Arm((12, 16)), 0), (Arm((9, 23)), 5)], f)
        else:
            R, ra = pick([(Arm((13, 15), (14, 18)), 7), (Arm((21, 21)), 2), (Arm((17, 23)), 3), (Arm((17, 22)), 3)], f)
            L, la = pick([(Arm((17, 22)), 3), (Arm((18, 22)), 3), (Arm((21, 20)), 2), (Arm((17, 22)), 3)], f)
    elif anim == "heavy":
        if view == "down":
            R, ra = pick([(Arm((18, 21)), 1), (Arm((11, 23)), 4), (Arm((6, 22)), 6), (Arm((8, 22)), 5)], f)
            L, la = pick([(Arm((12, 21)), 7), (Arm((19, 23)), 4), (Arm((24, 22)), 2), (Arm((22, 22)), 3)], f)
        elif view == "up":
            R, ra = pick([(Arm((12, 21)), 7), (Arm((19, 16)), 0), (Arm((24, 21)), 2), (Arm((22, 22)), 3)], f)
            L, la = pick([(Arm((18, 21)), 1), (Arm((11, 16)), 0), (Arm((6, 21)), 6), (Arm((8, 22)), 5)], f)
        else:
            R, ra = pick([(Arm((15, 20)), 6), (Arm((21, 22)), 2), (Arm((22, 21)), 1), (Arm((19, 22)), 2)], f)
            L, la = pick([(Arm((14, 21)), 6), (Arm((20, 23)), 2), (Arm((21, 24)), 3), (Arm((18, 23)), 2)], f)
    elif anim == "death":
        ra, la = pick([(7, 1), (5, 3), (6, 2)], f)

    if view == "side":
        add_arm(cell, view, pose, "L", L, "c", "x")
        cell.add(weapon_piece(SWORD, la, L.hand), "held")
        cell.add(weapon_piece(SWORD, ra, R.hand), "held")
        add_arm(cell, view, pose, "R", R, "c", "x")
        add_hand(cell, view, "R", R)
    else:
        for side, arm, ang in (("R", R, ra), ("L", L, la)):
            cell.add(weapon_piece(SWORD, ang, arm.hand), "held")
            add_arm(cell, view, pose, side, arm, "c", "x")
            add_hand(cell, view, side, arm)
    return cell


# ---- Ranger: bow, quiver, cloak ------------------------------------------------------------
# Heavy is the full draw of Pinning Shot (it ends on the held draw); attack is a quick shot.

def ranger_back(cell: GearCell, view: str, pose: Pose, sway: int) -> None:
    d, x = pose.dy, pose.dx
    std = pose.kind == "std"
    if view == "down":
        if std:
            cg = grid()
            put_rows(cg, ["CC"] * 9, 8, 20 + d)
            put_rows(cg, ["CC"] * 9, 22, 20 + d)
            put_rows(cg, ["CCCCCCCCCCCCCCCC"] * 2, 8 + sway, 28 + d)
            cell.add(piece(cg), "worn", behind=True)
        qg = grid()
        put_rows(qg, ["V.V", "VAV", ".UU", ".UU"], 7, 13 + d + (2 if not std else 0))
        cell.add(piece(qg), "worn", behind=True)
        if std:
            mg = grid()
            put_rows(mg, ["CCCCCCCCCC", "CCCCCCCCCC"], 11, 18 + d)
            cell.add(piece(mg), "worn")
            st = grid()
            for (px_, py_) in line_pts(12, 20 + d, 19, 24 + d):
                put(st, px_, py_, "g")
            put(st, 16, 19 + d, "Z")
            cell.add(shade(st), "worn")
    elif view == "up":
        if std:
            cg = grid()
            rows = ["..CCCCCCCCCC..", ".CCCCCCCCCCCC.", ".CCCCCCCCCCCC.", ".CCCCCCCCCCCC.", ".CCCCCCCCCCCC.",
                    ".CCCCCCCCCCCC.", "CCCCCCCCCCCCCC", "CCCCCCCCCCCCCC", "CCCCCCCCCCCCCC", "CCCCCCCCCCCCCC",
                    "CCCCCCCCCCCCCC"]
            put_rows(cg, rows, 9 + sway, 18 + d)
            cell.add(piece(cg), "worn")
        qg = grid()
        for (px_, py_) in line_pts(13, 25 + d, 19, 17 + d):
            put(qg, px_, py_, "U")
            put(qg, px_ + 1, py_, "U")
        put_rows(qg, ["V.V", "VAV", ".A."], 19, 13 + d)
        cell.add(piece(qg), "worn")
    else:
        if std:
            cg = grid()
            rows = ["CCC.", "CCC.", "CCCC", "CCCC", "CCCC", "CCCCC", "CCCCC", "CCCCC", "CCCCCC", "CCCCCC"]
            put_rows(cg, rows, 10 - sway + x, 18 + d)
            cell.add(piece(cg), "worn", behind=True)
        qg = grid()
        for (px_, py_) in line_pts(11, 25 + d, 13, 16 + d):
            put(qg, px_ + x, py_, "U")
            put(qg, px_ + x - 1, py_, "U")
        put_rows(qg, ["V.V", "VAV"], 11 + x, 14 + d)
        cell.add(piece(qg), "worn", behind=True)


def ranger(anim: str, view: str, f: int, pose: Pose, body: np.ndarray) -> GearCell:
    cell = GearCell(view, body)
    d, x = pose.dy, pose.dx
    if pose.kind == "lying":
        # the cloak spread under the body, the bow dropped beside the far hand
        cg = grid()
        for xx in range(LYING_NECK[0] - 1, LYING_NECK[0] + 8):
            for yy in (14, 15, 16, 25, 26, 27):
                if (xx + yy) % 7 or yy in (15, 16, 25, 26):
                    put(cg, xx, yy, "C")
        cell.add(piece(cg), "worn", behind=True)
        R, L = swing_hands(view, pose, anim, f)
        bow_img, _ = bow_piece("down", (L.hand[0] + 7, L.hand[1] - 2), aim=True, face=1)
        cell.add(bow_img, "held")
        st = grid()
        for (px_, py_) in line_pts(LYING_NECK[0] + 1, 18, LYING_NECK[0] + 4, 23):
            put(st, px_, py_, "g")
        cell.add(shade(st), "worn")
        for side, arm in (("R", R), ("L", L)):
            add_arm(cell, view, pose, side, arm, "c", "x" if side == "L" else None, 2)
            add_hand(cell, view, side, arm)
        return cell
    ranger_back(cell, view, pose, [0, 1, 0, -1][f] if anim == "walk" else 0)

    R, L = swing_hands(view, pose, anim, f)
    # carried bow: upright in the left hand, belly towards the body
    carried = anim in ("idle", "walk", "attack", "heavy") or (anim == "roll" and f == 3)
    if view == "down":
        face = -1
        if carried:
            L = Arm(off((22, 23), 0, d))
    elif view == "up":
        face = 1
        if carried:
            L = Arm(off((8, 23), 0, d))
    else:
        face = -1
        if carried:
            L = Arm(off((20, 25), x, d))      # held low and forward so the upper limb clears a jaw or a snout
        if anim == "cast":
            L = Arm((22, 23)) if f == 0 else Arm((24, 22))
    bow = dict(aim=False, draw=0, arrow=False, face=face)
    if pose.kind == "ball":                   # tucked: the bow lies along the body, under the head
        L = Arm((16, 27))
        bow = dict(aim=True, draw=0, arrow=False, face=1)
    elif pose.kind == "inv":                  # upside down: the bow held flat along the back
        L = Arm((16, 25) if view != "side" else (15, 26))
        bow = dict(aim=True, draw=0, arrow=False, face=1)
    elif anim == "roll" and f == 0:           # diving: the bow held out flat in front
        L = Arm({"down": (16, 29), "up": (16, 16), "side": (24, 26)}[view])
        bow = dict(aim=True, draw=0, arrow=False, face=1)
    draw_hand = None          # R hand follows the nock while drawing
    if anim == "attack" and f < 3:
        if view == "down":
            # the bow arm points at the camera, so it is short; the bow is held flat and centred at the
            # belly, the draw hand on the chest above it: one clean V of arms, nothing crossing the face
            L = pick([Arm((16, 28)), Arm((16, 28)), Arm((17, 27))], f)
            bow = pick([dict(aim=True, draw=3, arrow=True, face=1), dict(aim=True, face=1), dict(aim=True, face=1)], f)
            draw_hand = f == 0
            R = pick([R, Arm((8, 21)), Arm((9, 22))], f)
        elif view == "up":
            L = pick([Arm((16, 8)), Arm((16, 8)), Arm((16, 9))], f)
            bow = pick([dict(aim=True, draw=3, arrow=True, face=-1), dict(aim=True, face=-1),
                        dict(aim=True, face=-1)], f)
            draw_hand = f == 0
            R = pick([R, Arm((24, 15), (24, 18)), Arm((22, 20))], f)
        else:
            L = pick([Arm((26, 22)), Arm((26, 22)), Arm((25, 23))], f)
            L = Arm(off(L.hand, x, 0))
            bow = pick([dict(aim=True, draw=4, arrow=True, face=1), dict(aim=True, face=1), dict(aim=True, face=1)], f)
            draw_hand = f == 0
            R = pick([R, Arm((12, 18)), Arm((14, 21))], f)
    elif anim == "heavy":
        draw = [1, 2, 3, 4][f]
        if view == "down":
            L = Arm((16, 28))           # flat at the belly: the full draw stops below the chin
            bow = dict(aim=True, draw=min(draw, 3), arrow=True, face=1)
        elif view == "up":
            L = Arm((16, 8))
            bow = dict(aim=True, draw=draw, arrow=True, face=-1)
        else:
            L = Arm(off((26, 22), x, 0))     # low and forward: the upper limb clears a jaw or a snout
            bow = dict(aim=True, draw=draw, arrow=True, face=1)
        draw_hand = True
    elif anim == "death" and f == 2:
        bow = dict(aim=True, draw=0, arrow=False, face=1)
        L = Arm((22, 28))

    lying_bow = anim == "death" or tucked(pose) or (anim == "roll" and f == 0)
    bow_img, nock = bow_piece("down" if lying_bow else view, L.hand, **bow)
    if draw_hand:
        if view == "up":   # the drawing hand is hidden by the head; the elbow sticks out to the right
            R = Arm((nock[0], nock[1]), (24, 16))
        elif view == "down":
            R = Arm((nock[0] - 1, nock[1] - 1), (10, 24))
        else:
            R = Arm((nock[0] - 1, nock[1] - 1))

    if view == "side":
        add_arm(cell, view, pose, "L", L, "c", "x", 2)
        cell.add(bow_img, "held")
        add_hand(cell, view, "L", L)
        add_arm(cell, view, pose, "R", R, "c")
    else:
        add_arm(cell, view, pose, "R", R, "c")
        add_arm(cell, view, pose, "L", L, "c", "x", 2)
        cell.add(bow_img, "held")
        add_hand(cell, view, "L", L)
        if draw_hand:
            add_hand(cell, view, "R", R)
    return cell


def remapped(wp: Weapon, table: dict) -> Weapon:
    """The same weapon with some material characters swapped (a flaring crystal, a tier's metal)."""
    def sub(rows):
        return ["".join(table.get(ch, ch) for ch in r) for r in rows]
    return Weapon(sub(wp.g0), sub(wp.g45), wp.grip0, wp.grip45)


def body_fill(body: np.ndarray) -> np.ndarray:
    """The body's painted pixels (its own Ink outline excluded)."""
    return (body[..., 3] > 0) & ~np.all(body[..., :3] == np.array(INK[:3]), axis=-1)


def garment(g: np.ndarray, body: np.ndarray) -> np.ndarray:
    """Shade a worn garment grid and outline it only where it stands out past the body, so a robe or a
    tabard laid over the tunic gets no Ink line across the belt."""
    img = shade(g)
    m = img[..., 3] > 0
    ring = pixel.dilate(m) & ~m
    img[ring & ~body_fill(body)] = (*INK[:3], A_PLAIN)
    return img


def skirt_grid(body: np.ndarray, pose: Pose, hem: int, flare: int = 1, sway: int = 0) -> np.ndarray:
    """A garment over the legs: each row from the hip down to `hem` is filled between the outermost
    body pixels seen so far, so it covers both legs and the gap and widens with the stride. The hem
    row flares by `flare` px and `sway` moves it sideways (walk). Lit on the left, shaded on the right."""
    g = grid()
    fill = body_fill(body)
    hip = 24 + pose.dy
    x0, x1 = F, -1
    for y in range(hip, min(hem, F - 2) + 1):
        xs = np.nonzero(fill[y])[0]
        if len(xs):
            x0, x1 = min(x0, int(xs.min())), max(x1, int(xs.max()))
        if x1 < 0:
            continue
        a, b = x0, x1
        if y == hem:
            a, b = a - flare + sway, b + flare + sway
        split = a + (2 * (b - a + 1)) // 3
        for xx in range(a, b + 1):
            put(g, xx, y, "K2" if xx < split else "k2")
    return g


def tunic_top(body: np.ndarray, rows: int) -> np.ndarray:
    """Mask of the tunic's top `rows` rows (a capelet or a collar follows the body's pose)."""
    cloth = body[..., 3] == A_CLOTH
    ys = np.nonzero(cloth)[0]
    m = np.zeros(cloth.shape, bool)
    if len(ys):
        top = ys.min()
        m[top:top + rows] = cloth[top:top + rows]
    return m


def lamp_piece(at: tuple) -> np.ndarray:
    """The Mender's small brass lamp, hung from its ring at `at`. Unlit: the game draws its light."""
    g = grid()
    put_rows(g, [".G.", "GGG"], at[0] - 1, at[1])
    for yy in (2, 3):
        for xx in (-1, 0, 1):
            put(g, at[0] + xx, at[1] + yy, "lg")
    put_rows(g, ["GGG"], at[0] - 1, at[1] + 4)
    return piece(g)


# ---- Mender: two-handed maul, mail capelet, white tabard, the lamp ----------------------------
# Light attack is a sweep across the front (the maul's 120 degree arc); heavy is an overhead slam.
# Cast lifts the lamp (Mend and the essence actives); the maul rests on its head.

def mender_dress(cell: GearCell, body: np.ndarray, view: str, pose: Pose, lamp: bool, sway: int = 0) -> None:
    d, x = pose.dy, pose.dx
    cap = armour_from_tunic(body, "mail", view)
    cap[~tunic_top(body, 3)] = 0
    cell.add(cap, "worn")
    if pose.kind != "std":
        return
    cell.add(garment(skirt_grid(body, pose, 26 + d, 1, sway), body), "worn")
    tg = grid()
    if view == "down":
        # the white stole down the front, with the brass lamp badge on the chest
        for y in range(18 + d, 28 + d):
            put(tg, 15, y, "sl")
            put(tg, 16, y, "sl")
        put(tg, 15, 20 + d, "G")
        put(tg, 16, 20 + d, "G")
    elif view == "side":
        for y in range(18 + d, 28 + d):
            put(tg, 17 + x + (1 if y > 24 + d else 0), y, "sl")
    if view != "up":
        cell.add(garment(tg, body), "worn")
    if lamp and view != "side":
        cell.add(lamp_piece((21 if view == "down" else 10, 23 + d)), "worn")


# Maul angles per frame: (lower-hand position, angle). The upper hand sits up the haft.
MENDER_ATTACK = {      # a sweep across the front, right to left
    "down": [((9, 19), 7), ((11, 21), 5), ((19, 21), 3), ((20, 22), 2)],
    "up": [((20, 22), 3), ((21, 17), 1), ((12, 17), 7), ((11, 20), 6)],
    "side": [((14, 21), 6), ((17, 22), 5), ((20, 20), 2), ((20, 22), 3)],
}
MENDER_HEAVY = {       # an overhead slam into the floor
    "down": [((10, 23), 5), ((8, 18), 7), ((15, 21), 4), ((15, 22), 4)],
    "up": [((21, 23), 3), ((22, 17), 0), ((19, 16), 1), ((19, 17), 1)],
    "side": [((13, 23), 5), ((12, 19), 7), ((21, 22), 3), ((21, 23), 3)],
}


def mender(anim: str, view: str, f: int, pose: Pose, body: np.ndarray) -> GearCell:
    cell = GearCell(view, body)
    d, x = pose.dy, pose.dx
    if pose.kind == "lying":
        cap = lying_armour(body, "mail")
        cap[:, LYING_NECK[0] + 3:] = 0
        cell.add(cap, "worn")
        tg = grid()
        for xx in range(LYING_NECK[0], LYING_NECK[0] + 10):
            put(tg, xx, 20, "sl")
            put(tg, xx, 21, "sl")
        put(tg, LYING_NECK[0] + 2, 20, "G")
        put(tg, LYING_NECK[0] + 2, 21, "G")
        cell.add(garment(tg, body), "worn")
        R, L = swing_hands(view, pose, anim, f)
        cell.add(lamp_piece((26, 5)), "held")                       # rolled out of the far hand
        cell.add(weapon_piece(MAUL, 2, off(R.hand, 0, -1)), "held")
        for side, arm in (("R", R), ("L", L)):
            add_arm(cell, view, pose, side, arm, "c", "x")
            add_hand(cell, view, side, arm)
        return cell
    mender_dress(cell, body, view, pose, lamp=(anim != "cast"), sway=[0, 1, 0, -1][f] if anim == "walk" else 0)
    R, L = swing_hands(view, pose, anim, f)
    two = False                       # L hand on the haft as well
    lamp_at = None
    # idle and cast: the maul rests on its head beside the right foot, the hand on the pommel;
    # walk: shouldered (down, up), carried low and forward (side)
    maul = 4
    if view == "down":
        if anim == "cast":
            R = Arm((8, 21))
        elif anim in ("idle", "walk"):
            R, maul = Arm(off((10, 21), 0, d)), 7
    elif view == "up":
        if anim == "cast":
            R = Arm((24, 21))
        elif anim in ("idle", "walk"):
            R, maul = Arm(off((21, 21), 0, d)), 1
    else:
        if anim == "cast":
            R = Arm((22, 21))
        elif anim in ("idle", "walk"):
            R, maul = Arm(off((19, 22), x, d)), 3
            if anim == "walk":
                L = Arm(off(L.hand, 3, -1))
            else:
                L = Arm(off((17, 22), x, d))

    if anim == "cast":
        lamp_at = L.hand
    elif anim in ("attack", "heavy"):
        two = True
        hand, maul = pick((MENDER_ATTACK if anim == "attack" else MENDER_HEAVY)[view], f)
        R = Arm(off(hand, x, 0))
    elif anim == "roll":
        if pose.kind == "ball":
            two = True
            R, maul = (Arm((12, 27)), 2) if view != "side" else (Arm((15, 27)), 2)
        elif pose.kind == "inv":
            maul = 5 if view != "side" else 6
        elif f == 0:
            R, maul = {"down": (Arm((10, 28)), 6), "up": (Arm((22, 18)), 0), "side": (Arm((21, 25)), 2)}[view]
        else:
            maul = {"down": 7, "up": 1, "side": 2}[view]
    elif anim == "death":
        maul = pick([5, 6, 6], f)
        if f == 0:
            R = Arm((8, 22))

    if two:
        h2 = up_haft(R.hand, maul, 3 if maul % 2 == 0 else 2)
        sh = SHOULDER[view]["L"]
        elbow = None
        if view != "side" and abs(h2[0] - sh[0]) > 6 and h2[1] < 22:
            # the far hand crosses the chest: bend the arm under the chin, never across the face
            elbow = ((sh[0] + h2[0]) // 2, max(22, h2[1] + 3) + d)
        L = Arm(h2, elbow)
    mp = weapon_piece(MAUL, maul, R.hand)
    if view == "side":
        add_arm(cell, view, pose, "L", L, "c", "x")
        if lamp_at is not None:
            cell.add(lamp_piece(off(lamp_at, 0, 2)), "held")
        cell.add(mp, "held")
        add_arm(cell, view, pose, "R", R, "c", "x")
        add_hand(cell, view, "R", R)
        if two:
            add_hand(cell, view, "L", L)
    else:
        cell.add(mp, "held")
        add_arm(cell, view, pose, "R", R, "c", "x")
        add_hand(cell, view, "R", R)
        add_arm(cell, view, pose, "L", L, "c", "x")
        add_hand(cell, view, "L", L)
        if lamp_at is not None:
            cell.add(lamp_piece(off(lamp_at, 0, 2)), "held")
    return cell


# ---- Caster: focus, robe with soul trim ------------------------------------------------------
# Attack throws Spark (a thrust of the focus); heavy gathers with both hands and releases.

def caster_dress(cell: GearCell, body: np.ndarray, view: str, pose: Pose, sway: int = 0) -> None:
    """The robe (cloth key, so looks recolour it) to the ankles, a Soul-dark mantle over the shoulders,
    a broad Soul-dark panel down the front (and the back), a brass sash and a trimmed hem."""
    d, x = pose.dy, pose.dx
    if pose.kind == "std":
        hem = 28 + d
        sk = garment(skirt_grid(body, pose, hem, 1, sway), body)
        cell.add(sk, "worn")
        pg = grid()
        if view == "side":
            cols = (17 + x, 18 + x)
        else:
            cols = range(14, 18)
        for y in range(18 + d, hem + 1):
            for xx in cols:
                put(pg, xx + (1 if view == "side" and y > 24 + d else 0), y, "mt")
        cell.add(garment(pg, body), "worn")
        hg = grid()
        ys, xs = np.nonzero(sk[..., 3] > 0)
        for yy, xx in zip(ys, xs):
            if yy == hem and not np.all(sk[yy, xx, :3] == np.array(INK[:3])):
                put(hg, int(xx), int(yy), "ut")
        cell.add(shade(hg), "worn")
        sg = grid()
        fill = body_fill(body)
        for xx in range(F):
            if fill[23 + d, xx]:
                put(sg, xx, 23 + d, "G")
        cell.add(shade(sg), "worn")
    # the mantle: the tunic's top three rows, a pixel wider than the shoulders
    top = tunic_top(body, 3)
    mg = grid()
    for yy, xx in zip(*np.nonzero(top)):
        put(mg, int(xx), int(yy), "mt")
        if pose.kind == "std" and view != "side" and yy > top.nonzero()[0].min():
            if not top[yy, xx - 1]:
                put(mg, int(xx) - 1, int(yy), "mt")
            if not top[yy, xx + 1]:
                put(mg, int(xx) + 1, int(yy), "mt")
    cell.add(garment(mg, body), "worn")


def caster(anim: str, view: str, f: int, pose: Pose, body: np.ndarray) -> GearCell:
    cell = GearCell(view, body)
    d, x = pose.dy, pose.dx
    if pose.kind == "lying":
        # the robe spread over the legs to the boots, mantle at the shoulders, panel along the body
        n = LYING_NECK[0]
        rg = grid()
        fill = body_fill(body)
        y0, y1 = F, -1
        for xx in range(n + 6, n + 11):
            ys = np.nonzero(fill[:, xx])[0]
            if len(ys):
                y0, y1 = min(y0, int(ys.min())), max(y1, int(ys.max()))
            for yy in range(y0, y1 + 1):
                put(rg, xx, yy, "K2" if yy < 22 else "k2")
        rg_img = garment(rg, body)
        cell.add(rg_img, "worn")
        tg = grid()
        for yy in range(F):
            if rg[yy, n + 10] != ".":
                put(tg, n + 10, yy, "ut")
        for xx in range(n, n + 11):
            for yy in (19, 20, 21, 22):
                if fill[yy, xx] or rg[yy, xx] != ".":
                    put(tg, xx, yy, "mt")
        for yy in range(17, 25):
            put(tg, n + 5, yy, "G")
        for xx in range(n, n + 3):
            for yy in range(17, 25):
                if fill[yy, xx]:
                    put(tg, xx, yy, "mt")
        cell.add(garment(tg, body), "worn")
        R, L = swing_hands(view, pose, anim, f)
        cell.add(weapon_piece(FOCUS, 1, (L.hand[0] + 6, L.hand[1] + 1)), "held")
        for side, arm in (("R", R), ("L", L)):
            add_arm(cell, view, pose, side, arm, "c", "uT", 2)
            add_hand(cell, view, side, arm)
        return cell
    caster_dress(cell, body, view, pose, sway=[0, 1, 0, -1][f] if anim == "walk" else 0)
    R, L = swing_hands(view, pose, anim, f)
    ang = 0
    flare = anim == "idle" and f == 1
    both = False
    if view == "side" and anim in ("idle", "walk", "roll"):
        L = Arm(off((17, 22), x, d) if anim != "walk" else off(L.hand, 3, -1))
        ang = 3                       # carried low and forward, the crystal clear of the face
    if anim == "attack":
        flare = f in (1, 2)
        if view == "down":
            R, ang = pick([(Arm((7, 16), (7, 19)), 7), (Arm((12, 25)), 4), (Arm((12, 25)), 4), (Arm((10, 23)), 5)], f)
            L = pick([Arm((21, 21)), Arm((21, 23)), Arm((21, 23)), L], f)
        elif view == "up":
            R, ang = pick([(Arm((24, 15), (23, 18)), 1), (Arm((21, 13)), 1), (Arm((21, 13)), 1), (Arm((22, 17)), 1)], f)
        else:
            R, ang = pick([(Arm((12, 17), (13, 19)), 7), (Arm((23, 20)), 2), (Arm((23, 20)), 2), (Arm((20, 22)), 2)], f)
            R = Arm(off(R.hand, x, 0), R.elbow and off(R.elbow, x, 0))
    elif anim == "heavy":
        both = True
        flare = f >= 1
        # gather at the right hip with both hands, then thrust it out
        if view == "down":
            R, ang = pick([(Arm((9, 24)), 7), (Arm((8, 23)), 7), (Arm((14, 25)), 4), (Arm((14, 25)), 4)], f)
            L = pick([Arm((12, 25), (17, 25)), Arm((11, 24), (16, 25)), Arm((17, 25)), Arm((17, 25))], f)
        elif view == "up":
            R, ang = pick([(Arm((22, 24)), 1), (Arm((23, 23)), 1), (Arm((21, 13)), 1), (Arm((21, 13)), 1)], f)
            L = pick([Arm((19, 25), (14, 25)), Arm((20, 24), (15, 25)), Arm((19, 15)), Arm((19, 15))], f)
        else:
            R, ang = pick([(Arm((13, 24)), 6), (Arm((12, 23)), 6), (Arm((23, 20)), 2), (Arm((23, 20)), 2)], f)
            L = pick([Arm((15, 24)), Arm((14, 23)), Arm((22, 21)), Arm((22, 21))], f)
    elif anim == "cast":
        flare = f == 1
        if view == "side":
            ang = 2
    elif anim == "roll":
        if tucked(pose):
            ang = 2
        elif f == 0:
            ang = {"down": 5, "up": 1, "side": 2}[view]
        else:
            ang = {"down": 7, "up": 1, "side": 2}[view]
    elif anim == "death":
        ang = pick([5, 6, 6], f)

    if view == "down" and anim in ("idle", "walk"):
        R = Arm(off(R.hand, -3, 0), off(R.hand, -1, -2))   # held out from the side, the crystal clear of the body
    elif view == "up" and anim in ("idle", "walk"):
        R = Arm(off(R.hand, 3, 0), off(R.hand, 1, -2))
    wp = remapped(FOCUS, {"X": "y"}) if flare else FOCUS
    fp = weapon_piece(wp, ang, R.hand)
    # the focus goes over the sleeve and under the fingers, so the crystal always shows
    if view == "side":
        add_arm(cell, view, pose, "L", L, "c", "uT", 2)
        add_arm(cell, view, pose, "R", R, "c", "uT", 2)
        cell.add(fp, "held")
        add_hand(cell, view, "R", R)
        if both:
            add_hand(cell, view, "L", L)
    else:
        add_arm(cell, view, pose, "R", R, "c", "uT", 2)
        cell.add(fp, "held")
        add_hand(cell, view, "R", R)
        add_arm(cell, view, pose, "L", L, "c", "uT", 2)
        add_hand(cell, view, "L", L)
    return cell



# =====================================================================================
# Equipment tiers (the vault's "Equipment Tiers": iron, steel, shardsteel, blacksteel, skysteel).
# Tier 1 is the gear above, unchanged. For tiers 2 to 5 the same class functions run with TIER set:
# metal, edge, accent and wood materials are swapped for the tier's (TIER_MATS), weapons and shields
# take the tier's larger shapes (each contains the tier-1 shape, so an overlay never has to erase a
# pixel), armour takes the tier's pattern, and the class adds pauldrons, studs or plates (tier_extras).
# =====================================================================================

TIER = 1
TIERS = [1, 2, 3, 4, 5]
TIER_NAMES = {1: "iron", 2: "steel", 3: "shardsteel", 4: "blacksteel", 5: "skysteel"}


def set_tier(t: int) -> None:
    global TIER
    TIER = t


def _tmat(key: str, tier: int, ramp: tuple, base: int, auto: bool = True) -> str:
    """Register the tier's version of a material (same alpha role and depth) and return its key."""
    m = MATS[key]
    name = f"{key}~{tier}"
    MATS[name] = Mat(ramp, base, m.alpha, m.z, auto)
    return name


TIER_RAMPS = {
    # key: {tier: (ramp, base[, auto])}
    "M": {2: ((STEEL, ICE, RIME), 1), 3: ((SLATE, STEEL, ICE), 1), 4: ((DEEP, SLATE, STEEL), 1),
          5: ((ICE, RIME, WHITE), 1)},
    "E": {2: ((ICE, RIME, WHITE), 1), 3: ((SOUL_DARK, SOUL_LIGHT, WHITE), 1), 4: ((SLATE, ICE, RIME), 1),
          5: ((RIME, WHITE, WHITE), 1)},
    "H": {2: ((SLATE, STEEL, ICE, RIME), 2), 3: ((DEEP, SLATE, STEEL, ICE), 2), 4: ((DEEP, SLATE, STEEL), 1),
          5: ((STEEL, ICE, RIME, WHITE), 2)},
    "h": {2: ((STEEL, ICE, RIME), 1), 3: ((SLATE, STEEL, ICE), 1), 4: ((DEEP, SLATE, STEEL), 1),
          5: ((ICE, RIME, WHITE), 1)},
    "R": {2: ((SLATE, STEEL, ICE, RIME), 2), 3: ((SOUL_DARK, SOUL_LIGHT, WHITE), 1), 4: ((DEEP, SLATE, STEEL), 1),
          5: ((BRICK, EMBER, FLAME), 2)},
    "Q": {2: ((STEEL, ICE, RIME), 1), 3: ((SOUL_DARK, SOUL_LIGHT, WHITE), 1), 4: ((BRICK, EMBER, FLAME), 1),
          5: ((EMBER, FLAME, WHITE), 1)},
    "P": {2: ((STEEL, ICE, WHITE), 1), 3: ((SOUL_DARK, SOUL_LIGHT, WHITE), 1), 4: ((SLATE, ICE, RIME), 1),
          5: ((ICE, RIME, WHITE), 1)},
    "G": {3: ((DEEP, SOUL_DARK, SOUL_LIGHT), 1), 4: ((MAROON, BRICK, EMBER), 1), 5: ((BRICK, EMBER, FLAME), 2)},
    "Z": {2: ((STEEL, ICE, RIME), 1, False), 3: ((SOUL_DARK, SOUL_LIGHT), 1, False),
          4: ((STEEL, ICE), 1, False), 5: ((EMBER, FLAME), 1, False)},
    "a": {2: ((STEEL, IRON, ICE), 1), 3: ((SLATE, STEEL, ICE), 1), 4: ((DEEP, SLATE, STEEL), 1),
          5: ((ICE, RIME, WHITE), 1)},
    "p": {2: ((STEEL, ICE, RIME, WHITE), 1), 3: ((SLATE, STEEL, ICE, RIME), 2), 4: ((DEEP, SLATE, STEEL, ICE), 1),
          5: ((ICE, RIME, WHITE), 1)},
    "ma": {2: ((STEEL, IRON, ICE), 1), 3: ((SLATE, STEEL, ICE), 1), 4: ((DEEP, SLATE, STEEL), 1),
           5: ((ICE, RIME, WHITE), 1)},
    "w": {4: ((MAROON, BARK, LEATHER), 1), 5: ((LEATHER, TAN, FAIR), 1)},
    "x": {2: ((SLATE, STEEL, ICE), 1), 3: ((SLATE, STEEL, ICE), 1), 4: ((DEEP, SLATE, STEEL), 1),
          5: ((ICE, RIME, WHITE), 1)},
    "U": {4: ((MAROON, BARK, LEATHER), 1), 5: ((LEATHER, TAN, FAIR), 1)},
    "V": {3: ((SOUL_DARK, SOUL_LIGHT, WHITE), 1), 4: ((MAROON, BRICK, EMBER), 1), 5: ((ICE, RIME, WHITE), 1)},
    "X": {4: ((DEEP, SOUL_DARK, SOUL_LIGHT), 1), 5: ((SOUL_LIGHT, RIME, WHITE), 1)},
    "y": {4: ((DEEP, SOUL_DARK, SOUL_LIGHT), 2), 5: ((SOUL_LIGHT, RIME, WHITE), 2)},
    "mt": {4: ((DEEP, SLATE, STEEL), 0), 5: ((ICE, RIME, WHITE), 1)},
    "ut": {2: ((SLATE, STEEL, ICE), 1), 4: ((MAROON, BRICK, EMBER), 1), 5: ((BRICK, EMBER, FLAME), 2)},
    "uT": {2: ((SLATE, STEEL, ICE), 1), 4: ((MAROON, BRICK, EMBER), 1), 5: ((BRICK, EMBER, FLAME), 2)},
    "N": {3: ((DEEP, SOUL_DARK, SOUL_LIGHT), 1), 4: ((DEEP, SLATE, STEEL), 1), 5: ((BRICK, EMBER, FLAME), 2)},
}
TIER_MATS: dict[int, dict[str, str]] = {1: {}}
for _t in TIERS[1:]:
    TIER_MATS[_t] = {_k: _tmat(_k, _t, *_by[_t]) for _k, _by in TIER_RAMPS.items() if _t in _by}


def tmat(ch: str) -> str:
    """The material a grid character stands for at the current tier."""
    return TIER_MATS[TIER].get(ch, ch) if TIER > 1 else ch


# ---------------------------------------------------------------------------------- tiered weapons
# Each tier's grids, pointing up and up-right, with their grips. Every tier contains tier 1 (checked).

TIER_WEAPONS: dict[str, dict[int, Weapon]] = {
    "axe": {
        2: Weapon([
            "....G..",
            "..MMw..",
            ".EMMw..",
            "EEMMw..",
            "EMMMw..",
            "EMMMw..",
            "EEM.w..",
            ".E..w..",
            "....w..",
            "....w..",
            "....g..",
            "....g..",
            "....w..",
        ], [
            "..........",
            "...EE.....",
            "..EMMM..G.",
            ".EEMMMMw..",
            ".EEMMMw...",
            "...MMw....",
            "....w.....",
            "...w......",
            "..g.......",
            ".g........",
            "w.........",
        ], (4, 10), (2, 8)),
        3: Weapon([
            "....P..",
            "..MMw..",
            ".EMMwP.",
            "EEMMwPP",
            "EMMMwP.",
            "EMMMw..",
            "EEM.w..",
            ".E..w..",
            "....w..",
            "....w..",
            "....g..",
            "....g..",
            "....w..",
        ], [
            ".........P",
            "...EE...P.",
            "..EMMM..G.",
            ".EEMMMMw..",
            ".EEMMMwP..",
            "...MMw..P.",
            "....w.....",
            "...w......",
            "..g.......",
            ".g........",
            "w.........",
        ], (4, 10), (2, 8)),
        4: Weapon([
            "....P..",
            "..MMwM.",
            ".EMMwME",
            "EEMMwME",
            "EMMMwME",
            "EMMMwME",
            "EEM.wEE",
            ".E..w..",
            "....w..",
            "....w..",
            "....g..",
            "....g..",
            "....w..",
        ], [
            ".........P",
            "...EE...P.",
            "..EMMM..G.",
            ".EEMMMMw..",
            ".EEMMMwMM.",
            "...MMwMME.",
            "....w.EE..",
            "...w......",
            "..g.......",
            ".g........",
            "w.........",
        ], (4, 10), (2, 8)),
        5: Weapon([
            "...GPG.",
            "..MMwM.",
            ".EMMwME",
            "EEMMGME",
            "EMMMGME",
            "EMMMwME",
            "EEM.wEE",
            ".E..wE.",
            "....G..",
            "....w..",
            "....g..",
            "....g..",
            "....G..",
        ], [
            "........GP",
            "...EE...P.",
            "..EMMM..G.",
            "EEEMMMMG..",
            ".EEMMMGMM.",
            "...MMGMME.",
            "....w.EE..",
            "...w......",
            "..g.......",
            ".g........",
            "G.........",
        ], (4, 10), (2, 8)),
    },
    "sword": {
        2: Weapon([
            "..E...",
            "..E...",
            "..EM..",
            "..EM..",
            "..EM..",
            "..EM..",
            "..EM..",
            "GGGGGG",
            "..gg..",
            "..gg..",
            "..GG..",
        ], [
            "........E",
            ".......E.",
            "......EM.",
            ".....EM..",
            ".G..EM...",
            "..G.M....",
            "...G.....",
            "..g.G....",
            ".g...G...",
            ".........",
        ], (2, 8), (2, 7)),
        3: Weapon([
            "..E...",
            "..E...",
            "..EMP.",
            "..EM..",
            "..EMP.",
            "..EM..",
            "..EM..",
            "GGGGGG",
            "..gg..",
            "..gg..",
            "..GG..",
        ], [
            "........E",
            ".......E.",
            "......EMP",
            ".....EM..",
            ".G..EMP..",
            "..G.M....",
            "...G.....",
            "..g.G....",
            ".g...G...",
            ".........",
        ], (2, 8), (2, 7)),
        4: Weapon([
            "..E...",
            "..EM..",
            "..EMM.",
            "..EMM.",
            "..EMM.",
            "..EMM.",
            "..EMM.",
            "GGGGGG",
            "G.gg.G",
            "..gg..",
            "..GG..",
        ], [
            "........E",
            ".......EM",
            "......EMM",
            ".....EMM.",
            ".G..EMM..",
            "G.G.MM...",
            "...G.....",
            "..g.G....",
            ".g...G...",
            "......G..",
        ], (2, 8), (2, 7)),
        5: Weapon([
            "..E...",
            "..EM..",
            "..EMM.",
            "..EMM.",
            "..EMM.",
            "..EGM.",
            "..EMM.",
            "GGGGGG",
            "G.gg.G",
            "..gg..",
            ".GGGG.",
        ], [
            "........E",
            ".......EM",
            "......EMM",
            ".....EMM.",
            ".G..EGM..",
            "G.G.MM...",
            "...G.....",
            "..g.G....",
            ".g...G...",
            "G.....G..",
        ], (2, 8), (2, 7)),
    },
    "maul": {
        2: Weapon([
            ".........",
            "..HHGHH..",
            "HHHHGHHHH",
            "HHHHGHHHH",
            "..HHGHH..",
            "....h....",
            "....h....",
            "....h....",
            "....g....",
            "....g....",
            "....g....",
            "....G....",
        ], [
            "................",
            "........HH......",
            ".......HHHH.....",
            "......HHHHHG....",
            ".......HHHGHH...",
            "........HGHHHH..",
            ".......h.HHHH...",
            "......h...HH....",
            ".....h..........",
            "....g...........",
            "...g............",
            "..G.............",
        ], (4, 9), (4, 9)),
        3: Weapon([
            "....P....",
            "..HHGHH..",
            "HHHHGHHHH",
            "HHHHGHHHH",
            "..HHGHH..",
            "....h....",
            "....h....",
            "....h....",
            "....g....",
            "....g....",
            "....g....",
            "....G....",
        ], [
            "............P...",
            "........HH.P....",
            ".......HHHH.....",
            "......HHHHHG....",
            ".......HHHGHH...",
            "........HGHHHH..",
            ".......h.HHHH...",
            "......h...HH....",
            ".....h..........",
            "....g...........",
            "...g............",
            "..G.............",
        ], (4, 9), (4, 9)),
        4: Weapon([
            "...HPH...",
            ".HHHGHHH.",
            "HHHHGHHHH",
            "HHHHGHHHH",
            ".HHHGHHH.",
            "...HhH...",
            "....h....",
            "....h....",
            "....g....",
            "....g....",
            "....g....",
            "....G....",
        ], [
            "............P...",
            "........HHHP....",
            ".......HHHHH....",
            "......HHHHHGH...",
            "......HHHHGHHH..",
            ".......HHGHHHH..",
            ".......hHHHHH...",
            "......h..HHH....",
            ".....h..........",
            "....g...........",
            "...g............",
            "..G.............",
        ], (4, 9), (4, 9)),
        5: Weapon([
            "..GHPHG..",
            ".HHHGHHH.",
            "HHHHGHHHH",
            "HHHHGHHHH",
            ".HHHGHHH.",
            "...GhG...",
            "....h....",
            "....h....",
            "....g....",
            "....g....",
            "....g....",
            "...GGG...",
        ], [
            "...........GP...",
            "........HHHP....",
            ".......HHHHH....",
            "......HHHHHGG...",
            "......HHHHGHHH..",
            ".......GHGHHHH..",
            ".......hHHHHH...",
            "......G..HHH....",
            ".....h..........",
            "....g...........",
            "...g............",
            ".GG.............",
        ], (4, 9), (4, 9)),
    },
    "focus": {
        2: Weapon([
            ".......",
            "...X...",
            "..IXX..",
            "GXXXXXG",
            "G.XXX.G",
            ".G.X.G.",
            "..GGG..",
            "...g...",
            "...g...",
            "...G...",
        ], [
            "..........",
            "......XX..",
            ".....IXXX.",
            "....GXXXX.",
            "......XG..",
            ".....G....",
            "....G.....",
            "...g......",
            "..G.......",
            "..........",
        ], (3, 8), (3, 7)),
        3: Weapon([
            "...X...",
            ".X.X.X.",
            "..IXX..",
            "GXXXXXG",
            "G.XXX.G",
            ".G.X.G.",
            "..GGG..",
            "...g...",
            "...g...",
            "...G...",
        ], [
            ".........X",
            "......XX..",
            "....XIXXXX",
            "....GXXXX.",
            "......XG..",
            ".....G....",
            "....G.....",
            "...g......",
            "..G.......",
            "..........",
        ], (3, 8), (3, 7)),
        4: Weapon([
            "...X...",
            ".X.X.X.",
            "G.IXX.G",
            "GXXXXXG",
            "G.XXX.G",
            ".G.X.G.",
            "..GGG..",
            "...g...",
            "...g...",
            "..GGG..",
        ], [
            ".........X",
            "....G.XX..",
            "....XIXXXX",
            "....GXXXX.",
            "......XG..",
            ".....G.G..",
            "....G.....",
            "...g......",
            "..G.......",
            ".G........",
        ], (3, 8), (3, 7)),
        5: Weapon([
            "..GXG..",
            ".X.X.X.",
            "G.IXX.G",
            "GXXXXXG",
            "G.XXX.G",
            ".G.X.G.",
            "..GGG..",
            "...g...",
            "...G...",
            "..GGG..",
        ], [
            "........GX",
            "....G.XX.G",
            "....XIXXXX",
            "....GXXXX.",
            "......XG..",
            ".....G.G..",
            "....G.....",
            "...G......",
            "..G.......",
            ".G........",
        ], (3, 8), (3, 7)),
    },
}
_BASE_WEAPONS = {"axe": AXE, "sword": SWORD, "maul": MAUL, "focus": FOCUS}


def _contains(big: list, gb: tuple, small: list, gs: tuple) -> list:
    """Pixels of `small` (aligned by grip) that `big` does not cover."""
    miss = []
    for y, row in enumerate(small):
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            X, Y = x - gs[0] + gb[0], y - gs[1] + gb[1]
            if not (0 <= Y < len(big) and 0 <= X < len(big[Y]) and big[Y][X] != "."):
                miss.append((x, y))
    return miss


for _name, _by in TIER_WEAPONS.items():
    _b = _BASE_WEAPONS[_name]
    for _t, _w in _by.items():
        for _g, _gp, _bg, _bgp in ((_w.g0, _w.grip0, _b.g0, _b.grip0), (_w.g45, _w.grip45, _b.g45, _b.grip45)):
            _miss = _contains(_g, _gp, _bg, _bgp)
            if _miss:
                raise ValueError(f"tier {_t} {_name} does not contain tier 1 at {_miss[:4]}")


def tiered(wp: Weapon) -> Weapon:
    """The current tier's version of a slice weapon (with the same material swaps, such as a flare)."""
    if TIER == 1:
        return wp
    for name, base in _BASE_WEAPONS.items():
        if (wp.g0, wp.grip0) == (base.g0, base.grip0):
            return TIER_WEAPONS[name][TIER]
    # a remapped weapon: find its base by shape, then apply the same swaps to the tier's grids
    for name, base in _BASE_WEAPONS.items():
        if len(wp.g0) == len(base.g0) and all(len(a) == len(b) for a, b in zip(wp.g0, base.g0)) \
                and wp.grip0 == base.grip0:
            table = {}
            for ra, rb in zip(base.g0, wp.g0):
                for ca, cb in zip(ra, rb):
                    if ca != cb:
                        table[ca] = cb
            return remapped(TIER_WEAPONS[name][TIER], table)
    return wp


# ---------------------------------------------------------------------------------- tiered shields

def tier_shield_rows(kind: str) -> list[str]:
    """The tier's shield: tier 1 inside, rivets (2), a shard boss (3), rim spikes (4), a gold sun boss (5)."""
    rows = SHIELDS[kind]
    if TIER == 1:
        return rows
    h, w = len(rows), len(rows[0])
    g = [["."] * (w + 2) for _ in range(h + 2)]
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            g[y + 1][x + 1] = ch
    cy, cx = h // 2 + 1, w // 2 + 1
    rim = [(x, y) for y in range(h + 2) for x in range(w + 2) if g[y][x] == "R"]
    if TIER >= 2:
        for (x, y) in rim:
            if (x == cx or y == cy) and kind != "edge":
                g[y][x] = "Z"
    if TIER >= 3 and kind in ("front", "tilt"):
        for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
            if g[cy + dy][cx + dx] in ("F", "f"):
                g[cy + dy][cx + dx] = "Q"
    if TIER >= 4:                      # spikes at the sides and the foot, none up towards a face
        bot = max(y for (x, y) in rim)
        g[bot + 1][cx] = "P"
        if kind != "edge":
            lx = min(x for (x, y) in rim)
            rx = max(x for (x, y) in rim)
            g[cy][lx - 1] = "P"
            g[cy][rx + 1] = "P"
    if TIER >= 5 and kind in ("front", "tilt"):
        for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            if g[cy + dy][cx + dx] in ("F", "f"):
                g[cy + dy][cx + dx] = "G"
    return ["".join(r) for r in g]


# ---------------------------------------------------------------------------------- tiered armour

MAIL_TIERS = {    # mail: (light ring, light, dark ring, dark)
    1: (STEEL, IRON, SLATE, STEEL),
    2: (STEEL, ICE, SLATE, STEEL),
}


def tier_armour(body: np.ndarray, kind: str) -> np.ndarray:
    """The tier's body armour on the tunic (tier 1 is armour_from_tunic): mail grows brighter at tier 2,
    becomes shard-inlaid scale at 3, blackened plate with blood-red trim at 4 and skysteel plate with
    gold trim at 5; leather grows studs (2), lamellar bands (3), black (4) and white with gold (5)."""
    out = pixel.canvas(F, F)
    cloth = body[..., 3] == A_CLOTH
    ys, xs = np.nonzero(cloth)
    if len(ys) == 0:
        return out
    hem, top = ys.max(), ys.min()
    for y, x in zip(ys, xs):
        light = tuple(body[y, x, :3]) == TAN[:3]
        if y == hem:
            continue
        r = y - top
        if kind == "mail":
            if TIER <= 2:
                lr, li, dr, dk = MAIL_TIERS[TIER]
                ring = y % 2 == 0 and (x + y // 2) % 2 == 0
                c = (lr if ring else li) if light else (dr if ring else dk)
            elif TIER == 3:
                band = (r + (x // 2) % 2) % 2 == 0
                c = (ICE if band else STEEL) if light else (STEEL if band else SLATE)
                if light and (x + 2 * y) % 7 == 0:
                    c = SOUL_LIGHT
            elif TIER == 4:
                seam = r % 3 == 2
                c = (DEEP if seam else SLATE) if light else DEEP
                if y == hem - 1:
                    c = BRICK
            else:
                seam = r % 3 == 2
                c = (ICE if seam else RIME) if light else (STEEL if seam else ICE)
                if y == hem - 1:
                    c = FLAME
        else:
            if TIER == 2:
                c = LEATHER if light else BARK
                if r % 2 == 1 and (x + r) % 3 == 0:
                    c = IRON
            elif TIER == 3:
                band = r % 2 == 0
                c = (STEEL if band else LEATHER) if light else (SLATE if band else BARK)
            elif TIER == 4:
                c = BARK if light else MAROON
                if r % 2 == 1 and (x + r) % 3 == 0:
                    c = STEEL
            else:
                c = RIME if light else ICE
                if r % 2 == 1 and (x + r) % 3 == 0:
                    c = FLAME
        out[y, x] = (*c[:3], A_PLAIN)
    return out


def pauldron(cell: GearCell, view: str, pose: Pose, side: str, size: int = 1, spike: bool = False) -> None:
    """A shoulder plate over the top of the arm (held, so it sits on the sleeve)."""
    if not is_near(view, side) or pose.kind in ("lying", "inv"):
        return
    sx, sy = shoulder(view, pose, side)
    g = grid()
    out_dir = -1 if (view == "down") == (side == "R") else 1
    # a cap over the top of the sleeve, set on the shoulder and leaning outward, never up at the chin
    if view == "side":
        rows = ["pp", "ppp"] if size == 1 else ["ppp", "pppp", ".pp"]
        put_rows(g, rows, sx - 2, sy)
        if spike:
            put(g, sx - 3, sy + 1, "P")
    else:
        rows = ["ppp", ".pp"] if size == 1 else ["pppp", "pppp", ".ppp"]
        w = len(rows[0])
        if out_dir < 0:
            rows = [r[::-1] for r in rows]
            put_rows(g, rows, sx + 1 - w + 1, sy)
            if spike:
                put(g, sx + 1 - w, sy + 1, "P")
        else:
            put_rows(g, rows, sx, sy)
            if spike:
                put(g, sx + w, sy + 1, "P")
    cell.add(piece(g), "held")


def tier_extras(cls: str, cell: GearCell, anim: str, view: str, f: int, pose: Pose, body: np.ndarray) -> None:
    """What a class adds beyond tier 1 that is not a material swap: pauldrons, plates, crystals."""
    if TIER == 1:
        return
    if cls in ("ranger", "mender") and pose.kind not in ("inv",):
        # body armour under the class's own dress (the cloak and mantle, the capelet, stole and vestment)
        if cls == "ranger" or TIER >= 3:
            arm = tier_armour(body, "mail")
            if pose.kind == "lying":
                arm[:, LYING_NECK[0] + 6:] = 0
            cell.pieces.insert(0, (arm, "worn"))
    if pose.kind in ("lying", "inv", "ball"):
        return
    if cls == "vanguard":
        for side in ("R", "L"):
            pauldron(cell, view, pose, side, 1 if TIER < 4 else 2, spike=TIER >= 4)
    elif cls == "striker":
        if TIER >= 4:
            pauldron(cell, view, pose, "L" if view != "side" else "R", 2, spike=True)
        if TIER >= 5:
            pauldron(cell, view, pose, "R" if view != "side" else "R", 1)
    elif cls == "mender":
        if TIER >= 3:
            for side in ("R", "L"):
                pauldron(cell, view, pose, side, 1 if TIER < 5 else 2)
    elif cls == "ranger":
        if TIER >= 3:              # a spaulder on the bow arm, then on both
            pauldron(cell, view, pose, "L" if view != "side" else "R", 1 if TIER < 5 else 2)
        if TIER >= 4:
            pauldron(cell, view, pose, "R" if view != "side" else "R", 1)
        if TIER >= 5 and pose.kind == "std" and view != "side":
            g = grid()
            y = 20 + pose.dy
            for x in range(11, 21):
                put(g, x, y, "G")
            cell.add(shade(g), "worn")
    elif cls == "caster" and TIER >= 3 and pose.kind == "std":
        # shard crystals rising from the mantle's shoulders
        g = grid()
        top = tunic_top(body, 1)
        xs = np.nonzero(top.any(axis=0))[0]
        y0 = int(np.nonzero(top.any(axis=1))[0].min()) if len(xs) else 18
        if len(xs) and view != "side":
            for x0 in (int(xs.min()), int(xs.max())):
                put(g, x0, y0 - 1, "X")
                if TIER >= 5:
                    put(g, x0, y0 - 2, "X")
        elif len(xs):
            put(g, int(xs.min()) + 1, y0 - 1, "X")
        cell.add(piece(g), "worn")


GEAR = {"vanguard": vanguard, "striker": striker, "ranger": ranger, "mender": mender, "caster": caster}
# The full game's five classes. style.CLASSES lists the slice's three; the two that ship later are
# added here so the shared list does not change under the slice.
CLASSES = list(style.CLASSES) + [c for c in ("mender", "caster") if c not in style.CLASSES]


# =====================================================================================
# Busts (64x64) for the portraits
# =====================================================================================

def scale2x(img: np.ndarray) -> np.ndarray:
    """EPX / Scale2x: doubles a sprite and rounds its diagonals using only its own colours."""
    h, w = img.shape[:2]
    out = np.zeros((h * 2, w * 2, 4), np.uint8)
    key = lambda y, x: tuple(img[y, x]) if 0 <= y < h and 0 <= x < w else (0, 0, 0, 0)
    for y in range(h):
        for x in range(w):
            p = key(y, x)
            a, b, c, d = key(y - 1, x), key(y, x + 1), key(y, x - 1), key(y + 1, x)
            e = [p, p, p, p]
            if c == a and c != d and a != b:
                e[0] = a
            if a == b and a != c and b != d:
                e[1] = b
            if d == c and d != b and c != a:
                e[2] = c
            if b == d and b != a and d != c:
                e[3] = d
            out[2 * y, 2 * x], out[2 * y, 2 * x + 1] = e[0], e[1]
            out[2 * y + 1, 2 * x], out[2 * y + 1, 2 * x + 1] = e[2], e[3]
    return out


def strip_outline(img: np.ndarray) -> np.ndarray:
    """Remove the outer Ink ring (pixels touching transparency)."""
    m = img[..., 3] > 0
    edge = m & ~pixel.erode(m)
    ink = np.all(img[..., :3] == np.array(INK[:3]), axis=-1)
    out = img.copy()
    out[edge & ink] = 0
    return out


B = 64
BUST_CHIN = 46          # the doubled head's chin row in the 64x64 bust
EYES = {                # eye pixels (grid column, cell row) of the down heads, for the portrait glint
    "human": [(7, 15), (12, 15)], "barbarian": [(7, 12), (12, 12)], "dwarf": [(7, 16), (12, 16)],
    "beastfolk": [(6, 13), (13, 13)], "elf": [(7, 14), (12, 14)], "dragonkin": [],
}


BUST_LIFT = {"dwarf": 4}     # the Dwarf's head sits lower on the sprite; lift it so the HUD's crop keeps the eyes


def bust_head(race: str) -> np.ndarray:
    """64x64: a neck, then the down head doubled with Scale2x and re-outlined at 1 px."""
    top, rows = HEADS[race]["down"]
    raw = paint(rows, 0, 0, w=20, h=len(rows), name=race, width=20)
    big = scale2x(raw)
    ox, oy = 12, BUST_CHIN - 2 * (20 - top) + 2 - BUST_LIFT.get(race, 0)
    for c, r in EYES[race]:
        x, y = 2 * c, 2 * (r - top)
        big[y, x] = (*WHITE[:3], A_PLAIN)
    g = grid(B, B)
    for y in range(BUST_CHIN - 4, BUST_CHIN + 7):
        inset = max(0, y - (BUST_CHIN + 2))
        for x in range(26 + inset, 38 - inset):
            put(g, x, y, "n2" if x < 34 else "n1")
    out = shade_neck(g)
    style.stamp(out, big, ox, oy)
    return outlined(out)


def shade_neck(g: np.ndarray) -> np.ndarray:
    out = pixel.canvas(g.shape[1], g.shape[0])
    for y, x in zip(*np.nonzero(g != ".")):
        c = TAN if g[y, x] == "n2" else LEATHER
        if y <= BUST_CHIN:
            c = LEATHER
        out[y, x] = (*c[:3], A_SKIN)
    return out


def scaled_piece(g: np.ndarray) -> np.ndarray:
    """Shade at 1x, double with Scale2x, then a 1 px outline at 2x."""
    return outlined(scale2x(shade(g)))


def small_grid(rows: list[str]) -> np.ndarray:
    a = grid(max(len(r) for r in rows) + 2, len(rows) + 2)
    put_rows(a, rows, 1, 1)
    return a


def bust_torso() -> np.ndarray:
    """Shoulders and chest in the tunic, as a material grid: lit on the left, shaded on the right."""
    pts = [(8, 64), (10, 54), (15, 49), (24, 46), (40, 46), (49, 49), (54, 54), (56, 64)]
    m = pixel.polygon_mask(B, B, pts, ss=4)
    g = grid(B, B)
    for y, x in zip(*np.nonzero(m)):
        shadow = x >= 43 or (x >= 40 and y > 56) or (x in (31, 32) and y > 54)
        g[y, x] = "k" if shadow else "K"
    return g


class BustCell(GearCell):
    def __init__(self):
        super().__init__("down", pixel.canvas(B, B))

    def render(self) -> np.ndarray:
        out = pixel.canvas(B, B)
        for d in ("worn", "held"):
            for img, depth in self.pieces:
                if depth != d:
                    continue
                src = img.copy()
                if d == "worn":
                    for k, v in WORN.items():
                        src[..., 3][img[..., 3] == k] = v
                style.stamp(out, src)
        return out


def bust_gear(cls: str) -> np.ndarray:
    """64x64 class dress for the portrait: the torso (worn) and the weapons (held, over the head)."""
    cell = BustCell()
    torso = bust_torso()
    if cls == "vanguard":
        for y, x in zip(*np.nonzero(torso != ".")):
            light = torso[y, x] == "K"
            ring = (y // 2) % 2 == 0 and ((x // 2) + (y // 4)) % 2 == 0
            torso[y, x] = ("Ms" if ring else "Ml") if light else ("Md" if ring else "Ms")
        put_rows(torso, ["K" * 5 + "k" * 5] * 12, 27, 52)
        cell.add(outlined(shade_bust(torso)), "worn")
        pg = grid(B, B)
        for cx in (14, 50):
            m = pixel.ellipse_mask(B, B, cx, 51, 7, 5)
            pg[m] = "p"
        cell.add(piece(pg), "worn")
        cell.add(place64(scaled_piece(small_grid(AXE0)), 0, 14), "held")
        cell.add(place64(scaled_piece(small_grid(SHIELDS["front"])), 42, 42), "held")
    elif cls == "striker":
        for wx, ang in ((1, 3), (43, 5)):
            a, _ = oriented(SWORD, ang)
            cell.add(place64(scaled_piece(small_grid(["".join(r) for r in a])), wx, 30), "worn")
        for y, x in zip(*np.nonzero(torso != ".")):
            v = abs(x + 0.5 - 32) < (54 - y) * 0.6 and y < 56
            if v:
                continue
            torso[y, x] = "J" if torso[y, x] == "K" else "j"
        for (sx, sy) in ((26, 50), (37, 50), (28, 54), (35, 54)):
            put(torso, sx, sy, "Z")
        cell.add(outlined(shade_bust(torso)), "worn")
    elif cls == "mender":
        bust_mender(cell, torso)
    elif cls == "caster":
        bust_caster(cell, torso)
    else:
        qg = grid(B, B)
        for i, qx in enumerate((6, 9, 12)):
            for y in range(36 - (i % 2) * 2, 50):
                put(qg, qx, y, "A")
            put_rows(qg, ["V.V", "VVV", "V.V"], qx - 1, 33 - (i % 2) * 2)
        cell.add(piece(qg), "worn")
        cell.add(outlined(shade_bust(torso)), "worn")
        cg = grid(B, B)
        for side in (-1, 1):
            pts = [(32 + side * 6, 46), (32 + side * 18, 48), (32 + side * 25, 56), (32 + side * 26, 64),
                   (32 + side * 13, 64), (32 + side * 9, 52)]
            m = pixel.polygon_mask(B, B, pts, ss=4)
            for y, x in zip(*np.nonzero(m)):
                cg[y, x] = "C" if side < 0 or x < 44 else "c2"
        for y, x in ((47, 31), (47, 32), (48, 31), (48, 32)):
            cg[y, x] = "Z"
        cell.add(outlined(shade_bust(cg)), "worn")
        bow, _ = bow_piece("down", (8, 15), face=-1)      # upright, tips at x 11
        big = outlined(scale2x(strip_outline(bow)))
        cell.add(place64(big, 36, 10), "held")
    return cell.render()


def bust_mender(cell: BustCell, torso: np.ndarray) -> None:
    """Tunic, a mail capelet over the shoulders, the white tabard with its brass lamp badge, and the
    maul's head over the right shoulder."""
    cell.add(outlined(shade_bust(torso)), "worn")
    cap = grid(B, B)
    m = pixel.polygon_mask(B, B, [(9, 56), (12, 50), (20, 46.5), (44, 46.5), (52, 50), (55, 56), (46, 54),
                                  (32, 53), (18, 54)], ss=4)
    for y, x in zip(*np.nonzero(m)):
        ring = (y // 2) % 2 == 0 and ((x // 2) + (y // 4)) % 2 == 0
        light = x < 40
        cap[y, x] = ("Ms" if ring else "Ml") if light else ("Md" if ring else "Ms")
    cell.add(outlined(shade_bust(cap)), "worn")
    tab = grid(B, B)
    for y in range(47, 64):
        for x in range(27, 37):
            tab[y, x] = "Sl" if x < 34 else "Sd"
    for y, x in ((55, 31), (55, 32), (56, 30), (56, 31), (56, 32), (56, 33), (57, 30), (57, 33),
                 (58, 30), (58, 33), (59, 30), (59, 31), (59, 32), (59, 33)):
        tab[y, x] = "Gb"
    cell.add(outlined(shade_bust(tab)), "worn")
    a, _ = oriented(MAUL, 7)
    rows = ["".join(r) for r in a]
    cell.add(place64(scaled_piece(small_grid(rows)), -3, 14), "worn")      # over the shoulder, behind the head


BUST_FOCUS = [      # the portrait's focus, drawn larger than the sprite's (doubled with Scale2x)
    "..y..",
    ".yyy.",
    "yyyyy",
    "yyyyy",
    ".yyy.",
    "..y..",
    ".GGG.",
    "..g..",
    "..g..",
    "..G..",
]


def bust_caster(cell: BustCell, torso: np.ndarray) -> None:
    """The robe with its soul-trimmed collar and front, and the focus held up at the right."""
    cell.add(outlined(shade_bust(torso)), "worn")
    # the soul-trimmed shoulders of the robe: a band from each shoulder down to the opening
    tg = grid(B, B)
    for side in (-1, 1):
        pts = [(32 + side * 2, 64), (32 + side * 2, 52), (32 + side * 9, 47), (32 + side * 13, 47),
               (32 + side * 5, 53), (32 + side * 5, 64)]
        m = pixel.polygon_mask(B, B, pts, ss=4)
        for y, x in zip(*np.nonzero(m)):
            tg[y, x] = "Tu"
    cell.add(outlined(shade_bust(tg)), "worn")
    cell.add(place64(scaled_piece(small_grid([r.replace("y", "X") for r in BUST_FOCUS])), 44, 30), "held")


def place64(img: np.ndarray, x: int, y: int) -> np.ndarray:
    out = pixel.canvas(B, B)
    style.stamp(out, img, x, y)
    return out


BUST_MATS = {
    "K": (TAN, A_CLOTH), "k": (LEATHER, A_CLOTH),
    "Ml": (IRON, A_PLAIN), "Ms": (STEEL, A_PLAIN), "Md": (SLATE, A_PLAIN),
    "J": (LEATHER, A_PLAIN), "j": (BARK, A_PLAIN), "Z": (RIME, A_PLAIN),
    "C": (TAN, A_CLOTH), "c2": (LEATHER, A_CLOTH),
    "Sl": (RIME, A_PLAIN), "Sd": (ICE, A_PLAIN), "Gb": (EMBER, A_PLAIN), "Tu": (SOUL_DARK, A_PLAIN),
}


def shade_bust(g: np.ndarray) -> np.ndarray:
    """Flat fills for the large bust areas (their light is painted into the grid), plus a lit rim
    along the top-left edges."""
    out = pixel.canvas(g.shape[1], g.shape[0])
    filled = g != "."
    for y, x in zip(*np.nonzero(filled)):
        c, a = BUST_MATS[g[y, x]]
        top_edge = y == 0 or not filled[y - 1, x]
        if top_edge and c[:3] == LEATHER[:3] and a == A_CLOTH:
            c = TAN
        out[y, x] = (*c[:3], a)
    return out


# =====================================================================================
# Build
# =====================================================================================

def build_body() -> tuple[dict, dict]:
    strips, meta = {}, {}
    for anim, n in ANIMS:
        rows, mrows = [], []
        for view in views_of(anim):
            cells, mcells = [], []
            for f in range(n):
                pose = body_pose(anim, view, f)
                cell = body_cell(pose)
                anchor, hf = pose.anchor(), pose.hframe()
                cells.append(cell)
                mcells.append({"head": list(anchor), "head_frame": hf})
            rows.append(style.strip(cells))
            mrows.append(mcells)
        strips[anim] = style.rows(rows)
        meta[anim] = {"rows": views_of(anim), "frames": n, "cells": mrows}
    return strips, meta


def build_gear(cls: str, body: dict, tier: int = 1) -> dict:
    set_tier(tier)
    try:
        return _build_gear(cls, body)
    finally:
        set_tier(1)


def _build_gear(cls: str, body: dict) -> dict:
    out = {}
    for anim, n in ANIMS:
        rows = []
        for r, view in enumerate(views_of(anim)):
            cells = []
            for f in range(n):
                pose = body_pose(anim, view, f)
                bcell = body[anim][r * F:(r + 1) * F, f * F:(f + 1) * F]
                cell = GEAR[cls](anim, view, f, pose, bcell)
                tier_extras(cls, cell, anim, view, f, pose, bcell)
                cells.append(cell.render())
            rows.append(style.strip(cells))
        out[anim] = style.rows(rows)
    return out


def build() -> None:
    LAYERS.mkdir(parents=True, exist_ok=True)
    body, body_meta = build_body()
    for anim, img in body.items():
        pixel.save(img, LAYERS / f"body_{anim}.png")
    race_layers: dict[str, dict[str, list[str]]] = {}
    for race in style.RACES:
        pixel.save(style.strip(head_cells(race)), LAYERS / f"head_{race}.png")
        pixel.save(bust_head(race), LAYERS / f"bust_{race}.png")
        if race in RACE_LAYER_RACES:
            race_layers[race] = {"back": [], "front": []}
            for anim, (bk, fr) in build_race_layers(race).items():
                for kind, img in (("back", bk), ("front", fr)):
                    if img[..., 3].any():
                        pixel.save(img, LAYERS / f"race{kind}_{race}_{anim}.png")
                        race_layers[race][kind].append(anim)
    for cls in CLASSES:
        for anim, img in build_gear(cls, body).items():
            pixel.save(img, LAYERS / f"gear_{cls}_{anim}.png")
        pixel.save(bust_gear(cls), LAYERS / f"bust_gear_{cls}.png")
        for t in TIERS[1:]:
            for anim, img in build_gear(cls, body, t).items():
                pixel.save(img, LAYERS / f"gear_{cls}_t{t}_{anim}.png")
    manifest = {
        "frame": [F, F],
        "pivot": list(PIVOT),
        "alpha": {"plain": A_PLAIN, "hair": A_HAIR, "cloth": A_CLOTH, "skin": A_SKIN, "sleeve": A_SLEEVE,
                  "worn_plain": WORN[A_PLAIN], "worn_cloth": WORN[A_CLOTH], "worn_skin": WORN[A_SKIN],
                  "worn_sleeve": WORN[A_SLEEVE]},
        "skin_key": [list(LEATHER[:3]), list(TAN[:3]), list(FAIR[:3])],
        "draw_order": {"down": ["race_back", "body", "worn", "race_front", "head", "held"],
                       "side": ["race_back", "body", "worn", "race_front", "head", "held"],
                       "up": ["race_back", "held", "body", "worn", "race_front", "head"]},
        "race_layers": race_layers,
        "head_frames": HEAD_FRAMES,
        "head_neck": [list(NECK[i]) for i in range(len(HEAD_FRAMES))],
        "races": style.RACES,
        "classes": CLASSES,
        "tiers": {str(t): TIER_NAMES[t] for t in TIERS},
        "body": body_meta,
        "bust": {"size": [64, 64]},
    }
    (LAYERS / "manifest.json").write_text(json.dumps(manifest, indent=1) + "\n", encoding="utf-8")
    review_sheet(body)


def review_sheet(body: dict) -> None:
    """Working sheet for the layers alone (the baked sheets are in delvers.png)."""
    import sheet
    s = sheet.Sheet("delver_layers")
    s.title("Heads: down, side, up, fallen")
    for race in style.RACES:
        s.add(style.strip(head_cells(race)), race)
    s.title("Body")
    for anim, img in body.items():
        s.add(img, anim, k=2)
    s.title("Weapons")
    for wp, name in ((AXE, "axe"), (SWORD, "sword"), (MAUL, "maul"), (FOCUS, "focus")):
        cells = []
        for a in range(8):
            cells.append(weapon_piece(wp, a, (16, 16))[4:28, 4:28].copy())
        s.add(style.strip(cells), name)
    s.title("Weapons and shields by tier: 1 iron, 2 steel, 3 shardsteel, 4 blacksteel, 5 skysteel")
    for wp, name in ((AXE, "axe"), (SWORD, "sword"), (MAUL, "maul"), (FOCUS, "focus")):
        cells = []
        for t in TIERS:
            set_tier(t)
            for a in (0, 1, 3):
                cells.append(weapon_piece(wp, a, (16, 16))[2:30, 2:30].copy())
        set_tier(1)
        s.add(style.strip(cells), name, k=2)
    cells = []
    for t in TIERS:
        set_tier(t)
        for kind in ("front", "tilt", "back"):
            cells.append(shield_piece(kind, 12, 12)[0:24, 0:24].copy())
        bow, _ = bow_piece("down", (12, 12), face=-1)
        cells.append(bow[0:24, 0:24].copy())
    set_tier(1)
    s.add(style.strip(cells), "shields and bow", k=2)
    s.save()


if __name__ == "__main__":
    build()
