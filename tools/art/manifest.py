"""Merge every family's fragment (tools/art/manifests/*.json) into game/assets/sprites/manifest.json (C8).

    python tools/art/manifest.py

The game looks a sheet up by its key, "<category>/<name>" without ".png". Each entry gives
frame [w, h], frames per row, rows (3 = down, side, up; the side row faces right), fps, loop,
and pivot [x, y] inside a frame (the feet for bodies).
"""

from __future__ import annotations

import json

from style import MANIFESTS, SPRITES


def merge() -> dict:
    out: dict[str, dict] = {}
    for frag in sorted(MANIFESTS.glob("*.json")):
        entries = json.loads(frag.read_text(encoding="utf-8"))
        for key, entry in entries.items():
            if key in out:
                raise ValueError(f"{key} is written by two families (second: {frag.name})")
            out[key] = entry
    missing = [k for k in out if not (SPRITES / f"{k}.png").exists()]
    if missing:
        raise FileNotFoundError(f"manifest lists files that do not exist: {missing[:5]}")
    doc = {"version": 1, "sheets": dict(sorted(out.items()))}
    (SPRITES / "manifest.json").write_text(json.dumps(doc, indent=1) + "\n", encoding="utf-8")
    return doc


if __name__ == "__main__":
    d = merge()
    print(f"manifest.json: {len(d['sheets'])} sheets")
