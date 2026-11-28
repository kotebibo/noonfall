"""Contact sheets: every sprite of a family at 1x and 3x, with its name, on the game's backgrounds.

    sheet = Sheet("delvers")
    sheet.title("Bodies")
    sheet.add(img, "body_walk")        # shown at 3x
    sheet.add(img, "body_walk", k=1)   # shown at 1x
    sheet.add_tiled(tile, "floor", n=3)
    sheet.save()                       # tools/art/sheets/delvers.png

Read the PNG after every build and go through the checklist in the game-assets skill.
"""

from __future__ import annotations

import numpy as np

import pixel
from pixel import blend, canvas, draw_text, scale, text_width, tile
from style import DEEP, ICE, INK, RIME, SHEETS, SIGNAL, SLATE, STEEL

BG = DEEP  # the cave floor between lanterns: what most sprites sit on
BG_SNOW = RIME  # the Rimehollow's snow
LABEL = ICE
TITLE = RIME


def _label(text: str, colour) -> np.ndarray:
    t = canvas(text_width(text) + 2, 7)
    draw_text(t, 1, 1, text, colour)
    return t


class Sheet:
    def __init__(self, name: str, width: int = 1400, bg=BG):
        self.name = name
        self.w = width
        self.bg = bg
        self.blocks: list[tuple[np.ndarray, int, int]] = []
        self.x = 12
        self.y = 12
        self.row_h = 0

    def title(self, text: str) -> None:
        self.newline()
        self.blocks.append((scale(_label(text.upper(), TITLE), 2), 12, self.y))
        bar = canvas(self.w - 24, 2, SIGNAL)
        self.blocks.append((bar, 12, self.y + 18))
        self.y += 28

    def add(self, img: np.ndarray, label: str | None = None, k: int = 3, bg=None, gap: int = 12) -> None:
        """One sprite or strip, scaled by k, on its own background panel."""
        big = scale(img, k) if k > 1 else img
        h, w = big.shape[:2]
        panel = canvas(w + 4, h + 4, bg if bg is not None else self.bg)
        blend(panel, big, 2, 2)
        lab = scale(_label(label.upper(), LABEL), 1) if label else None
        lw = lab.shape[1] if lab is not None else 0
        if self.x + max(panel.shape[1], lw) > self.w - 12:
            self.newline()
        self.blocks.append((panel, self.x, self.y))
        if lab is not None:
            self.blocks.append((lab, self.x, self.y + panel.shape[0] + 2))
        self.x += max(panel.shape[1], lw) + gap
        self.row_h = max(self.row_h, panel.shape[0] + (10 if lab is not None else 0))

    def add_tiled(self, img: np.ndarray, label: str | None = None, n: int = 3, k: int = 2, bg=None) -> None:
        """A tileable texture repeated n x n, so seams show."""
        self.add(tile(img, n, n), label, k=k, bg=bg)

    def newline(self) -> None:
        if self.row_h:
            self.y += self.row_h + 14
        self.x = 12
        self.row_h = 0

    def render(self) -> np.ndarray:
        self.newline()
        out = canvas(self.w, self.y + 12, INK)
        for img, x, y in self.blocks:
            blend(out, img, x, y)
        return out

    def save(self) -> str:
        SHEETS.mkdir(parents=True, exist_ok=True)
        path = SHEETS / f"{self.name}.png"
        pixel.save(self.render(), path)
        return str(path)


def palette_card() -> np.ndarray:
    """The style anchor: the 24 colours in their ramps, 16 px swatches."""
    import style
    groups = [
        ("stone", [style.INK, style.DEEP, style.SLATE, style.STEEL, style.ICE, style.RIME, style.WHITE, style.IRON]),
        ("fire", style.FIRE),
        ("skin", style.SKIN),
        ("green", style.GREEN),
        ("signals and soul", [style.SIGNAL, style.FROST, style.SOUL_DARK, style.SOUL_LIGHT]),
    ]
    img = canvas(8 * 18 + 4, len(groups) * 28 + 4, INK)
    for gy, (name, cols) in enumerate(groups):
        draw_text(img, 2, gy * 28 + 2, name.upper(), STEEL)
        for i, c in enumerate(cols):
            pixel.rect(img, 2 + i * 18, gy * 28 + 10, 2 + i * 18 + 15, gy * 28 + 25, c)
    return img


if __name__ == "__main__":
    s = Sheet("palette", width=600)
    s.title("Noonfall 24")
    s.add(palette_card(), "palette", k=2, bg=SLATE)
    print(s.save())
