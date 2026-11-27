"""Bake the delver layers into the game's race and class sheets and portraits.

    python tools/art/build_all.py layers bake_delvers

Reads tools/art/layers/ (written by layers.py) and writes, through style.Family("delvers"):

    game/assets/sprites/delver/<race>_<class>_<animation>.png   126 sheets, 32x32 frames
    game/assets/sprites/ui/portrait_<race>_<class>.png           18 portraits, 64x64, opaque
    game/assets/sprites/delver/looks.json                        look palettes for the shader
    tools/art/manifests/delvers.json                             manifest fragment
    tools/art/sheets/delvers.png, portraits.png                  contact sheets

Each frame is composed from the body, the race's head (placed so its neck point lands on the body
frame's head anchor) and the class's gear, in the order body, worn gear, head, held gear for the down
and side rows and held gear, body, worn gear, head for the up row (see layers.py). The race's skin
ramp replaces the Human key. Hair pixels keep alpha 254 and cloth pixels alpha 253 in the sheets; the
game swaps them per look using looks.json. Portraits are baked at look 0 with alpha 255 everywhere.
"""

from __future__ import annotations

import json

import numpy as np

import pixel
import style
from layers import ANIMS, CLASSES, LAYERS, PIVOT, A_CLOTH, A_HAIR, A_PLAIN, A_SKIN, UNWORN, WORN

F = 32
FPS = {"idle": 3, "walk": 8, "attack": 12, "heavy": 10, "roll": 12, "cast": 8, "death": 8}
LOOP = {"idle": True, "walk": True, "attack": False, "heavy": False, "roll": False, "cast": False, "death": False}
HUMAN = style.RACE_SKIN["human"]

# Portrait backdrops by class: a stone arch lit from the top-left, in the class's colour family.
BACKDROP = {
    "vanguard": (style.DEEP, style.SLATE, style.STEEL),
    "striker": (style.DEEP, style.MAROON, style.BRICK),
    "ranger": (style.DEEP, style.PINE, style.GOBLIN),
    "mender": (style.DEEP, style.ICE, style.RIME),
    "caster": (style.DEEP, style.SOUL_DARK, style.SOUL_LIGHT),
}


def load(name: str) -> np.ndarray:
    return pixel.load(LAYERS / f"{name}.png")


def manifest() -> dict:
    return json.loads((LAYERS / "manifest.json").read_text(encoding="utf-8"))


def swap_skin(img: np.ndarray, race: str) -> np.ndarray:
    """Skin-key pixels take the race's ramp; their alpha becomes plain."""
    out = img.copy()
    a = out[..., 3]
    skin = a == A_SKIN
    target = style.RACE_SKIN[race]
    # masks from the original pixels, so a swap never feeds the next (Elf: Leather->Tan, Tan->Fair...)
    masks = [skin & np.all(img[..., :3] == np.array(src[:3]), axis=-1) for src in HUMAN]
    for m, dst in zip(masks, target):
        out[m, :3] = dst[:3]
    rest = skin & ~np.any([np.all(img[..., :3] == np.array(c[:3]), axis=-1) for c in HUMAN], axis=0)
    if rest.any():
        raise ValueError("skin-keyed pixel outside the Human ramp")
    a[skin] = A_PLAIN
    return out


def split_gear(cell: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """(held, worn) with plain alpha codes."""
    a = cell[..., 3]
    worn_m = np.isin(a, list(WORN.values()))
    held = cell.copy()
    held[worn_m] = 0
    worn = pixel.canvas(cell.shape[1], cell.shape[0])
    worn[worn_m] = cell[worn_m]
    wa = worn[..., 3]
    for code, plain in UNWORN.items():
        wa[cell[..., 3] == code] = plain
    return held, worn


def place_head(head_strip: np.ndarray, frame: int, anchor: list, neck: list) -> np.ndarray:
    cell = head_strip[:, frame * F:(frame + 1) * F]
    out = pixel.canvas(F, F)
    style.stamp(out, cell, anchor[0] - neck[0], anchor[1] - neck[1])
    return out


def compose_cell(body: np.ndarray, head: np.ndarray, gear: np.ndarray, view: str, race: str) -> np.ndarray:
    held, worn = split_gear(gear)
    order = [held, body, worn, head] if view == "up" else [body, worn, head, held]
    out = pixel.canvas(F, F)
    for layer in order:
        style.stamp(out, swap_skin(layer, race))
    a = out[..., 3]
    a[(a > 0) & (a != A_HAIR) & (a != A_CLOTH)] = A_PLAIN
    return out


def bake_sheet(race: str, cls: str, anim: str, man: dict, cache: dict, report: list | None = None) -> np.ndarray:
    meta = man["body"][anim]
    body = cache[f"body_{anim}"]
    gear = cache[f"gear_{cls}_{anim}"]
    heads = cache[f"head_{race}"]
    rows = []
    for r, view in enumerate(meta["rows"]):
        cells = []
        for f in range(meta["frames"]):
            sl = (slice(r * F, (r + 1) * F), slice(f * F, (f + 1) * F))
            info = meta["cells"][r][f]
            head = place_head(heads, info["head_frame"], info["head"], man["head_neck"][info["head_frame"]])
            if report is not None and view != "up" and info["head_frame"] in (0, 1):
                held, _ = split_gear(gear[sl])
                # the face: skin inside the face block (down) or in front of the ear (side)
                ax = info["head"][0] - man["head_neck"][info["head_frame"]][0]
                ay = info["head"][1] - man["head_neck"][info["head_frame"]][1]
                xs = np.arange(F)[None, :] - ax
                ys = np.arange(F)[:, None] - ay
                region = ((xs >= 10) & (xs <= 21)) if info["head_frame"] == 0 else (xs >= 16)
                region = region & (ys >= 12)          # below the ears and horns
                covered = int(((held[..., 3] > 0) & (head[..., 3] == A_SKIN) & region).sum())
                if covered > 1:
                    report.append(f"{race}_{cls}_{anim} {view} frame {f}: {covered} face pixels under gear")
            cells.append(compose_cell(body[sl], head, gear[sl], view, race))
        rows.append(style.strip(cells))
    return style.rows(rows)


# ---------------------------------------------------------------------------------- looks

def look_map(look: int) -> dict:
    base, cur = style.LOOKS[0], style.LOOKS[look]
    return {"hair": list(zip(base["hair"], cur["hair"])), "cloth": list(zip(base["cloth"], cur["cloth"]))}


def apply_look(img: np.ndarray, look: int) -> np.ndarray:
    """Preview of the game's look shader: recolour the keyed pixels and make them opaque."""
    out = img.copy()
    mp = look_map(look)
    for key, alpha in (("hair", A_HAIR), ("cloth", A_CLOTH)):
        m = out[..., 3] == alpha
        src = img.copy()
        for frm, to in mp[key]:
            hit = m & np.all(src[..., :3] == np.array(frm[:3]), axis=-1)
            out[hit, :3] = to[:3]
        out[m, 3] = 255
    return out


def looks_json() -> dict:
    def rgb(c):
        return [int(c[0]), int(c[1]), int(c[2])]

    def hexs(c):
        return "#%02x%02x%02x" % tuple(int(v) for v in c[:3])

    looks = []
    for i, lk in enumerate(style.LOOKS):
        mp = look_map(i)
        looks.append({
            "look": i,
            "name": lk["name"],
            "hair": [{"from": rgb(a), "to": rgb(b), "from_hex": hexs(a), "to_hex": hexs(b)} for a, b in mp["hair"]],
            "cloth": [{"from": rgb(a), "to": rgb(b), "from_hex": hexs(a), "to_hex": hexs(b)} for a, b in mp["cloth"]],
        })
    return {
        "about": "Delver sheets are baked at look 0. Pixels with alpha 254 are hair and pixels with alpha 253 "
                 "are cloth. Each keyed pixel's colour is exactly one 'from' colour of its key (shadow, then "
                 "light); draw it with that entry's 'to' colour, opaque. Match against the baked colour, never "
                 "against an already swapped one. Every other pixel is drawn as is.",
        "hair_alpha": A_HAIR,
        "cloth_alpha": A_CLOTH,
        "looks": looks,
    }


# ---------------------------------------------------------------------------------- portraits

def backdrop(cls: str) -> np.ndarray:
    dark, mid, light = BACKDROP[cls]
    img = pixel.canvas(64, 64, style.INK)
    # an arch of dressed stone behind the bust: banded, lit from the top-left, no gradients
    yy, xx = np.mgrid[0:64, 0:64]
    inside = ((xx - 31.5) ** 2 / 27.5 ** 2 + (yy - 40) ** 2 / 34 ** 2) <= 1.0
    img[inside] = dark
    ring = ((xx - 31.5) ** 2 / 24 ** 2 + (yy - 40) ** 2 / 30 ** 2) <= 1.0
    img[ring] = mid
    glow = ((xx - 27) ** 2 / 15 ** 2 + (yy - 26) ** 2 / 17 ** 2) <= 1.0
    img[glow & ring] = light
    # floor line and frame
    img[60:64, :] = style.INK
    img[0, :] = img[-1, :] = img[:, 0] = img[:, -1] = style.INK
    return img


def portrait(race: str, cls: str) -> np.ndarray:
    img = backdrop(cls)
    head = swap_skin(load(f"bust_{race}"), race)
    gear = load(f"bust_gear_{cls}")
    held, worn = split_gear(gear)
    for layer in (worn, head, held):
        style.stamp(img, swap_skin(layer, race))
    img[..., 3] = 255
    return img


# ---------------------------------------------------------------------------------- build

def build() -> None:
    man = manifest()
    cache: dict[str, np.ndarray] = {}
    for anim, _ in ANIMS:
        cache[f"body_{anim}"] = load(f"body_{anim}")
        for cls in CLASSES:
            cache[f"gear_{cls}_{anim}"] = load(f"gear_{cls}_{anim}")
    for race in style.RACES:
        cache[f"head_{race}"] = load(f"head_{race}")

    fam = style.Family("delvers")
    baked: dict[tuple, np.ndarray] = {}
    report: list[str] = []
    for race in style.RACES:
        for cls in CLASSES:
            for anim, n in ANIMS:
                img = bake_sheet(race, cls, anim, man, cache, report)
                for name in style.RESERVED:
                    c = style.PALETTE[name]
                    if np.any(np.all(img[..., :3] == np.array(c[:3]), axis=-1) & (img[..., 3] > 0)):
                        raise ValueError(f"{race}_{cls}_{anim} uses the reserved colour {name}")
                baked[(race, cls, anim)] = img
                fam.sheet(img, "delver", f"{race}_{cls}_{anim}", (F, F), n, rows=len(man["body"][anim]["rows"]),
                          fps=FPS[anim], loop=LOOP[anim], pivot=PIVOT, allow_keys=True,
                          extra={"looks": "delver/looks.json"})
            fam.single(portrait(race, cls), "ui", f"portrait_{race}_{cls}")
    fam.write()
    for line in report:
        print("face check:", line)
    (style.SPRITES / "delver").mkdir(parents=True, exist_ok=True)
    (style.SPRITES / "delver" / "looks.json").write_text(json.dumps(looks_json(), indent=1) + "\n", encoding="utf-8")
    contact_sheets(baked)


def _bg_tile(atlas: str, fallback) -> np.ndarray:
    """A floor tile from the tile family's atlas if it exists (only for the preview)."""
    path = style.SPRITES / "tiles" / f"{atlas}.png"
    if path.exists():
        return pixel.load(path)[0:16, 0:16].copy()
    return pixel.canvas(16, 16, fallback)


def mock_scene(baked: dict, atlas: str, fallback, pairs: list, look: int = 0) -> np.ndarray:
    tile = _bg_tile(atlas, fallback)
    w, h = 16 * 14, 16 * 4
    img = pixel.tile(tile, w // 16, h // 16)
    for i, (race, cls) in enumerate(pairs):
        sheet = apply_look(baked[(race, cls, "walk")], (i + look) % 4)
        x = 6 + i * 36
        cell = sheet[0:F, (i % 4) * F:(i % 4 + 1) * F]
        shadow = pixel.canvas(F, F)
        for yy in (30, 31):
            for xx in range(11, 21):
                if yy == 31 and xx in (11, 20):
                    continue
                shadow[yy, xx] = style.SHADOW
        pixel.blend(img, shadow, x, 26)
        style.stamp(img, cell, x, 26)
    return img


def class_sheet(cls: str, baked: dict, samples: tuple = ("human", "dwarf")) -> str:
    """One class on its own: every race in every view, every animation of two races, the portraits."""
    import sheet

    s = sheet.Sheet(f"delvers_{cls}", width=1400)
    s.title(f"{cls}: every race, idle in three rows, 3x")
    for race in style.RACES:
        s.add(apply_look(baked[(race, cls, "idle")], 0), race)
    for race in samples:
        s.title(f"{cls}: every animation, {race}, 3x")
        for anim, _ in ANIMS:
            s.add(apply_look(baked[(race, cls, anim)], 0), anim)
    s.title(f"{cls}: walk down, side, up at 1x (cave and snow), looks 0 to 3 at 2x")
    pairs = [(r, cls) for r in style.RACES]
    for r in range(3):
        row = style.strip([apply_look(baked[p + ("walk",)][r * F:(r + 1) * F, 0:F], 0) for p in pairs])
        s.add(row, ["down", "side", "up"][r], k=1)
        s.add(row, "snow", k=1, bg=sheet.BG_SNOW)
    for lk in range(4):
        s.add(apply_look(baked[("elf", cls, "walk")], lk), style.LOOKS[lk]["name"], k=2)
    s.title(f"{cls}: portraits, 2x")
    for race in style.RACES:
        s.add(pixel.load(style.SPRITES / "ui" / f"portrait_{race}_{cls}.png"), race, k=2)
    s.title("In place beside the other classes, 2x")
    s.add(mock_scene(baked, "lantern_caves_atlas", style.DEEP,
                     [("human", c) for c in CLASSES] + [("dwarf", cls)]), "cave", k=2)
    return s.save()


def contact_sheets(baked: dict) -> None:
    import sheet

    pairs = [(r, c) for r in style.RACES for c in CLASSES]
    for cls in CLASSES[3:]:
        print(class_sheet(cls, baked))
    s = sheet.Sheet("delvers", width=1400)
    s.title("All pairs walking down, 3x")
    for race, cls in pairs:
        s.add(apply_look(baked[(race, cls, "walk")][0:F], 0), f"{race} {cls}")
    s.title("All pairs walking down, 1x (cave and snow)")
    row = style.strip([apply_look(baked[p + ("walk",)][0:F, 0:F], 0) for p in pairs])
    s.add(row, "cave", k=1)
    s.add(row, "snow", k=1, bg=sheet.BG_SNOW)
    row2 = style.strip([apply_look(baked[p + ("idle",)][F:2 * F, 0:F], 0) for p in pairs])
    s.add(row2, "side", k=1)
    row3 = style.strip([apply_look(baked[p + ("idle",)][2 * F:3 * F, 0:F], 0) for p in pairs])
    s.add(row3, "up", k=1)
    for sample in (("dwarf", "vanguard"), ("elf", "ranger"), ("beastfolk", "striker")):
        s.title(f"Every animation: {sample[0]} {sample[1]}, 3x")
        for anim, _ in ANIMS:
            s.add(apply_look(baked[sample + (anim,)], 0), anim)
    s.title("Looks 0 to 3: human striker")
    for lk in range(4):
        s.add(apply_look(baked[("human", "striker", "walk")], lk), style.LOOKS[lk]["name"], k=2)
    s.title("In place: lantern caves and rimehollow, 2x")
    s.add(mock_scene(baked, "lantern_caves_atlas", style.DEEP, pairs[0::3][:6]), "cave", k=2)
    s.add(mock_scene(baked, "rimehollow_atlas", style.RIME, pairs[1::3][:6], look=1), "snow", k=2)
    print(s.save())

    p = sheet.Sheet("portraits", width=1400)
    p.title("Portraits, 2x")
    for race, cls in pairs:
        p.add(pixel.load(style.SPRITES / "ui" / f"portrait_{race}_{cls}.png"), f"{race} {cls}", k=2)
    p.title("Portraits, 1x")
    p.add(style.strip([pixel.load(style.SPRITES / "ui" / f"portrait_{r}_{c}.png") for r, c in pairs]), "all", k=1)
    print(p.save())


if __name__ == "__main__":
    build()
