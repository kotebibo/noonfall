"""The effect spec of every essence active skill: which shapes, which palette, which size.

Each entry: (block, skill id, palette, {part: (anchor, builder)}, meta). A builder takes (palette tuple, seed).
Parts: cast (at the hand), travel (projectile, beam, dash, wave), impact (burst or summon at the target),
zone (lingering), overlay (loops on a body), marker (a sigil over a body). "wall" gives impact + zone.
A part value of ("reuse", "fx/<id>") points at an existing effect instead of drawing one.
"""

from __future__ import annotations

import style
from style import BARK, FAIR, LEATHER, SOUL_LIGHT, TAN
from . import kit as K

SPECS: list[tuple] = []


def sk(block, sid, pal, parts, **meta):
    SPECS.append((block, sid, pal, parts, meta))


C, Z, T, G, L_ = "caster", "target", "line", "ground", "line"


def flash(r=10, kind="star"):
    return lambda P, s: K.flash(P, r, kind, seed=s)


def bolt(shape="orb", L=20, r=4):
    return lambda P, s: K.bolt(P, shape, L, r, seed=s)


def beam(L, w=7, **kw):
    return lambda P, s: K.beam(P, L, w, seed=s, **kw)


def cone(R, deg=60, kind="plain"):
    return lambda P, s: K.cone(P, R, deg, kind=kind, seed=s)


def slash(R, deg=120, thick=0.34):
    return lambda P, s: K.slash(P, R, deg, thick=thick)


def burst(R, kind="ring", n=6):
    return lambda P, s: K.burst(P, R, kind, n, seed=s)


def zone(rx, ry=None, kind="pool"):
    return lambda P, s: K.zone(P, rx, ry, kind, seed=s)


def trail(L, kind="streak"):
    return lambda P, s: K.trail(P, L, kind=kind, seed=s)


def marker(g, ring=True):
    return lambda P, s: K.marker(P, g, ring)


def overlay(kind="aura", mote="spark", r=11, count=7, down=False):
    return lambda P, s: K.overlay(P, kind, mote, r, count=count, down=down, seed=s)


def summon(r=12, mote="spark"):
    return lambda P, s: K.summon(P, r, mote=mote, seed=s)


def blink(mode, r=11):
    return lambda P, s: K.blink(P, r, mode)


def obj(kind):
    return lambda P, s: K.obj(P, kind)


def pop(kind="star", r=8):
    return lambda P, s: K.pop(P, r, kind, seed=s)


def wall(tiles=3):
    return lambda P, s: K.wall(P, tiles)


R_ = "reuse"

# ======================================================================== block 1: grades 9 to 7 (bands I and II)
sk(1, "stonecloak", "earth", {"cast": (C, flash(9, "puff")), "overlay": (C, overlay("stone", r=10)),
                              "impact": (Z, burst(16, "shock", 5))})
sk(1, "snare_trap", "earth", {"all": (G, (R_, "fx/snare_trap"))})
sk(1, "soft_step", "shade", {"cast": (C, flash(10, "puff")), "overlay": (C, overlay("dash", "dot", 10, 4, True))})
sk(1, "lunge", "fire", {"all": (L_, (R_, "fx/lunge_trail"))})
sk(1, "mire", "poison", {"cast": (C, flash(8, "puff")), "impact": (G, burst(14, "splash", 5)), "zone": (G, zone(32))})
sk(1, "pin", "earth", {"cast": (C, flash(8, "glyph")), "travel": (T, bolt("dart", 26, 4)), "impact": (Z, (R_, "fx/pin_root"))})
sk(1, "raise_ghouls", "dark", {"cast": (C, flash(9, "swirl")), "impact": (G, summon(12, "spark"))})
sk(1, "winter_howl", "cold", {"all": (C, (R_, "fx/howl_ring"))})
sk(1, "glacier_charge", "cold", {"all": (L_, (R_, "fx/glacier_charge"))})
sk(1, "rewind", "soul", {"cast": (C, flash(10, "implode")), "overlay": (C, overlay("dash", "spark", 11, 5, True)),
                         "marker": (C, marker("clock"))})
sk(1, "warding_chant", "earth", {"cast": (C, flash(8, "glyph")), "travel": (T, bolt("wisp", 18, 3)),
                                 "overlay": (Z, overlay("hex", "dot", 11, 5))})
sk(1, "skewer_shot", "steel", {"cast": (C, flash(6, "star")), "travel": (T, bolt("dart", 28, 4)),
                               "impact": (Z, pop("star", 8))})
sk(1, "scree_burst", "earth", {"cast": (C, flash(8, "puff")), "impact": (G, burst(32, "spikes", 6))})
sk(1, "weak_point", "steel", {"cast": (C, flash(6, "glyph")), "marker": (Z, marker("crosshair")),
                              "impact": (Z, pop("brand", 7))})
sk(1, "heat_sight", "fire", {"cast": (C, flash(8, "glyph")), "marker": (C, marker("eye"))})
sk(1, "borrowed_face", "soul", {"cast": (C, flash(10, "swirl")), "marker": (C, marker("mask"))})
sk(1, "flesh_burst", "blood", {"cast": (C, flash(8, "puff")), "impact": (C, burst(48, "splash", 6))})
sk(1, "hidden_hold", "brass", {"cast": (C, flash(9, "glyph")), "overlay": (C, overlay("dash", "spark", 10, 5)),
                               "marker": (C, marker("box")), "impact": (C, pop("star", 9))})
sk(1, "leech_strike", "blood", {"cast": (C, flash(8, "star")), "overlay": (C, overlay("aura", "drop", 10, 5)),
                                "impact": (Z, pop("heal", 9))})
sk(1, "marrow_lance", "bone", {"cast": (C, flash(6, "star")), "travel": (T, beam(80, 5)), "impact": (Z, pop("star", 8))})
sk(1, "bone_ward", "bone", {"cast": (C, flash(8, "glyph")), "overlay": (C, overlay("hex", "spark", 11, 4)),
                            "impact": (C, burst(14, "crack", 5))})
sk(1, "rooted_stance", "slate", {"cast": (C, flash(8, "puff")), "overlay": (C, overlay("stone", r=11)),
                                 "impact": (C, pop("absorb", 8))})
sk(1, "frost_fangs", "cold", {"cast": (C, flash(7, "star")), "overlay": (C, overlay("aura", "flake", 8, 5)),
                              "impact": (Z, burst(10, "ring", 5))})
sk(1, "snowveil", "cold", {"cast": (C, flash(9, "puff")), "travel": (L_, trail(80, "wide")),
                           "impact": (Z, burst(16, "shock", 5))})
sk(1, "frost_slam", "cold", {"all": (C, (R_, "fx/frost_burst"))})

# ======================================================================== block 2: grades 6 and 5
sk(2, "grave_pall", "dark", {"cast": (C, flash(10, "glyph")), "zone": (C, zone(64, kind="aura")),
                             "marker": (Z, marker("antiheal"))})
sk(2, "barrow_cleave", "dark", {"cast": (C, flash(8, "puff")), "impact": (C, slash(48, 120))})
sk(2, "foretell", "soul", {"cast": (C, flash(9, "glyph")), "travel": (T, bolt("feather", 22, 2)),
                           "marker": (Z, marker("hourglass"))})
sk(2, "crows_curse", "dark", {"cast": (C, flash(9, "swirl")), "travel": (T, bolt("feather", 22, 2)),
                              "marker": (Z, marker("down"))})
sk(2, "arc_release", "lightning", {"cast": (C, flash(10, "implode")),
                                   "travel": (T, beam(160, 4, zig=4, kind="lightning")),
                                   "impact": (Z, burst(14, "ring", 5))})
sk(2, "live_wire", "lightning", {"cast": (C, flash(9, "star")), "overlay": (C, overlay("crackle", r=11)),
                                 "impact": (Z, pop("star", 8))})
sk(2, "cauterise", "fire", {"cast": (C, flash(9, "glyph")), "travel": (T, bolt("orb", 18, 3)),
                            "marker": (Z, marker("antiheal"))})
sk(2, "drake_breath", "fire", {"cast": (C, flash(9, "star")), "travel": (C, cone(64, 60, "fire")),
                               "impact": (Z, pop("star", 8))})
sk(2, "stone_gaze", "slate", {"cast": (C, flash(12, "implode")), "travel": (C, cone(96, 60, "rings")),
                              "impact": (Z, burst(12, "crack", 5))})
sk(2, "viper_brood", "poison", {"cast": (C, flash(10, "glyph")), "impact": (G, summon(11, "drop"))})
sk(2, "war_cry", "fire", {"cast": (C, flash(10, "star")), "impact": (C, burst(96, "shock", 7)),
                          "overlay": (Z, overlay("aura", "arrow", 11, 5))})
sk(2, "war_banner", "fire", {"cast": (C, flash(8, "puff")), "zone": (G, obj("banner"))})
sk(2, "loom", "earth", {"cast": (C, flash(12, "swirl")), "overlay": (C, overlay("aura", "arrow", 12, 5)),
                        "impact": (C, burst(14, "ring", 5))})
sk(2, "lend_voice", "soul", {"cast": (C, flash(9, "glyph")), "travel": (T, bolt("wisp", 20, 3)),
                             "marker": (Z, marker("note"))})
sk(2, "smear", "dark", {"cast": (C, flash(8, "puff")), "impact": (G, burst(16, "splash", 5)), "zone": (G, zone(48))})
sk(2, "shadeform", "shade", {"cast": (C, flash(10, "puff")), "overlay": (C, overlay("aura", "dot", 11, 5)),
                             "impact": (C, flash(10, "puff"))})
sk(2, "frenzy", "fire", {"cast": (C, flash(10, "star")), "overlay": (C, overlay("aura", "spark", 11, 8))})
sk(2, "knit_flesh", "heal", {"cast": (C, flash(8, "glyph")), "overlay": (Z, overlay("aura", "plus", 11, 5)),
                             "impact": (Z, pop("heal", 9))})
sk(2, "blood_mark", "blood", {"cast": (C, flash(8, "glyph")), "travel": (T, bolt("orb", 18, 3)),
                              "marker": (Z, marker("drop"))})
sk(2, "red_thirst", "blood", {"cast": (C, flash(10, "swirl")), "overlay": (C, overlay("aura", "drop", 11, 6))})
sk(2, "borrowed_blood", "blood", {"cast": (C, flash(9, "glyph")), "marker": (Z, marker("mask"))})
sk(2, "tail_spike", "poison", {"cast": (C, flash(6, "star")), "travel": (T, bolt("spike", 30, 3)),
                               "impact": (Z, pop("star", 8))})
sk(2, "lions_roar", "earth", {"cast": (C, flash(8, "star")), "impact": (C, burst(96, "shock", 7)),
                              "overlay": (C, overlay("dash", "dot", 11, 4))})

# ======================================================================== block 3: grade 4 and the start of grade 3
sk(3, "mark_quarry", "soul", {"cast": (C, flash(9, "glyph")), "travel": (T, bolt("wisp", 20, 3)),
                              "marker": (Z, marker("crosshair"))})
SOUL_EARTH = "earth_rune"
sk(3, "mazewall", SOUL_EARTH, {"cast": (C, flash(9, "glyph")), "wall": (G, wall(3))})
sk(3, "echo_sentry", "soul", {"cast": (C, flash(9, "glyph")), "zone": (G, obj("sentry")),
                              "travel": (T, bolt("orb", 16, 3)), "impact": (Z, pop("star", 7))})
sk(3, "string_puppet", "wood", {"cast": (C, flash(9, "glyph")), "travel": (T, beam(96, 3, charge=False)),
                                "marker": (Z, marker("strings"))})
sk(3, "wooden_double", "wood", {"cast": (C, flash(9, "puff")), "impact": (G, summon(12, "dot"))})
sk(3, "keep_faith", "holy", {"cast": (C, flash(9, "glyph")), "overlay": (C, overlay("guard", r=11)),
                             "impact": (C, pop("absorb", 8))})
sk(3, "oathbrand", "holy", {"cast": (C, flash(8, "glyph")), "impact": (Z, pop("brand", 10))})
sk(3, "scurvy_gulls", "poison", {"cast": (C, flash(10, "swirl")), "travel": (T, bolt("wisp", 22, 3)),
                                 "impact": (Z, burst(14, "splash", 5))})
sk(3, "rot_wake", "poison", {"cast": (C, flash(8, "puff")), "zone": (L_, zone(48, 10))})
sk(3, "unfair_terms", "soul", {"cast": (C, flash(9, "glyph")), "travel": (T, bolt("wisp", 20, 3)),
                               "marker": (Z, marker("chain"))})
sk(3, "borrowed_tide", "water", {"cast": (C, flash(10, "swirl")), "overlay": (C, overlay("aura", "spark", 11, 6)),
                                 "impact": (C, burst(12, "implode", 5))})
sk(3, "piston_fist", "brass", {"cast": (C, flash(6, "star")), "impact": (Z, burst(18, "shock", 5))})
sk(3, "rivet_volley", "brass", {"cast": (C, flash(7, "star")), "travel": (T, bolt("rivet", 20, 3)),
                                "impact": (Z, pop("star", 6))})
sk(3, "bulkhead", "brass", {"cast": (C, flash(8, "star")), "overlay": (C, overlay("guard", r=12))})
sk(3, "overclock", "brass", {"cast": (C, flash(10, "swirl")), "overlay": (C, overlay("aura", "spark", 11, 7))})
sk(3, "steam_vent", "steel", {"cast": (C, flash(10, "puff")), "zone": (G, zone(48, kind="cloud"))})
sk(3, "stay_of_death", "holy", {"cast": (C, flash(12, "star")), "overlay": (C, overlay("hex", "plus", 12, 5))})
sk(3, "raise_court", "bone", {"cast": (C, flash(10, "glyph")), "impact": (G, summon(12, "spark"))})
sk(3, "reaping_arc", "dark", {"cast": (C, flash(8, "puff")), "impact": (C, slash(56, 120, 0.4))})
sk(3, "bone_tithe", "bone", {"cast": (C, flash(9, "implode")), "impact": (C, pop("heal", 10))})
sk(3, "misers_scales", "steel", {"cast": (C, flash(9, "glyph")), "marker": (C, marker("scales")),
                                 "overlay": (C, overlay("hex", "dot", 11, 4))})
sk(3, "hoard_pearl", "soul", {"cast": (C, flash(12, "glyph")), "zone": (C, zone(96, kind="rune"))})
sk(3, "gilded_breath", "key", {"cast": (C, flash(9, "star")), "travel": (C, cone(64, 60)),
                               "impact": (Z, pop("star", 8))}, tint="element")
sk(3, "appraising_glare", "brass", {"cast": (C, flash(8, "glyph")), "marker": (Z, marker("eye"))})
sk(3, "coin_ward", "brass", {"cast": (C, flash(8, "glyph")), "overlay": (C, overlay("hex", "dot", 11, 4)),
                             "impact": (C, pop("absorb", 8))})

# ======================================================================== block 4: grade 3
sk(4, "maul", "steel", {"cast": (C, flash(8, "star")), "impact": (C, slash(40, 90, 0.4))})
sk(4, "hunker", "slate", {"cast": (C, flash(9, "puff")), "overlay": (C, overlay("stone", r=12))})
sk(4, "boulder_toss", "earth", {"cast": (C, flash(8, "puff")), "travel": (T, bolt("boulder", 22, 6)),
                                "impact": (G, burst(32, "shock", 6))})
sk(4, "ground_stomp", "earth", {"cast": (C, flash(10, "puff")), "impact": (C, burst(48, "shock", 6))})
sk(4, "drag_down", "earth", {"cast": (C, flash(9, "implode")), "marker": (Z, marker("chain")),
                             "impact": (Z, burst(20, "implode", 5))})
sk(4, "martyrs_casket", "steel", {"cast": (C, flash(8, "glyph")), "travel": (T, bolt("wisp", 22, 3)),
                                  "marker": (Z, marker("box"))})
sk(4, "slate_bash", "slate", {"cast": (C, flash(6, "star")), "impact": (Z, burst(20, "shock", 5))})
sk(4, "shed_plates", "slate", {"cast": (C, flash(10, "puff")), "impact": (C, burst(48, "splash", 6))})
sk(4, "bedrock", "earth", {"cast": (C, flash(9, "puff")), "overlay": (C, overlay("stone", r=12))})
sk(4, "quarry_wall", "slate", {"cast": (C, flash(9, "glyph")), "wall": (G, wall(3))})
sk(4, "undertow", "water", {"cast": (C, flash(12, "implode")), "impact": (C, burst(80, "implode", 6))})
sk(4, "thunderclap", "lightning", {"cast": (C, flash(10, "star")), "impact": (C, burst(96, "shock", 7))})
sk(4, "squalls_eye", "water", {"cast": (C, flash(12, "swirl")), "zone": (C, zone(56, kind="dome")),
                               "impact": (Z, pop("absorb", 8))})
sk(4, "maw_snap", "bone", {"cast": (C, flash(6, "star")), "impact": (Z, pop("jaw", 10))})
sk(4, "breach", "water", {"cast": (C, flash(9, "puff")), "travel": (L_, trail(80, "wide")),
                          "impact": (Z, burst(20, "shock", 5))})
sk(4, "deep_form", "water", {"cast": (C, flash(14, "swirl")), "overlay": (C, overlay("hex", "dot", 13, 5))})
sk(4, "pressure", "water", {"cast": (C, flash(11, "implode")), "zone": (C, zone(64, kind="press"))})
sk(4, "trench_hammer", "water", {"cast": (C, flash(9, "puff")), "impact": (G, burst(48, "shock", 6))})
sk(4, "abyss_lantern", "light", {"cast": (C, flash(9, "star")), "zone": (C, zone(64, kind="glow"))})

# ======================================================================== block 5: grades 2 and 1, wardens, floor lords
sk(5, "risen_altar", "soul", {"cast": (C, flash(10, "glyph")), "zone": (G, obj("altar")),
                              "impact": (G, summon(12, "spark"))})
sk(5, "pale_thrall", "shade", {"cast": (C, flash(10, "swirl")), "impact": (G, summon(12, "dot"))})
sk(5, "winter_pall", "cold", {"cast": (C, flash(12, "glyph")), "zone": (C, zone(64, kind="aura"))})
sk(5, "wasting_wail", "dark", {"cast": (C, flash(9, "glyph")), "travel": (T, bolt("wisp", 20, 3)),
                               "marker": (Z, marker("skull"))})
sk(5, "carrion_flock", "dark", {"cast": (C, flash(10, "swirl")), "impact": (G, summon(13, "spark"))})
sk(5, "false_face", "shade", {"cast": (C, flash(10, "puff")), "overlay": (C, overlay("dash", "dot", 11, 4)),
                              "marker": (C, marker("mask"))})
sk(5, "stoop", "steel", {"cast": (C, flash(9, "puff")), "travel": (L_, trail(96)),
                         "impact": (Z, burst(16, "shock", 5))})
sk(5, "shriek", "steel", {"cast": (C, flash(8, "glyph")), "travel": (C, cone(80, 90, "rings")),
                          "impact": (Z, pop("stun", 9))})
sk(5, "aegis_dome", "holy", {"cast": (C, flash(10, "glyph")), "zone": (C, zone(64, kind="dome")),
                             "impact": (Z, pop("absorb", 8))})
sk(5, "lend_ward", "holy", {"cast": (C, flash(9, "glyph")), "travel": (T, bolt("wisp", 20, 3)),
                            "overlay": (Z, overlay("hex", "dot", 11, 4))})
sk(5, "return_light", "holy", {"cast": (C, flash(8, "star")), "overlay": (C, overlay("aura", "spark", 11, 5)),
                               "travel": (T, bolt("orb", 18, 3)), "impact": (Z, pop("star", 8))})
sk(5, "wisp_step", "holy", {"cast": (C, blink("out")), "travel": (L_, trail(64)), "impact": (G, blink("in"))})
sk(5, "mote_lance", "holy", {"cast": (C, flash(7, "star")), "travel": (T, beam(160, 8)),
                             "impact": (Z, pop("star", 9))})
sk(5, "call_the_debt", "dark", {"cast": (C, flash(10, "swirl")), "overlay": (C, overlay("aura", "arrow", 11, 5))})
sk(5, "evil_eye", "dark", {"cast": (C, flash(9, "glyph")), "travel": (T, bolt("wisp", 20, 3)),
                           "marker": (Z, marker("eye"))})
sk(5, "snake_eyes", "holy", {"cast": (C, flash(8, "glyph")), "marker": (C, marker("dice")),
                             "impact": (Z, pop("star", 9))})
sk(5, "black_cat", "dark", {"cast": (C, flash(9, "puff")), "marker": (C, marker("cat")),
                            "impact": (Z, pop("stun", 9))})
sk(5, "misrule", "soul", {"cast": (C, flash(12, "glyph")), "zone": (C, zone(64, kind="aura"))})
sk(5, "warding_eye", "soul", {"cast": (C, flash(9, "glyph")), "overlay": (C, overlay("hex", "dot", 11, 4)),
                              "marker": (C, marker("eye"))})
sk(5, "searing_eye", "fire", {"cast": (C, flash(10, "implode")), "travel": (T, beam(192, 9)),
                              "impact": (Z, burst(16, "ring", 5))})
sk(5, "blinking_eye", "soul", {"cast": (C, blink("out")), "impact": (G, blink("in"))})
sk(5, "stilling_eye", "cold", {"cast": (C, flash(9, "glyph")), "impact": (C, burst(64, "ring", 6))})
sk(5, "mirror_eye", "soul", {"cast": (C, flash(9, "glyph")), "impact": (G, summon(12, "spark")),
                             "marker": (G, marker("eye"))})
sk(5, "draining_eye", "dark", {"cast": (C, flash(9, "glyph")), "travel": (T, beam(96, 5)),
                               "impact": (Z, burst(12, "implode", 5))})
sk(5, "high_tide", "water", {"cast": (C, flash(12, "swirl")), "zone": (C, zone(96, kind="aura")),
                             "impact": (Z, pop("heal", 10))})
sk(5, "unravel", "soul", {"cast": (C, flash(9, "glyph")), "travel": (T, bolt("wisp", 20, 3)),
                          "marker": (Z, marker("unravel"))})

PAL_EXTRA = {"earth_rune": (BARK, LEATHER, TAN, FAIR, SOUL_LIGHT)}
