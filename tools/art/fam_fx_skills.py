"""Effects of every essence active skill: cast, travel, impact, zone, overlay and marker strips.

    python tools/art/build_all.py fam_fx_skills

The drawing lives in tools/art/fxskills/ (kit.py: shape generators; specs.py: one line per skill).
Writes game/assets/sprites/fx/skill_<id>_<part>.png, the map game/assets/sprites/fx/map_skills.json and
one contact sheet per block of about 20 skills in tools/art/sheets/fx_skills_<n>.png.
"""

from __future__ import annotations

import json

import numpy as np

import pixel
import style
from fxskills import kit as K
from fxskills.specs import PAL_EXTRA, SPECS
from sheet import BG_SNOW, Sheet
from style import SPRITES, Family

OUT = SPRITES / "fx"
BLOCK_TITLES = {1: "Block 1: grades 9 to 7 (bands I and II)", 2: "Block 2: grades 6 and 5",
                3: "Block 3: grade 4 and part of grade 3", 4: "Block 4: grade 3",
                5: "Block 5: grades 2 and 1, wardens, floor lords"}
PART_ORDER = ["cast", "travel", "impact", "zone", "overlay", "marker"]


def palette(name):
    return K.PAL.get(name) or PAL_EXTRA[name]


def strip_of(part: K.Part):
    return style.strip(part.frames)


def build(only_block: int | None = None) -> dict:
    fam = Family("fx_skills")
    map_: dict = {}
    sheets: dict[int, list] = {}
    n_files = n_frames = 0
    for block, sid, pname, parts, meta in SPECS:
        if only_block and block != only_block:
            continue
        pal = palette(pname)
        seed = K.seed_of(sid)
        entry: dict = {}
        anchors: dict = {}
        shown: list = []
        rotate = False
        for part, (anchor, builder) in parts.items():
            if isinstance(builder, tuple) and builder[0] == "reuse":
                if part == "all":
                    entry["reuse"] = builder[1]
                else:
                    entry[part] = builder[1]
                    anchors[part] = anchor
                shown.append((part, builder[1], pixel.load(SPRITES / (builder[1] + ".png"))))
                continue
            made = builder(pal, seed)
            if part == "wall":
                made_parts = {"impact": made[0], "zone": made[1]}
            else:
                made_parts = {part: made}
            for pn, mp in made_parts.items():
                fw, fh = mp.frames[0].shape[1], mp.frames[0].shape[0]
                img = style.strip(mp.frames)
                key = f"skill_{sid}_{pn}"
                extra = {k: v for k, v in mp.meta.items() if isinstance(v, (int, str, bool))}
                if mp.meta.get("faces"):
                    rotate = True
                fam.sheet(img, "fx", key, (fw, fh), len(mp.frames), fps=mp.fps, loop=mp.loop,
                          pivot=(int(mp.pivot[0]), int(mp.pivot[1])), extra=extra or None)
                entry[pn] = f"fx/{key}"
                anchors[pn] = anchor
                for k, v in extra.items():
                    if k in ("radius_px", "length_px", "cone_deg", "arc_deg"):
                        entry[k] = max(entry.get(k, 0), v)
                n_files += 1
                n_frames += len(mp.frames)
                shown.append((pn, key, img))
        if "reuse" not in entry:
            entry["anchor"] = anchors.get("impact") or anchors.get("zone") or next(iter(anchors.values()), "caster")
            entry["anchors"] = anchors
            entry["rotate"] = rotate
        entry["tint"] = meta.get("tint")
        map_[f"skill:{sid}"] = entry
        sheets.setdefault(block, []).append((sid, shown))
    path = OUT / "map_skills.json"
    OUT.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(map_, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    fam.write()
    files = [make_sheet(b, items) for b, items in sorted(sheets.items())]
    print(f"fx_skills: {len(map_)} skills, {n_files} strips, {n_frames} frames; map {path}")
    for f in files:
        print(f)
    return {"files": files}


def make_sheet(block, items) -> str:
    sh = Sheet(f"fx_skills_{block}", width=1500)
    sh.title(BLOCK_TITLES.get(block, f"Block {block}"))
    for sid, shown in items:
        icon = SPRITES / "icons" / f"{sid}.png"
        sh.newline()
        if icon.exists():
            sh.add(pixel.load(icon), sid, k=3, bg=style.SLATE)
        else:
            sh.add(np.zeros((16, 16, 4), np.uint8), sid, k=3, bg=style.SLATE)
        for pn, _, img in shown:
            k = 2 if img.shape[1] <= 150 and img.shape[0] <= 80 else 1
            sh.add(img, pn, k=k, bg=style.DEEP, gap=6)
        for pn, _, img in shown:
            k = 2 if img.shape[1] <= 150 and img.shape[0] <= 80 else 1
            sh.add(img, None, k=k, bg=BG_SNOW, gap=6)
    return sh.save()


if __name__ == "__main__":
    build()
