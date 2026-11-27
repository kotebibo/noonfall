"""Rebuild every sprite, the manifest and the contact sheets.

    python tools/art/build_all.py            # everything
    python tools/art/build_all.py delvers    # one family (its module name)

Each family is a module with build() that writes its sprites through style.Family,
its fragment in tools/art/manifests/ and its contact sheet in tools/art/sheets/.
The same command gives the same bytes every run.
"""

from __future__ import annotations

import importlib
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import manifest  # noqa: E402

# Order matters only where one family reads another's output: bake_delvers reads the layers.
FAMILIES = ["layers", "bake_delvers", "monsters", "boss", "tiles", "fx", "ui", "icons", "font"]


def main(names: list[str]) -> int:
    todo = names or FAMILIES
    for name in todo:
        if not (Path(__file__).resolve().parent / f"{name}.py").exists():
            print(f"skip {name}: not written yet")
            continue
        t = time.time()
        mod = importlib.import_module(name)
        mod.build()
        print(f"{name}: {time.time() - t:.1f} s")
    doc = manifest.merge()
    print(f"manifest.json: {len(doc['sheets'])} sheets")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
