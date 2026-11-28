"""The rest of the icons, 16x16: every essence and essence skill, relics, consumables and tools, equipment by
family and tier, the Mender and Caster, the six races, currency, status effects, traps and the warden's rolls.

The drawing lives in tools/art/iconset/ (kit.py is the toolkit; one module per group). Each icon is
game/assets/sprites/icons/<id>.png, listed in the manifest as icons/<id>.

    python tools/art/build_all.py fam_icons_full
"""

from __future__ import annotations

import importlib

import numpy as np

import pixel
from iconset import kit
from pixel import canvas
from sheet import Sheet
from style import DEEP, SLATE, Family

MODULES = ["essences", "skills", "relics", "items", "equipment", "status", "people", "hazards"]
TITLES = {
    "essences": "Essences", "skills": "Essence skills", "relics": "Relics", "items": "Consumables and tools",
    "equipment": "Equipment by family and tier", "status": "Status effects", "people": "Classes, races and currency",
    "hazards": "Traps, the pitfall, the warden's rolls and the riftkey",
}


def load() -> None:
    for m in MODULES:
        try:
            importlib.import_module(f"iconset.{m}")
        except ModuleNotFoundError as e:
            if e.name != f"iconset.{m}":
                raise


def sheet_for(group: str, icons: dict[str, np.ndarray], name: str, k: int = 4, width: int = 1400) -> str:
    s = Sheet(name, width=width)
    s.title(TITLES.get(group, group))
    for n in kit.GROUPS[group]:
        s.add(icons[n], n, k=k, gap=8)
    s.newline()
    s.title("at 1x and 2x on the panel colour")
    for n in kit.GROUPS[group]:
        s.add(icons[n], None, k=1, bg=SLATE, gap=3)
    s.newline()
    for n in kit.GROUPS[group]:
        s.add(icons[n], None, k=2, bg=DEEP, gap=3)
    s.newline()
    return s.save()


def build(only: list[str] | None = None) -> dict:
    load()
    icons = kit.make_all()
    fam = Family("icons_full")
    for k, img in icons.items():
        fam.single(img, "icons", k, pivot=(8, 8))
    fam.write()
    files = [sheet_for(g, icons, f"icons_full_{g}") for g in kit.GROUPS if not only or g in only]
    return {"files": files, "count": len(icons)}


if __name__ == "__main__":
    print(build())
