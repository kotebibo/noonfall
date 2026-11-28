"""Every warden and lord side by side with a delver and two ordinary monsters, and their footprints.

    python tools/art/boss_lineup.py                 # tools/art/sheets/bosses_lineup.png
    python tools/art/boss_lineup.py --footprints    # also print the footprint table (markdown)
    python tools/art/boss_lineup.py --before REV    # the same sheet from the sprites at a git revision
                                                    # (tools/art/sheets/bosses_lineup_before.png)

Reads only the built sprites and game/assets/sprites/manifest.json (or both at REV), so it runs after
build_all. The footprint of a boss is measured on the first idle frame, facing down and facing right:

- feet: the width of the drawn pixels in the bottom 5% of the frame above the pivot row;
- body: the widest row of the lower half of the body (hips and legs, arms included where they hang
  there), facing down, and its length facing right; the height from the pivot row to the top;
- suggested radius: half the mean of the body width facing down and its length facing right, times
  0.69, so a circle on the floor sits just inside the drawn body (the old 64 px Hoarfang gives 16, the
  radius he has in game/data).
"""

from __future__ import annotations

import io
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))

import pixel  # noqa: E402
import style  # noqa: E402
from sheet import Sheet  # noqa: E402

WARDENS = ["hoarfang", "grusk", "ser_halrec", "duke_veyran", "the_foreman", "ferrun", "orc_warchief", "hael", "ocul", "likeness",
           "last_vigil"]
LORDS = ["morrowgrim", "old_hollowmaw", "vhal", "curator", "mute_sovereign", "leagueswallow", "nightfather", "dawnkeeper"]
REFS = ["delver/human_vanguard_idle", "monster/goblin_idle", "monster/yeti_idle"]
RADIUS_K = 0.69


class Source:
    """The sprites and manifest now, or at a git revision."""

    def __init__(self, rev: str | None = None):
        self.rev = rev
        self.man = json.loads(self._read("game/assets/sprites/manifest.json").decode("utf-8"))["sheets"]

    def _read(self, rel: str) -> bytes:
        if self.rev is None:
            return (ROOT / rel).read_bytes()
        return subprocess.run(["git", "show", f"{self.rev}:{rel}"], cwd=ROOT, capture_output=True, check=True).stdout

    def frame(self, key: str, row: int = 0, col: int = 0) -> tuple[np.ndarray, int]:
        m = self.man[key]
        fw, fh = m["frame"]
        img = np.array(Image.open(io.BytesIO(self._read(f"game/assets/sprites/{key}.png"))).convert("RGBA"))
        f = img[row * fh:(row + 1) * fh, col * fw:(col + 1) * fw].copy()
        a = f[..., 3]
        f[..., 3] = np.where((a == style.HAIR_ALPHA) | (a == style.CLOTH_ALPHA), 255, a)
        return f, int(m["pivot"][1])


def _drawn(f: np.ndarray) -> np.ndarray:
    """Drawn pixels: opaque, not the 40% shadow tone."""
    return f[..., 3] == 255


def footprint(src: Source, boss: str) -> dict:
    key = f"boss/{boss}_idle"
    down, py = src.frame(key, 0)
    side, _ = src.frame(key, 1) if src.man[key]["rows"] == 3 else (down, py)
    fh = down.shape[0]
    out = {"frame": src.man[key]["frame"]}
    m = _drawn(down)
    ys, xs = np.nonzero(m)
    top = ys.min()
    out["height"] = int(py - top + 1)
    band = max(3, int(round(fh * 0.05)))
    fe = m[max(0, py - band + 1):py + 1]
    cols = np.nonzero(fe.any(axis=0))[0]
    out["feet"] = int(cols.max() - cols.min() + 1) if len(cols) else 0
    mid = top + (py - top) // 2

    def widest(mm):
        w = 0
        for y in range(mid, py + 1):
            c = np.nonzero(mm[y])[0]
            if len(c):
                w = max(w, int(c.max() - c.min() + 1))
        return w
    out["body_w"] = widest(m)
    out["side_l"] = widest(_drawn(side))
    out["full_w"] = int(xs.max() - xs.min() + 1)
    out["radius"] = int(round(RADIUS_K * 0.5 * (out["body_w"] + out["side_l"]) / 2.0))
    return out


def lineup_sheet(src: Source, name: str) -> str:
    sh = Sheet(name, width=2600)
    refs = [src.frame(k) for k in REFS if k in src.man]
    for title, group in (("rift wardens", WARDENS), ("floor lords and the last bosses", LORDS)):
        sh.title(f"{title}: idle facing down beside a delver, a goblin and a yeti (pivots aligned, 1x and 2x)")
        items = list(refs)
        for b in group:
            if f"boss/{b}_idle" in src.man:
                items.append(src.frame(f"boss/{b}_idle"))
        import monsters
        sh.add(monsters.lineup(items, style.DEEP, k=1), None, k=1)
        sh.newline()
        half = (len(items) - len(refs) + 1) // 2
        for part in (items[:len(refs) + half], list(refs) + items[len(refs) + half:]):
            sh.add(monsters.lineup(part, style.DEEP, k=2), None, k=1)
            sh.newline()
    return sh.save()


def main(argv: list[str]) -> int:
    rev = None
    if "--before" in argv:
        rev = argv[argv.index("--before") + 1]
    src = Source(rev)
    print(lineup_sheet(src, "bosses_lineup" if rev is None else "bosses_lineup_before"))
    if "--footprints" in argv:
        data = json.loads((ROOT / "game/data/monsters.json").read_text(encoding="utf-8"))
        print("| boss | frame | feet w | body w (down) | body l (side) | height | suggested radius | radius in game/data |")
        print("|---|---|---|---|---|---|---|---|")
        for b in WARDENS + LORDS:
            if f"boss/{b}_idle" not in src.man:
                continue
            fp = footprint(src, b)
            now = data.get(b, {}).get("radius", "-")
            print(f"| {b} | {fp['frame'][0]} | {fp['feet']} | {fp['body_w']} | {fp['side_l']} | {fp['height']} | "
                  f"{fp['radius']} | {now} |")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
