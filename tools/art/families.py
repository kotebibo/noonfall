"""Writes game/assets/sprites/families.json: which monsters belong to which family and which
bosses are wardens or lords, read from the manifest fragments in tools/art/manifests/ (one per
family module) and, for the slice's monsters, from game/data/monsters.json's "family".

    python tools/art/families.py

The game's galleries page through it, and the web build groups its sprite packs by it. The same
command gives the same bytes every run.
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FRAGMENTS = ROOT / "tools/art/manifests"
OUT = ROOT / "game/assets/sprites/families.json"
DATA = ROOT / "game/data/monsters.json"

# Fragment file -> family name, where the file name is not the family's.
RENAME = {"fey": "fey", "scaled": "scaled", "monsters": None, "boss": None, "fam_pact": "beasts"}
BOSS_GROUPS = {"boss": "wardens", "fam_wardens": "wardens", "fam_lords": "lords", "fam_overlord": "wardens"}


def _ids(sheets: dict, category: str) -> list[str]:
    out = set()
    for key in sheets:
        if key.startswith(category + "/") and key.endswith("_idle"):
            out.add(key.split("/", 1)[1][: -len("_idle")])
    return sorted(out)


def build() -> dict:
    families: dict[str, list[str]] = {}
    bosses: dict[str, list[str]] = {"wardens": [], "lords": []}
    data = json.loads(DATA.read_text(encoding="utf-8")) if DATA.exists() else {}
    for path in sorted(FRAGMENTS.glob("*.json")):
        doc = json.loads(path.read_text(encoding="utf-8"))
        sheets = doc.get("sheets", doc)
        stem = path.stem
        for mid in _ids(sheets, "monster"):
            family = data.get(mid, {}).get("family") if stem == "monsters" else None
            if family is None:
                family = RENAME.get(stem, stem.removeprefix("fam_")) or "slice"
            families.setdefault(family, []).append(mid)
        group = BOSS_GROUPS.get(stem)
        if group:
            bosses[group].extend(_ids(sheets, "boss"))
    doc = {
        "about": "Monster families and bosses, from tools/art/manifests (python tools/art/families.py).",
        "families": {k: sorted(set(v)) for k, v in sorted(families.items())},
        "bosses": {k: sorted(set(v)) for k, v in sorted(bosses.items())},
    }
    OUT.write_text(json.dumps(doc, indent=1, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
    return doc


if __name__ == "__main__":
    d = build()
    print(f"{OUT.relative_to(ROOT)}: {sum(len(v) for v in d['families'].values())} monsters in "
          f"{len(d['families'])} families, {sum(len(v) for v in d['bosses'].values())} bosses")
