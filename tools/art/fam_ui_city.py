"""City and social UI: the market and trade window, bank and vault, the Tithe notice, temple and essence deletion,
guild board, clan panel, renown, the Codex pages, the heir and epitaph wall, the Bell clock and calendar, plus a
mock 640x360 screen each for the city, the market and the Codex.

Pieces are ui/<id>.png (families by prefix: city_, market_, bank_, tithe_, temple_, guild_, clan_, renown_, codex_,
wall_, bell_). Panels carry extra={"nine": [l, t, r, b]} like ui.py. Drawing lives in tools/art/uicity/.

    python tools/art/build_all.py fam_ui_city
"""

from __future__ import annotations

import ui
from sheet import Sheet
from style import SHEETS, SLATE, Family
import pixel
from uicity import parts

TITLES = {
    "city": "City: panels, tabs, slots, wards and facilities", "market": "Market and trade window", "bank": "Bank and vault",
    "tithe": "The Tithe", "temple": "Temple and essence deletion", "guild": "Guild board", "clan": "Clan panel",
    "renown": "Renown", "codex": "The Codex and bestiary", "wall": "Heirs and the epitaph wall", "bell": "The Bell clock and calendar",
}


def write(made, fam: Family) -> None:
    for name, img, meta in made:
        frames, e = meta["frames"], meta["extra"]
        if frames > 1:
            fam.sheet(img, "ui", name, (img.shape[1] // frames, img.shape[0]), frames, fps=8, loop=False,
                      pivot=(img.shape[1] // frames // 2, img.shape[0] // 2), extra=e)
        else:
            fam.single(img, "ui", name, extra=e)


def sheet(made) -> str:
    s = Sheet("ui_city", width=1500)
    by = {n: (img, meta) for n, img, meta in made}
    for g, names in parts.GROUPS.items():
        s.title(TITLES[g])
        for n in names:
            img, meta = by[n]
            k = 3 if img.shape[1] * 3 < 640 else 2 if img.shape[1] * 2 < 700 else 1
            s.add(img, n, k=k, bg=SLATE)
            if n in parts.NINE:
                m = parts.NINE[n]
                h0, w0 = img.shape[:2]
                for (sw_, sh_) in ((w0 * 2, h0 * 2),):
                    sw_ = min(sw_, 360)
                    sh_ = h0 if (m[1] + m[3] >= h0 - 1 or h0 <= 20) else min(sh_, 160)
                    s.add(ui.nine(img, m, sw_, sh_), None, k=1, gap=10)
        s.newline()
    return s.save()


def build() -> dict:
    parts.build_pieces()
    made = parts.PIECES
    fam = Family("ui_city")
    write(made, fam)
    fam.write()
    files = [sheet(made)]
    try:
        from uicity import mocks
        files += mocks.build(made)
    except ImportError as e:
        if "mocks" not in str(e):
            raise
    return {"files": files, "count": len(made)}


if __name__ == "__main__":
    print(build())
