"""The Noonfall art style: one palette, one light, one outline rule, one writer.

Every generator in tools/art imports this module and nothing else defines colours.
The rules come from the vault note "Art Requirements":

- Every opaque pixel is one of the 24 colours of Noonfall 24, or fully transparent.
- Light comes from the top-left. Shadows lean cool, highlights lean warm.
- A 1 px outline in INK around every sprite; inner outlines only where parts overlap.
- SIGNAL (danger), FROST (cold) and LANTERN (safety and warmth) are reserved: never skin, hair, cloth or decoration.
- No anti-aliasing, no gradients, no orphan pixels.

Delver sheets carry two look keys in the alpha channel: hair pixels have alpha 254 and
cloth pixels alpha 253 (they look opaque). The game swaps their colours for the chosen
look (0 to 3) at load time, so 18 baked sheets give 72 looks. See LOOKS.
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np

import pixel
from pixel import hx, save as _save

ROOT = Path(__file__).resolve().parents[2]
SPRITES = pixel.SPRITES
MANIFESTS = Path(__file__).resolve().parent / "manifests"
SHEETS = Path(__file__).resolve().parent / "sheets"

# ---------------------------------------------------------------- Noonfall 24
INK = hx("12121c")
DEEP = hx("1f2238")
SLATE = hx("343b5c")
STEEL = hx("566a8c")
ICE = hx("8fb0c8")
RIME = hx("d6eef2")
WHITE = hx("ffffff")
IRON = hx("8a8f9e")
MAROON = hx("3a1c24")
BRICK = hx("7a2e2b")
EMBER = hx("c2512e")
FLAME = hx("ee8a34")
LANTERN = hx("f9d25c")  # reserved: safety and warmth
BARK = hx("4a2f2a")
LEATHER = hx("7d5238")
TAN = hx("b98659")
FAIR = hx("e9c39a")
PINE = hx("1f3d33")
GOBLIN = hx("3f7d45")
VENOM = hx("9bcf5a")
SIGNAL = hx("e02f4f")  # reserved: danger
FROST = hx("2fd0e8")  # reserved: cold
SOUL_DARK = hx("5b3a8c")
SOUL_LIGHT = hx("a57be0")

PALETTE = {
    "ink": INK, "deep": DEEP, "slate": SLATE, "steel": STEEL, "ice": ICE, "rime": RIME,
    "white": WHITE, "iron": IRON, "maroon": MAROON, "brick": BRICK, "ember": EMBER,
    "flame": FLAME, "lantern": LANTERN, "bark": BARK, "leather": LEATHER, "tan": TAN,
    "fair": FAIR, "pine": PINE, "goblin": GOBLIN, "venom": VENOM, "signal": SIGNAL,
    "frost": FROST, "soul_dark": SOUL_DARK, "soul_light": SOUL_LIGHT,
}
RESERVED = {"signal", "frost", "lantern"}

# Ramps, dark to light. Index 0 is the darkest.
STONE = [INK, DEEP, SLATE, STEEL, ICE, RIME, WHITE]
FIRE = [MAROON, BRICK, EMBER, FLAME, LANTERN]
SKIN = [BARK, LEATHER, TAN, FAIR]
GREEN = [PINE, GOBLIN, VENOM]
SOUL = [DEEP, SOUL_DARK, SOUL_LIGHT]
METAL = [DEEP, SLATE, IRON, RIME]  # cool steel, warm-white glint

OUTLINE = INK
SHADOW = (INK[0], INK[1], INK[2], 102)  # the one shadow tone: Ink at 40%
LIGHT = (-1.0, -1.0)  # top-left

# ---------------------------------------------------------------- races and looks
# Skin ramps (shadow, mid, light). Body and heads are painted with HUMAN as the key; the bake swaps it.
RACE_SKIN = {
    "human": (LEATHER, TAN, FAIR),
    "barbarian": (BARK, LEATHER, TAN),
    "dwarf": (BRICK, TAN, FAIR),
    "beastfolk": (SLATE, STEEL, IRON),
    "elf": (IRON, ICE, RIME),
    "dragonkin": (DEEP, SOUL_DARK, SOUL_LIGHT),
}
RACES = ["human", "barbarian", "dwarf", "beastfolk", "elf", "dragonkin"]
CLASSES = ["vanguard", "striker", "ranger", "mender", "caster"]  # layers.CLASSES is the bake's list

HAIR_ALPHA = 254
CLOTH_ALPHA = 253
# Each look: hair (shadow, light) and cloth (shadow, light). Look 0 is what the bake writes.
LOOKS = [
    {"name": "Bark and Leather", "hair": (BARK, LEATHER), "cloth": (LEATHER, TAN)},
    {"name": "Ember and Slate", "hair": (BRICK, EMBER), "cloth": (SLATE, STEEL)},
    {"name": "White and Pine", "hair": (ICE, WHITE), "cloth": (PINE, GOBLIN)},
    {"name": "Maroon and Steel", "hair": (MAROON, BRICK), "cloth": (STEEL, ICE)},
]

# ---------------------------------------------------------------- checks
_PAL = {c[:3] for c in PALETTE.values()}
_SHADOW_RGB = SHADOW[:3]


def off_palette(img: np.ndarray, allow_keys: bool = False) -> list[tuple[int, int, tuple]]:
    """Pixels that break the palette rule: returns (x, y, rgba) for each, at most 20."""
    bad = []
    h, w = img.shape[:2]
    a = img[..., 3]
    ys, xs = np.nonzero(a)
    for y, x in zip(ys, xs):
        r, g, b, al = (int(v) for v in img[y, x])
        ok_alpha = al == 255 or (allow_keys and al in (HAIR_ALPHA, CLOTH_ALPHA)) or ((r, g, b) == _SHADOW_RGB and al == SHADOW[3])
        if not ok_alpha or ((r, g, b) not in _PAL):
            bad.append((int(x), int(y), (r, g, b, al)))
            if len(bad) >= 20:
                break
    return bad


def check(img: np.ndarray, name: str, allow_keys: bool = False) -> None:
    bad = off_palette(img, allow_keys)
    if bad:
        raise ValueError(f"{name}: {len(bad)}+ off-palette pixels, first {bad[:3]}")


def snap(img: np.ndarray) -> np.ndarray:
    """Snap every opaque pixel to the nearest palette colour and make alpha binary (keys kept).

    Use after any blending step. Fully transparent below alpha 128."""
    out = img.copy()
    pal = np.array([c[:3] for c in PALETTE.values()], dtype=np.int32)
    a = out[..., 3]
    keep = (a == HAIR_ALPHA) | (a == CLOTH_ALPHA)
    ys, xs = np.nonzero(a >= 128)
    for y, x in zip(ys, xs):
        rgb = out[y, x, :3].astype(np.int32)
        k = int(np.argmin(((pal - rgb) ** 2).sum(axis=1)))
        out[y, x, :3] = pal[k]
        if not keep[y, x]:
            out[y, x, 3] = 255
    out[a < 128] = 0
    return out


# ---------------------------------------------------------------- writing and the manifest
class Family:
    """Writes the sprites of one generator and its fragment of manifest.json.

    Each family owns its own fragment file in tools/art/manifests/, so families can be built
    independently; tools/art/manifest.py merges the fragments into game/assets/sprites/manifest.json.
    """

    def __init__(self, name: str):
        self.name = name
        self.entries: dict[str, dict] = {}

    def sheet(self, img: np.ndarray, category: str, key: str, frame: tuple[int, int], frames: int,
              rows: int = 1, fps: int = 8, loop: bool = True, pivot: tuple[int, int] | None = None,
              allow_keys: bool = False, extra: dict | None = None) -> Path:
        """A horizontal strip: `frames` cells of `frame` px per row, `rows` rows (down, side, up)."""
        fw, fh = frame
        if img.shape[1] != fw * frames or img.shape[0] != fh * rows:
            raise ValueError(f"{category}/{key}: {img.shape[1]}x{img.shape[0]} is not {frames}x{rows} cells of {fw}x{fh}")
        check(img, f"{category}/{key}", allow_keys)
        path = _save(img, SPRITES / category / f"{key}.png")
        entry = {"frame": [fw, fh], "frames": frames, "rows": rows, "fps": fps, "loop": loop,
                 "pivot": list(pivot) if pivot else [fw // 2, fh - 1]}
        if extra:
            entry.update(extra)
        self.entries[f"{category}/{key}"] = entry
        return path

    def single(self, img: np.ndarray, category: str, key: str, pivot: tuple[int, int] | None = None,
               extra: dict | None = None, allow_keys: bool = False) -> Path:
        h, w = img.shape[:2]
        return self.sheet(img, category, key, (w, h), 1, 1, fps=1, loop=False,
                          pivot=pivot or (w // 2, h // 2), extra=extra, allow_keys=allow_keys)

    def write(self) -> Path:
        MANIFESTS.mkdir(parents=True, exist_ok=True)
        path = MANIFESTS / f"{self.name}.json"
        path.write_text(json.dumps(self.entries, indent=1, sort_keys=True) + "\n", encoding="utf-8")
        return path


def stamp(dst: np.ndarray, src: np.ndarray, x: int = 0, y: int = 0) -> np.ndarray:
    """Copy src's opaque pixels onto dst at (x, y), alpha keys included. No blending:
    every pixel in this art is either fully transparent or opaque (or a look key)."""
    sh, sw = src.shape[:2]
    dh, dw = dst.shape[:2]
    x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + sw, dw), min(y + sh, dh)
    if x0 >= x1 or y0 >= y1:
        return dst
    s = src[y0 - y:y1 - y, x0 - x:x1 - x]
    m = s[..., 3] > 0
    dst[y0:y1, x0:x1][m] = s[m]
    return dst


def strip(frames: list[np.ndarray]) -> np.ndarray:
    """Frames of equal size side by side."""
    return np.concatenate(frames, axis=1)


def rows(row_strips: list[np.ndarray]) -> np.ndarray:
    """Row strips of equal size stacked (down, side, up)."""
    return np.concatenate(row_strips, axis=0)
