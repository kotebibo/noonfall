"""Bake the delver layers into the game's race and class sheets, portraits and equipment-tier overlays.

    python tools/art/build_all.py layers bake_delvers

Reads tools/art/layers/ (written by layers.py) and writes, through style.Family("delvers") and
style.Family("delver_gear"):

    game/assets/sprites/delver/<race>_<class>_<animation>.png      210 sheets (6 races x 5 classes x 7), 32x32
    game/assets/sprites/ui/portrait_<race>_<class>.png              30 portraits, 64x64, opaque
    game/assets/sprites/delver/looks.json                           look palettes for the shader
    game/assets/sprites/delver_gear/<class>_t<tier>_<animation>.png 140 tier overlays (tiers 2 to 5)
    game/assets/sprites/delver_gear/overlay.json                    the overlay rule as data
    tools/art/manifests/delvers.json, delver_gear.json              manifest fragments
    tools/art/sheets/delvers*.png, delver_tiers.png, portraits.png  contact sheets

Each frame is composed from the body, the race's head (placed so its neck point lands on the body
frame's head anchor) and the class's gear, in the order body, worn gear, head, held gear for the down
and side rows and held gear, body, worn gear, head for the up row (see layers.py). The race's skin
ramp replaces the Human key. Hair pixels keep alpha 254 and cloth pixels alpha 253 in the sheets; the
game swaps them per look using looks.json. Portraits are baked at look 0 with alpha 255 everywhere.

The tier overlays and their compositing rule are documented in tools/art/layers/README.md; every build
proves that base sheet plus overlay equals a full bake of each race at that tier, pixel for pixel.
"""

from __future__ import annotations

import json

import numpy as np

import pixel
import style
from layers import ANIMS, CLASSES, LAYERS, PIVOT, A_CLOTH, A_HAIR, A_PLAIN, A_SKIN, A_SLEEVE, UNWORN, WORN

F = 32
FPS = {"idle": 3, "walk": 8, "attack": 12, "heavy": 10, "roll": 12, "cast": 8, "death": 8}
LOOP = {"idle": True, "walk": True, "attack": False, "heavy": False, "roll": False, "cast": False, "death": False}
HUMAN = style.RACE_SKIN["human"]
BARE_ARMS = {"barbarian"}          # their cloth sleeves are bare skin (the sleeve key, layers.A_SLEEVE)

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


def compose_cell(body: np.ndarray, head: np.ndarray, gear: np.ndarray, view: str, race: str,
                 back: np.ndarray | None = None, front: np.ndarray | None = None) -> np.ndarray:
    """Stack one frame. `back` and `front` are the race's own layers (tails, see layers.race_cells):
    back lies under everything, front at the head's depth (over worn gear, under held gear)."""
    held, worn = split_gear(gear)
    empty = pixel.canvas(F, F)
    back = empty if back is None else back
    front = empty if front is None else front
    order = [back, held, body, worn, front, head] if view == "up" else [back, body, worn, front, head, held]
    out = pixel.canvas(F, F)
    for layer in order:
        style.stamp(out, swap_skin(sleeves(layer, race), race))
    a = out[..., 3]
    a[(a > 0) & (a != A_HAIR) & (a != A_CLOTH)] = A_PLAIN
    return out


def sleeves(layer: np.ndarray, race: str) -> np.ndarray:
    """Cloth sleeves (painted Leather and Tan, the skin key's shadow and mid) become the cloth key, or the
    skin key for a race with bare arms, which swap_skin then gives the race's ramp."""
    m = layer[..., 3] == A_SLEEVE
    if not m.any():
        return layer
    out = layer.copy()
    out[m, 3] = A_SKIN if race in BARE_ARMS else A_CLOTH
    return out


def race_layer(cache: dict, kind: str, race: str, anim: str) -> np.ndarray | None:
    """The race's back or front layer strip for an animation, or None (most races have none)."""
    return cache.get(f"race{kind}_{race}_{anim}")


def bake_sheet(race: str, cls: str, anim: str, man: dict, cache: dict, report: list | None = None,
               gear_key: str | None = None) -> np.ndarray:
    meta = man["body"][anim]
    body = cache[f"body_{anim}"]
    gear = cache[gear_key or f"gear_{cls}_{anim}"]
    heads = cache[f"head_{race}"]
    back_s, front_s = race_layer(cache, "back", race, anim), race_layer(cache, "front", race, anim)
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
            cells.append(compose_cell(body[sl], head, gear[sl], view, race,
                                      None if back_s is None else back_s[sl],
                                      None if front_s is None else front_s[sl]))
        rows.append(style.strip(cells))
    return style.rows(rows)


# ---------------------------------------------------------------------------------- tier overlays
# delver_gear/<class>_t<tier>_<animation>.png, tiers 2 to 5, drawn over any race's base sheet of that
# class and animation (same layout). The rule is in tools/art/layers/README.md and overlay.json:
#   alpha 0          keep the base pixel
#   alpha 255 / 253  draw this pixel (253 keeps it a cloth look key)
#   alpha 200 + e    draw it (plain) only where the base pixel still shows EXPECT[e]
#   alpha 160 + e    the same, drawn as a cloth look key
# EXPECT[0..23] is the palette colour of that index, plain; 24 is a transparent pixel; 25 and 26 are
# cloth-keyed Leather and Tan. A conditional pixel sits under the head: where a race's head covers it,
# the base shows the head instead of the tier-1 pixel, so the head stays on top.

PAL_NAMES = list(style.PALETTE.keys())
PAL_RGB = [tuple(int(v) for v in style.PALETTE[k][:3]) for k in PAL_NAMES]
E_CLEAR, E_CLOTH = 24, {tuple(style.LEATHER[:3]): 25, tuple(style.TAN[:3]): 26}
COND_PLAIN, COND_CLOTH = 200, 160


def expect_code(px) -> int | None:
    r, g, b, a = (int(v) for v in px)
    if a == 0:
        return E_CLEAR
    if a == A_CLOTH:
        return E_CLOTH.get((r, g, b))
    if a == A_PLAIN and (r, g, b) in PAL_RGB:
        return PAL_RGB.index((r, g, b))
    return None          # a skin-keyed hand: race-dependent, so it cannot be expected


def expect_rgba(e: int) -> tuple:
    if e == E_CLEAR:
        return (0, 0, 0, 0)
    if e in (25, 26):
        c = style.LEATHER if e == 25 else style.TAN
        return (int(c[0]), int(c[1]), int(c[2]), A_CLOTH)
    return (*PAL_RGB[e], A_PLAIN)


def face_mask(info: dict, neck: list, placed: list, view: str) -> np.ndarray:
    """Any race's face skin in this cell (the bake's face-check region)."""
    face = np.zeros((F, F), bool)
    if view != "up" and info["head_frame"] in (0, 1):
        xs = np.arange(F)[None, :] - (info["head"][0] - neck[0])
        ys = np.arange(F)[:, None] - (info["head"][1] - neck[1])
        region = ((xs >= 10) & (xs <= 21)) if info["head_frame"] == 0 else (xs >= 16)
        region = region & (ys >= 12)
        for h in placed:
            face |= (h[..., 3] == A_SKIN) & region
    return face


def overlay_sheet(cls: str, tier: int, anim: str, man: dict, cache: dict, baked: dict, truths: dict,
                  repairs: list) -> np.ndarray:
    """The overlay for one class, tier and animation, derived from every race's base sheet and its full
    bake at the tier (`truths[race]`). For each pixel where some race's bake changes, the overlay takes
    the first form that gives every race its full bake: a plain pixel (the same result for all races),
    else a conditional pixel on a colour one of the bases shows there (heads, beards, manes and tails
    differ by race, and the test keeps whatever the race draws on top). A pixel that no form can express,
    or tier gear that would cover a face, goes into `repairs` (sheet y, x): the bake then keeps the
    tier-1 gear there, which makes that pixel the same as the base for every race."""
    meta = man["body"][anim]
    gn = cache[f"gear_{cls}_t{tier}_{anim}"]
    bases = [baked[(race, cls, anim)] for race in style.RACES]
    tru = [truths[race] for race in style.RACES]
    out = pixel.canvas(bases[0].shape[1], bases[0].shape[0])
    changed = np.zeros(out.shape[:2], bool)
    for b, t in zip(bases, tru):
        changed |= np.any(b != t, axis=-1)
    for r, view in enumerate(meta["rows"]):
        for f in range(meta["frames"]):
            sl = (slice(r * F, (r + 1) * F), slice(f * F, (f + 1) * F))
            if not changed[sl].any():
                continue
            info = meta["cells"][r][f]
            neck = man["head_neck"][info["head_frame"]]
            placed = [place_head(cache[f"head_{race}"], info["head_frame"], info["head"], neck)
                      for race in style.RACES]
            face = face_mask(info, neck, placed, view)
            held_n, _ = split_gear(gn[sl])
            on_top = (held_n[..., 3] > 0) if view != "up" else np.zeros((F, F), bool)
            for y, x in zip(*np.nonzero(changed[sl])):
                at = (r * F + y, f * F + x)
                if on_top[y, x] and face[y, x]:            # gear never covers a face, at any tier
                    repairs.append(at)
                    continue
                vals = [t[at] for t in tru]
                bs = [b[at] for b in bases]
                v0 = vals[0]
                if int(v0[3]) in (A_PLAIN, A_CLOTH) and all(np.array_equal(v, v0) for v in vals[1:]):
                    out[at] = v0                          # the same for every race: draw it
                    continue
                done = False
                for e in sorted({c for c in (expect_code(b) for b in bs) if c is not None}):
                    want = np.array(expect_rgba(e))
                    hit = [np.array_equal(b, want) for b in bs]
                    if any((not h) and not np.array_equal(v, b) for h, v, b in zip(hit, vals, bs)):
                        continue                          # a race the test skips must keep its base
                    drawn = [v for h, v in zip(hit, vals) if h]
                    if not drawn or int(drawn[0][3]) not in (A_PLAIN, A_CLOTH) or \
                            any(not np.array_equal(v, drawn[0]) for v in drawn[1:]):
                        continue
                    cloth = int(drawn[0][3]) == A_CLOTH
                    out[at] = (*drawn[0][:3], (COND_CLOTH if cloth else COND_PLAIN) + e)
                    done = True
                    break
                if not done:
                    repairs.append(at)
    return out


def apply_overlay(base: np.ndarray, ov: np.ndarray) -> np.ndarray:
    """The game's compositing rule in numpy (the reference the shader must match)."""
    out = base.copy()
    a = ov[..., 3].astype(int)
    over = (a == A_PLAIN) | (a == A_CLOTH)
    out[over] = ov[over]
    ba = base[..., 3].astype(int)
    for lo, alpha in ((COND_PLAIN, A_PLAIN), (COND_CLOTH, A_CLOTH)):
        cond = (a >= lo) & (a <= lo + 26)
        if not cond.any():
            continue
        e = a - lo
        shows = np.zeros(cond.shape, bool)
        for code in np.unique(e[cond]):
            want = expect_rgba(int(code))
            if want[3] == 0:
                hit = ba == 0
            else:
                hit = (ba == want[3]) & np.all(base[..., :3] == np.array(want[:3]), axis=-1)
            shows |= cond & (e == code) & hit
        out[shows, :3] = ov[shows, :3]
        out[shows, 3] = alpha
    return out


def check_overlay(img: np.ndarray, name: str) -> None:
    a = img[..., 3].astype(int)
    ok = (a == 0) | (a == A_PLAIN) | (a == A_CLOTH) | ((a >= COND_PLAIN) & (a <= COND_PLAIN + 26)) | \
        ((a >= COND_CLOTH) & (a <= COND_CLOTH + 26))
    if not ok.all():
        raise ValueError(f"{name}: alpha codes outside the overlay rule")
    pal = np.array(PAL_RGB)
    rgb = img[a > 0][:, :3].astype(int)
    if len(rgb) and not np.all(np.any(np.all(rgb[:, None, :] == pal[None, :, :], axis=-1), axis=1)):
        raise ValueError(f"{name}: off-palette pixels")


def overlay_json() -> dict:
    return {
        "about": "Equipment tier overlays. delver_gear/<class>_t<tier>_<animation>.png (tiers 2 to 5) has the "
                 "layout of every delver/<race>_<class>_<animation>.png; tier 1 is the base sheet alone. Sample "
                 "both at the same texel. Overlay alpha 0: keep the base. 255: use the overlay pixel. 253: use it "
                 "as a cloth look key (alpha 253). 200 + e: use it (alpha 255) only if the base texel equals "
                 "expect[e], else keep the base. 160 + e: the same, as a cloth look key. Then apply the look "
                 "swap from looks.json to the result. Compare the base's raw baked colour and alpha, before "
                 "any look swap. See tools/art/layers/README.md.",
        "plain": A_PLAIN, "cloth": A_CLOTH, "cond_plain": COND_PLAIN, "cond_cloth": COND_CLOTH,
        "expect": [{"e": e, "rgb": list(expect_rgba(e)[:3]), "alpha": expect_rgba(e)[3],
                    "name": (PAL_NAMES[e] if e < 24 else ["clear", "leather (cloth)", "tan (cloth)"][e - 24])}
                   for e in range(27)],
        "tiers": {"1": "iron (the base sheet)", "2": "steel", "3": "shardsteel", "4": "blacksteel", "5": "skysteel"},
    }


def bake_tiers(man: dict, cache: dict, baked: dict) -> dict:
    """Write the overlays and prove the rule: for every race, the base sheet plus the overlay must equal
    a full bake of that race with the tier's gear, pixel for pixel."""
    from layers import TIERS
    fam = style.Family("delver_gear")
    fitted = 0
    fitted_by: dict[str, int] = {}
    mismatch: dict[str, int] = {}
    report: list[str] = []
    truth_cache: dict[tuple, np.ndarray] = {}
    for cls in CLASSES:
        for tier in TIERS[1:]:
            for anim, n in ANIMS:
                gk = f"gear_{cls}_t{tier}_{anim}"
                cache[gk] = load(gk)
                truths = {race: bake_sheet(race, cls, anim, man, cache, None, gear_key=gk) for race in style.RACES}
                repairs: list = []
                ov = overlay_sheet(cls, tier, anim, man, cache, baked, truths, repairs)
                if repairs:
                    # fit the tier's gear to the rule: keep the tier-1 gear where no overlay pixel could
                    # express the change for every race, rewrite the layer, and derive the overlay again
                    gn = cache[gk].copy()
                    for (yy, xx) in repairs:
                        gn[yy, xx] = cache[f"gear_{cls}_{anim}"][yy, xx]
                    cache[gk] = gn
                    pixel.save(gn, LAYERS / f"{gk}.png")
                    fitted += len(repairs)
                    fitted_by[cls] = fitted_by.get(cls, 0) + len(repairs)
                    truths = {race: bake_sheet(race, cls, anim, man, cache, None, gear_key=gk)
                              for race in style.RACES}
                    again: list = []
                    ov = overlay_sheet(cls, tier, anim, man, cache, baked, truths, again)
                    if again:
                        raise ValueError(f"{gk}: still {len(again)} pixels after fitting")
                key = f"{cls}_t{tier}_{anim}"
                check_overlay(ov, key)
                pixel.save(ov, style.SPRITES / "delver_gear" / f"{key}.png")
                fam.entries[f"delver_gear/{key}"] = {
                    "frame": [F, F], "frames": n, "rows": len(man["body"][anim]["rows"]), "fps": FPS[anim],
                    "loop": LOOP[anim], "pivot": list(PIVOT),
                    "overlay": {"class": cls, "tier": tier, "animation": anim,
                                "over": f"delver/<race>_{cls}_{anim}", "rule": "delver_gear/overlay.json"},
                    "looks": "delver/looks.json"}
                for race in style.RACES:
                    truth = bake_sheet(race, cls, anim, man, cache, report, gear_key=f"gear_{cls}_t{tier}_{anim}")
                    got = apply_overlay(baked[(race, cls, anim)], ov)
                    bad = int(np.any(got != truth, axis=-1).sum())
                    if bad:
                        mismatch[f"{race}_{key}"] = bad
                    truth_cache[(race, cls, tier, anim)] = truth
    fam.write()
    (style.SPRITES / "delver_gear" / "overlay.json").write_text(json.dumps(overlay_json(), indent=1) + "\n",
                                                                 encoding="utf-8")
    for k, v in list(mismatch.items())[:40]:
        print(f"tier mismatch: {k}: {v} px")
    print(f"tier overlays: {len(fam.entries)} sheets, {fitted} tier pixels fitted to the rule, "
          f"{sum(mismatch.values())} pixels differ from a full bake over {len(style.RACES)} races")
    print("tier pixels fitted by class:", fitted_by)
    if mismatch:
        raise ValueError("an overlay does not reproduce the full bake")
    for line in report:
        print("face check (tier):", line)
    return truth_cache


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
        for kind in ("back", "front"):
            for anim in man.get("race_layers", {}).get(race, {}).get(kind, []):
                cache[f"race{kind}_{race}_{anim}"] = load(f"race{kind}_{race}_{anim}")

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
    truths = bake_tiers(man, cache, baked)
    contact_sheets(baked)
    print(tier_sheet(baked, truths, cache))
    overlays = {(cls, tier, anim): pixel.load(style.SPRITES / "delver_gear" / f"{cls}_t{tier}_{anim}.png")
                for cls in CLASSES for tier in range(2, 6) for anim in ("walk", "idle")}
    print(race_sheet(baked, overlays))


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


def motion_sheet(baked: dict) -> str:
    """The shared motions: every class's roll and death, the Ranger's draws, and the side views where a
    bow or a shield passes a heavy jaw or a snout."""
    import sheet

    s = sheet.Sheet("delvers_motion", width=1400)
    for anim, label in (("roll", "roll: dive, over (head tucked), curl, rise"), ("death", "death")):
        s.title(f"{label}, every class, 3x")
        for cls in CLASSES:
            for race in ("human", "beastfolk"):
                s.add(apply_look(baked[(race, cls, anim)], 0), f"{race} {cls}")
    s.title("Ranger draws (attack, heavy) and the side carry, 3x")
    for race in ("human", "barbarian", "dragonkin"):
        for anim in ("attack", "heavy", "idle"):
            s.add(apply_look(baked[(race, "ranger", anim)], 0), f"{race} {anim}")
    s.title("Vanguard side shield beside a heavy jaw, 3x")
    for anim in ("attack", "heavy"):
        s.add(apply_look(baked[("barbarian", "vanguard", anim)][F:2 * F], 0), f"barbarian {anim} side")
    return s.save()


def tier_sheet(baked: dict, truths: dict, cache: dict) -> str:
    """Tiers 1 to 5 per class, the overlay files themselves, the overlay on several races, a mock."""
    import sheet

    s = sheet.Sheet("delver_tiers", width=1400)
    names = ["1 iron", "2 steel", "3 shardsteel", "4 blacksteel", "5 skysteel"]

    def sheet_at(race, cls, tier, anim):
        return baked[(race, cls, anim)] if tier == 1 else truths[(race, cls, tier, anim)]

    for cls in CLASSES:
        s.title(f"{cls}: tiers 1 to 5, idle (three rows) and attack frame 2, 3x")
        for tier in range(1, 6):
            idle = apply_look(sheet_at("human", cls, tier, "idle")[:, 0:F], 0)
            atk = apply_look(sheet_at("human", cls, tier, "attack")[:, 2 * F:3 * F], 0)
            s.add(style.strip([idle, atk]), names[tier - 1])
    s.title("The overlay files (tier 5 idle) as stored: conditional pixels show at their stored alpha, 3x")
    for cls in CLASSES:
        ov = pixel.load(style.SPRITES / "delver_gear" / f"{cls}_t5_idle.png")
        s.add(ov, f"{cls}_t5_idle")
    s.title("One overlay over different heads: base plus overlay, tier 4 and 5 walk, 3x")
    for cls in ("vanguard", "ranger", "mender"):
        for race in ("dwarf", "beastfolk", "elf", "dragonkin"):
            for tier in (4, 5):
                ov = pixel.load(style.SPRITES / "delver_gear" / f"{cls}_t{tier}_walk.png")
                got = apply_overlay(baked[(race, cls, "walk")], ov)
                s.add(apply_look(got[:, 0:F], (tier + 1) % 4), f"{race} t{tier}", gap=6)
    s.title("In place: a party at tiers 1 to 5, 2x")
    for cls in CLASSES:
        tile = _bg_tile("lantern_caves_atlas", style.DEEP)
        img = pixel.tile(tile, 12, 3)
        for tier in range(1, 6):
            cell = apply_look(sheet_at(("human", "dwarf", "elf", "beastfolk", "dragonkin")[tier - 1], cls, tier,
                                       "walk")[0:F, F:2 * F], tier % 4)
            style.stamp(img, cell, 8 + (tier - 1) * 36, 12)
        s.add(img, cls, k=2)
    return s.save()


def silhouette(img: np.ndarray) -> np.ndarray:
    out = pixel.canvas(img.shape[1], img.shape[0])
    out[img[..., 3] > 0] = style.INK
    return out


def fight_scene(baked: dict, pairs: list, anims: list, tiers: dict | None = None) -> np.ndarray:
    """A party of six on the cave floor against goblins and a razorhound, mid-fight, at 1x."""
    tile = _bg_tile("lantern_caves_atlas", style.DEEP)
    img = pixel.tile(tile, 15, 5)
    foes = [("goblin_attack", 24, 2), ("razorhound_attack", 24, 1), ("goblin_idle", 24, 0)]
    for i, (name, fs, fr) in enumerate(foes):
        path = style.SPRITES / "monster" / f"{name}.png"
        if path.exists():
            sh = pixel.load(path)
            cell = sh[fs:2 * fs, fr * fs:(fr + 1) * fs] if i != 1 else sh[0:fs, fr * fs:(fr + 1) * fs]
            style.stamp(img, apply_look(cell, 0), 170 + (i % 2) * 26, 6 + i * 22)
    spots = [(20, 6), (58, 2), (96, 10), (34, 40), (72, 44), (110, 40)]
    for i, ((race, cls), anim, (x, y)) in enumerate(zip(pairs, anims, spots)):
        sheet_ = baked[(race, cls, anim)]
        if tiers is not None:
            sheet_ = tiers.get((race, cls, anim), sheet_)
        r = 1 if i % 3 != 2 else 0                # most of the party side-on, facing the foes
        f = (i + 1) % (sheet_.shape[1] // F)
        cell = apply_look(sheet_[r * F:(r + 1) * F, f * F:(f + 1) * F], i % 4)
        shadow = pixel.canvas(F, F)
        for yy in (30, 31):
            for xx in range(11, 21):
                if not (yy == 31 and xx in (11, 20)):
                    shadow[yy, xx] = style.SHADOW
        pixel.blend(img, shadow, x, y)
        style.stamp(img, cell, x, y)
    return img


def race_sheet(baked: dict, overlays: dict | None = None) -> str:
    """The race review: every race and class at 6x and 1x, silhouettes in black, a fight at 1x, every
    animation per race, and (with the overlays) gear tiers 1 to 5 on every race."""
    import sheet

    races = style.RACES
    summary = sheet.Sheet("delver_races_summary", width=1300)
    summary.title("Every race (columns) and class (rows), idle facing down, 6x")
    for cls in CLASSES:
        for race in races:
            summary.add(apply_look(baked[(race, cls, "idle")][0:F, 0:F], 0), f"{race} {cls}", k=6, gap=8)
    summary.title("The same at 1x, and filled in black at 2x (down, side, up)")
    for cls in CLASSES:
        summary.add(style.strip([apply_look(baked[(r, cls, "idle")][0:F, 0:F], 0) for r in races]), cls, k=1)
    for row in range(3):
        for cls in ("vanguard", "caster"):
            strip_ = style.strip([silhouette(baked[(r, cls, "idle")][row * F:(row + 1) * F, 0:F]) for r in races])
            summary.add(strip_, f"{cls} {['down', 'side', 'up'][row]}", k=2, bg=sheet.BG_SNOW, gap=8)
    print(summary.save())
    s = sheet.Sheet("delver_races", width=1300)
    s.title("Every race (columns) and class (rows), idle facing down, 6x")
    for cls in CLASSES:
        for race in races:
            s.add(apply_look(baked[(race, cls, "idle")][0:F, 0:F], 0), f"{race} {cls}", k=6, gap=8)
    s.title("1x: idle down, side, up; walk; every race in every class (cave, snow)")
    pairs = [(r, c) for c in CLASSES for r in races]
    for row, anim in ((0, "idle"), (1, "idle"), (2, "idle"), (0, "walk")):
        strip_ = style.strip([apply_look(baked[p + (anim,)][row * F:(row + 1) * F, 0:F], 0) for p in pairs])
        s.add(strip_, f"{anim} {['down', 'side', 'up'][row]}", k=1)
        s.add(strip_, "snow", k=1, bg=sheet.BG_SNOW)
    s.title("2x: the same, idle down and side, one class per strip")
    for row in (0, 1):
        for cls in CLASSES:
            s.add(style.strip([apply_look(baked[(r, cls, "idle")][row * F:(row + 1) * F, 0:F], 0) for r in races]),
                  f"{cls} {['down', 'side'][row]}", k=2, gap=8)
    s.title("Silhouettes in black: idle down, side, up for every class, 2x and 1x")
    for row in range(3):
        for cls in CLASSES:
            strip_ = style.strip([silhouette(baked[(r, cls, "idle")][row * F:(row + 1) * F, 0:F]) for r in races])
            s.add(strip_, f"{cls} {['down', 'side', 'up'][row]}", k=2, bg=sheet.BG_SNOW, gap=8)
    for row in range(3):
        strip_ = style.strip([silhouette(baked[p + ("idle",)][row * F:(row + 1) * F, 0:F]) for p in pairs])
        s.add(strip_, ["down", "side", "up"][row], k=1, bg=sheet.BG_SNOW)
    s.title("In a fight at 1x and 3x: human vanguard, elf ranger, dwarf mender, barbarian striker, "
            "beastfolk caster, dragonkin vanguard")
    party = [("human", "vanguard"), ("elf", "ranger"), ("dwarf", "mender"), ("barbarian", "striker"),
             ("beastfolk", "caster"), ("dragonkin", "vanguard")]
    for anims in (["attack", "attack", "cast", "heavy", "cast", "walk"], ["walk"] * 6):
        scene = fight_scene(baked, party, anims)
        s.add(scene, "1x", k=1)
        s.add(scene, "3x", k=3)
    s.title("Every animation (all rows), 2x")
    for race, cls in party:
        for anim, _ in ANIMS:
            s.add(apply_look(baked[(race, cls, anim)], 0), f"{race} {cls} {anim}", k=2, gap=6)
    if overlays is not None:
        s.title("Gear tiers 1 to 5 on every race (base sheet plus the class overlay), walk facing down, 2x")
        for cls in CLASSES:
            for race in races:
                cells = []
                for tier in range(1, 6):
                    base = baked[(race, cls, "walk")]
                    got = base if tier == 1 else apply_overlay(base, overlays[(cls, tier, "walk")])
                    cells.append(apply_look(got[0:F, F:2 * F], 0))
                s.add(style.strip(cells), f"{race} {cls} t1-5", k=2, gap=8)
        s.title("Tier 5 on every race, idle down, side, up, 3x")
        for cls in CLASSES:
            for race in races:
                got = apply_overlay(baked[(race, cls, "idle")], overlays[(cls, 5, "idle")])
                s.add(apply_look(got[:, 0:F], 0), f"{race} {cls} t5", k=3, gap=6)
    return s.save()


def contact_sheets(baked: dict) -> None:
    import sheet

    pairs = [(r, c) for r in style.RACES for c in CLASSES]
    for cls in CLASSES[3:]:
        print(class_sheet(cls, baked))
    print(motion_sheet(baked))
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
