"""The Orc Overlord: the war camp's rarer hidden boss (Boss - The Orc Warchief). On one Bell in eight the Overlord
answers the drums instead of the Warchief: grade 4, two War Banners, heavier blows, and the camp flies a black banner
from the start.

    python tools/art/fam_overlord.py

He is the Warchief's rig and moves (fam_wardens.OrcWarchief) made a greater chief at a glance: taller and broader,
blackened iron over the chest and shoulders, a horned war-helm over the topknot, a black banner on a pole at his back
and a black War Banner, his kilt black, his skin a darker, older green. Writes boss/orc_overlord_<anim> through
bosskit.run_group (fragment tools/art/manifests/fam_overlord.json, contact sheet tools/art/sheets/boss_orc_overlord.png)
and tools/art/sheets/boss_orc_overlord_vs_warchief.png, the two chiefs side by side.
"""

from __future__ import annotations

import math
import sys
from contextlib import contextmanager
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import fam_wardens  # noqa: E402
import pixel  # noqa: E402
import style  # noqa: E402
from bosskit import B_ARM, B_HEAD, B_TORSO, MAT, Fr, Spec, add, lerp3, mul, run_group  # noqa: E402
from fam_wardens import OrcWarchief  # noqa: E402
from monsters import Mat  # noqa: E402
from sheet import Sheet  # noqa: E402
from style import BRICK, DEEP, EMBER, FLAME, INK, IRON, PINE, RIME, SLATE, STEEL, TAN  # noqa: E402

# blackened iron, black cloth, an older hide
BLACK_IRON = Mat([INK, DEEP, SLATE, IRON, RIME], 2, lit=0.5, mid=0.0, hi=0.92)
BLACK_CLOTH = Mat([INK, INK, DEEP, SLATE], 2, lit=0.62, mid=0.02, tex="cloth")
SKIN_OLD = Mat([INK, DEEP, PINE, style.GOBLIN], 2, lit=0.74, mid=0.16, tex="hide")
SKIN_OLD_D = Mat([INK, DEEP, PINE, style.GOBLIN], 1, lit=0.8, mid=0.0, tex="hide")


@contextmanager
def overlord_materials():
    """The Warchief's drawing reads its cloth and pauldron materials from bosskit.MAT by name and its skin from
    fam_wardens' module globals: swap them for the Overlord's while he is drawn."""
    saved = {k: MAT[k] for k in ("cloth_red", "steel")}
    skins = (fam_wardens.SKIN_O, fam_wardens.SKIN_O_D)
    MAT["cloth_red"], MAT["steel"] = BLACK_CLOTH, BLACK_IRON
    fam_wardens.SKIN_O, fam_wardens.SKIN_O_D = SKIN_OLD, SKIN_OLD_D
    try:
        yield
    finally:
        MAT.update(saved)
        fam_wardens.SKIN_O, fam_wardens.SKIN_O_D = skins


class OrcOverlord(OrcWarchief):
    id = "orc_overlord"
    title = "The Orc Overlord (floor 2, hidden: one Bell in eight)"
    home_name = "shale"
    # taller in the leg and the back, broader in the shoulder and the arm
    spec = Spec(hip=17.2, hip_u=5.8, thigh=9.8, shin=8.8, foot_u=6.8, chest_v=12.6, sh_v=17.8, sh_u=12.8,
                neck_v=19.8, head_v=4.0, upper=10.8, fore=10.4, r_thigh=5.4, r_knee=4.3, r_ankle=3.5,
                r_upper=5.4, r_elbow=4.6, r_wrist=3.7, r_hand=3.9, foot=(3.8, 1.9, 5.0),
                hoff=(0.0, -1.4, 4.2))

    def strip(self, anim: str, nrows: int) -> np.ndarray:
        with overlord_materials():
            return OrcWarchief.strip(self, anim, nrows)

    def draw(self, F: Fr):
        OrcWarchief.draw(self, F)
        P, sk = F.P, F.sk
        ph = P.get("ph", 0.0)
        # a blackened breastplate over the barrel chest, riveted, with a bronze boss
        n = F.tn((0, 0, 1))
        F.ell(BLACK_IRON, F.tp((0, 12.2, 1.6)), F.axes("t", 11.0, 6.2, 8.2), B_TORSO + 0.25)
        if F.sees(n, -0.2):
            F.sph("ivory", F.tp((0, 12.0, 9.2)), 1.8, B_TORSO + 0.3)
            for sx in (-1, 1):
                F.dot(RIME, F.tp((sx * 6.0, 15.0, 7.0)), B_TORSO + 0.3, n=n)
                F.dot(RIME, F.tp((sx * 7.4, 10.0, 6.4)), B_TORSO + 0.3, n=n)
        # the black banner on its pole at his back (the camp's colours), its cloth waving with the idle phase
        if P.get("banner") is None and P.get("axe") != "ground":
            foot = F.tp((-4.2, 4.0, -7.8))
            self.banner(F, (foot, F.tn((-0.08, 1.0, -0.25)), ph), pole=22.0)

    def head(self, F: Fr):
        OrcWarchief.head(self, F)
        P = F.P
        # a horned war-helm over the scalp and topknot: an iron cap, a brow band, two horns sweeping up and out
        F.ell(BLACK_IRON, F.hp((0, 3.6, -0.6)), F.axes("h", 5.8, 3.4, 5.6), B_HEAD + 0.22)
        F.ell(BLACK_IRON, F.hp((0, 2.2, 0.6)), F.axes("h", 6.0, 1.2, 5.4), B_HEAD + 0.24)
        for sx in (-1, 1):
            F.blade("ivory", F.hp((sx * 4.8, 3.6, 0.0)), F.hn((sx * 1.0, 0.7, -0.1)), 5.0, 1.7, B_HEAD + 0.26)
        F.blade(BLACK_IRON, F.hp((0, 6.6, -0.6)), F.hn((0, 1.0, -0.4)), 2.2, 1.3, B_HEAD + 0.27)  # the crest spike


def side_by_side() -> str:
    """The Warchief and the Overlord: idle, cleave and war_banner first frames at 2x and 1x."""
    import json
    man = json.loads((style.SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"]
    frag = json.loads((style.MANIFESTS / "fam_overlord.json").read_text(encoding="utf-8"))
    man.update(frag)
    sh = Sheet("boss_orc_overlord_vs_warchief", width=1800)
    for k in (2, 1):
        sh.title(f"the Orc Warchief (left of each pair) and the Orc Overlord, first frames at {k}x: idle, cleave, war_banner")
        for anim in ("idle", "cleave", "war_banner"):
            pair = []
            for b in ("orc_warchief", "orc_overlord"):
                e = man[f"boss/{b}_{anim}"]
                fw, fh = e["frame"]
                pair.append(pixel.load(style.SPRITES / f"boss/{b}_{anim}.png")[0:fh, 0:fw])
            sh.add(style.strip(pair), anim, k=k, bg=style.STEEL)
        sh.newline()
    return sh.save()


def build(only=None) -> None:
    run_group("fam_overlord", [OrcOverlord()], sheet_width=2200, k=2)
    print(side_by_side())


if __name__ == "__main__":
    build()
