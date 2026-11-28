# Delver layers, the bake and the equipment-tier overlays

Everything here is generated. Do not edit a PNG: change `tools/art/layers.py` or
`tools/art/bake_delvers.py` and rebuild.

    python tools/art/build_all.py layers bake_delvers

`layers.py` writes this folder; `bake_delvers.py` reads it and writes the game's sheets. The same
command gives the same bytes every run.

## What is in this folder

| File | Frames | What |
|---|---|---|
| `body_<animation>.png` | 64 in all | The one shared body (torso, belt, legs), no arms |
| `head_<race>.png` | 5 | Down, side, up, fallen, tucked (empty: the roll's upside-down frame hides the head) |
| `gear_<class>_<animation>.png` | 64 per class | Tier-1 gear: arms, weapon, armour. Five classes |
| `gear_<class>_t<tier>_<animation>.png` | 64 per class and tier | The same gear at tiers 2 to 5 |
| `bust_<race>.png`, `bust_gear_<class>.png` | 1 | 64 x 64 portrait layers |
| `manifest.json` | | Head anchors per body frame, neck points, alpha roles, draw order, classes, tiers |

Animations: idle 2, walk 4, attack 4, heavy 4, roll 4, cast 2 (three rows: down, side, up) and
death 4 (one row). Frames are 32 x 32 with the pivot at (16, 31).

Classes: vanguard (axe, round shield, mail), striker (twin blades, jerkin), ranger (bow, quiver,
cloak), mender (two-handed maul, mail capelet, white stole, lamp), caster (focus, robe with a
Soul-dark mantle). `style.CLASSES` lists the slice's three; `layers.CLASSES` adds the mender and
the caster.

Alpha roles inside the layers (all look opaque): 255 plain, 254 hair key, 253 cloth key, 252 skin key;
gear only: 250, 249, 248 are the same as "worn" (drawn under the head). The bake draws body, worn gear,
head, held gear for the down and side rows and held gear, body, worn gear, head for the up row, swaps
the Human skin key for the race's ramp, and keeps the hair and cloth keys for the game's look shader
(`delver/looks.json`).

## What the bake writes

| Output | Count |
|---|---|
| `game/assets/sprites/delver/<race>_<class>_<animation>.png` | 6 races x 5 classes x 7 = 210 |
| `game/assets/sprites/ui/portrait_<race>_<class>.png` | 30 |
| `game/assets/sprites/delver/looks.json` | look palettes (unchanged) |
| `game/assets/sprites/delver_gear/<class>_t<tier>_<animation>.png` | 5 classes x tiers 2 to 5 x 7 = 140 |
| `game/assets/sprites/delver_gear/overlay.json` | the overlay rule as data |
| `tools/art/manifests/delvers.json`, `delver_gear.json` | manifest fragments |

## Equipment tiers

Tier 1 (iron) is the base sheet. Tiers 2 (steel), 3 (shardsteel), 4 (blacksteel) and 5 (skysteel) each
change the class's weapon and armour together:

- Metal: iron grey, bright steel, steel with violet shard edges, blackened steel with blood-red trim,
  and white skysteel with gold.
- Shape: each tier's weapon and shield contain the tier-1 shape and grow. Ferrules and guards come
  first, then shard spikes, then double bits, flanges and rim spikes, then gold crowns.
- Armour: each tier has its own pattern (mail, then scale, then plate, then gilded plate), and pauldrons
  or spaulders are added.

One overlay shows one tier for both weapon and armour. Draw the overlay for the character's weapon
tier, since every character carries a class weapon. If the weapon and the body armour ever have to
show different tiers, the bake can split each overlay into a weapon file and an armour file.

### The compositing rule

An overlay `delver_gear/<class>_t<tier>_<animation>.png` has the same layout as every
`delver/<race>_<class>_<animation>.png` of that class and animation (same frame size, frames and rows).
Sample both at the same texel. Let **b** be the base texel as baked (look-0 colours, keys in alpha)
and **o** the overlay texel. Read each alpha as an integer 0 to 255.

| o.alpha | Result |
|---|---|
| 0 | b, unchanged |
| 255 | o.rgb, alpha 255 |
| 253 | o.rgb, alpha 253 (a cloth look key) |
| 200 + e (200 to 226) | o.rgb with alpha 255 **if b equals EXPECT[e]**, else b |
| 160 + e (160 to 186) | o.rgb with alpha 253 **if b equals EXPECT[e]**, else b |

EXPECT[e] is listed in `delver_gear/overlay.json`:

- e = 0 to 23: the Noonfall 24 colour with that index, in `style.PALETTE` order, alpha 255.
- e = 24: a transparent texel (alpha 0).
- e = 25: Leather with alpha 253.
- e = 26: Tan with alpha 253.

"b equals EXPECT[e]" compares b's raw RGB and alpha, before any look swap. A hair-keyed texel
(alpha 254) never matches.

Then apply the look swap (`delver/looks.json`) to the result, exactly as for a sheet without an overlay.
Hair keeps alpha 254 from the base. Cloth keeps alpha 253 from either texture. Finally, draw keyed
texels opaque.

Why there are conditional texels: tier gear that lies under the head (worn armour, the far arm, and
everything in the up row) must stay under each race's own head. A conditional texel carries the colour
the tier-1 sheet shows there without a head. Where a race's head covers that spot, the base shows the
head instead, the test fails, and the head stays on top.

A Godot 4 sketch of the fragment step (filter off, mipmaps off, lossless import, never premultiply):

```glsl
uniform sampler2D gear_overlay : filter_nearest;
uniform bool has_overlay = false;
uniform vec3 palette[24];          // overlay.json "expect" 0..23, as 0..1 floats
const vec3 LEATHER = vec3(125.0, 82.0, 56.0) / 255.0;
const vec3 TAN = vec3(185.0, 134.0, 89.0) / 255.0;

bool same(vec3 a, vec3 b) { return all(lessThan(abs(a - b), vec3(0.002))); }

vec4 with_overlay(vec4 b, vec2 uv) {
    if (!has_overlay) return b;
    vec4 o = texture(gear_overlay, uv);
    int oa = int(round(o.a * 255.0));
    if (oa == 0) return b;
    if (oa == 255 || oa == 253) return o;
    bool cloth = oa < 200;
    int e = cloth ? oa - 160 : oa - 200;
    int ba = int(round(b.a * 255.0));
    bool shows = e == 24 ? ba == 0
               : e == 25 ? (ba == 253 && same(b.rgb, LEATHER))
               : e == 26 ? (ba == 253 && same(b.rgb, TAN))
               : (ba == 255 && same(b.rgb, palette[e]));
    return shows ? vec4(o.rgb, cloth ? 253.0 / 255.0 : 1.0) : b;
}
// fragment(): vec4 c = with_overlay(texture(TEXTURE, UV), UV); then the look swap on c.
```

`bake_delvers.apply_overlay` is the same rule in numpy and is the reference.

### What the bake guarantees

On every build, for every class, tier and animation and every one of the six races, the bake checks
that `apply_overlay(base sheet, overlay)` equals a full bake of that race with the tier's gear,
pixel for pixel. If any pixel differs, the build stops.

Some tier pixels cannot be expressed by the rule, or would break the face rule. The bake fits the
tier's gear in those places, keeps the tier-1 pixel there, and rewrites
`gear_<class>_t<tier>_<animation>.png`. The build prints how many pixels it fitted. There are three
kinds:

- An Ink outline under a head that sits exactly where some race's head has its own Ink outline. No
  per-texel test can tell those apart.
- A pixel the tier would erase, or one that would show skin (skin is race-dependent).
- Tier gear that would cover a face. Gear never covers the face, at any tier.

The bake's face check runs on every tier as well as tier 1.

Review sheets: `tools/art/sheets/delver_tiers.png` (tiers per class, the stored overlays, one overlay
over several heads, a party at tiers 1 to 5), `delvers_mender.png`, `delvers_caster.png`,
`delvers_motion.png` (rolls, deaths, Ranger draws), `delvers.png`, `portraits.png`, `delver_layers.png`.
