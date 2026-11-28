"""Shared toolkit of the full-game icon set (tools/art/fam_icons_full.py).

Icons are 16x16 and follow icons.py: filled masks shaded by one rule (light on the top-left edge, dark on the
bottom-right), a 1 px INK outline round the lot, content inside a 12 px square at (2, 2) so the outline fits.

An icon is registered from ASCII rows. Every distinct character is its own mask, shaded with the ramp the legend
names. The legend is a string of `char=SPEC` words, where SPEC is
    RAMP        a ramp from RAMPS, auto-shaded (light top-left edge, dark bottom-right edge, mid inside)
    !RAMP       the ramp's mid colour, flat
    @colour     one palette colour, flat (lower case palette name: @rime, @ink ...)
`post` rows are drawn after the outline (sparkles, motion ticks), on the full 16x16 grid.
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import pixel  # noqa: E402
from icons import Icon, disc, poly, rect, ring, seg  # noqa: E402,F401
from pixel import canvas  # noqa: E402
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, FROST, GOBLIN, ICE, INK, IRON, LANTERN, LEATHER, MAROON,  # noqa: E402,F401
                   PALETTE, PINE, RIME, SIGNAL, SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

S = 16

# ramps, dark to light
RAMPS: dict[str, tuple] = {
    "BLADE": (STEEL, ICE, RIME),
    "DARKM": (DEEP, SLATE, STEEL),
    "STONE": (DEEP, SLATE, STEEL),
    "SLAB": (SLATE, STEEL, ICE),
    "IRONR": (SLATE, IRON, RIME),
    "WOOD": (BARK, LEATHER, TAN),
    "BRASS": (LEATHER, TAN, FAIR),
    "GOLD": (TAN, FLAME, FAIR),
    "GREEN": (PINE, GOBLIN, VENOM),
    "DGREEN": (PINE, PINE, GOBLIN),
    "FROSTY": (STEEL, FROST, RIME),
    "SEA": (SLATE, STEEL, ICE),
    "ICER": (STEEL, ICE, WHITE),
    "SOULR": (DEEP, SOUL_DARK, SOUL_LIGHT),
    "FIRE": (BRICK, EMBER, FLAME),
    "BLOOD": (MAROON, BRICK, EMBER),
    "BONE": (TAN, FAIR, RIME),
    "SKIN": (LEATHER, TAN, FAIR),
    "CLOTH": (SLATE, STEEL, ICE),
    "RED": (MAROON, BRICK, EMBER),
    "LAMP": (FLAME, LANTERN, FAIR),
    "WHITER": (ICE, RIME, WHITE),
    "SHADE": (DEEP, SLATE, ICE),
}


def parse_legend(legend: str) -> dict:
    out = {}
    for word in legend.split():
        ch, spec = word.split("=", 1)
        if spec.startswith("@"):
            out[ch] = ("solid", PALETTE[spec[1:]])
        elif spec.startswith("!"):
            out[ch] = ("solid", RAMPS[spec[1:]][1])
        else:
            out[ch] = ("ramp", RAMPS[spec])
    return out


def masks_of(rows: list[str], ox: int = 0, oy: int = 0) -> dict[str, np.ndarray]:
    out: dict[str, np.ndarray] = {}
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                out.setdefault(ch, np.zeros((S, S), bool))[oy + y, ox + x] = True
    return out


def art(rows: list[str], legend: str, post: list[str] | None = None, ox: int = 2, oy: int = 2,
        pox: int = 0, poy: int = 0, outline: bool = True) -> np.ndarray:
    """Draw ASCII rows with a legend. See the module docstring."""
    leg = parse_legend(legend)
    ic = Icon()
    for ch, m in masks_of(rows, ox, oy).items():
        if ch not in leg:
            raise KeyError(f"legend has no '{ch}'")
        kind, spec = leg[ch]
        if kind == "solid":
            ic.solid(m, spec)
        else:
            ic.paint(m, spec)
    if post:
        for ch, m in masks_of(post, pox, poy).items():
            kind, spec = leg[ch]
            col = spec if kind == "solid" else spec[1]
            ys, xs = np.nonzero(m)
            ic.after(list(zip(xs.tolist(), ys.tolist())), col)
    return ic.done() if outline else ic.img


# ---------------------------------------------------------------- registry
GROUPS: dict[str, list[str]] = {}
MAKERS: dict[str, "callable"] = {}
TITLES: dict[str, str] = {}


def add(group: str, name: str, maker) -> None:
    if name in MAKERS:
        raise ValueError(f"icon {name} registered twice")
    MAKERS[name] = maker
    GROUPS.setdefault(group, []).append(name)


def reg(group: str, name: str, rows: list[str], legend: str, post: list[str] | None = None, ox: int = 2, oy: int = 2,
        pox: int = 0, poy: int = 0) -> None:
    add(group, name, lambda: art(rows, legend, post, ox, oy, pox, poy))


def make_all() -> dict[str, np.ndarray]:
    out = {}
    for k, f in MAKERS.items():
        img = f()
        if img.shape != (S, S, 4):
            raise ValueError(f"{k}: {img.shape}")
        out[k] = img
    return out
