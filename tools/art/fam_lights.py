"""Light sources of the dark floors (T-149): a wall torch and a wall brazier with animated flames, and
the light map of every effect strip.

    python tools/art/build_all.py fam_lights

Output (game/assets/sprites/):
    tiles/wall_torch.png       6 frames of 16x24: a torch in an iron ring on a wall face, its flame in flicker
    tiles/wall_brazier.png     6 frames of 16x24: an iron fire basket hung from a wall face on a bracket
    fx/lights.json             strip key -> {colour, power, radius}: the light an effect strip gives while it
                               plays (warm for fire and sparks, cold for frost), measured from its pixels

Both wall pieces are drawn for the three-quarter view: the frame's bottom row is the foot of the wall face
(pivot 8, 23), so the iron sits on the face's 16 rows and the flame rises over the wall top above it.
Their light (the manifest's "light") is centred on the floor just in front of the face, so it pools where
the delvers walk and lights the face, not the wall tops behind. They
are decoration: the renderer places them on the walls of lit rooms from the floor's layout and never on
walkable floor, and their light changes no result (Light and Hunger: distance only, the sim's lights).

The light map is art, not code: a strip lights when enough of its pixels are fire (Ember, Flame, Lantern)
or cold (Frost, Ice, Rime) colours; dust, blood, blades and shadows give none. Contact sheet:
tools/art/sheets/fam_lights.png (the pieces on a cave wall beside a delver, and the brightest effect lights).
"""

from __future__ import annotations

import json
import math

import numpy as np

import pixel
import style
from pixel import blend, canvas, outline, scale
from sheet import Sheet
from style import (BARK, BRICK, DEEP, EMBER, FLAME, FROST, ICE, INK, IRON, LANTERN, LEATHER, MAROON, RIME, SLATE,
                   SOUL_LIGHT, STEEL, VENOM, WHITE, SPRITES)
from tilekit import flame_rgba

FRAMES = 6
W, H = 16, 24


def _flame(frame: int, width: float, height: int, sway_seed: int) -> np.ndarray:
    """A flame strip `height` rows tall whose bottom row is its base; six frames loop."""
    f = flame_rgba(W, height, (frame + sway_seed) % FRAMES, FRAMES, width)
    return f


def _spark(img: np.ndarray, frame: int, x0: int, top: int) -> None:
    """One rising ember over the flame on some frames (a pixel, never a cloud)."""
    path = {1: (x0 + 2, top - 1), 2: (x0 + 3, top - 3), 4: (x0 - 2, top - 2), 5: (x0 - 3, top - 4)}
    if frame in path:
        x, y = path[frame]
        if 0 <= y < H and 0 <= x < W and img[y, x, 3] == 0:
            img[y, x] = LANTERN if frame in (1, 4) else FLAME


def torch_frame(frame: int) -> np.ndarray:
    img = canvas(W, H)
    # The ring's backplate on the face (rows 15-20), lit from the top-left.
    img[15:21, 6:10] = SLATE
    img[15, 6:10] = IRON
    img[15:21, 6] = IRON
    img[16, 7] = RIME
    img[19, 8] = DEEP
    img[20, 6:10] = DEEP
    # The shaft: wood, its left side catching the flame.
    img[10:19, 7] = LEATHER
    img[10:19, 8] = BARK
    # The ring round the shaft.
    img[14, 5:11] = IRON
    img[14, 5] = RIME
    img[14, 10] = SLATE
    # The pitch-soaked head.
    img[8:11, 6:10] = BRICK
    img[8, 6:10] = EMBER
    img[10, 6:10] = MAROON
    img[9, 6] = EMBER
    img = outline(img, INK)
    # The flame stands on the head (base row 8), 9 rows tall.
    lay = canvas(W, H)
    lay[0:9, :] = _flame(frame, 2.8, 9, 0)
    lay = outline(lay, INK)
    img = style.stamp(img, lay)
    # Its hot core where it meets the pitch.
    img[8, 7:9] = LANTERN
    _spark(img, frame, 8, 1)
    return img


def brazier_frame(frame: int) -> np.ndarray:
    img = canvas(W, H)
    # The bracket: a plate on the face and an arm out to the basket's foot.
    img[17:22, 7:9] = SLATE
    img[17, 7:9] = IRON
    img[21, 7:9] = DEEP
    img[16, 6:10] = IRON
    img[16, 6] = RIME
    # The basket: iron bars round a bed of coals, wider at the mouth.
    for y in range(10, 16):
        half = 6 - (y - 10) // 2
        x0, x1 = 8 - half, 8 + half
        img[y, x0:x1] = DEEP
        for x in range(x0, x1):
            if (x - x0) % 3 == 0:
                img[y, x] = IRON if x < 8 else SLATE
    img[10, 2:14] = IRON
    img[10, 2] = RIME
    img[10, 13] = SLATE
    img[15, 5:11] = SLATE
    # Coals glowing between the bars.
    for (x, y) in [(4, 11), (6, 12), (10, 11), (9, 13), (7, 11), (11, 12)]:
        img[y, x] = EMBER if (x + y + frame) % 3 else FLAME
    img = outline(img, INK)
    # A wide flame over the coals (base row 10), 10 rows tall, a little behind the rim.
    lay = canvas(W, H)
    lay[0:10, :] = _flame(frame, 4.0, 10, 3)
    lay = outline(lay, INK)
    over = style.stamp(lay.copy(), img)          # the rim stays in front of the flame's foot
    over[10, 3:13] = img[10, 3:13]
    over[9, 5:11] = LANTERN
    _spark(over, frame, 8, 0)
    return over


def torch_strip() -> np.ndarray:
    return style.strip([torch_frame(f) for f in range(FRAMES)])


def brazier_strip() -> np.ndarray:
    return style.strip([brazier_frame(f) for f in range(FRAMES)])


# ---------------------------------------------------------------- the light of effect strips
# Each light colour, the palette colours that make it (weight) and the one that must be present: Ice and Rime are
# the highlights of steel, snow and steam as often as of frost, so a cold light needs Frost itself.
KINDS = [
    ("flame", {EMBER[:3]: 0.5, FLAME[:3]: 1.0, LANTERN[:3]: 0.6}, FLAME[:3]),
    ("lantern", {LANTERN[:3]: 1.0, WHITE[:3]: 0.25, FLAME[:3]: 0.3}, LANTERN[:3]),
    ("frost", {FROST[:3]: 1.0, ICE[:3]: 0.2, RIME[:3]: 0.2}, FROST[:3]),
    ("soul_light", {SOUL_LIGHT[:3]: 0.8}, SOUL_LIGHT[:3]),
    ("venom", {VENOM[:3]: 0.6}, VENOM[:3]),
]
MIN_GLOW_PX = 14          # a frame needs this many glowing pixels (weighted) on average to light
MIN_KEY_PX = 6            # and this many of the light's own colour
# Strips named for the cold may light cold from Ice and Rime alone (the frost family often has no Frost pixel).
COLD_WORDS = ("frost", "ice", "cold", "chill", "rime", "glacier", "snow", "freez", "frozen", "blizzard", "hoar", "winter", "sleet")
SKIP = ("dust", "blood", "shadow", "smoke", "puff", "mark", "trail_dark", "crack", "rubble", "web", "bone")


def effect_lights() -> dict:
    """strip key -> {colour, power, radius}: the light an effect strip gives while it plays."""
    sheets = json.loads((SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"]
    out = {}
    for key in sorted(sheets):
        if not key.startswith("fx/") or any(s in key for s in SKIP):
            continue
        path = SPRITES / f"{key}.png"
        if not path.exists():
            continue
        img = pixel.load(path)
        e = sheets[key]
        frames = max(1, int(e["frames"]) * int(e.get("rows", 1)))
        opaque = img[..., 3] > 0
        rgb = img[..., :3]
        count = {}
        for _, table, _key in KINDS:
            for col in table:
                if col not in count:
                    count[col] = float((opaque & np.all(rgb == np.array(col, np.uint8), axis=-1)).sum()) / frames
        best, best_w = "", 0.0
        cold_named = any(w in key for w in COLD_WORDS)
        for name, table, key_col in KINDS:
            if name == "frost" and cold_named:
                table = {FROST[:3]: 1.0, ICE[:3]: 0.5, RIME[:3]: 0.5}
                if count[FROST[:3]] + count[ICE[:3]] + count[RIME[:3]] < MIN_KEY_PX:
                    continue
            elif count[key_col] < MIN_KEY_PX:
                continue
            w = sum(k * count[col] for col, k in table.items())
            if w > best_w:
                best, best_w = name, w
        if best_w < MIN_GLOW_PX:
            continue
        # A fuller strip lights farther and brighter; a small spark is a small light.
        radius = int(round(min(96.0, max(24.0, math.sqrt(best_w) * 6.0)) / 4.0) * 4)
        power = round(min(0.9, 0.3 + best_w / 300.0), 2)
        out[key] = {"colour": best, "power": power, "radius": radius}
    return out


# ---------------------------------------------------------------- build
def build() -> None:
    fam = style.Family("fam_lights")
    (SPRITES / "tiles").mkdir(parents=True, exist_ok=True)
    note = "wall decoration of a lit room: pivot is the foot of the wall face; loops while shown; lights 80 px (torch) and 104 px (brazier)"
    fam.sheet(torch_strip(), "tiles", "wall_torch", (W, H), FRAMES, fps=8, loop=True, pivot=(8, 23),
              extra={"note": note, "light": {"colour": "flame", "radius": 80, "power": 0.8, "at": [8, 30]}})
    fam.sheet(brazier_strip(), "tiles", "wall_brazier", (W, H), FRAMES, fps=8, loop=True, pivot=(8, 23),
              extra={"note": note, "light": {"colour": "flame", "radius": 104, "power": 0.9, "at": [8, 30]}})
    fam.write()
    # The effect light map reads the merged manifest: merge first so this family's sheets are in it.
    import manifest
    manifest.merge()
    lights = effect_lights()
    doc = {"about": "The light each effect strip gives while it plays (tools/art/fam_lights.py, T-149): colour is a "
                    "palette name, radius in world pixels, power 0 to 1. Presentation only.",
           "lights": lights}
    (SPRITES / "fx" / "lights.json").write_text(json.dumps(doc, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    contact_sheet(lights)


def _atlas_cell(atlas: np.ndarray, cells: dict, name: str) -> np.ndarray:
    c, r = cells[name]
    return atlas[r * 16:(r + 1) * 16, c * 16:(c + 1) * 16].copy()


def _wall_scene(frame: int, dark: bool) -> np.ndarray:
    """A strip of cave wall with a torch and a brazier on its face and a delver standing before it."""
    sheets = json.loads((SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"]
    atlas = pixel.load(SPRITES / "tiles" / "lantern_caves_atlas.png")
    cells = sheets["tiles/lantern_caves_atlas"]["cells"]
    cols, rows = 9, 5
    img = canvas(cols * 16, rows * 16, INK)
    for x in range(cols):
        blend(img, _atlas_cell(atlas, cells, ["wall_top_0", "wall_top_1", "wall_top_2"][x % 3]), x * 16, 0)
        blend(img, _atlas_cell(atlas, cells, ["wall_face_0", "wall_face_1", "wall_face_0", "wall_face_crack"][x % 4]), x * 16, 16)
        for y in range(2, rows):
            blend(img, _atlas_cell(atlas, cells, "floor_0" if (x + y) % 3 else "floor_1"), x * 16, y * 16)
        blend(img, _atlas_cell(atlas, cells, "floor_shadow_s"), x * 16, 32)
    foot = 32                               # the face's foot: the first floor row
    blend(img, torch_frame(frame), 1 * 16, foot - H)
    blend(img, brazier_frame(frame), 4 * 16, foot - H)
    blend(img, torch_frame((frame + 3) % FRAMES), 7 * 16, foot - H)
    delver = pixel.load(SPRITES / "delver" / "human_vanguard_idle.png")[0:32, 0:32]
    blend(img, delver, 5 * 16 + 4, 3 * 16 - 8)
    if dark:
        # How it reads at 80% dark with the flames above the dark (the renderer's order).
        base = img.astype(np.float32)
        ink = np.array(INK[:3], np.float32)
        base[..., :3] = base[..., :3] * 0.2 + ink * 0.8
        out = base.astype(np.uint8)
        for (fx_, kind) in [(1, "t"), (4, "b"), (7, "t")]:
            piece = torch_frame(frame) if kind == "t" else brazier_frame(frame)
            blend(out, piece, fx_ * 16, foot - H)
        blend(out, delver, 5 * 16 + 4, 3 * 16 - 8)
        return out
    return img


def contact_sheet(lights: dict) -> None:
    sh = Sheet("fam_lights", width=1400)
    sh.title("Wall torch and wall brazier, 6 frames, 6x")
    sh.add(torch_strip(), "wall_torch", k=6, bg=SLATE)
    sh.newline()
    sh.add(brazier_strip(), "wall_brazier", k=6, bg=SLATE)
    sh.title("On a Lantern Caves wall beside a delver, 4x: lit and at 80% dark (flames above the dark)")
    sh.add(_wall_scene(0, False), "lit", k=4)
    sh.add(_wall_scene(2, True), "80% dark", k=4)
    sh.title(f"Effect lights: {len(lights)} strips light (colour, radius); the twelve strongest")
    top = sorted(lights.items(), key=lambda kv: (-kv[1]["power"] * kv[1]["radius"], kv[0]))[:12]
    for key, li in top:
        img = pixel.load(SPRITES / f"{key}.png")
        sheets = json.loads((SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"]
        fw, fh = sheets[key]["frame"]
        sh.add(img[0:fh, 0:fw * min(3, int(sheets[key]["frames"]))], f"{key[3:][:18]} {li['colour']} {li['radius']}", k=2)
    sh.save()


if __name__ == "__main__":
    build()
