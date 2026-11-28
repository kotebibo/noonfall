"""Creature voices for every monster family and the sounds of every boss.

    python tools/audio/voices_full.py [creatures|bosses|name ...]

Creatures (08 Monsters/Families): four sounds per voice set (alert, attack, hurt, death), mono OGG in sfx/.
There is one set per type where the types differ in size or nature, and one set shared by a family's
look-alikes at another pitch (`PITCH` below: play the shared set at that pitch_scale, written into each
manifest event). Bosses (07 Rifts and Bosses/Bosses): a roar, one sound per named attack and a death for
each of the eighteen bosses other than Hoarfang (whose sounds are in sfx.py). Mono OGG in sfx/.

Everything is a seeded function of its name. A voice is the glottal source of voices.py (`voice`) with
per-type formants, roughness, breath and pitch contours; type-specific textures (stone, fire, wet,
gears, glass, bone, steam, wood) are added around it. Levels: -17 LUFS, never past -3 dBFS.
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import numpy as np

from dsp import SR, add_at, hz, lp, hp, n_of, reson, reverb, sat, tt, write_ogg
from instruments import IR_HALL, IR_ROOM, IR_SHORT, bell, click, mix, thud
from music import choir
from music_full import tone
from voices import (R, bump_env, crackle, cv, env_pts, ex, finish, glass, horn, metal, nbp, shards, sweep_noise, voice)

G_CREATURE = "Monsters"
G_BOSS = "Bosses"
QUALITY = 0.6


def buf(sec: float) -> np.ndarray:
    return np.zeros(n_of(sec))


def put(b: np.ndarray, t: float, s: np.ndarray, g: float = 1.0) -> None:
    add_at(b, n_of(t), s * g)


def slow(r, n: int, f: float) -> np.ndarray:
    """Unit-variance noise below f Hz (stick-slip and flutter gates)."""
    x = lp(r.standard_normal(n), f, 1)
    return x / (np.std(x) + 1e-12)


def pn(n: int, pts, d: float) -> np.ndarray:
    return env_pts(n, [(t * d, v) for t, v in pts])


SHAPE = {"alert": [(0, 0), (.3, 1), (.7, .8), (1, 0)], "attack": [(0, 0), (.1, 1), (1, 0)],
         "hurt": [(0, 0), (.08, 1), (1, 0)], "death": [(0, 0), (.15, 1), (.6, .6), (1, 0)]}

BASE = {
    "alert": dict(dur=0.8, f0=[(0, .9), (.3, 1.05), (.7, 1.0), (1, .8)], env=[(0, 0), (.12, .8), (.35, 1), (.8, .85), (1, 0)], op=[(0, 0), (.3, 1), (1, .3)]),
    "attack": dict(dur=0.32, f0=[(0, 1.05), (.25, 1.3), (1, .8)], env=[(0, 0), (.04, 1), (.4, .8), (1, 0)], op=[(0, .3), (.3, 1), (1, 0)]),
    "hurt": dict(dur=0.36, f0=[(0, 1.25), (.15, 1.45), (1, .85)], env=[(0, 0), (.04, 1), (.4, .9), (1, 0)], op=[(0, 1), (1, .2)]),
    "death": dict(dur=1.0, f0=[(0, 1.2), (.2, 1.25), (.6, .7), (1, .35)], env=[(0, 0), (.05, 1), (.5, .85), (1, 0)], op=[(0, .8), (1, -.2)]),
}
EVENT = {"alert": "notices a delver", "attack": "attacks", "hurt": "is hurt", "death": "dies"}


# ---- textures: each returns fn(r, which, d) -> array ----------------------------------------

def _shape(which, n, d):
    return pn(n, SHAPE[which], d)


def X_rattle(lo=1200, hi=5000, lvl=1.0):
    def f(r, which, d):
        out = np.zeros(n_of(d))
        cnt = {"alert": int(10 * d), "attack": 4, "hurt": 6, "death": int(24 * d)}[which]
        for _ in range(cnt):
            t = d * 0.95 * r.random() ** (0.7 if which == "death" else 1.0)
            add_at(out, n_of(t), click(r, r.uniform(lo, hi), r.uniform(4, 10), r.uniform(.003, .01), .03) * r.uniform(.2, 1))
        return out * lvl
    return f


def X_fire(lvl=1.0, lo=120, hi=1500):
    def f(r, which, d):
        n = n_of(d)
        w = nbp(r, n, lo, hi) * _shape(which, n, d)
        out = w * 0.6
        for _ in range(int(40 * d)):
            add_at(out, n_of(d * 0.95 * r.random()), click(r, np.exp(r.uniform(np.log(900), np.log(5000))), r.uniform(5, 15), r.uniform(.002, .008), .04) * r.uniform(.1, .7))
        return out * lvl
    return f


def X_wet(lvl=1.0):
    def f(r, which, d):
        n = n_of(d)
        c = r.uniform(300, 700)
        x = sweep_noise(r, n, [(0, c), (d * .5, c * 2.2), (d, c * .8)], 3.0) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * r.uniform(12, 22) * tt(n))))
        out = x * _shape(which, n, d)
        for _ in range(int(10 * d) + 2):
            m = n_of(0.2)
            fr = r.uniform(120, 420) * (1 + 0.8 * (1 - np.exp(-tt(m) / 0.04)))
            add_at(out, n_of(d * 0.9 * r.random()), np.sin(2 * np.pi * np.cumsum(fr) / SR) * ex(m, 0.04, 0.003) * r.uniform(.3, .9))
        return out * lvl
    return f


def X_stone(lvl=1.0, hi=400):
    def f(r, which, d):
        n = n_of(d)
        g = nbp(r, n, 60, hi) * (0.4 + 0.6 * (slow(r, n, 12) > 0.0)) * _shape(which, n, d)
        out = g.copy()
        for _ in range({"alert": 6, "attack": 5, "hurt": 8, "death": 30}[which]):
            add_at(out, n_of(d * 0.95 * r.random()), click(r, r.uniform(500, 2500), 5, 0.01, 0.05) * r.uniform(.3, 1))
        if which in ("attack", "death"):
            add_at(out, n_of(d * (0.3 if which == "attack" else 0.6)), thud(70, 38, .1, .5, .04, 1.6) * 1.2)
        return out * lvl
    return f


def X_gear(f0=700, lvl=1.0):
    def f(r, which, d):
        n = n_of(d)
        out = np.zeros(n)
        k = {"alert": 12, "attack": 6, "hurt": 3, "death": 16}[which]
        gap = d / (k + 1)
        for i in range(k):
            add_at(out, n_of(gap * (i + 1) * (0.7 + 0.3 * (i / k) if which == "death" else 1)), click(r, f0 * r.uniform(2, 3.5), 8, .004, .02) * 0.8)
        pts = {"alert": [(0, f0 * .6), (d, f0 * 1.4)], "attack": [(0, f0), (d, f0 * .8)], "hurt": [(0, f0 * 1.2), (d, f0 * .7)], "death": [(0, f0), (d, f0 * .2)]}[which]
        fr = cv(n, pts, True)
        w = (np.sin(2 * np.pi * np.cumsum(fr) / SR) + 0.4 * np.sin(4 * np.pi * np.cumsum(fr) / SR)) * _shape(which, n, d) * 0.35
        return (out + w) * lvl
    return f


def X_steam(lvl=1.0, lo=2500, hi=8000):
    def f(r, which, d):
        n = n_of(d)
        return nbp(r, n, lo, hi) * _shape(which, n, d) * lvl
    return f


def X_hiss(lo=2000, hi=7000, lvl=1.0):
    return X_steam(lvl, lo, hi)


def X_glass(notes, lvl=1.0):
    def f(r, which, d):
        n = n_of(d)
        t = tt(n)
        out = np.zeros(n)
        for i, nme in enumerate(notes):
            fr = hz(nme)
            sh = 1 + {"alert": 0 * t, "attack": 0.5 * (t / d), "hurt": 0 * t, "death": -0.4 * (t / d)}[which]
            out += np.sin(2 * np.pi * np.cumsum(fr * sh * (1 + 0.003 * i)) / SR) * (0.7 + 0.3 * np.sin(2 * np.pi * (5.5 + i) * t))
        out *= _shape(which, n, d)
        if which == "death":
            add_at(out, n_of(d * .5), shards(r, d * .4, 24, 2500, 8000, .04, .25, .8)[:n_of(d * .5)] * 0.8)
        return out * 0.35 * lvl
    return f


def X_metal(f0=300, lvl=1.0):
    def f(r, which, d):
        out = np.zeros(n_of(d))
        times = {"alert": [0.0, d * .5], "attack": [0.0], "hurt": [0.0], "death": [0.0, d * .3, d * .55]}[which]
        for t in times:
            m = metal(f0 * r.uniform(.8, 1.3), min(.9, d), r, .25, 1.0)
            add_at(out, n_of(t), m / (np.max(np.abs(m)) + 1e-9) * r.uniform(.6, 1))
        return out * lvl
    return f


def X_wood(lvl=1.0):
    def f(r, which, d):
        n = n_of(d)
        c = r.uniform(180, 420)
        x = sweep_noise(r, n, [(0, c), (d * .5, c * 1.5), (d, c * .9)], 14.0) * _shape(which, n, d) * (1 + 0.5 * np.sin(2 * np.pi * 25 * tt(n)))
        for _ in range({"alert": 2, "attack": 3, "hurt": 3, "death": 6}[which]):
            add_at(x, n_of(d * .9 * r.random()), click(r, r.uniform(500, 1100), 4, .01, .05) * .9)
        return x * lvl
    return f


def X_electric(lvl=1.0):
    def f(r, which, d):
        n = n_of(d)
        t = tt(n)
        buzz = np.tanh(3 * np.sin(2 * np.pi * np.cumsum(cv(n, [(0, 110), (d, 170 if which == "alert" else 90)], True)) / SR)) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 95 * t)))
        out = (buzz * 0.4 + crackle(r, d * .95, int(60 * d) + 10, 2500, 8000, 10, .002, .006, 1.0)[:n] * 0.6) * _shape(which, n, d)
        return out * lvl
    return f


def X_water(lvl=1.0):
    def f(r, which, d):
        n = n_of(d)
        out = (nbp(r, n, 200, 2400) * 0.6 + nbp(r, n, 2400, 7000) * 0.15) * _shape(which, n, d)
        for _ in range(int(14 * d) + 3):
            m = n_of(0.2)
            fr = r.uniform(250, 900) * (1 + 0.7 * (1 - np.exp(-tt(m) / 0.03)))
            add_at(out, n_of(d * .9 * r.random()), np.sin(2 * np.pi * np.cumsum(fr) / SR) * ex(m, 0.035, 0.002) * r.uniform(.2, .8))
        return out * lvl
    return f


def X_chime(notes, lvl=1.0):
    def f(r, which, d):
        out = np.zeros(n_of(d))
        for i in range({"alert": 7, "attack": 3, "hurt": 2, "death": 9}[which]):
            add_at(out, n_of(d * .85 * (i / 8 if which != "hurt" else .0) ), tone("glass", hz(notes[i % len(notes)]), .5) * r.uniform(.4, 1))
        return out * lvl
    return f


def XX(*fns):
    def f(r, which, d):
        out = np.zeros(n_of(d))
        for fn in fns:
            y = fn(r, which, d)
            add_at(out, 0, y[:len(out)] if len(y) > len(out) else y)
        return out
    return f


# ---- the voice framework ---------------------------------------------------------------------

def vox(name: str, which: str, P: dict, dur: float | None = None, pitch: float = 1.0) -> np.ndarray:
    r = R(f"{name}_{which}")
    B = BASE[which]
    d = dur or B["dur"] * P.get("dur", 1.0) * P.get("d_" + which, 1.0)
    n = n_of(d)
    out = np.zeros(n)
    vg = P.get("vox", 1.0)
    if vg > 0:
        f = P.get("f", 150.0) * pitch
        cont = P.get("c_" + which, B["f0"])
        sw = P.get("sw", 1.0)
        f0 = cv(n, [(t * d, f * float(np.exp(sw * np.log(m)))) for t, m in cont], True)
        if P.get("vib"):
            f0 = f0 * (1 + P["vib"][0] * np.sin(2 * np.pi * P["vib"][1] * tt(n)))
        op = cv(n, [(t * d, o) for t, o in B["op"]])
        fo = P.get("fo", .25)
        qs, gs = P.get("q", (4, 6, 8)), (1.0, .7, .35)
        fm = [(P["fm"][i] * pitch ** 0.3 * (1 + fo * op * (1 if i == 0 else .5)), qs[i], gs[i]) for i in range(3)]
        v = voice(r, f0, fm, rough=P.get("rough", .4), rough_hz=P.get("rough_hz", 40), breath=P.get("breath", .2),
                  tilt=P.get("tilt", 2500), sub=P.get("sub", 0.0), jitter=P.get("jitter", .012))
        e = pn(n, B["env"], d)
        if which == "alert" and P.get("pulses"):
            k = P["pulses"]
            e = e * (0.12 + bump_env(n, [d * i / k for i in range(k)], [d / k * .8] * k))
        out += v * e * vg
        if P.get("noise"):
            lv, lo, hi = P["noise"]
            out += sweep_noise(r, n, [(0, lo), (d, hi)], 1.0) * e * lv
        if which == "attack" and P.get("clk"):
            add_at(out, 0, click(r, 3500, 5, .004, .03) * P["clk"])
    xf = P.get("x")
    if xf:
        y = xf(r, which, d)
        add_at(out, 0, y)
    tail = P.get("tail", 0.35 if which == "death" else 0.0)
    out = np.concatenate([out, np.zeros(n_of(tail))])
    if which == "death" and P.get("thud"):
        put(out, d * .8, thud(P.get("thud_f", 100), 45, .12, .6, .05, 1.6), P["thud"])
    if P.get("rev"):
        out = reverb(out, IR_HALL if P.get("hall") else IR_ROOM, P["rev"])
    return out


def lead(x: np.ndarray) -> np.ndarray:
    """12 ms of silence first and 20 ms after: the codec's first block is smeared by up to a few ms, and this keeps the
    first sample at zero after decoding (the delay is below what a hit sound can show)."""
    return np.concatenate([np.zeros(n_of(0.012)), x, np.zeros(n_of(0.02))])


# ---- creature presets ------------------------------------------------------------------------
# key: set name -> (display, preset). Pitch variants are listed in PITCH.
CREATURES: dict = {
    # Aberrations
    "slime": ("Slime", dict(vox=0, dur=.9, x=XX(X_wet(1.2)), d_death=1.2)),
    "gorgon": ("Gorgon", dict(f=160, fm=(500, 1100, 2400), rough=.4, breath=.5, sw=.8, x=XX(X_hiss(3000, 9000, .5), X_stone(.35)), vox=.8, dur=1.1)),
    "wailwing": ("Wailwing", dict(f=720, fm=(1000, 2200, 3300), rough=.2, breath=.3, sw=1.5, vib=(.025, 6), tilt=4000, rev=.3, d_alert=1.5, d_death=1.3,
                                  c_alert=[(0, .7), (.3, 1.2), (.7, 1.3), (1, .9)])),
    "aegis_wisp": ("Aegis Wisp", dict(vox=0, dur=1.0, x=X_glass(["D6", "A6", "F7"], 1.0))),
    "jinx_sovereign": ("Jinx Sovereign", dict(f=125, fm=(450, 900, 2300), breath=.6, rough=.35, vox=.5, rev=.5, hall=True, d_alert=1.4,
                                              x=X_glass(["D4", "Eb4", "G#4"], .8))),
    # Beasts (razorhound and yeti are in sfx.py)
    "sabre_cat": ("Sabre Cat", dict(f=260, fm=(700, 1500, 2600), rough=.35, breath=.35, sw=1.4, tilt=3200, d_alert=1.0, clk=.3,
                                    x=XX(X_hiss(3000, 9000, .4)), c_alert=[(0, 1), (.25, 1.5), (.5, 1.35), (1, .8)])),
    "werewolf": ("Werewolf", dict(f=130, fm=(450, 900, 2300), rough=.55, sub=.4, sw=1.4, d_alert=1.5, thud=.6, thud_f=90, rev=.15,
                                  c_alert=[(0, .8), (.4, 1.6), (.8, 1.5), (1, 1.0)])),
    "strigbear": ("Strigbear", dict(f=80, fm=(500, 950, 2200), rough=.6, rough_hz=24, sub=.5, d_alert=1.2, thud=.8, rev=.15, noise=(.1, 400, 1200))),
    "shale_wyrm": ("Shale Wyrm", dict(f=70, fm=(400, 700, 1900), rough=.5, tilt=1800, d_alert=1.3, rev=.25, noise=(.2, 800, 3000), x=XX(X_stone(.5, 600)), thud=.7)),
    "rimefox": ("Rimefox", dict(f=520, fm=(900, 2300, 3200), rough=.2, sw=1.5, dur=.7, pulses=2, x=XX(X_chime(["A6", "D7"], .25)))),
    "ramhorn": ("Ramhorn", dict(f=190, fm=(700, 1200, 2500), rough=.3, vib=(.09, 7), x=XX(X_wood(.5)), thud=.8, d_alert=.9)),
    "omen_crow": ("Omen Crow", dict(f=480, fm=(900, 1700, 2800), rough=.65, rough_hz=70, breath=.3, tilt=4000, pulses=3, dur=.8, x=XX(X_steam(.3, 2500, 9000)))),
    "stormcoil": ("Stormcoil", dict(f=200, vox=.25, fm=(700, 1400, 2600), x=XX(X_electric(1.2)), dur=1.0)),
    "manticore": ("Manticore", dict(f=95, fm=(550, 950, 2300), rough=.5, sub=.4, d_alert=1.3, thud=.7, rev=.2, x=XX(X_rattle(4000, 9000, .6)))),
    "redbellow": ("Redbellow", dict(f=75, fm=(450, 800, 2000), rough=.45, vib=(.05, 4), d_alert=1.5, d_death=1.3, thud=.8, noise=(.12, 300, 900))),
    # Constructs
    "cairn_golem": ("Cairn Golem", dict(vox=0, dur=1.1, x=XX(X_stone(1.3)), thud=.0)),
    "hollow_mail": ("Hollow Mail", dict(f=110, fm=(400, 900, 2000), vox=.35, breath=.5, rev=.3, x=XX(X_rattle(1500, 4500, .7), X_metal(450, .7)))),
    "homunculus": ("Homunculus", dict(f=420, fm=(900, 2000, 3200), rough=.5, rough_hz=70, dur=.7, x=XX(X_wet(.5)))),
    "mimic": ("Mimic", dict(f=130, vox=.6, fm=(500, 900, 2100), rough=.6, x=XX(X_wood(1.0), X_rattle(500, 1500, .8)), d_alert=1.0)),
    "blank_idol": ("Blank Idol", dict(vox=0, dur=1.2, x=XX(X_stone(.7, 300), X_glass(["D3", "A3"], .5)))),
    "marionettist": ("Marionettist", dict(f=350, fm=(700, 1700, 2800), rough=.3, pulses=4, dur=.9, x=XX(X_wood(.6), X_rattle(700, 2500, .5)))),
    # Fey
    "burrow_gnome": ("Burrow Gnome", dict(f=360, fm=(650, 1500, 2500), rough=.3, breath=.2, dur=.6, pulses=3, x=XX(X_metal(900, .3)))),
    "sprite": ("Sprite", dict(f=900, vox=.3, fm=(1800, 3200, 4500), dur=.6, x=XX(X_chime(["D6", "F6", "A6", "C7"], .8), X_steam(.15, 3000, 9000)))),
    "hag_lantern": ("Hag-lantern", dict(f=200, vox=.3, breath=.7, fm=(500, 1100, 2300), rev=.4, d_alert=1.2, x=XX(X_glass(["D4", "A4"], .6), X_hiss(1500, 5000, .2)))),
    "dryad": ("Dryad", dict(f=220, fm=(500, 1000, 2400), breath=.4, rough=.2, d_alert=1.2, vib=(.015, 5.5), rev=.25, x=XX(X_wood(.5), X_steam(.12, 3000, 9000)))),
    # Fiends
    "cinder_dead": ("Cinder Dead", dict(f=120, fm=(500, 1000, 2300), rough=.5, breath=.5, x=XX(X_fire(.9)))),
    "pyre_wisp": ("Pyre Wisp", dict(vox=0, dur=1.0, x=XX(X_fire(1.2, 300, 3500), X_glass(["A5"], .25)))),
    "ifrit": ("Ifrit", dict(f=70, fm=(420, 800, 2000), rough=.5, sub=.6, d_alert=1.3, rev=.2, thud=.5, x=XX(X_fire(1.0, 100, 1200)))),
    "tainted_shade": ("Tainted Shade", dict(f=170, fm=(450, 1100, 2300), breath=.8, rough=.3, sw=1.5, rev=.5, hall=True, vox=.7, d_alert=1.2, x=XX(X_hiss(1500, 6000, .3)))),
    # Giants
    "troll": ("Troll", dict(f=65, fm=(480, 820, 2000), rough=.5, sub=.5, d_alert=1.1, thud=.8, rev=.12, noise=(.1, 300, 1000))),
    # Machines
    "cogling": ("Cogling", dict(vox=0, dur=.8, x=XX(X_gear(900, 1.0)))),
    "ruin_sentry": ("Ruin Sentry", dict(vox=0, dur=1.1, x=XX(X_gear(300, 1.0), X_metal(250, .8)), thud=0)),
    "boiler_crawler": ("Boiler Crawler", dict(vox=0, dur=1.0, x=XX(X_steam(1.0, 1500, 7000), X_metal(220, .9), X_gear(160, .5)))),
    "brass_titan": ("Brass Titan", dict(vox=0, dur=1.6, x=XX(X_gear(110, 1.0), X_metal(90, 1.1), X_steam(.5, 800, 5000)), rev=.2, thud=.9)),
    # Orcs
    "orc": ("Orc", dict(f=105, fm=(550, 1050, 2350), rough=.5, breath=.3, pulses=3, dur=1.0, thud=.5)),
    "orc_shaman": ("Orc Shaman", dict(f=200, fm=(500, 1000, 2400), vib=(.02, 5), rough=.25, d_alert=1.4, x=XX(X_glass(["A4", "E5"], .4)))),
    # Scaled
    "saurian_scout": ("Saurian Scout", dict(f=380, fm=(900, 2200, 3400), rough=.8, rough_hz=90, vox=.5, pulses=4, x=XX(X_hiss(3000, 9000, .6)))),
    "drake": ("Drake", dict(f=90, fm=(500, 900, 2100), rough=.6, d_alert=1.2, d_death=1.3, rev=.2, thud=.8, noise=(.15, 600, 3000), x=XX(X_hiss(1500, 6000, .3)))),
    # Seaborn
    "siren_queen": ("Siren Queen", dict(f=587, fm=(750, 1150, 2600), vib=(.012, 5.5), rough=.05, breath=.2, rev=.35, hall=True, d_alert=1.6, d_death=1.4,
                                        c_alert=[(0, 1), (.3, 1.19), (.6, 1.12), (1, .84)], c_attack=[(0, 1.2), (.3, 1.7), (1, 1.2)], sw=1.0)),
    "rotgull_serpent": ("Rotgull Serpent", dict(f=1000, fm=(1800, 3000, 4200), rough=.5, breath=.2, tilt=5000, dur=.9, x=XX(X_hiss(2500, 8000, .5), X_wet(.4)), pulses=2)),
    "tide_broker": ("Tide Broker", dict(f=150, fm=(500, 1000, 2200), rough=.6, pulses=4, dur=1.0, x=XX(X_water(.5), X_metal(2400, .5)))),
    "squallmaw": ("Squallmaw", dict(f=85, fm=(450, 800, 2000), rough=.55, d_alert=1.3, d_death=1.4, thud=.7, x=XX(X_water(.9)))),
    "trench_colossus": ("Trench Colossus", dict(f=45, fm=(300, 600, 1500), rough=.3, tilt=1200, vib=(.02, 2), sw=.6, d_alert=2.2, d_death=2.4, rev=.4, hall=True, thud=.9, thud_f=60)),
    # Undead
    "ghoul": ("Ghoul", dict(f=140, fm=(550, 1000, 2200), rough=.7, breath=.6, d_alert=1.0, clk=.4, x=XX(X_hiss(2000, 6000, .3), X_rattle(1500, 3500, .3)))),
    "wraith": ("Wraith", dict(f=300, fm=(500, 1300, 2500), breath=.8, rough=.15, vib=(.03, 5), rev=.5, hall=True, d_alert=1.4, d_death=1.4, x=XX(X_hiss(1000, 5000, .35)))),
    "bone_knight": ("Ossuary and Barrow Knight", dict(f=100, fm=(400, 900, 2000), vox=.4, breath=.5, rev=.3, x=XX(X_rattle(1500, 5000, .9), X_metal(500, .6)))),
    "charnel_golem": ("Charnel Golem", dict(f=60, fm=(400, 800, 1900), rough=.7, vox=.55, dur=1.2, rev=.2, thud=.8, x=XX(X_rattle(900, 3500, 1.0), X_stone(.5)))),
    "vampire": ("Vampire", dict(f=150, fm=(500, 1500, 2500), rough=.1, breath=.4, sw=1.3, clk=.3, rev=.25, x=XX(X_hiss(4000, 9500, .45)))),
    "grave_regent": ("Grave Regent", dict(f=50, fm=(350, 700, 1800), breath=.5, rough=.4, rev=.6, hall=True, d_alert=1.8, d_death=2.0, noise=(.1, 200, 900), x=XX(X_hiss(800, 3000, .2)))),
    # Goblin look-alikes with their own opener
    "goblin_hornblower": ("Goblin Hornblower", None),
    "goblin_sapper": ("Goblin Sapper", None),
}

# type -> (set, pitch_scale); types that have their own set are not listed
PITCH = {
    "Ridge Stalker": ("sabre_cat", 0.85), "Ogre": ("troll", 0.78), "Oathbinder": ("hollow_mail", 0.8),
    "Orc Javelineer": ("orc", 1.12), "Orc Raider": ("orc", 1.0), "Orc Bonebreaker": ("orc", 0.84), "Orc Overlord": ("orc", 0.72),
    "Hoardscale": ("drake", 0.8), "Slatehide": ("drake", 0.65), "Brinefather": ("trench_colossus", 0.7),
    "Gravefiend": ("ghoul", 0.78), "Ossuary Knight": ("bone_knight", 1.0), "Barrow Knight": ("bone_knight", 0.88),
    "The Thrice-Risen": ("grave_regent", 1.1), "Goblin Hornblower": ("goblin", 0.9), "Goblin Sapper": ("goblin", 1.08),
}


def creature_sounds(sname: str):
    disp, P = CREATURES[sname]
    users = [t for t, (s, p) in PITCH.items() if s == sname]
    for which in ("alert", "attack", "hurt", "death"):
        ev = f"{disp.lower()} {EVENT[which]}" if disp[0].isupper() else f"{disp} {EVENT[which]}"
        if users:
            ev += "; also played for " + ", ".join(f"{t} at pitch_scale {PITCH[t][1]}" for t in users)
        yield f"{sname}_{which}", ev, which


def build_creatures(names=None) -> int:
    n = 0
    for sname, (disp, P) in CREATURES.items():
        if P is None:
            continue
        for fname, ev, which in creature_sounds(sname):
            if names and fname not in names and sname not in names:
                continue
            x = lead(finish(vox(sname, which, P), -3.0, 0.02, lufs_target=-17.0))
            write_ogg(fname, x, False, f"{fname} ({disp})", "sfx", ev, G_CREATURE, quality=QUALITY)
            n += 1
    # the two goblins with their own opener
    for nm_, disp, fn in (("goblin_hornblower_alert", "Goblin Hornblower", _hornblower), ("goblin_sapper_alert", "Goblin Sapper", _sapper)):
        if names and nm_ not in names:
            continue
        x = lead(finish(fn(R(nm_)), -3.0, 0.02, lufs_target=-17.0))
        ev = f"{disp.lower()} notices a delver; its other sounds are the goblin set at pitch_scale {PITCH[disp][1]}"
        write_ogg(nm_, x, False, f"{nm_} ({disp})", "sfx", ev, G_CREATURE, quality=QUALITY)
        n += 1
    return n


def _hornblower(r):
    b = buf(1.5)
    put(b, 0.0, horn(hz("A3"), 0.9, r, 0.04, 0.25, 1800, 0.08), 0.8)
    put(b, 0.45, horn(hz("A3") * 1.5, 0.7, r, 0.04, 0.3, 1800, 0.05), 0.6)
    put(b, 0.0, click(r, 700, 3, .01, .04), 0.3)
    return reverb(b, IR_ROOM, 0.2)


def _sapper(r):
    b = buf(1.2)
    n = n_of(1.0)
    put(b, 0.0, nbp(r, n, 3000, 9000) * pn(n, [(0, 0), (.1, 1), (1, .5)], 1.0) * 0.4, 1.0)      # the fuse
    put(b, 0.0, crackle(r, 0.9, 50, 2000, 7000, 10, .002, .006, 1.0), 0.5)
    m = n_of(0.5)
    f0 = cv(m, [(0, 380), (.1, 450), (.2, 400), (.5, 360)], True)
    v = voice(r, f0, [(np.full(m, 700.0), 6, 1.0), (np.full(m, 1700.0), 8, 0.7), (np.full(m, 2600.0), 10, 0.4)], rough=.4, breath=.2) * bump_env(m, [0, .17, .33], [.13, .13, .17])
    put(b, 0.3, v, 0.7)
    return b


# ==============================================================================================
# Bosses
# ==============================================================================================

def fit(x: np.ndarray, n: int) -> np.ndarray:
    return np.pad(x, (0, max(0, n - len(x))))[:n]


def tex(kind: str, r, d: float, lvl: float = 1.0) -> np.ndarray:
    return fit(_tex(kind, r, d, lvl), n_of(d))


def _tex(kind: str, r, d: float, lvl: float = 1.0) -> np.ndarray:
    n = n_of(d)
    e = pn(n, [(0, 0), (.15, 1), (.7, .6), (1, 0)], d)
    if kind == "frost":
        return (fit(shards(r, d * .8, int(30 * d) + 8, 2500, 8000, .03, .25, 1.0), n) * .5 + fit(crackle(r, d * .9, int(20 * d) + 5, 1500, 6500, 14, .003, .012, 1.0), n) * .4) * lvl
    if kind == "fire":
        out = nbp(r, n, 120, 1800) * e * .5
        for _ in range(int(30 * d) + 5):
            add_at(out, n_of(d * .95 * r.random()), click(r, np.exp(r.uniform(np.log(900), np.log(5000))), r.uniform(5, 15), r.uniform(.002, .008), .04) * r.uniform(.1, .7))
        return out * lvl
    if kind == "blood":
        out = sweep_noise(r, n, [(0, 250), (d * .5, 700), (d, 300)], 3.0) * e * (.5 + .5 * np.abs(np.sin(2 * np.pi * 16 * tt(n)))) * .5
        put(out, d * .1, thud(80, 48, .08, .4, .04, 1.2), .6)
        return out * lvl
    if kind == "iron":
        out = np.zeros(n)
        for t in (0.0, d * .3, d * .6):
            m = metal(r.uniform(300, 650), min(.9, d), r, .25, 1.0)
            add_at(out, n_of(t), m / (np.max(np.abs(m)) + 1e-9) * r.uniform(.4, .9))
        return out * lvl
    if kind == "stone":
        out = nbp(r, n, 60, 500) * e * .8
        for _ in range(int(12 * d) + 4):
            add_at(out, n_of(d * .9 * r.random()), click(r, r.uniform(500, 2500), 5, .01, .05) * r.uniform(.3, 1))
        return out * lvl
    if kind == "glass":
        out = fit(shards(r, d * .8, int(26 * d) + 6, 2500, 9000, .04, .3, .8), n) * .5
        add_at(out, 0, tone("glass", hz("A5"), min(d, 1.0)) * .25)
        return out * lvl
    if kind == "dark":
        sub = np.sin(2 * np.pi * np.cumsum(cv(n, [(0, 100), (d, 34)], True)) / SR) * pn(n, [(0, 0), (.1, 1), (1, 0)], d)
        return (sub * .7 + nbp(r, n, 300, 1600) * pn(n, [(0, 0), (.8, 1), (1, 0)], d) * .25) * lvl
    if kind == "light":
        out = np.zeros(n)
        for nme, g in (("D5", .6), ("A5", .4), ("F6", .25)):
            add_at(out, 0, tone("bell", hz(nme), min(d, 2.0)) * g)
        return (out + nbp(r, n, 3000, 9000) * e * .06) * lvl
    if kind == "water":
        return fit(X_water(1.0)(r, "attack", d), n) * lvl
    if kind == "gas":
        return (nbp(r, n, 1500, 6000) * e * .4 + nbp(r, n, 80, 400) * e * .5) * lvl
    if kind == "holy":
        out = np.zeros(n)
        for nme in ("D3", "A3", "D4", "F4"):
            add_at(out, 0, choir(hz(nme), d * .8, r, "o", d * .35, d * .3) * .3)
        return out * lvl
    if kind == "bone":
        return fit(X_rattle(1500, 5000, 1.0)(r, "death", d), n) * lvl
    if kind == "wind":
        return (sweep_noise(r, n, [(0, 500), (d * .6, 2200), (d, 800)], 6.0) * e) * lvl
    if kind == "gold":
        out = np.zeros(n)
        for i in range(int(8 * d) + 3):
            m = metal(r.choice([1800, 2400, 3100, 3700]), .6, r, .15, 1.0)
            add_at(out, n_of(d * .9 * r.random()), m / (np.max(np.abs(m)) + 1e-9) * r.uniform(.2, .8))
        return out * .5 * lvl
    if kind == "mist":
        return nbp(r, n, 800, 5000) * pn(n, [(0, 0), (.4, 1), (1, 0)], d) * .5 * lvl
    return np.zeros(n)


def _ensure(x: np.ndarray, n: int) -> np.ndarray:
    return np.pad(x, (0, max(0, n - len(x))))[:n] if len(x) != n else x


def K_swing(r, d, hit=1.0, lo=150, hi=900, claws=0, f_hit=100, wide=1.0):
    b = buf(d + 0.6)
    n = n_of(d * .65 * wide)
    put(b, 0.0, sweep_noise(r, n, [(0, lo), (n / SR * .8, hi), (n / SR, lo * 1.5)], 1.1) * pn(n, [(0, 0), (.7, 1), (1, .2)], n / SR), .8)
    for i in range(claws):
        m = n_of(.1)
        put(b, d * .5 + 0.03 * i, sweep_noise(r, m, [(0, 4500), (.1, 2000)], 2.5) * ex(m, .03), .35)
    t_hit = d * .62
    put(b, t_hit, thud(f_hit, f_hit * .5, .07 * hit, .4 + .2 * hit, .03, 1.8), min(1.0, .5 + .5 * hit))
    put(b, t_hit, nbp(r, n_of(.08), 300, 2500) * ex(n_of(.08), .02), .5 * hit)
    return b


def K_lunge(r, d, f_hit=90, steps=3):
    b = buf(d + .5)
    n = n_of(d * .6)
    put(b, 0, sweep_noise(r, n, [(0, 300), (d * .5, 1500), (d * .6, 600)], 1.2) * pn(n, [(0, 0), (.5, 1), (1, 0)], n / SR), .7)
    for i in range(steps):
        put(b, d * (.25 + .25 * i), thud(f_hit, f_hit * .5, .05, .25, .02, 1.5), .5 + .15 * i)
    return b


def K_lance(r, d, f0=300, f1=1800, kick=1.0):
    b = buf(d + .8)
    n = n_of(d * .75)
    fr = cv(n, [(0, f0), (d * .75, f1)], True)
    t = np.sin(2 * np.pi * np.cumsum(fr) / SR) * pn(n, [(0, 0), (.9, 1), (1, .6)], n / SR)
    put(b, 0, t, .35)
    put(b, 0, sweep_noise(r, n, [(0, f0 * 2), (n / SR, f1 * 3)], 2.0) * pn(n, [(0, 0), (.9, 1), (1, 0)], n / SR), .25)
    m = n_of(.5)
    put(b, d * .75, sweep_noise(r, m, [(0, f1 * 4), (.5, f1)], 1.5) * ex(m, .1) * 1.2, .7 * kick)
    put(b, d * .75, thud(130, 60, .06, .35, .03, 1.5), .7 * kick)
    return b


def K_beam(r, d, f=900, wob=7.0):
    b = buf(d + .6)
    n = n_of(d)
    t = tt(n)
    fr = f * (1 + .03 * np.sin(2 * np.pi * wob * t))
    x = sat(np.sin(2 * np.pi * np.cumsum(fr) / SR) + .5 * np.sin(4 * np.pi * np.cumsum(fr) / SR), 1.5) * pn(n, [(0, 0), (.08, 1), (.85, .9), (1, 0)], d)
    put(b, 0, x, .35)
    put(b, 0, nbp(r, n, f, f * 5) * pn(n, [(0, 0), (.08, 1), (.9, .8), (1, 0)], d), .3)
    put(b, 0, thud(100, 50, .06, .3, .03, 1.4), .5)
    return b


def K_volley(r, d, k=4, lo=1200, hi=5000):
    b = buf(d + .6)
    for i in range(k):
        t = d * i / k
        m = n_of(.18)
        put(b, t, sweep_noise(r, m, [(0, lo), (.18, hi)], 2.0) * pn(m, [(0, 0), (.3, 1), (1, 0)], .18), .6)
        put(b, t + .12, click(r, r.uniform(1800, 3000), 6, .004, .03), .6)
    return b


def K_slam(r, d, f=80, debris=1.0):
    b = buf(d + 1.0)
    n = n_of(d * .5)
    put(b, 0, sweep_noise(r, n, [(0, 200), (d * .5, 1000)], 1.0) * pn(n, [(0, 0), (.9, 1), (1, 0)], d * .5), .3)       # the rise
    put(b, d * .5, thud(f * 1.3, f * .45, .16, 1.0, .06, 2.0), 1.0)
    put(b, d * .5, nbp(r, n_of(.3), 80, 3000) * ex(n_of(.3), .08), .7)
    put(b, d * .5, crackle(r, .6, int(25 * debris), 600, 5000, 6, .004, .02, .8), .5 * debris)
    return b


def K_ring(r, d, f=100, lo=250, hi=4000):
    b = buf(d + .8)
    n = n_of(d)
    put(b, 0, thud(f * 1.2, f * .5, .1, .7, .05, 1.8), .9)
    put(b, 0, sweep_noise(r, n, [(0, lo), (d * .8, hi)], 1.0) * pn(n, [(0, 0), (.1, 1), (1, 0)], d), .5)
    put(b, d * .15, sweep_noise(r, n, [(0, lo * .6), (d, hi * .5)], 2.0) * pn(n, [(0, 0), (.2, 1), (1, 0)], d), .3)
    return b


def K_channel(r, d, f=90, hi=2500):
    b = buf(d + .8)
    n = n_of(d)
    t = tt(n)
    fr = cv(n, [(0, f), (d * .8, f * 1.5), (d, f * 1.45)], True) * (1 + .01 * np.sin(2 * np.pi * 5 * t))
    x = lp(sum(np.sin(2 * np.pi * np.cumsum(fr * k) / SR) / k for k in (1, 2, 3, 4)), hi, 1)
    put(b, 0, x * pn(n, [(0, 0), (.7, 1), (.95, .8), (1, 0)], d), .4)
    put(b, 0, sweep_noise(r, n, [(0, 300), (d, hi)], 1.0) * pn(n, [(0, 0), (.85, 1), (1, 0)], d), .3)
    return b


def K_toll(r, d, f="D3", sub=True):
    b = buf(d + 1.0)
    put(b, 0, bell(hz(f), d, r, .7, d / 2.2), .8)
    put(b, 0, bell(hz(f) * 1.5, d * .8, r, .4, d / 2.5), .3)
    put(b, 0, thud(80, 38, .15, .7, .05, 1.6), .6 if sub else 0)
    return b


def K_inhale(r, d, lo=100, hi=1500):
    b = buf(d + .6)
    n = n_of(d)
    put(b, 0, sweep_noise(r, n, [(0, hi), (d, lo)], 1.2) * pn(n, [(0, 0), (.85, 1), (.97, .6), (1, 0)], d), .9)
    put(b, 0, nbp(r, n, 40, 200) * pn(n, [(0, 0), (.9, 1), (1, 0)], d), .6)
    put(b, d * .97, click(r, 900, 3, .01, .05), .5)
    return b


def K_wall(r, d):
    b = buf(d + .8)
    n = n_of(d)
    put(b, 0, nbp(r, n, 50, 350) * pn(n, [(0, 0), (.3, 1), (.9, .8), (1, 0)], d) * (.5 + .5 * (slow(r, n, 12) > 0.0)), 1.1)
    for i in range(int(d * 8)):
        put(b, d * .9 * r.random(), click(r, r.uniform(500, 2200), 5, .01, .05), .5)
    put(b, d * .9, thud(70, 36, .1, .5, .04, 1.8), .9)
    return b


def K_whispers(r, d, k=9, lo=.0):
    b = buf(d + .6)
    for _ in range(k):
        m = n_of(r.uniform(.4, .9))
        f1, f2 = r.choice([(500, 1100), (350, 2200), (700, 1200), (400, 800)])
        s = r.standard_normal(m)
        x = reson(s, f1, 8) + .7 * reson(s, f2, 10)
        put(b, r.uniform(0, d * .85), x * bump_env(m, [0, m / SR * .4], [m / SR * .4, m / SR * .5]), .12)
    return b


def K_burst(r, d, lo=60, hi=2500, f=70):
    b = buf(d + 1.0)
    put(b, 0, thud(f * 1.4, f * .5, .2, 1.0, .06, 2.0), 1.0)
    put(b, 0, nbp(r, n_of(d), lo, hi) * ex(n_of(d), d * .3), .9)
    return b


def K_pull(r, d, f_hit=90):
    b = buf(d + .8)
    n = n_of(d * .7)
    fr = cv(n, [(0, 150), (n / SR, 900)], True)
    put(b, 0, np.sin(2 * np.pi * np.cumsum(fr) / SR) * pn(n, [(0, 0), (.9, 1), (1, 0)], n / SR), .3)
    put(b, 0, sweep_noise(r, n, [(0, 400), (n / SR, 2500)], 1.5) * pn(n, [(0, 0), (.9, 1), (1, 0)], n / SR), .4)
    put(b, d * .72, thud(f_hit, f_hit * .5, .09, .5, .03, 1.8), .9)
    put(b, d * .72, nbp(r, n_of(.1), 300, 2500) * ex(n_of(.1), .02), .6)
    return b


def K_march(r, d, f=80, steps=6):
    b = buf(d + .8)
    for i in range(steps):
        put(b, d * i / steps, thud(f, f * .5, .06, .3, .03, 1.5), .6)
        put(b, d * i / steps, click(r, 1400, 3, .006, .03), .3)
    put(b, 0, K_channel(r, d, 110, 1800)[:n_of(d + .8)], .4)
    return b


def K_whistle(r, d, f=900):
    b = buf(d + .5)
    n = n_of(d * .7)
    fr = f * (1 + .04 * np.sin(2 * np.pi * 8 * tt(n)))
    put(b, 0, np.tanh(2 * np.sin(2 * np.pi * np.cumsum(fr) / SR)) * pn(n, [(0, 0), (.05, 1), (.9, .8), (1, 0)], n / SR), .4)
    put(b, 0, nbp(r, n, 2000, 8000) * pn(n, [(0, 0), (.05, 1), (.9, .6), (1, 0)], n / SR), .3)
    put(b, d * .7, thud(90, 50, .05, .3, .03, 1.4), .6)
    return b


def K_snuff(r, d):
    b = buf(d + .5)
    m = n_of(.35)
    put(b, 0, sweep_noise(r, m, [(0, 5000), (.35, 900)], 1.5) * ex(m, .08), .8)
    put(b, 0, click(r, 1200, 3, .01, .04), .8)
    put(b, .02, thud(90, 36, .12, .5, .06, 1.4), .6)
    return b


def K_blips(r, d, k=3):
    b = buf(d + .5)
    for i in range(k):
        m = n_of(.3)
        f0 = cv(m, [(0, 500 + 70 * i), (.1, 650 + 70 * i), (.3, 400)], True)
        v = voice(r, f0, [(np.full(m, 900.0), 6, 1.0), (np.full(m, 1900.0), 8, .6)], rough=.1, breath=.6)
        put(b, d * i / k, v * pn(m, [(0, 0), (.2, 1), (1, 0)], .3), .45)
    return b


def K_mist(r, d):
    b = buf(d + .6)
    n = n_of(d * .5)
    put(b, 0, sweep_noise(r, n, [(0, 4500), (n / SR, 700)], 1.0) * pn(n, [(0, 0), (.3, 1), (1, 0)], n / SR), .6)
    put(b, d * .5, sweep_noise(r, n, [(0, 700), (n / SR, 4500)], 1.0) * pn(n, [(0, 0), (.7, 1), (1, 0)], n / SR), .6)
    put(b, d * .5 + n / SR * .85, thud(100, 50, .06, .3, .03, 1.5), .6)
    return b


def K_vox(r, d, name, which, pitch=1.0):
    P = BOSS_VOICE[name]
    return vox("boss_" + name, which, P, dur=d, pitch=pitch)


def K_pillar(r, d, notes=("D5", "A5"), f_hit=100):
    """Rings of bell hits: circles one after another."""
    b = buf(d + 1.5)
    for i, nme in enumerate(notes):
        put(b, d * i / max(len(notes), 1), bell(hz(nme), 1.4, r, 0.9, 0.8), .6)
        put(b, d * i / max(len(notes), 1), thud(f_hit, f_hit * .5, .05, .25, .02, 1.4), .5)
    return b


# boss voices (roar and death), preset = vox preset
BOSS_VOICE = {
    "duke_veyran": dict(f=170, fm=(500, 1500, 2500), rough=.2, breath=.4, sw=1.4, rev=.4, hall=True, x=XX(X_hiss(4000, 9500, .5), X_wet(.3))),
    "ferrun": dict(f=70, fm=(420, 800, 1900), rough=.35, vox=.7, rev=.3, hall=True, x=XX(X_metal(160, 1.2), X_gear(120, .5)), thud=.8),
    "grusk": dict(f=58, fm=(450, 800, 1900), rough=.55, sub=.5, rev=.3, hall=True, noise=(.12, 300, 1000), thud=.9),
    "hael": dict(f=88, fm=(480, 900, 2000), rough=.3, vox=.7, rev=.4, hall=True, x=XX(X_stone(.9, 500)), thud=.7),
    "leagueswallow": dict(f=44, fm=(300, 600, 1500), rough=.25, tilt=1800, vib=(.02, 1.5), sw=.6, rev=.5, hall=True, x=XX(X_water(.8)), thud=1.0, thud_f=50),
    "morrowgrim": dict(f=78, fm=(430, 800, 2100), rough=.5, sub=.5, breath=.5, rev=.45, hall=True, x=XX(X_hiss(800, 4000, .3)), thud=.7),
    "nightfather": dict(f=52, fm=(330, 700, 1800), rough=.3, breath=.8, rev=.6, hall=True, x=XX(X_hiss(600, 3000, .3)), noise=(.1, 150, 800)),
    "ocul": dict(f=110, fm=(450, 900, 2300), vox=.45, breath=.4, rev=.5, hall=True, x=XX(X_glass(["D3", "Eb3", "A3"], .8), X_hiss(3000, 9000, .15))),
    "hollowmaw": dict(f=50, fm=(300, 600, 1500), rough=.6, tilt=1800, rev=.4, hall=True, x=XX(X_wet(.9), X_stone(.4)), thud=.9, thud_f=60),
    "halrec": dict(f=118, fm=(550, 1050, 2400), rough=.35, breath=.2, rev=.35, hall=True, x=XX(X_metal(500, .5)), thud=.5),
    "curator": dict(f=200, fm=(500, 1100, 2300), breath=.8, rough=.15, vox=.55, rev=.4, hall=True, x=XX(X_rattle(900, 3000, .4), X_hiss(2500, 8000, .25))),
    "dawnkeeper": dict(f=260, fm=(750, 1150, 2600), breath=.2, rough=.05, vib=(.012, 5), rev=.5, hall=True, x=XX(X_glass(["D5", "F#5", "A5"], 1.0), X_chime(["D6", "A6"], .3))),
    "foreman": dict(f=100, fm=(500, 1000, 2300), rough=.45, rev=.3, hall=True, x=XX(X_metal(700, .5), X_steam(.2, 2000, 7000)), thud=.7),
    "last_vigil": dict(f=90, fm=(420, 850, 2000), rough=.25, breath=.4, vox=.8, rev=.5, hall=True, x=XX(X_metal(400, .5), X_glass(["D4"], .4))),
    "likeness": dict(f=260, fm=(700, 1700, 2800), rough=.2, fo=.9, rev=.45, hall=True, x=XX(X_glass(["D5", "F5", "A5", "C6"], .9)), pulses=3),
    "mute_sovereign": dict(f=140, fm=(450, 950, 2200), vox=.3, breath=.95, rough=.1, rev=.7, hall=True, x=XX(X_hiss(500, 2500, .5), X_metal(1800, .15))),
    "orc_warchief": dict(f=78, fm=(540, 1000, 2300), rough=.5, breath=.3, pulses=2, rev=.3, hall=True, thud=.7),
    "vhal": dict(f=118, fm=(480, 950, 2200), rough=.2, vib=(.015, 5), rev=.45, hall=True, x=XX(X_rattle(1500, 4500, .5), X_metal(600, .4), X_glass(["D4", "A4"], .3)), thud=.4),
}
BOSS_ROAR_DUR = dict(leagueswallow=3.0, hollowmaw=2.8, nightfather=2.6, grusk=2.2, ferrun=2.0, morrowgrim=2.4, orc_warchief=1.8, mute_sovereign=2.2)
BOSS_DEATH_DUR = dict(leagueswallow=4.0, hollowmaw=3.2, nightfather=3.0, grusk=2.6, ferrun=2.8, ocul=3.0, dawnkeeper=3.0)
BOSS_DEATH_TAIL = dict(duke_veyran="blood", ferrun="iron", grusk="frost", hael="stone", leagueswallow="water", morrowgrim="dark", nightfather="dark", ocul="glass",
                       hollowmaw="stone", halrec="iron", curator="glass", dawnkeeper="light", foreman="gas", last_vigil="holy", likeness="glass",
                       mute_sovereign="gold", orc_warchief="bone", vhal="holy")

# (id, description, kind, kwargs, texture, texture level, duration)
A = lambda *a, **k: (a, k)
ATTACKS: dict = {
    "duke_veyran": ("Duke Veyran", [
        ("rapier_thrusts", "three fast rapier thrusts, 20 ticks apart", "volley", dict(k=3, lo=1500, hi=6000), "iron", .3, .7),
        ("crimson_arc", "Crimson Arc, 120 degree cone", "swing", dict(hit=1.0, lo=300, hi=1600, wide=1.2, f_hit=110), "blood", .6, .6),
        ("mist_step", "Mist Step: he dissolves, then lands on the mark", "mist", dict(), "mist", .3, 1.1),
        ("feast", "Feast: the Thralls' blood lines drain into him", "channel", dict(f=70, hi=1400), "blood", .9, 2.2)]),
    "ferrun": ("Ferrun the Rivet Saint", [
        ("rivet_hammer", "Rivet Hammer, 90 degree cone", "swing", dict(hit=1.6, lo=120, hi=700, f_hit=75), "iron", .8, .7),
        ("rivet_volley", "Rivet Volley: four rivets down a line", "volley", dict(k=4, lo=1000, hi=4000), "iron", .7, 1.1),
        ("anvil_verdict", "Anvil Verdict: the anvil's circle", "slam", dict(f=60, debris=.6), "iron", 1.2, 1.4),
        ("forge_brand", "Forge Brand: a ring of heat round him", "ring", dict(f=90, lo=300, hi=3500), "fire", .8, 1.3),
        ("lodestar_hammer", "Lodestar Hammer: the pull, then the blow", "pull", dict(f_hit=70), "iron", .6, 1.4)]),
    "grusk": ("Grusk the Unthawed", [
        ("club_sweep", "Club Sweep, 120 degree cone", "swing", dict(hit=1.6, lo=100, hi=600, wide=1.3, f_hit=70), "frost", .4, .8),
        ("rime_breath", "Rime Breath, a narrow cone of frost", "beam", dict(f=300, wob=3), "frost", 1.0, 1.4),
        ("smother", "Smother: he falls on the burning brazier", "slam", dict(f=60, debris=.4), "gas", .8, 1.2),
        ("floe_toss", "Floe Toss: an ice floe thrown on a mark", "lance", dict(f0=200, f1=900, kick=1.2), "frost", .9, 1.2),
        ("deep_cold", "Deep Cold: the hall freezes", "channel", dict(f=55, hi=1800), "frost", 1.0, 2.6)]),
    "hael": ("Hael the Mazewright", [
        ("masons_strike", "Mason's Strike, 90 degree cone", "swing", dict(hit=1.3, f_hit=90), "stone", .7, .65),
        ("echo_lance", "Echo Lance: a line that rings back from the wall", "lance", dict(f0=400, f1=2200), "glass", .4, 1.0),
        ("rising_wall", "a wall segment rises", "wall", dict(), "stone", .5, 1.4),
        ("sentinel_bolt", "a Sentinel's bolt", "beam", dict(f=1800, wob=12), "glass", .3, .5),
        ("resonant_toll", "Resonant Toll: the whole court rings", "toll", dict(f="D3"), "stone", .3, 3.2)]),
    "leagueswallow": ("Leagueswallow", [
        ("tail_sweep", "Tail Sweep across the deck", "swing", dict(hit=2.0, lo=80, hi=500, wide=1.6, f_hit=60), "water", .9, 1.0),
        ("spout", "Spout: jets on the helm, ballista and pump", "burst", dict(lo=500, hi=7000, f=90), "water", 1.0, 1.0),
        ("boarding_coil", "Boarding Coil across the deck", "slam", dict(f=55, debris=.8), "water", .8, 1.2),
        ("ram", "Ram: the whole ship is struck", "slam", dict(f=40, debris=1.6), "water", 1.0, 1.8),
        ("undertow", "Undertow drags the ship", "inhale", dict(lo=60, hi=900), "water", 1.0, 2.8),
        ("swallow", "Swallow: the lanes are taken into the maw", "inhale", dict(lo=50, hi=700), "water", 1.0, 2.4)]),
    "morrowgrim": ("Morrowgrim", [
        ("rake", "Rake, 120 degree cone", "swing", dict(hit=1.0, claws=3, lo=300, hi=2000, f_hit=110), "dark", .4, .55),
        ("lope", "Lope: a bounding run", "lunge", dict(f_hit=80, steps=4), "dark", .4, .8),
        ("dread_howl", "Dread Howl: fear in a ring", "vox", dict(which="alert", pitch=1.2), "dark", .7, 2.4),
        ("shroud_of_doubt", "Shroud of Doubt: whispers in wedges", "whispers", dict(k=12), "dark", .5, 2.6),
        ("doubts", "Doubts: false shapes", "blips", dict(k=3), "mist", .4, 1.0)]),
    "nightfather": ("Nightfather", [
        ("reaping_arm", "Reaping Arm, 140 degree cone", "swing", dict(hit=1.2, lo=200, hi=1500, wide=1.4, f_hit=80), "dark", .6, .8),
        ("grasp", "Grasp: hands rise under the unlit", "mist", dict(), "dark", .8, 1.0),
        ("snuff", "Snuff: a brazier is put out", "snuff", dict(), "gas", .5, .7),
        ("long_dark", "Long Dark: the bowl dims", "channel", dict(f=50, hi=1200), "dark", 1.0, 3.2),
        ("discord", "Discord: a thread between two delvers", "beam", dict(f=330, wob=2), "glass", .5, 1.5),
        ("total_night", "Total Night: all but the lit circles", "toll", dict(f="D2"), "dark", 1.0, 3.4)]),
    "ocul": ("Ocul the Seven-Eyed", [
        ("warding", "Warding eye (white): a shield from his front", "channel", dict(f=300, hi=2500), "glass", .6, 1.2),
        ("searing", "Searing eye (orange): a line of fire", "beam", dict(f=700, wob=9), "fire", .8, 1.1),
        ("blinking", "Blinking eye (blue): he vanishes and lands", "mist", dict(), "dark", .8, 1.1),
        ("stone_gaze", "Stone Gaze (yellow): a petrifying cone", "channel", dict(f=130, hi=900), "stone", .8, 1.2),
        ("draining", "Draining eye (violet): soul power drawn off", "lance", dict(f0=1200, f1=250, kick=.3), "dark", .5, 1.3),
        ("mirror", "Mirror eye (green): two images", "pillar", dict(notes=("D5", "D5", "F#5")), "glass", .7, 1.0),
        ("stilling", "Stilling eye (grey): the court freezes", "snuff", dict(), "frost", .6, 1.6),
        ("lash", "Lash: a short fiery cone", "swing", dict(hit=.7, lo=500, hi=2500, f_hit=130), "fire", .5, .4)]),
    "hollowmaw": ("Old Hollowmaw", [
        ("tongue_lash", "Tongue Lash: a long line from the maw", "swing", dict(hit=1.0, lo=250, hi=1800, wide=1.2, f_hit=110), "water", .5, .8),
        ("rim_snap", "Rim Snap: the pit's edge closes", "ring", dict(f=90, lo=400, hi=3500), "stone", .6, .7),
        ("disgorge", "Disgorge: spew on every delver", "burst", dict(lo=120, hi=2500, f=60), "water", .9, 1.2),
        ("inhale", "Inhale: the whole shelf pulls in", "inhale", dict(lo=50, hi=1200), "wind", .7, 3.0),
        ("shelf_break", "Shelf Break: the ring round the pit collapses", "wall", dict(), "stone", .9, 1.6)]),
    "halrec": ("Ser Halrec the Forsworn", [
        ("oathblade_cut", "Oathblade Cut, 90 degree cone", "swing", dict(hit=1.1, lo=400, hi=2500, f_hit=130), "iron", .5, .55),
        ("perjury_lunge", "Perjury Lunge, a 160 px line", "lunge", dict(f_hit=100, steps=2), "iron", .4, .7),
        ("shackle_ring", "Shackle Ring: chains snap out in a ring", "ring", dict(f=100, lo=500, hi=5000), "iron", .8, 1.2),
        ("oath_of_ruin", "Oath of Ruin: the oath sworn again", "channel", dict(f=100, hi=1800), "holy", .8, 2.6)]),
    "curator": ("The Curator", [
        ("index", "Index, 90 degree cone", "swing", dict(hit=.8, lo=600, hi=3000, f_hit=140), "glass", .2, .55),
        ("shelve", "Shelve: a bookcase falls", "wall", dict(), "stone", .6, 1.4)]),
    "dawnkeeper": ("The Dawnkeeper", [
        ("lance_of_morning", "Lance of Morning, a line from the gnomon", "beam", dict(f=1100, wob=5), "light", .8, 1.2),
        ("gloria", "Gloria: a ring of light", "ring", dict(f=110, lo=800, hi=7000), "light", 1.0, 1.7),
        ("mercy", "Mercy: three circles on the hour marks", "pillar", dict(notes=("D5", "F#5", "A5")), "light", .6, 1.5),
        ("second_sun", "Second Sun: a glare wedge turns", "channel", dict(f=330, hi=4000), "light", .9, 1.8),
        ("noonfall", "Noonfall: the dial outside the shadow", "toll", dict(f="D3"), "light", 1.2, 3.6)]),
    "foreman": ("The Foreman", [
        ("pick_swing", "Pick Swing, 90 degree cone", "swing", dict(hit=1.2, lo=300, hi=1800, f_hit=95), "iron", .6, .6),
        ("cave_in", "Cave-in: a circle on the target", "slam", dict(f=70, debris=1.5), "stone", .8, 1.4),
        ("blackdamp", "Blackdamp: gas pours out", "burst", dict(lo=200, hi=3000, f=60), "gas", 1.0, 1.1),
        ("shift_change", "Shift Change: the whistle calls gnomes", "whistle", dict(f=880), "iron", .5, 1.6),
        ("firedamp", "Firedamp: the gas ignites", "burst", dict(lo=60, hi=3500, f=65), "fire", 1.0, 1.6)]),
    "last_vigil": ("The Last Vigil", [
        ("vigil_cut", "Vigil Cut, 90 degree cone", "swing", dict(hit=1.1, lo=400, hi=2500, f_hit=125), "holy", .4, .6),
        ("hilt_strike", "Hilt Strike, a short blunt blow", "swing", dict(hit=.9, lo=300, hi=1500, f_hit=150), "iron", .3, .4),
        ("lunge", "Lunge at the Grudge", "lunge", dict(f_hit=100, steps=2), "iron", .4, .7),
        ("grave_lance", "Grave Lance, a line to the wall", "lance", dict(f0=250, f1=1800), "holy", .5, 1.0),
        ("vesper_toll", "Vesper Toll: a ring of bell", "toll", dict(f="D3"), "holy", .6, 3.0)]),
    "likeness": ("The Likeness", [
        ("face_turn", "Face Turn: it wears another face", "mist", dict(), "glass", 1.0, .9),
        ("crystallise", "Crystallise: the shell forms", "channel", dict(f=500, hi=6000), "glass", 1.1, 1.3),
        ("shatterglass", "Shatterglass: the shell breaks into a ring", "burst", dict(lo=1500, hi=9000, f=120), "glass", 1.2, 1.5)]),
    "mute_sovereign": ("The Mute Sovereign", [
        ("sceptre_arc", "Sceptre Arc, 120 degree cone", "swing", dict(hit=1.1, lo=300, hi=2000, wide=1.2, f_hit=110), "gold", .6, .65),
        ("edict", "Edict: a line through the farthest delver", "lance", dict(f0=300, f1=2400), "gold", .6, 1.0),
        ("court_of_ash", "Court of Ash: four circles", "pillar", dict(notes=("D4", "A4", "D4", "A4"), f_hit=90), "fire", .7, 1.3),
        ("the_breath", "The Breath: the Hush shrinks", "inhale", dict(lo=300, hi=3000), "mist", .8, 2.0),
        ("decree", "Decree: everything inside the Hush", "toll", dict(f="D3"), "gold", .8, 2.4)]),
    "orc_warchief": ("The Orc Warchief", [
        ("cleave", "Cleave, 150 degree cone", "swing", dict(hit=1.4, lo=150, hi=900, wide=1.3, f_hit=85), "iron", .4, .7),
        ("skull_splitter", "Skull Splitter: an overhead on the mark", "slam", dict(f=75, debris=.8), "bone", .5, .9),
        ("war_cry", "War Cry: a ring round him", "vox", dict(which="alert", pitch=1.1), "bone", .4, 1.7),
        ("shaman_ward", "Shaman ward: a chant over the Warchief", "channel", dict(f=200, hi=2600), "glass", .5, 2.2),
        ("war_banner", "War Banner: planted in front of him", "march", dict(f=90, steps=3), "iron", .3, 1.5),
        ("loom", "Loom: he swells to a greater size", "inhale", dict(lo=60, hi=900), "bone", .5, 1.6)]),
    "vhal": ("Vhal the Blighted Pilgrim", [
        ("censer_swing", "Censer Swing, a 180 degree arc", "swing", dict(hit=1.0, lo=250, hi=1600, wide=1.5, f_hit=95), "holy", .7, .85),
        ("staff_fall", "Staff Fall: a line on the target", "slam", dict(f=70, debris=.7), "iron", .5, .9),
        ("litany", "Litany: a ring of chant and bells", "ring", dict(f=100, lo=400, hi=4000), "holy", 1.0, 1.9),
        ("procession", "Procession: he walks across the crossing", "march", dict(f=70, steps=8), "holy", .8, 2.2),
        ("last_rite", "Last Rite: the whole crossing", "toll", dict(f="D3"), "holy", 1.0, 3.2)]),
}

KIND = {"swing": K_swing, "lunge": K_lunge, "lance": K_lance, "beam": K_beam, "volley": K_volley, "slam": K_slam, "ring": K_ring,
        "channel": K_channel, "toll": K_toll, "inhale": K_inhale, "wall": K_wall, "whispers": K_whispers, "burst": K_burst,
        "pull": K_pull, "march": K_march, "whistle": K_whistle, "snuff": K_snuff, "blips": K_blips, "mist": K_mist, "pillar": K_pillar}


def boss_attack(slug: str, aid: str, kind: str, kw: dict, tx: str, tl: float, d: float) -> np.ndarray:
    r = R(f"{slug}_{aid}")
    if kind == "vox":
        b = K_vox(r, d, slug, kw["which"], kw.get("pitch", 1.0))
    else:
        b = KIND[kind](r, d, **kw)
    t = tex(tx, r, d, tl)
    m = max(len(b), len(t))
    b = np.pad(b, (0, m - len(b))) + np.pad(t, (0, m - len(t)))
    return reverb(b, IR_HALL if d > 1.4 else IR_ROOM, 0.25)


def build_bosses(names=None) -> int:
    n = 0
    for slug, (disp, attacks) in ATTACKS.items():
        P = BOSS_VOICE[slug]
        todo = []
        todo.append((f"{slug}_roar", f"{disp} roars (aggro and each phase start)", lambda s=slug, P=P: vox("boss_" + s, "alert", P, dur=BOSS_ROAR_DUR.get(s, 2.0))))

        for aid, desc, kind, kw, tx, tl, d in attacks:
            todo.append((f"{slug}_{aid}", f"{disp}: {desc}",
                         lambda s=slug, a=aid, k=kind, w=kw, t=tx, l=tl, dd=d: boss_attack(s, a, k, w, t, l, dd)))

        def death(s=slug, P=P):
            d = BOSS_DEATH_DUR.get(s, 2.2)
            r = R(f"{s}_death_tail")
            v = vox("boss_" + s, "death", P, dur=d)
            t = tex(BOSS_DEATH_TAIL[s], r, d * .8, .8)
            b = np.pad(v, (0, max(0, n_of(d + 1.2) - len(v))))
            put(b, d * .55, t, .7)
            put(b, d * .55, bell(hz("D3"), 2.5, r, .3, 1.8), .25)
            return reverb(b, IR_HALL, .35)
        todo.append((f"{slug}_death", f"{disp} dies (the rift or raid is won)", death))
        for fname, ev, fn in todo:
            if names and fname not in names and slug not in names:
                continue
            x = lead(finish(np.asarray(fn(), dtype=float), -3.0, 0.03, lufs_target=-17.0))
            write_ogg(fname, x, False, f"{fname} ({disp})", "sfx", ev, G_BOSS, quality=QUALITY)
            n += 1
    return n


def main(argv: list[str] | None = None) -> None:
    names = set(argv or [])
    slugs = set(ATTACKS)
    if not names or "creatures" in names or names & {f for s in CREATURES for f, _, _ in creature_sounds(s)} or names & set(CREATURES):
        n = build_creatures(None if (not names or "creatures" in names) else names)
        print(f"creatures: {n} sounds")
    if not names or "bosses" in names or any(x.split("_")[0] in slugs or any(x.startswith(s) for s in slugs) for x in names):
        n = build_bosses(None if (not names or "bosses" in names) else names)
        print(f"bosses: {n} sounds")


if __name__ == "__main__":
    main(sys.argv[1:])
