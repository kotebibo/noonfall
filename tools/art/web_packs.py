"""Splits the web build so the first load is small.

    python tools/art/web_packs.py              # writes game/assets/packs.json and game/export_presets.cfg
    python tools/art/web_packs.py --export     # also exports every pack and copies the streams to build/web/
    python tools/art/web_packs.py --export fx_more fam_beasts    # only these packs (and the streams)

The first load (the Web preset's index.pck) carries the code, the data, the interface, the
delvers and everything the slice's rifts draw and play. The rest of the art is cut into packs
fetched when a run needs them (game/autoload/packs.gd): each monster family, each boss, each
tile atlas, each class's gear tiers, the full-game effects and creature sounds. Music and
ambience are never packed: they are served as plain .ogg files under build/web/stream/ and
streamed when they start (SoundBoard). Run --export after tools/build-web.cmd has exported the
Web preset; set GODOT_BIN as for the other tools. The same inputs give the same files.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "game"
SPRITES = GAME / "assets/sprites"
AUDIO = GAME / "assets/audio"
WEB = ROOT / "build/web"
INDEX = GAME / "assets/packs.json"
PRESETS = GAME / "export_presets.cfg"
GODOT = os.environ.get("GODOT_BIN") or (
    r"D:\dev\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
    if Path(r"D:\dev\tools\godot\Godot_v4.7.2-stable_win64_console.exe").exists() else "godot")

# Creature sound groups of the audio manifest that wait for their pack. The voices of the content's
# monsters (their sets in assets/audio/cues.json, written by tools/audio/write_cues.py) and the
# wardens' sounds never do: they are in the first load (_first_voices()).
SOUND_PACKS = {"Monsters": "sfx_monsters", "Bosses": "sfx_bosses", "City and economy": "sfx_city"}
STREAMED = ("music/", "loops/")
MAP_PARTS = ("cast", "travel", "travel_body", "impact", "impact_large", "zone", "overlay", "marker", "reuse")

# The Web preset's options, kept as the editor writes them.
WEB_OPTIONS = """custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include="<meta name=\\"theme-color\\" content=\\"#0e0f14\\"><meta name=\\"description\\" content=\\"Noonfall: a hardcore co-op labyrinth game where every run is re-run by the server and recorded on Solana.\\"><style>html,body{background:#0e0f14 !important;margin:0;overflow:hidden}#canvas{background:#0e0f14;display:block}</style>"
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false"""


def _json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _strips(entry: dict) -> set[str]:
    out = set()
    for part in MAP_PARTS:
        v = entry.get(part)
        if isinstance(v, str) and v.startswith("fx/"):
            out.add(v)
    for pick in entry.get("by_element", {}).values():
        out |= _strips(pick)
    return out


def _first_voices(monsters: dict) -> tuple[str, ...]:
    """Name prefixes of the sounds the content's monsters make (cues.json voices and bosses)."""
    cues = _json(AUDIO / "cues.json")
    out = set()
    for kind in monsters:
        row = cues.get("voices", {}).get(kind)
        if row and row.get("set"):
            out.add(row["set"] + "_")
            if row.get("alert"):
                out.add(row["alert"])
        boss = cues.get("bosses", {}).get(kind)
        if boss:
            out.add(boss["prefix"] + "_")
    return tuple(sorted(out))


def _atlas_for(rift: dict) -> str:
    """scenes/world/tile_layer.gd atlas_for(): the Rimehollow's ice for its rift, cave stone elsewhere."""
    name = str(rift.get("name", "")).lower()
    return "rimehollow" if "rime" in name or rift.get("kind") == "sealed" else "lantern_caves"


def plan() -> dict:
    sheets = _json(SPRITES / "manifest.json")["sheets"]
    maps: dict[str, dict] = {}
    for name in ("map_combat", "map_skills", "map_bosses"):
        maps.update({k: v for k, v in _json(SPRITES / f"fx/{name}.json").items() if k != "_doc"})
    families = _json(SPRITES / "families.json")
    monsters = _json(GAME / "data/monsters.json")
    items = _json(GAME / "data/items.json")
    classes = _json(GAME / "data/classes.json")
    essences = _json(GAME / "data/essences.json")
    rifts = _json(GAME / "data/rifts.json")

    # What the slice's content can draw: its monsters and wardens, its atlases, its weapons,
    # actives, statuses and impacts, and every strip the client names in code.
    kinds = set(monsters)
    atlases = {_atlas_for(r) for r in rifts.values()}
    # A floor's atlas and its zones' ("<floor id>_<zone>", scenes/world/world_view.gd floor_look).
    floor_ids = set(_json(GAME / "data/floors.json"))
    atlases |= {k[len("tiles/"):-len("_atlas")] for k in sheets if k.startswith("tiles/") and k.endswith("_atlas")
                and any(k[len("tiles/"):].startswith(f + "_") for f in floor_ids)}
    core_entries = {k for k in maps if k.startswith(("impact:", "status:"))}
    core_entries |= {k for k in maps if k.split(":")[0] in ("monster", "boss") and k.split(":")[1] in kinds}
    families_of_items = {v.get("family") for v in items.values() if v.get("family")}
    core_entries |= {k for k in maps if k.startswith("weapon:") and k.split(":")[1] in families_of_items}
    actives = {c.get("active", {}).get("id") for c in classes.values()}
    for e in essences.values():
        for acts in e.get("actives", {}).values():
            actives |= {a.get("id") for a in acts}
    core_entries |= {k for k in maps if k.startswith("skill:") and k.split(":", 1)[1] in actives}
    core_entries |= {"world:item_drop_sparkle", "world:chest_open"}
    core_fx = set()
    for k in core_entries:
        core_fx |= _strips(maps.get(k, {}))
    code = "\n".join(p.read_text(encoding="utf-8") for p in (GAME / "scenes").rglob("*.gd"))
    core_fx |= set(re.findall(r'"(fx/[a-z0-9_]+)"', code))
    core_fx |= {"fx/" + n for n in re.findall(r'spawn\("([a-z0-9_]+)"', code)}
    fragment = _json(ROOT / "tools/art/manifests/fx.json")
    slice_fx = set(fragment.get("sheets", fragment))
    core_fx |= slice_fx

    family_of = {mid: fam for fam, ids in families["families"].items() for mid in ids}
    atlas_names = sorted({k[len("tiles/"):-len("_atlas")] for k in sheets if k.startswith("tiles/") and k.endswith("_atlas")},
                         key=len, reverse=True)
    entry_pack: dict[str, str] = {}
    for k in maps:
        kind, _, rest = k.partition(":")
        sub = rest.split(":")[0]
        if kind == "monster" and sub not in kinds:
            entry_pack[k] = "fam_" + family_of[sub] if sub in family_of else "fx_more"
        elif kind == "boss" and sub not in kinds:
            entry_pack[k] = "boss_" + sub
        elif kind == "skill":
            entry_pack[k] = "fx_skills"
        elif kind == "world":
            entry_pack[k] = "fx_world"
    fx_pack: dict[str, str] = {}
    for k, pack in sorted(entry_pack.items()):
        for strip in sorted(_strips(maps[k])):
            fx_pack.setdefault(strip, pack)

    packs: dict[str, list[str]] = {}
    core: list[str] = []
    for key in sorted(sheets):
        cat, _, name = key.partition("/")
        res = f"res://assets/sprites/{key}.png"
        if not (SPRITES / f"{key}.png").exists():
            continue
        pack = None
        if cat == "monster":
            mid = next((m for m in sorted(family_of, key=len, reverse=True) if name.startswith(m + "_")), None)
            if mid is not None and mid not in kinds:
                pack = "fam_" + family_of[mid]
        elif cat == "boss":
            bid = next((b for fam in families["bosses"].values() for b in sorted(fam, key=len, reverse=True) if name.startswith(b + "_")), None)
            if bid is not None and bid not in kinds:
                pack = "boss_" + bid
        elif cat == "tiles":
            atlas = next((a for a in atlas_names if name.startswith(a + "_")), None)
            if atlas is not None and atlas not in atlases:
                pack = "tiles_" + atlas
        elif cat == "delver_gear":
            pack = "gear_" + name.split("_t")[0]
        elif cat == "fx" and key not in core_fx:
            pack = fx_pack.get(key, "fx_more")
        if pack is None:
            core.append(res)
        else:
            packs.setdefault(pack, []).append(res)

    streams: dict[str, str] = {}
    first_voices = _first_voices(monsters)
    for path, info in sorted(_json(AUDIO / "manifest.json").items()):
        res = f"res://assets/audio/{path}"
        if path.startswith(STREAMED):
            streams[res] = "stream/" + path
            continue
        group = SOUND_PACKS.get(info.get("group", ""))
        if group and not Path(path).name.startswith(first_voices):
            packs.setdefault(group, []).append(res)
        else:
            core.append(res)

    sizes = {}
    for name, files in packs.items():
        sizes[name] = sum((GAME / f[len("res://"):]).stat().st_size for f in files)
    return {"packs": packs, "streams": streams, "core": core, "sizes": sizes}


def write_index(p: dict) -> None:
    doc = {
        "about": "The web build's packs and streams (python tools/art/web_packs.py). A file listed here is not in "
                 "index.pck: game/autoload/packs.gd fetches packs/<name>.pck, and music and ambience stream from stream/.",
        "packs": {name: {"bytes": p["sizes"][name], "files": files} for name, files in sorted(p["packs"].items())},
        "streams": p["streams"],
    }
    INDEX.write_text(json.dumps(doc, indent=1, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def _files(files: list[str]) -> str:
    return "PackedStringArray(" + ", ".join(f'"{f}"' for f in files) + ")"


# The judges' build (Characters.showcase): the Web preset carries the "judge" feature when
# NOONFALL_WEB_FEATURES=judge is set for this script and tools/build-web.cmd; the Windows Desktop
# preset (the judges' download: one .exe with the game inside) always does.
WEB_FEATURES = os.environ.get("NOONFALL_WEB_FEATURES", "")

WINDOWS_PRESET = """name="Windows Desktop"
platform="Windows Desktop"
runnable=true
dedicated_server=false
custom_features="judge"
export_filter="all_resources"
include_filter="data/*.json"
exclude_filter="sim/tests/*,scenes/world/tests/*,scenes/pool/*_test.gd"
export_path="../build/windows/Noonfall.exe"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2"""

WINDOWS_OPTIONS = """custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=0
binary_format/embed_pck=true
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=false
application/product_name="Noonfall"
application/file_description="Noonfall"
"""


def write_presets(p: dict) -> None:
    outside = sorted(f for files in p["packs"].values() for f in files) + sorted(p["streams"])
    blocks = [f"""[preset.0]

name="Web"
platform="Web"
runnable=true
dedicated_server=false
custom_features="{WEB_FEATURES}"
export_filter="exclude"
export_files={_files(outside)}
include_filter="data/*.json"
exclude_filter="sim/tests/*,scenes/world/tests/*,scenes/pool/*_test.gd"
export_path="../build/web/index.html"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

{WEB_OPTIONS}
"""]
    for i, (name, files) in enumerate(sorted(p["packs"].items()), start=1):
        blocks.append(f"""[preset.{i}]

name="Pack {name}"
platform="Web"
runnable=false
dedicated_server=false
custom_features=""
export_filter="resources"
export_files={_files(sorted(files))}
include_filter=""
exclude_filter=""
export_path="../build/web/packs/{name}.pck"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.{i}.options]

{WEB_OPTIONS}
""")
    n = len(blocks)
    blocks.append(f"""[preset.{n}]

{WINDOWS_PRESET}

[preset.{n}.options]

{WINDOWS_OPTIONS}""")
    PRESETS.write_text("\n".join(blocks), encoding="utf-8", newline="\n")


def export(p: dict, only: list[str]) -> int:
    (WEB / "packs").mkdir(parents=True, exist_ok=True)
    for name in sorted(p["packs"]):
        if only and name not in only:
            continue
        out = WEB / "packs" / f"{name}.pck"
        r = subprocess.run([GODOT, "--headless", "--path", str(GAME), "--export-pack", f"Pack {name}", str(out)],
                           capture_output=True, text=True)
        if r.returncode != 0 or not out.exists():
            print(f"pack {name}: export failed\n{r.stdout[-2000:]}\n{r.stderr[-2000:]}", file=sys.stderr)
            return 1
        print(f"packs/{name}.pck: {out.stat().st_size / 1e6:.2f} MB")
    for res, rel in sorted(p["streams"].items()):
        dst = WEB / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(GAME / res[len("res://"):], dst)
    print(f"stream/: {len(p['streams'])} files, {sum((WEB / r).stat().st_size for r in p['streams'].values()) / 1e6:.1f} MB")
    return 0


def main(argv: list[str]) -> int:
    p = plan()
    write_index(p)
    write_presets(p)
    total = sum(p["sizes"].values())
    print(f"packs.json: {len(p['packs'])} packs, {total / 1e6:.1f} MB of sources; {len(p['streams'])} streams; "
          f"{len(p['core'])} asset files stay in index.pck")
    if "--export" in argv:
        return export(p, argv[argv.index("--export") + 1:])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
