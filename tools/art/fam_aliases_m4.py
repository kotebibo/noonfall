"""Sheets the simulation names that the art already draws under another name (C8), written as copies so
the renderer finds them by the sim's id with no per-monster code:

    boss/veyran_heart_{idle,walk,stagger,death}  the Duke's Heart (monsters.json veyran_heart, T-116), a beating
                                                 heart that never moves: the drawn fx/veyran_heart, its death
                                                 the same beat played once

    python tools/art/build_all.py fam_aliases_m4
"""

from __future__ import annotations

import json
import shutil
from pathlib import Path

import pixel

# new sheet -> (drawn sheet, its manifest entry changed by these keys)
ALIASES: dict[str, tuple[str, dict]] = {
    "boss/veyran_heart_idle": ("fx/veyran_heart", {"loop": True}),
    "boss/veyran_heart_walk": ("fx/veyran_heart", {"loop": True}),
    "boss/veyran_heart_stagger": ("fx/veyran_heart", {"loop": False}),
    "boss/veyran_heart_death": ("fx/veyran_heart", {"loop": False}),
}


def build() -> None:
    sprites = pixel.SPRITES
    sheets = json.loads((sprites / "manifest.json").read_text(encoding="utf-8"))["sheets"]
    out: dict[str, dict] = {}
    for key, (src, changes) in ALIASES.items():
        shutil.copyfile(sprites / f"{src}.png", sprites / f"{key}.png")
        entry = dict(sheets[src])
        entry.pop("body_scale", None)
        entry["pivot"] = [entry["frame"][0] // 2, entry["frame"][1] - 4]   # stands on its feet like any body
        entry.update(changes)
        out[key] = entry
    frag = Path(__file__).resolve().parent / "manifests" / "fam_aliases_m4.json"
    frag.write_text(json.dumps(out, indent=1, sort_keys=True) + chr(10), encoding="utf-8")
