"""Milestone-4 icons, 16x16: Stele offerings, lord trophies and crafting materials, the warden and floor-lord
essences and their skills, the band-I bosses for the codex and the lords' schedule, the new statuses, the marks and
rites, and the race mechanics of the Barbarians, Beastfolk and Dragonkin.

The drawing lives in tools/art/iconset/m4_*.py and uses iconset.kit like the full set, but registers under its own
group names (m4_*), so tools/art/fam_icons_full.py and its manifest fragment are unchanged. The full set is loaded
first only so that kit.add refuses an id it already has. Each icon is game/assets/sprites/icons/<id>.png, listed in
the manifest fragment tools/art/manifests/fam_icons_m4.json as icons/<id>, with the same entry form as the rest.

    python tools/art/fam_icons_m4.py
"""

from __future__ import annotations

import importlib
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import fam_icons_full  # noqa: E402
import icons as slice_icons  # noqa: E402
import pixel  # noqa: E402
from iconset import kit  # noqa: E402
from pixel import canvas  # noqa: E402
from sheet import Sheet  # noqa: E402
from style import DEEP, MANIFESTS, SLATE, SPRITES, Family  # noqa: E402

MODULES = ["m4_items", "m4_essences", "m4_bosses", "m4_status", "m4_races"]
# group: (sheet suffix, title, existing icons of the same kind shown beside the new ones at 1x)
GROUPS = {
    "m4_items": ("items", "Stele offerings, lord trophies, the writ and materials by grade",
                 ["noonshard", "shard", "riftkey", "relic_3", "relic_4471", "essence_phial"]),
    "m4_essences": ("essences", "Warden and floor-lord essences and their skills",
                    ["hoarfang", "vampire", "ossuary_knight", "ramhorn", "brine", "discord", "snowveil", "winter_howl"]),
    "m4_bosses": ("bosses", "Bosses for the codex and the lords' schedule",
                  ["hoarfang", "hael", "vampire", "orc_warchief", "race_barbarian"]),
    "m4_status": ("status", "Status effects",
                  ["status_chill", "status_curse", "status_fear", "status_stun", "status_bleeding", "status_frozen"]),
    "m4_marks": ("marks", "Marks and rites",
                 ["relic_137", "mark_quarry", "status_curse", "relic_3", "draught_soul"]),
    "m4_barbarians": ("barbarians", "Barbarians: ancestor-marks, branches and the Last Gift",
                      ["race_barbarian", "vanguard", "status_bleeding", "roll_essence"]),
    "m4_beastfolk": ("beastfolk", "Beastfolk: clans, clan senses and pacts",
                     ["race_beastfolk", "rimefox", "razorhound", "winter_howl", "soft_step"]),
    "m4_dragonkin": ("dragonkin", "Dragonkin: heart sets, the Old Tongue and Dread Presence",
                     ["race_dragonkin", "drake", "status_fear", "relic_3"]),
}
FRAGMENT = "fam_icons_m4"
DELVER = SPRITES / "delver" / "human_vanguard_idle.png"


def load() -> None:
    """The full set first (so a clash raises in kit.add), then ours."""
    fam_icons_full.load()
    before = set(kit.MAKERS)
    for m in MODULES:
        importlib.import_module(f"iconset.{m}")
    ours = [n for g in GROUPS for n in kit.GROUPS.get(g, [])]
    clash = [n for n in ours if n in slice_icons.ICONS or n not in set(kit.MAKERS) - before]
    if clash:
        raise ValueError(f"icon ids already taken: {clash}")
    # an id already on disk must be one this family wrote before
    old = MANIFESTS / f"{FRAGMENT}.json"
    mine = {k.split("/", 1)[1] for k in json.loads(old.read_text(encoding="utf-8"))} if old.exists() else set()
    taken = [n for n in ours if (SPRITES / "icons" / f"{n}.png").exists() and n not in mine]
    if taken:
        raise ValueError(f"icons on disk that another family wrote: {taken}")


def make() -> dict[str, np.ndarray]:
    out = {}
    for g in GROUPS:
        for n in kit.GROUPS.get(g, []):
            img = kit.MAKERS[n]()
            if img.shape != (16, 16, 4):
                raise ValueError(f"{n}: {img.shape}")
            out[n] = img
    return out


def lineup(icons: list[np.ndarray], refs: list[np.ndarray], bg) -> np.ndarray:
    """At 1x on one background: the delver, the existing icons of the kind, a gap, then the new ones."""
    delver = pixel.load(DELVER)[0:32, 0:32]
    gap = 3
    w = 4 + 32 + 8 + len(refs) * (16 + gap) + 10 + len(icons) * (16 + gap) + 4
    img = canvas(w, 40, bg)
    pixel.blend(img, delver, 4, 4)
    x = 4 + 32 + 8
    for r in refs:
        pixel.blend(img, r, x, 16)
        x += 16 + gap
    x += 4
    pixel.rect(img, x, 10, x + 1, 36, DEEP if tuple(bg) == tuple(SLATE) else SLATE)
    x += 6
    for i in icons:
        pixel.blend(img, i, x, 16)
        x += 16 + gap
    return img


def sheet_for(group: str, icons: dict[str, np.ndarray]) -> str:
    suffix, title, ref_names = GROUPS[group]
    names = kit.GROUPS[group]
    refs = [pixel.load(SPRITES / "icons" / f"{n}.png") for n in ref_names]
    s = Sheet(f"icons_m4_{suffix}", width=1400)
    s.title(title)
    for n in names:
        s.add(icons[n], n, k=4, gap=8)
    s.newline()
    s.title("at 1x beside a delver and existing icons (left of the bar), then 2x")
    row = [icons[n] for n in names]
    s.add(lineup(row, refs, DEEP), None, k=1, gap=8)
    s.newline()
    s.add(lineup(row, refs, SLATE), None, k=1, gap=8)
    s.newline()
    s.add(lineup(row, refs, DEEP), None, k=2, gap=8)
    s.newline()
    return s.save()


def build(only: list[str] | None = None) -> dict:
    load()
    icons = make()
    fam = Family(FRAGMENT)
    for k, img in icons.items():
        fam.single(img, "icons", k, pivot=(8, 8))
    fam.write()
    files = [sheet_for(g, icons) for g in GROUPS if g in kit.GROUPS and (not only or GROUPS[g][0] in only)]
    return {"files": files, "count": len(icons)}


if __name__ == "__main__":
    print(build(sys.argv[1:] or None))
