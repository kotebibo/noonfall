"""Animated previews of Noonfall boss attacks, built from the existing art.

Usage (from the repository root):
    python tools/art/preview_attacks.py            # every attack
    python tools/art/preview_attacks.py hoarfang   # one boss
    python tools/art/preview_attacks.py hoarfang_cleave

For each attack it writes tools/art/previews/<boss>_<attack>.gif (3x, nearest neighbour,
30 fps, looping), <boss>_<attack>_strip.png (every 3rd frame) and finally index.html.

Presentation only: floats and PIL are fine here, nothing in game/sim/ is touched.
Timeline per attack: telegraph for `warn` ticks (boss holds the first frame of the
attack strip), then the attack strip plus effects, then 15 ticks of follow-through.

The bosses are drawn at 128 px (wardens) and 192 px (lords). Their shapes below are written at the
old sizes; a boss drawn at the new size has every shape measured from its centre grown by its
radius increase (fam_fx_bosses.RADIUS: the rule sent to sim with T-140), the width of its dash
grown by twice that, and each delver pushed out by the same amount so it stays as far from the
edge. Effects drawn with a radius_px are fitted to their telegraph as the game does.
"""

from __future__ import annotations

import html
import json
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SPR = ROOT / "game" / "assets" / "sprites"
OUT = HERE / "previews"
sys.path.insert(0, str(HERE))

import simids  # noqa: E402
import style  # noqa: E402  (palette)

W, H = 336, 240
SCALE = 3
TICK = 30
FOLLOW = 15
OX, OY = 168, 136  # default boss body centre
FLOOR = (16, 32, 320, 224)  # x0, y0, x1, y1 of the walkable floor
MANIFEST = json.load(open(SPR / "manifest.json"))["sheets"]
MAP_B = json.load(open(SPR / "fx" / "map_bosses.json"))
SIG = tuple(style.SIGNAL[:3])
FRO = tuple(style.FROST[:3])
LAN = tuple(style.LANTERN[:3])

# ------------------------------------------------------------------ assets
_img: dict = {}


def png(rel: str) -> Image.Image:
    if rel not in _img:
        _img[rel] = Image.open(SPR / (rel + ".png")).convert("RGBA")
    return _img[rel]


def sheet_info(key: str) -> dict:
    return MANIFEST[key]


def frame(key: str, idx: int, row: int = 0, look0: bool = False) -> Image.Image:
    m = sheet_info(key)
    fw, fh = m["frame"]
    idx = max(0, min(idx, m["frames"] - 1))
    sh = png(key)
    f = sh.crop((idx * fw, row * fh, idx * fw + fw, row * fh + fh)).copy()
    if look0:  # look keys: alpha 254 hair, 253 cloth -> opaque, baked colours are look 0
        a = np.array(f)
        a[..., 3] = np.where((a[..., 3] == 254) | (a[..., 3] == 253), 255, a[..., 3])
        f = Image.fromarray(a)
    return f


def white(img: Image.Image) -> Image.Image:
    a = np.array(img)
    a[..., :3] = 255
    return Image.fromarray(a)


_rot: dict = {}


def placed(img: Image.Image, pivot, angle=None, scale=1.0, flip=False):
    """Return (image, (ox, oy)) so that pasting at anchor - (ox, oy) puts the pivot on the anchor."""
    px, py = pivot
    if flip:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
        px = img.width - 1 - px
    if scale != 1.0:
        img = img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))), Image.NEAREST)
        px, py = round(px * scale), round(py * scale)
    if angle is None:
        return img, (px, py)
    r = int(math.ceil(max(math.hypot(x - px, y - py) for x in (0, img.width) for y in (0, img.height)))) + 1
    big = Image.new("RGBA", (2 * r + 1, 2 * r + 1), (0, 0, 0, 0))
    big.paste(img, (r - px, r - py))
    big = big.rotate(-angle, resample=Image.NEAREST)
    return big, (r, r)


def paste(canvas: Image.Image, img: Image.Image, anchor, off, alpha: float = 1.0):
    if alpha < 1.0:
        a = np.array(img)
        a[..., 3] = (a[..., 3] * alpha).astype(np.uint8)
        img = Image.fromarray(a)
    canvas.alpha_composite(img, (0, 0)) if False else None
    x, y = int(round(anchor[0] - off[0])), int(round(anchor[1] - off[1]))
    # clip manually (alpha_composite refuses negative/oversize destinations)
    sx0, sy0 = max(0, -x), max(0, -y)
    sx1, sy1 = min(img.width, canvas.width - x), min(img.height, canvas.height - y)
    if sx1 <= sx0 or sy1 <= sy0:
        return
    canvas.alpha_composite(img.crop((sx0, sy0, sx1, sy1)), (x + sx0, y + sy0))


# ------------------------------------------------------------------ arena
def build_floor(atlas: str) -> Image.Image:
    info = json.load(open(SPR / "tiles" / f"{atlas}_atlas.json"))
    sheet = png(f"tiles/{atlas}_atlas")
    cells = info["cells"]
    rnd = random.Random(atlas)

    def cell(name):
        c = cells[name]
        return sheet.crop((c["col"] * 16, c["row"] * 16, c["col"] * 16 + 16, c["row"] * 16 + 16))

    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    floors = ["floor_0", "floor_0", "floor_1", "floor_2", "floor_3", "floor_0", "floor_detail_0", "floor_rubble_0"]
    for ty in range(H // 16):
        for tx in range(W // 16):
            if ty == 0 or ty == H // 16 - 1 or tx == 0 or tx == W // 16 - 1:
                name = f"wall_top_{rnd.randrange(3)}"
            elif ty == 1:
                name = rnd.choice(["wall_face_0", "wall_face_0", "wall_face_1"])
            else:
                name = rnd.choice(floors)
            img.alpha_composite(cell(name), (tx * 16, ty * 16))
    # the wall face runs along the top of the floor; give the side/bottom walls a face too
    for tx in range(1, W // 16 - 1):
        pass
    return img


def facing_row(angle_deg: float):
    """row index (0 down, 1 side, 2 up) and flip for a facing angle (screen coordinates)."""
    c, s = math.cos(math.radians(angle_deg)), math.sin(math.radians(angle_deg))
    if abs(c) > abs(s) * 1.0:
        return 1, c < 0
    return (0, False) if s > 0 else (2, False)


# ------------------------------------------------------------------ shapes
YY, XX = np.mgrid[0:H, 0:W]
PX, PY = XX + 0.5, YY + 0.5
FLOOR_MASK = (PX >= FLOOR[0]) & (PX <= FLOOR[2]) & (PY >= FLOOR[1]) & (PY <= FLOOR[3])


def angdiff(a, b):
    return (a - b + 180) % 360 - 180


def m_cone(o, aim, half, r):
    dx, dy = PX - o[0], PY - o[1]
    d = np.hypot(dx, dy)
    a = np.degrees(np.arctan2(dy, dx))
    return (d <= r) & (np.abs(angdiff(a, aim)) <= half)


def m_line(o, aim, w, L):
    u = (math.cos(math.radians(aim)), math.sin(math.radians(aim)))
    dx, dy = PX - o[0], PY - o[1]
    al = dx * u[0] + dy * u[1]
    pe = -dx * u[1] + dy * u[0]
    if L is None:
        L = ray_to_wall(o, aim)
    return (al >= 0) & (al <= L) & (np.abs(pe) <= w / 2)


def m_circle(c, r):
    return np.hypot(PX - c[0], PY - c[1]) <= r


def m_ring(c, r0, r1):
    d = np.hypot(PX - c[0], PY - c[1])
    return (d >= r0) & (d <= r1)


def m_rect(c, w, h, aim=0):
    return m_line((c[0] - math.cos(math.radians(aim)) * w / 2, c[1] - math.sin(math.radians(aim)) * w / 2), aim, h, w)


def ray_to_wall(o, aim):
    ux, uy = math.cos(math.radians(aim)), math.sin(math.radians(aim))
    best = 1e9
    for t in np.arange(0, 400, 1.0):
        x, y = o[0] + ux * t, o[1] + uy * t
        if not (FLOOR[0] <= x <= FLOOR[2] and FLOOR[1] <= y <= FLOOR[3]):
            return t
    return best


def m_shadow(o, c, half_w):
    """The part behind a pillar at c (half width half_w) as seen from o."""
    dx, dy = c[0] - o[0], c[1] - o[1]
    d = math.hypot(dx, dy)
    aim = math.degrees(math.atan2(dy, dx))
    half = math.degrees(math.atan2(half_w, d))
    pxd = np.hypot(PX - o[0], PY - o[1])
    return m_cone(o, aim, half, 999) & (pxd > d)


# ------------------------------------------------------------------ the attack model
BOSS_NAMES = {
    "hoarfang": "Hoarfang the Tyrant", "orc_warchief": "The Orc Warchief", "ocul": "Ocul the Seven-Eyed",
    "morrowgrim": "Morrowgrim", "leagueswallow": "Leagueswallow", "dawnkeeper": "The Dawnkeeper",
    "grusk": "Grusk the Unthawed", "ferrun": "Ferrun the Rivet Saint", "foreman": "The Foreman",
    "halrec": "Ser Halrec the Forsworn", "hael": "Hael the Mazewright", "nightfather": "Nightfather",
    "veyran": "Duke Veyran", "vhal": "Vhal the Blighted Pilgrim", "curator": "The Curator",
    "last_vigil": "The Last Vigil", "mute_sovereign": "The Mute Sovereign", "likeness": "The Likeness",
    "hollowmaw": "Old Hollowmaw",
}
BOSS_ATLAS = {
    "hoarfang": "rimehollow", "grusk": "rimehollow", "orc_warchief": "shale_waste", "ocul": "burning_court",
    "morrowgrim": "lantern_caves", "leagueswallow": "saltdeep", "dawnkeeper": "first_light",
    "ferrun": "iron_barrow", "foreman": "verdigris_shaft", "halrec": "sanguine_bastion", "veyran": "sanguine_bastion",
    "hael": "echo_bastion", "nightfather": "gloomwold", "vhal": "long_roads", "curator": "undercroft",
    "last_vigil": "pale_sanctum", "mute_sovereign": "ashfall_range", "likeness": "gilded_ruin",
    "hollowmaw": "sump",
}
BOSS_NAMES = {simids.sim_id(k): v for k, v in BOSS_NAMES.items()}
BOSS_ATLAS = {simids.sim_id(k): v for k, v in BOSS_ATLAS.items()}
DELVERS = ["dwarf_vanguard", "elf_ranger", "human_striker"]

# attacks flagged hits=False deal no damage, so nobody flashes
ATTACKS: list[dict] = []


def atk(boss, strip, name, warn, shape, dl, survive, **kw):
    # the strips and map keys carry the simulation's ids and move names (simids.py)
    boss, strip = simids.sim_id(boss), simids.first(boss, strip)
    d = dict(boss=boss, strip=strip, name=name, warn=warn, shape=shape, dl=dl, survive=survive)
    d.update(kw)
    ATTACKS.append(d)


# ---- shape spec: dict(kind=..., ...). kinds: cone(half,r) line(w,L) circle(r,at) ring(r0,r1) whole rect(w,h,at,aim)
def cone(full, r):
    return dict(kind="cone", half=full / 2, r=r)


def line(w, L=None):
    return dict(kind="line", w=w, L=L)


def circ(r, at="targets"):
    return dict(kind="circle", r=r, at=at)


def ring(r0, r1):
    return dict(kind="ring", r0=r0, r1=r1)


def whole():
    return dict(kind="whole")


def rect(w, h, at, aim=0):
    return dict(kind="rect", w=w, h=h, at=at, aim=aim)


# ===================== HOARFANG (rimehollow) =====================
atk("hoarfang", "cleave", "Cleave", 20, cone(90, 72), [(8, 46), (-66, -2), (62, -34)],
    "Walk behind him or out of the cone.", el="cut", aim="d0")
atk("hoarfang", "charge", "Charge", 30, line(32), [(92, 8), (70, -44), (-26, 36)],
    "Step 20 px off the line, or put a pillar on it.", el="blunt", aim="d0", origin=(OX - 74, OY), dash=8,
    status=("stun", 0))
atk("hoarfang", "icefall", "Icefall", 36, circ(32), [(-60, 18), (62, 14), (4, 46)],
    "Keep walking and never double back.", el="cold", aim="down",
    waves=[0, 24, 48], moves={0: [(0, -60, 18), (36, -60, -40), (84, 40, -40)], 1: [(0, 62, 14), (36, 62, 50), (84, -10, 50)],
                              2: [(0, 4, 46), (36, 4, 46), (72, -70, 46), (84, -70, 46)]}, cold_edge=True)
atk("hoarfang", "howl", "Winter Howl", 48, whole(), [(-70, 10), (95, 8), (8, 44)],
    "Shelter behind a pillar: a pillar between his centre and yours stops the stun.", el="cold", aim="down",
    pillar=(OX + 30, OY), status=("stun", 60), cold_edge=True)

# ===================== ORC WARCHIEF (shale_waste) =====================
atk("orc_warchief", "cleave", "Cleave", 24, cone(150, 48), [(6, 38), (-56, 6), (58, -30)],
    "Roll through towards his back; Guard halves it.", el="cut", aim="d0")
atk("orc_warchief", "skull_splitter", "Skull Splitter", 30, circ(24, "d0"), [(10, 50), (-62, -4), (58, -28)],
    "Move 24 px, then punish.", el="blunt", aim="d0", status=("stun", 30))
atk("orc_warchief", "war_cry", "War Cry", 36, circ(104, "boss"), [(0, 40), (-76, -6), (84, 22)],
    "Decide who stands farthest: he marks the farthest delver for his next two patterns.", el="blunt",
    aim="down", impact_boss=False)
atk("orc_warchief", "war_banner", "War Banner", 45, circ(96, "banner"), [(-60, 40), (70, -20), (10, 26)],
    "Break the banner (Reeling for 120 ticks) or lead him out of the ring.", el="blunt", aim="down", hits=False,
    banner=(0, 48), persist=60)
atk("orc_warchief", "loom", "Loom", 45, circ(22, "boss"), [(-60, 40), (66, -20), (10, 52)],
    "Fight at the new range and use the longer openings.", el="blunt", aim="down", hits=False, loop_cast=75)

# ===================== OCUL (burning_court) =====================
atk("ocul", "warding", "Warding Eye", 24, circ(22, "boss"), [(-56, 40), (60, -24), (8, 52)],
    "Strike from behind.", el="fire", aim="down", hits=False, loop_cast=75, icon=0)
atk("ocul", "searing", "Searing Eye", 30, line(24), [(40, 44), (-64, 8), (66, -36)],
    "Get off the line after the lock.", el="fire", aim="d0", icon=1)
atk("ocul", "blinking", "Blinking Eye", 30, ring(32, 112), [(-70, 22), (80, 20), (-6, 40)],
    "Be within 32 px or beyond 112 px of the destination.", el="dark", aim="down", icon=2,
    dest=(OX - 74, OY + 24), ring_at="dest", teleport=True)
atk("ocul", "stone_gaze", "Stone Gaze", 24, cone(60, 160), [(46, 40), (-30, 46), (-80, -10)],
    "Face away or leave the cone.", el="dark", aim="d0", icon=3, status=("petrification", 45))
atk("ocul", "draining", "Draining Eye", 36, circ(160, "d0"), [(-84, 40), (100, 30), (-20, -22)],
    "Get 160 px away from the mark.", el="dark", aim="down", icon=4, impact_boss=False)
atk("ocul", "mirror", "Mirror Eye", 24, circ(22, "boss"), [(-60, 40), (68, 30), (10, 54)],
    "Strike the open brow: the images' brows are shut.", el="fire", aim="down", hits=False, icon=5,
    ghosts=[(-56, -34), (56, 34)])
atk("ocul", "stilling", "Stilling Eye", 48, whole(), [(-72, 14), (80, -22), (10, 46)],
    "Look away on the last tick.", el="dark", aim="down", icon=6, status=("stun", 45))
atk("ocul", "lash", "Lash", 12, cone(90, 56), [(8, 40), (-56, 10), (60, -22)],
    "Step back.", el="fire", aim="d0")

# ===================== MORROWGRIM (lantern_caves) =====================
atk("morrowgrim", "rake", "Rake", 24, cone(120, 56), [(6, 42), (-62, 6), (64, -28)],
    "Roll through it or step behind.", el="cut", aim="d0")
atk("morrowgrim", "lope", "Lope", 30, line(24, 160), [(88, 8), (64, -42), (-26, 40)],
    "Sidestep with a wall behind you.", el="blunt", aim="d0", origin=(OX - 56, OY), dash=13, trail_fx="fx/morrowgrim_lope",
    status=None)
atk("morrowgrim", "dread_howl", "Dread Howl", 36, circ(136, "boss"), [(-34, 54), (76, 24), (-82, -14)],
    "Stand in a lantern's light, which the howl cannot enter, or roll on its last tick.", el="dark", aim="down",
    lanterns=[1], lantern_safe=28, status=("fear", 90), impact_boss=False)
atk("morrowgrim", "shroud", "Shroud of Doubt", 60, whole(), [(-62, 46), (72, 16), (-10, -36)],
    "Be in your own wedge before it lands; roll towards or away from the lord, never sideways.", el="dark",
    aim="down", hits=False, lanterns=[0, 1, 2], wedges=72, shroud=True)

# ===================== LEAGUESWALLOW (saltdeep) =====================
atk("leagueswallow", "tail_sweep", "Tail Sweep", 36, line(32, 192), [(78, 8), (-60, -26), (-24, 44)],
    "Cross to the far rail.", el="blunt", aim="d0", origin=(OX - 54, OY))
atk("leagueswallow", "spout", "Spout", 30, circ(24, "targets"), [(-62, 42), (62, 38), (4, -32)],
    "Step off, step back (the drenched station is out of use for 90 ticks).", el="cold", aim="down")
atk("leagueswallow", "boarding_coil", "Boarding Coil", 45, rect(64, 16, (OX, OY + 36)), [(-18, 38), (70, -22), (-66, 14)],
    "Choose your side first; melee strikes it.", el="blunt", aim="down", coil=True, persist=45)
atk("leagueswallow", "ram", "Ram", 120, whole(), [(-62, 38), (66, 28), (8, -30)],
    "The helm starts a lane change in the first 30 ticks.", el="blunt", aim="down", hits=False,
    ram=True, warn_cap=75)
atk("leagueswallow", "undertow", "Undertow", 45, whole(), [(-62, 38), (66, 28), (8, -30)],
    "Steer back out.", el="cold", aim="down", hits=False, cast_at="arena")
atk("leagueswallow", "swallow", "Swallow", 150, whole(), [(-62, -28), (66, -22), (8, 48)],
    "Be in the outer lane.", el="cold", aim="down", cast_at="arena", minus_rect=(OX - 120, OY + 26, OX + 120, OY + 58),
    warn_cap=90, impact_boss=False)

# ===================== DAWNKEEPER (first_light) =====================
atk("dawnkeeper", "lance_of_morning", "Lance of Morning", 24, line(24), [(30, 44), (-70, -4), (68, -22)],
    "Sidestep, or stand in shadow.", el="holy", aim="d0", origin=(OX, OY - 12))
atk("dawnkeeper", "gloria", "Gloria", 36, ring(64, 128), [(0, 28), (-96, 12), (68, 36)],
    "Stand inside 64 px or beyond 128 px.", el="holy", aim="down", origin=(OX, OY - 12))
atk("dawnkeeper", "mercy", "Mercy", 45, circ(32, "mercy"), [(-96, -8), (96, -8), (4, 36)],
    "Take the gift, then leave within 60 ticks.", el="holy", aim="down", origin=(OX, OY - 12), mercy=True,
    moves={0: [(0, -96, -8), (75, -96, -8), (100, -96, 40)], 1: [(0, 96, -8), (75, 96, -8), (100, 96, 40)]})
atk("dawnkeeper", "second_sun", "Second Sun", 60, cone(40, 150), [(-44, 36), (-70, -34), (64, 6)],
    "Stay out of the wedge and never cross the dial through it.", el="holy", aim=-20, origin=(OX, OY - 12),
    turn=0.4, persist=90, per_tick_hits=30)
atk("dawnkeeper", "noonfall", "Noonfall", 90, whole(), [(-74, 34), (70, 28), (-10, -36)],
    "Be in the shadow.", el="holy", aim="down", origin=(OX, OY - 12), shadow_wedge=(-60, 40),
    warn_note=(900, "the whole turn (900 to 1,800 ticks), then a 60-tick flash; shortened to 90 ticks here"),
    cast_at="boss", impact_boss=False, flash=60)

# ===================== OTHERS (one or two signature attacks) =====================
atk("grusk", "sweep", "Club Sweep", 20, cone(120, 64), [(6, 42), (-60, 6), (62, -28)],
    "Behind him or out.", el="blunt", aim="d0")
atk("grusk", "breath", "Rime Breath", 30, cone(60, 112), [(40, 36), (-56, 12), (62, -30)],
    "Sidestep or use a pillar.", el="cold", aim="d0", status=("chill", 60), cold_edge=True)
atk("ferrun", "hammer", "Rivet Hammer", 20, cone(90, 64), [(6, 40), (-60, 6), (62, -28)],
    "Behind him or out.", el="blunt", aim="d0")
atk("ferrun", "forge_brand", "Forge Brand", 24, ring(48, 112), [(0, 26), (-72, 24), (74, -30)],
    "Inside 48 px or beyond 112 px.", el="fire", aim="down")
atk("foreman", "pick_swing", "Pick Swing", 24, cone(90, 64), [(6, 40), (-60, 6), (62, -28)],
    "Behind him or out.", el="pierce", aim="d0")
atk("halrec", "lunge", "Perjury Lunge", 30, line(32, 160), [(88, 8), (62, -42), (-26, 40)],
    "Step off after the lock.", el="pierce", aim="d0", origin=(OX - 56, OY), dash=10, trail_fx="fx/halrec_lunge")
atk("halrec", "shackle_ring", "Shackle Ring", 24, ring(40, 104), [(0, 24), (-74, 24), (70, -34)],
    "Hug him or go beyond 104.", el="blunt", aim="down")
atk("hael", "lance", "Echo Lance", 30, line(24), [(40, 44), (-64, 8), (66, -36)],
    "Put a wall between you and him.", el="dark", aim="d0")
atk("nightfather", "reaping_arm", "Reaping Arm", 24, cone(140, 72), [(6, 46), (-64, 4), (66, -32)],
    "Roll through. Stay near light and you are not the target.", el="dark", aim="d0")
atk("veyran", "crimson_arc", "Crimson Arc", 20, cone(120, 72), [(6, 46), (-66, 4), (66, -34)],
    "Behind him.", el="cut", aim="d0")
atk("vhal", "litany", "Litany", 36, ring(48, 112), [(0, 26), (-74, 24), (70, -34)],
    "Stand inside 48 px or beyond 112 px.", el="dark", aim="down")
atk("curator", "index", "Index", 24, cone(90, 72), [(6, 46), (-64, 4), (66, -32)],
    "Roll through.", el="cut", aim="d0")
atk("last_vigil", "toll", "Vesper Toll", 24, ring(48, 128), [(0, 26), (-80, 24), (78, -34)],
    "Inside 48 px or beyond 128 px.", el="dark", aim="down")
atk("mute_sovereign", "edict", "Edict", 36, line(24), [(40, 44), (-64, 8), (66, -36)],
    "Sidestep 24 px.", el="dark", aim="d0")
atk("likeness", "shatterglass", "Shatterglass", 24, ring(40, 120), [(0, 24), (-76, 22), (72, -34)],
    "Within 40 px or beyond 120 px.", el="cut", aim="down")

# ------------------------------------------------------------------ timeline builders
BOSS_FOOT = {64: 16, 128: 32, 192: 48}  # body centre to feet, by frame height
NEW_FRAME = {128: "warden", 192: "lord"}  # frames of the bosses drawn at the new sizes


def grown(a: dict, d: float) -> dict:
    """The attack at the new size: shapes measured from the boss's centre grow by d (his radius increase), a
    dash's width by 2d, and the delvers (offsets from the centre) move out by d."""
    import copy
    a = copy.deepcopy(a)
    s = a["shape"]
    k = s["kind"]
    if k == "cone":
        s["r"] += d
    elif k == "circle" and s.get("at") == "boss":
        s["r"] += d
    elif k == "ring" and a.get("ring_at") != "dest":
        s["r0"] += d
        s["r1"] += d
    elif k == "line":
        if s.get("L") is not None:
            s["L"] += d
        if a.get("dash"):
            s["w"] += 2 * d

    def out(dx, dy):
        n = math.hypot(dx, dy)
        return (dx, dy) if n < 1e-6 else (dx + dx / n * d, dy + dy / n * d)
    a["dl"] = [out(dx, dy) for dx, dy in a["dl"]]
    if a.get("moves"):
        a["moves"] = {i: [(t,) + out(x, y) for t, x, y in mv] for i, mv in a["moves"].items()}
    if a.get("lantern_safe"):
        pass
    return a


class Timeline:
    """Everything that happens in one attack, resolved tick by tick."""

    def __init__(self, a: dict):
        fh = sheet_info(f"boss/{a['boss']}_idle")["frame"][1]
        if fh in NEW_FRAME:
            from fam_fx_bosses import RADIUS
            old, new = RADIUS[a["boss"]]
            a = grown(a, float(new - old))
        self.a = a
        self.boss = a["boss"]
        self.O = a.get("origin", (OX, OY))
        self.warn = a.get("warn_cap", a["warn"])
        self.atlas = a.get("atlas", BOSS_ATLAS[self.boss])
        self.floor = build_floor(self.atlas)
        self.skey = f"boss/{self.boss}_{a['strip']}"
        self.sm = sheet_info(self.skey)
        self.idle = sheet_info(f"boss/{self.boss}_idle")
        self.bfoot = BOSS_FOOT.get(self.sm["frame"][1], 16)
        self.dpos0 = [(self.O[0] + dx, self.O[1] + dy) for dx, dy in a["dl"]]
        self.moves = a.get("moves", {})
        self.fxlist: list[dict] = []
        self.hits: list[tuple] = []  # (delver, tick, element)
        self.waves: list[dict] = []
        self.fxm = MAP_B.get(f"boss:{self.boss}:{a['strip']}", {})
        self.missing = [k for k in ("cast", "travel", "impact", "reuse") if False]
        self.aim = self.resolve_aim(a.get("aim", "down"))
        self.dash_dist = 0.0
        self.dash_speed = a.get("dash", 0)
        self.build()

    # -- positions
    def dpos(self, i: int, t: float):
        mv = self.moves.get(i)
        x0, y0 = self.dpos0[i]
        if not mv:
            return x0, y0, False
        kf = [(k, self.O[0] + x, self.O[1] + y) for k, x, y in mv]
        if t <= kf[0][0]:
            return kf[0][1], kf[0][2], False
        for (ta, xa, ya), (tb, xb, yb) in zip(kf, kf[1:]):
            if ta <= t < tb:
                f = (t - ta) / (tb - ta)
                return xa + (xb - xa) * f, ya + (yb - ya) * f, (xa, ya) != (xb, yb)
        return kf[-1][1], kf[-1][2], False

    def body(self, i, t):
        x, y, _ = self.dpos(i, t)
        return x, y - 8

    def resolve_aim(self, aim):
        if aim == "down":
            return 90.0
        if aim == "d0":
            bx, by = self.body(0, 0)
            return math.degrees(math.atan2(by - self.O[1], bx - self.O[0]))
        return float(aim)

    # -- shape of one wave at its start
    def comps(self, start: int):
        a, s = self.a, self.a["shape"]
        k = s["kind"]
        o = self.O
        out = []
        if k == "cone":
            out.append((m_cone(o, self.aim, s["half"], s["r"]), o))
        elif k == "line":
            out.append((m_line(o, self.aim, s["w"], s["L"]), o))
        elif k == "ring":
            c = a["dest"] if a.get("ring_at") == "dest" else o
            out.append((m_ring(c, s["r0"], s["r1"]), c))
        elif k == "whole":
            out.append((np.ones((H, W), bool), o))
        elif k == "rect":
            out.append((m_rect(s["at"], s["w"], s["h"], s["aim"]), s["at"]))
        elif k == "circle":
            at = s["at"]
            if at == "boss":
                pts = [o]
            elif at == "banner":
                pts = [(o[0] + a["banner"][0], o[1] + a["banner"][1])]
            elif at == "mercy":
                pts = [(o[0] - 96, o[1] - 8), (o[0] + 96, o[1] - 8), (o[0] + 4, o[1] + 44)]
            elif at == "d0":
                pts = [self.body(0, start)]
            else:
                pts = [self.body(i, start) for i in range(3)]
            for p in pts:
                out.append((m_circle(p, s["r"]), p))
        # subtractions
        minus = np.zeros((H, W), bool)
        if a.get("lantern_safe"):
            for i in a.get("lanterns", []):
                lx, ly = self.lantern(i, start)
                minus |= m_circle((lx, ly), a["lantern_safe"])
        if a.get("pillar"):
            minus |= m_shadow(o, a["pillar"], 16)
        if a.get("wedges"):
            for i in range(3):
                lx, ly = self.lantern(i, start)
                ang = math.degrees(math.atan2(ly - o[1], lx - o[0]))
                minus |= m_cone(o, ang, a["wedges"] / 2, 999)
        if a.get("minus_rect"):
            x0, y0, x1, y1 = a["minus_rect"]
            minus |= (PX >= x0) & (PX <= x1) & (PY >= y0) & (PY <= y1)
        if a.get("shadow_wedge"):
            ang = math.degrees(math.atan2(self.body(0, start)[1] - o[1], self.body(0, start)[0] - o[0]))
            minus |= m_cone(o, ang, 20, 999)
        return [(m & ~minus, org) for m, org in out]

    def lantern(self, i, t):
        x, y, _ = self.dpos(i, t)
        return x + 12, y - 4

    # -- build the schedule
    def build(self):
        a = self.a
        wstarts = a.get("waves", [0])
        warn = self.warn
        if a.get("mercy"):
            wstarts = [0, 45]
        self.R = []
        for n, st in enumerate(wstarts):
            wr = dict(start=st, warn=warn)
            if a.get("mercy"):
                wr["warn"] = 45 if n == 0 else 60
                wr["gift"] = n == 0
            wr["R"] = st + wr["warn"]
            wr["comps"] = self.comps(st)
            self.waves.append(wr)
            self.R.append(wr["R"])
        self.attack_ticks = max(1, round(self.sm["frames"] * TICK / self.sm["fps"]))
        self.dash_ticks = 0
        # dash
        if self.dash_speed:
            L = self.a["shape"].get("L") or ray_to_wall(self.O, self.aim)
            self.dash_len = max(0.0, min(L, ray_to_wall(self.O, self.aim) - 18))
            self.dash_ticks = int(math.ceil(self.dash_len / self.dash_speed))
        # hits
        hit_el = a["el"]
        if a.get("hits", True):
            for n, wr in enumerate(self.waves):
                if wr.get("gift"):
                    continue
                self.persist_hits = []
                for i in range(3):
                    t_hit = wr["R"]
                    bx, by = self.body(i, wr["start"] if a.get("waves") else wr["R"])
                    inside = any(m[min(H-1,max(0,int(by))), min(W-1,max(0,int(bx)))] for m, _ in wr["comps"])
                    if a.get("waves"):  # shape locked at the start; the delver is judged where it stands at R
                        bx, by = self.body(i, wr["R"])
                        inside = any(m[min(H-1,max(0,int(by))), min(W-1,max(0,int(bx)))] for m, _ in wr["comps"])
                    if inside:
                        if self.dash_speed:
                            bx0, by0 = self.body(i, 0)
                            al = (bx0 - self.O[0]) * math.cos(math.radians(self.aim)) + (by0 - self.O[1]) * math.sin(math.radians(self.aim))
                            t_hit = wr["R"] + max(0, int(math.ceil((al - 16) / self.dash_speed)))
                        self.hits.append((i, t_hit, hit_el))
        # persistent zone (re-test every per_tick_hits)
        self.persist = a.get("persist", 0)
        if a.get("turn"):
            for k in range(1, 4):
                t = self.waves[-1]["R"] + a["per_tick_hits"] * k
                if t > self.waves[-1]["R"] + self.persist:
                    break
                m = self.turned_mask(t)
                for i in range(3):
                    bx, by = self.body(i, t)
                    if m[min(H-1,max(0,int(by))), min(W-1,max(0,int(bx)))]:
                        self.hits.append((i, t, hit_el))
        # total length
        last_R = max(self.R)
        end_fx = last_R + max(self.attack_ticks, self.dash_ticks, 14)
        if self.persist:
            end_fx = max(end_fx, last_R + self.persist)
        if a.get("flash"):
            end_fx = max(end_fx, last_R + a["flash"])
        if self.hits:
            end_fx = max(end_fx, max(h[1] for h in self.hits) + 14)
        self.total = end_fx + FOLLOW
        self.build_fx()

    def turned_mask(self, t):
        a = self.a
        R0 = self.waves[-1]["R"]
        ang = self.aim + a["turn"] * (t - self.waves[0]["start"])
        return m_cone(self.O, ang, a["shape"]["half"], a["shape"]["r"])

    # -- effects
    def fxspec(self, key):
        return self.fxm.get(key) or None

    def add(self, key, start, anchor, **kw):
        if key not in MANIFEST:
            return
        d = dict(key=key, start=start, anchor=anchor)
        d.update(kw)
        self.fxlist.append(d)

    def build_fx(self):
        a, fm = self.a, self.fxm
        rot = fm.get("rotate", False)
        ang = self.aim if rot else None
        o = self.O
        R0 = self.R[0]
        self.missing = []
        if not fm or not any(k in fm for k in ("cast", "travel", "impact", "reuse")):
            self.missing.append("no effect parts in map_bosses.json")
        cast, travel, impact, reuse = fm.get("cast"), fm.get("travel"), fm.get("impact"), fm.get("reuse")
        el = a["el"]
        elkey = {"cut": "cut", "blunt": "blunt", "cold": "cold", "fire": "fire", "dark": "dark", "holy": "holy",
                 "pierce": "cut"}.get(el, "blunt")
        # cast
        loop_for = a.get("loop_cast")
        if cast and cast in MANIFEST and not a.get("turn"):
            where = a.get("cast_at", "boss")
            if self.boss == "morrowgrim" and a["strip"] == "shroud":
                for i in range(3):
                    self.add(cast, R0, ("d", i, 0, -8), loop_for=60, scale=1.0)
            elif where == "arena":
                self.add(cast, R0, (OX, OY), loop_for=loop_for)
            elif a["strip"] == "howl":
                self.add(cast, R0, o)
            else:
                self.add(cast, R0, o, angle=ang, loop_for=loop_for)
        # howl: ring after landing
        if self.boss == "hoarfang" and a["strip"] == "howl":
            self.add("fx/howl_ring", R0 + 8, o, scale=3.0)
        # travel
        mode = None
        if travel and travel in MANIFEST:
            anch = fm.get("anchor")
            if self.a.get("dash"):
                mode = "trail"
            elif anch == "line" or (anch == "caster" and a["shape"]["kind"] == "line"):
                mode = "tile"
            elif anch == "ground":
                mode = "drop"
            else:
                mode = "trail" if self.a.get("dash") else None
        if self.a.get("trail_fx") and self.a["trail_fx"] in MANIFEST and not (travel and mode):
            travel, mode = self.a["trail_fx"], "trail"
        if travel and mode is None:  # a cone's breath: the strip itself is the effect, aimed like a cast
            self.add(travel, R0, o, angle=self.aim if rot else None)
        elif travel and mode == "tile":
            self.add(travel, R0, o, angle=self.aim, tile=True, length=ray_to_wall(o, self.aim) if a["shape"].get("L") is None else a["shape"]["L"], loop_for=12)
        elif travel and mode == "trail":
            self.add(travel, R0, o, angle=self.aim, trail=True, loop_for=self.dash_ticks)
        elif travel and mode == "drop":
            for n, wr in enumerate(self.waves):
                for m, org in wr["comps"]:
                    self.add(travel, wr["R"] - 6, org, drop=True, loop_for=6)
        # impact part of the map
        imp = impact or (reuse if (a["shape"]["kind"] == "circle" or fm.get("anchor") == "ground") and not cast else None)
        if self.boss == "hoarfang" and a["strip"] == "icefall":
            imp = "fx/icefall_impact"
        if imp and imp in MANIFEST and imp != cast:
            for n, wr in enumerate(self.waves):
                if wr.get("gift"):
                    continue
                if self.boss == "orc_warchief" and a["strip"] == "war_banner":
                    continue
                if a["shape"]["kind"] == "circle" and a["shape"]["at"] not in ("boss",):
                    for m, org in wr["comps"]:
                        if a["strip"] in ("mercy",):
                            continue
                        self.add(imp, wr["R"], org, scale=1.0)
                elif a.get("impact_boss") is not False and a["strip"] not in ("howl",):
                    self.add(imp, wr["R"] + 0, o if a["shape"]["kind"] in ("circle", "ring", "whole") else o)
        # banner pole
        if a.get("banner"):
            bx, by = o[0] + a["banner"][0], o[1] + a["banner"][1]
            self.add("fx/orc_warchief_war_banner", R0, (bx, by), loop_for=60)
            self.add("fx/orc_warchief_banner_aura", R0, (bx, by), loop_for=a["persist"])
        if a.get("coil"):
            self.add("fx/leagueswallow_coil", R0, a["shape"]["at"], loop_for=a["persist"])
        if a.get("mercy"):
            for wr in self.waves[:1]:
                for m, org in wr["comps"]:
                    self.add("fx/dawnkeeper_mercy", wr["R"] - 30, org, loop_for=60)
        if a.get("turn"):
            self.add(cast, R0, o, angle=self.aim, loop_for=self.persist, turn=a["turn"])
        if a.get("flash"):
            self.add("fx/world_noonfall_close", R0 + 10, o, scale=2.0)
        if a.get("ram"):
            self.add("fx/hit_heavy", R0, (OX, OY + 58), scale=6.0)
        if self.boss == "hoarfang" and a["strip"] == "charge":
            pass
        # lanterns drawn for the whole run
        for i in a.get("lanterns", []):
            self.add("fx/morrowgrim_lantern", 0, ("d", i, 12, -4), loop_for=9999)
        # hits: element impact + status
        for i, t, e in self.hits:
            k = {"cut": "cut", "pierce": "cut", "blunt": "blunt", "cold": "cold", "fire": "fire", "dark": "dark",
                 "holy": "holy"}.get(e, "blunt")
            self.add(f"fx/impact_{k}_l", t, ("d", i, 0, -10))
            st = a.get("status")
            if st and st[1] and f"fx/status_{st[0]}" in MANIFEST:
                self.add(f"fx/status_{st[0]}", t + 2, ("d", i, 0, 0), loop_for=min(st[1], 40))
        if self.boss == "ocul" and a["strip"] == "blinking":
            self.add("fx/ocul_eyes", 0, (a["dest"][0], a["dest"][1] - 30), frameidx=2, loop_for=9999, scale=2.0)
        # ocul eye icon
        if a.get("icon") is not None:
            self.add("fx/ocul_eyes", 0, (self.O[0], self.O[1] - 52), frameidx=a["icon"], loop_for=9999, scale=2.0)

    # -- boss pose
    def boss_state(self, t):
        a = self.a
        R0, Rl = self.R[0], self.R[-1]
        pos = self.O
        if a.get("teleport") and t >= R0:
            pos = a["dest"]
        elif self.dash_speed and t >= R0:
            d = min(self.dash_len, self.dash_speed * (t - R0))
            pos = (self.O[0] + math.cos(math.radians(self.aim)) * d, self.O[1] + math.sin(math.radians(self.aim)) * d)
        # animation
        if t < R0:
            idx, key = 0, self.skey
        else:
            Rk = max(r for r in self.R if r <= t)
            idx = int((t - Rk) * self.sm["fps"] / TICK)
            key = self.skey
            if idx >= self.sm["frames"]:
                dashing = self.dash_speed and t < R0 + self.dash_ticks
                if dashing or t < Rl:
                    idx = self.sm["frames"] - 1 if dashing else 0
                else:
                    key = f"boss/{self.boss}_idle"
                    idx = int(t * self.idle["fps"] / TICK) % self.idle["frames"]
        return key, idx, pos


def telegraph_layer(tl: Timeline, t: int) -> np.ndarray:
    """RGBA float layer (H, W, 4) for this tick, plus edges as (H,W) bool + colour."""
    a = tl.a
    fill = np.zeros((H, W, 4), np.float32)
    for wr in tl.waves:
        st, R = wr["start"], wr["R"]
        if not (st <= t < R + 3 + (tl.persist if wr is tl.waves[-1] and a.get("persist") else 0)):
            continue
        col = LAN if wr.get("gift") else SIG
        edge_col = col
        if t < R:
            p = min(1.0, (t - st + 1) / wr["warn"])
            alpha = 0.45
            solid = True
        elif t < R + 3:
            p, alpha, solid = 1.0, 0.62, True
        else:
            p, alpha, solid = 1.0, 0.22, True
        comps = wr["comps"]
        if a.get("turn") and t >= R:
            ang = tl.aim + a["turn"] * (t - wr["start"])
            comps = [(m_cone(tl.O, ang, a["shape"]["half"], a["shape"]["r"]), tl.O)]
        elif a.get("turn"):
            ang = tl.aim + a["turn"] * (t - st)
            comps = [(m_cone(tl.O, ang, a["shape"]["half"], a["shape"]["r"]), tl.O)]
        for m, org in comps:
            mc = m & FLOOR_MASK
            if not mc.any():
                continue
            d = np.hypot(PX - org[0], PY - org[1])
            dmin, dmax = d[mc].min(), d[mc].max()
            grown = mc & (d <= dmin + (dmax - dmin) * p + 0.5)
            if a["shape"]["kind"] == "whole" and a["strip"] != "second_sun":
                pass
            # edge of the full shape
            er = m.copy()
            for sh in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                er &= np.roll(m, sh, axis=(0, 1))
            edge = m & ~er & FLOOR_MASK
            # do not draw an edge along the arena boundary
            fa = np.array(col, np.float32) / 255.0
            sel = grown
            fill[sel, :3] = fa
            fill[sel, 3] = np.maximum(fill[sel, 3], alpha)
            fill[edge, :3] = fa
            fill[edge, 3] = 1.0
            if a.get("cold_edge"):
                inner = er & ~(er & np.roll(er, (1, 0), axis=(0, 1)) & np.roll(er, (-1, 0), axis=(0, 1)) & np.roll(er, (0, 1), axis=(0, 1)) & np.roll(er, (0, -1), axis=(0, 1))) & FLOOR_MASK
                fr = np.array(FRO, np.float32) / 255.0
                fill[inner, :3] = fr
                fill[inner, 3] = 0.8
    return fill


def fx_frame_idx(d, t):
    m = MANIFEST[d["key"]]
    if "frameidx" in d:
        return d["frameidx"]
    el = (t - d["start"]) * m["fps"] / TICK
    n = m["frames"]
    if d.get("loop_for") or m.get("loop"):
        return int(el) % n
    return int(el)


def render(tl: Timeline) -> list[Image.Image]:
    a = tl.a
    frames = []
    dsheet = {i: f"delver/{DELVERS[i]}" for i in range(3)}
    hitflash = {i: [] for i in range(3)}
    for i, t, e in tl.hits:
        hitflash[i] += [t, t + 1]
    for t in range(tl.total):
        canvas = tl.floor.copy()
        # telegraph under the actors
        layer = telegraph_layer(tl, t)
        base = np.array(canvas).astype(np.float32)
        al = layer[..., 3:4]
        base[..., :3] = base[..., :3] * (1 - al) + layer[..., :3] * 255 * al
        canvas = Image.fromarray(base.astype(np.uint8))
        # pillar
        if a.get("pillar"):
            px, py = a["pillar"]
            sprite = frame("tiles/rimehollow_pillar", 0)
            paste(canvas, sprite, (px, py + 16), (8, 31))
            pimg = sprite
        actors = []
        key, idx, bpos = tl.boss_state(t)
        actors.append((bpos[1] + tl.bfoot, "boss", key, idx, bpos))
        for i in range(3):
            actors.append((tl.dpos(i, t)[1], "d", i))
        actors.sort(key=lambda z: z[0])
        for z in actors:
            if z[1] == "boss":
                _, _, key, idx, bpos = z
                m = sheet_info(key)
                if m["rows"] == 3:
                    row, flip = facing_row(tl.aim)
                else:
                    row, flip = 0, False
                if a.get("teleport") and t < tl.R[0]:
                    pass
                img = frame(key, idx, row)
                px, py = m["pivot"]
                foot = (bpos[0], bpos[1] + tl.bfoot)
                # shadow
                rx = max(14.0, m["frame"][0] * 0.3)  # as wide as the game draws it
                ImageDraw.Draw(canvas, "RGBA").ellipse((foot[0] - rx, foot[1] - rx * 0.2, foot[0] + rx, foot[1] + rx * 0.2),
                                                       fill=tuple(style.SHADOW))
                im2, off = placed(img, (px, py), flip=flip)
                paste(canvas, im2, foot, off)
            else:
                i = z[2]
                x, y, moving = tl.dpos(i, t)
                bx, by = tl.O if True else (0, 0)
                # face the boss
                cur = tl.boss_state(t)[2]
                ang = math.degrees(math.atan2(cur[1] - y, cur[0] - x))
                if moving:
                    nx, ny, _ = tl.dpos(i, t + 1)
                    ang = math.degrees(math.atan2(ny - y, nx - x))
                row, flip = facing_row(ang)
                anim = "walk" if moving else "idle"
                m = sheet_info(f"{dsheet[i]}_{anim}")
                fi = int(t * m["fps"] / TICK) % m["frames"]
                img = frame(f"{dsheet[i]}_{anim}", fi, row, look0=True)
                if t in hitflash[i]:
                    img = white(img)
                ImageDraw.Draw(canvas, "RGBA").ellipse((x - 8, y - 2, x + 8, y + 2), fill=tuple(style.SHADOW))
                im2, off = placed(img, m["pivot"], flip=flip)
                paste(canvas, im2, (x, y), off)
        # ghosts (mirror eye)
        if a.get("ghosts") and t >= tl.R[0]:
            for gx, gy in a["ghosts"]:
                g = frame(tl.skey, 0, 0)
                m = sheet_info(tl.skey)
                paste(canvas, g, (tl.O[0] + gx, tl.O[1] + gy + tl.bfoot), m["pivot"], alpha=0.55)
        # effects
        for d in tl.fxlist:
            life = d.get("loop_for")
            m = MANIFEST[d["key"]]
            dur = life if life else m["frames"] * TICK / m["fps"]
            if "frameidx" in d:
                dur = 9999
            if not (d["start"] <= t < d["start"] + dur):
                continue
            fi = fx_frame_idx(d, t)
            if fi >= m["frames"]:
                continue
            fimg = frame(d["key"], fi)
            fa = 0.6 if max(m["frame"]) >= 150 else 1.0  # the big glare/ring sheets are opaque art: drawn see-through
            anc = d["anchor"]
            if isinstance(anc, tuple) and anc and anc[0] == "d":
                _, i, ox_, oy_ = anc
                x, y, _ = tl.dpos(i, t)
                anc = (x + ox_, y + oy_)
            ang = d.get("angle")
            scale = d.get("scale", 1.0)
            if m.get("radius_px") and "scale" not in d:
                sh = a["shape"]
                want = sh.get("r", sh.get("r1"))
                if want:
                    scale = max(0.25, min(6.0, float(want) / float(m["radius_px"])))
            if d.get("turn"):
                ang = tl.aim + d["turn"] * (t - tl.waves[0]["start"])
            if d.get("tile"):
                L = d["length"]
                fw, fh = m["frame"]
                strip = Image.new("RGBA", (int(L) + fw, fh), (0, 0, 0, 0))
                x = 0
                while x < L:
                    strip.paste(fimg, (x, 0))
                    x += fw
                strip = strip.crop((0, 0, int(L), fh))
                im2, off = placed(strip, m["pivot"], ang)
                paste(canvas, im2, anc, off, fa)
                continue
            if d.get("trail"):
                key2, idx2, bpos = tl.boss_state(t)
                anc = (bpos[0], bpos[1])
            if d.get("drop"):
                prog = (t - d["start"]) / 6
                anc = (anc[0], anc[1] - 90 * (1 - prog))
            fl = False
            im2, off = placed(fimg, m["pivot"], ang, scale, fl)
            paste(canvas, im2, anc, off, fa)
        # taller of the delvers' lantern etc. done; frame complete
        frames.append(canvas.convert("RGB"))
    return frames


# ------------------------------------------------------------------ output
def make_palette(frames: list[Image.Image]) -> Image.Image:
    step = max(1, len(frames) // 16)
    sample = frames[::step][:16]
    mosaic = Image.new("RGB", (W * 4, H * ((len(sample) + 3) // 4)))
    for n, f in enumerate(sample):
        mosaic.paste(f, ((n % 4) * W, (n // 4) * H))
    return mosaic.quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)


def save_gif(frames, path: Path, every: int = 1):
    """Palette shared by all frames; unchanged pixels become a transparent index so LZW stays small."""
    pal = make_palette(frames)
    use = frames[::every]
    flat = pal.getpalette()[: 255 * 3]
    out_pal = Image.new("P", (1, 1))
    out_pal.putpalette(flat + [0, 0, 0] * (256 - len(flat) // 3))
    prev = None
    q = []
    for f in use:
        cur = np.array(f.quantize(palette=pal, dither=Image.Dither.NONE))
        arr = cur.copy()
        if prev is not None:
            arr[cur == prev] = 255
        prev = cur
        im = Image.fromarray(arr.astype(np.uint8), "P")
        im.putpalette(out_pal.getpalette())
        im = im.resize((W * SCALE, H * SCALE), Image.NEAREST)
        im.info["transparency"] = 255
        q.append(im)
    durs, acc = [], 0.0
    for _ in use:
        acc += 100.0 / TICK * every  # centiseconds, remainder carried
        c = int(round(acc))
        durs.append(max(2, c) * 10)
        acc -= c
    q[0].info.pop("transparency", None)
    q[0].save(path, save_all=True, append_images=q[1:], loop=0, duration=durs, disposal=1, optimize=False)


def save_strip(frames, path: Path):
    pick = frames[::3]
    cols = 6
    rows = (len(pick) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * W, rows * H), (18, 18, 28))
    dr = ImageDraw.Draw(sheet)
    for n, f in enumerate(pick):
        x, y = (n % cols) * W, (n // cols) * H
        sheet.paste(f, (x, y))
        dr.rectangle((x, y, x + W - 1, y + H - 1), outline=(60, 60, 90))
        dr.text((x + 3, y + 2), f"t{n * 3}", fill=(255, 255, 255))
    sheet.save(path)


def build_one(a: dict) -> dict:
    tl = Timeline(a)
    frames = render(tl)
    name = f"{a['boss']}_{a['strip']}"
    gif = OUT / f"{name}.gif"
    save_gif(frames, gif)
    every = 1
    while gif.stat().st_size > 1_500_000 and every < 3:
        every += 1
        save_gif(frames, gif, every)
    save_strip(frames, OUT / f"{name}_strip.png")
    print(f"{name}: {len(frames)} frames, {gif.stat().st_size // 1024} KB" + (f" (every {every})" if every > 1 else "")
          + ("  MISSING: " + ", ".join(tl.missing) if tl.missing else ""), flush=True)
    return dict(name=name, size=gif.stat().st_size, missing=tl.missing, frames=len(frames), every=every)


def write_index(done: list[dict]):
    by_boss: dict[str, list] = {}
    for a in ATTACKS:
        nm = f"{a['boss']}_{a['strip']}"
        if any(d["name"] == nm for d in done):
            by_boss.setdefault(a["boss"], []).append(a)
    parts = ["""<!doctype html><html lang="en-GB"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Noonfall boss attack previews</title>
<style>
body{background:#12121c;color:#d6eef2;font:15px/1.5 system-ui,sans-serif;margin:0;padding:24px 16px 64px;max-width:1500px;margin-inline:auto}
h1{font-size:26px;margin:0 0 4px}h2{font-size:21px;margin:40px 0 4px;border-bottom:1px solid #343b5c;padding-bottom:6px}
p.sub{color:#8fb0c8;margin:0 0 8px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(360px,1fr));gap:18px;margin-top:14px}
.card{background:#1f2238;border:1px solid #343b5c;border-radius:6px;padding:10px}
.card img{width:100%;height:auto;image-rendering:pixelated;display:block;background:#000}
.card h3{margin:8px 0 2px;font-size:16px;color:#ffffff}
.warn{color:#f9d25c;font-variant-numeric:tabular-nums}.surv{color:#d6eef2}.note{color:#8fb0c8;font-size:13px}
a{color:#2fd0e8}
</style></head><body>
<h1>Noonfall boss attacks</h1>
<p class="sub">Animated previews at 30 ticks per second, built from the existing sprites by tools/art/preview_attacks.py. Red is the telegraph; the boss holds its wind-up frame until it lands. Click a picture for the contact strip (every 3rd frame).</p>"""]
    for boss, items in by_boss.items():
        parts.append(f"<h2>{html.escape(BOSS_NAMES[boss])}</h2>")
        parts.append('<div class="grid">')
        for a in items:
            nm = f"{boss}_{a['strip']}"
            w = a["warn"]
            note = ""
            if a.get("warn_note"):
                w = a["warn_note"][0]
                note = f'<div class="note">{html.escape(a["warn_note"][1])}</div>'
            elif a.get("warn_cap"):
                note = f'<div class="note">Shown shortened to {a["warn_cap"]} ticks.</div>'
            if a.get("waves"):
                note = '<div class="note">Three volleys, 24 ticks apart.</div>'
            if a.get("mercy"):
                note = '<div class="note">45 ticks for the gift, then 60 for the burst.</div>'
            wtxt = f"{w:,} ticks, {w / 30:.2f} s".replace(".00 s", " s")
            parts.append(
                f'<div class="card"><a href="{nm}_strip.png"><img src="{nm}.gif" alt="{html.escape(a["name"])}" loading="lazy"></a>'
                f'<h3>{html.escape(a["name"])}</h3><div class="warn">Warning {wtxt}</div>{note}'
                f'<div class="surv">{html.escape(a["survive"])}</div></div>')
        parts.append("</div>")
    parts.append("</body></html>")
    (OUT / "index.html").write_text("\n".join(parts), encoding="utf-8")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sel = sys.argv[1:]
    todo = [a for a in ATTACKS if not sel or any(a["boss"] == s or f"{a['boss']}_{a['strip']}" == s for s in sel)]
    done = []
    for a in todo:
        try:
            done.append(build_one(a))
        except Exception as e:  # keep going, report at the end
            import traceback
            traceback.print_exc()
            print("FAILED", a["boss"], a["strip"], e)
    if not sel:
        write_index(done)
        total = sum(d["size"] for d in done)
        print(f"{len(done)} gifs, {total / 1e6:.1f} MB")
    else:
        # existing previews still belong in the index
        have = [dict(name=f.stem) for f in OUT.glob("*.gif")]
        write_index(have)


if __name__ == "__main__":
    main()
