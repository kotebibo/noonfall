"""The rest of the ambience, and the city and economy one-shots.

    python tools/audio/sfx_full.py [ambience|city|name ...]

Ambience: one seamless loop per floor 2 to 10 and B1 and per rift except the Rimehollow (OGG Vorbis,
mono, -26 dBFS RMS like the existing loops). Rendered circularly, like ambience.py: noise is made in
the frequency domain, events wrap past the end and the reverb is a circular convolution. A loop is a
data list of layers (beds, hums, scattered events); events are placed with a fixed seed.

City sounds: mono WAV one-shots in sfx/ (-17 LUFS; the button-driven market sounds at the UI level,
-20 LUFS and -6 dBFS).
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import numpy as np

from dsp import (SR, add_at, add_circ, brown, db, finish_loop, hz, loop_bp, loop_conv, loop_hp, loop_lp, loop_reson,
                 n_of, pink, reverb, smooth_mod, tt, white, write_ogg, write_wav)
from instruments import IR_HALL, IR_ROOM, IR_SHORT, bell, click, mix, thud
from music import choir
from music_full import tone
from voices import (R, bump_env, cv, env_pts, ex, finish, glass, horn, metal, nbp, shards, crackle, sweep_noise, voice)

G_AMB = "Ambience loops"
G_CITY = "City and economy"
AMB_DUR = 24.0


def circ_sine(f: float, n: int, phase: float = 0.0) -> np.ndarray:
    k = max(1, round(f * n / SR))
    return np.sin(2 * np.pi * (k * np.arange(n) / n + phase))


# ---- event generators: each returns a short mono array ---------------------------------------

def ev_drip(r, p):
    f = r.choice(p.get("f", [740, 880, 1175, 1480, 1760])) * r.uniform(0.98, 1.02)
    m = n_of(0.35)
    t = tt(m)
    fr = f * (1 + 0.4 * np.exp(-t / 0.012))
    return np.sin(2 * np.pi * np.cumsum(fr) / SR) * ex(m, 0.045, 0.0004) + 0.3 * np.sin(2 * np.pi * np.cumsum(fr * 2.7) / SR) * ex(m, 0.02, 0.0004)


def ev_tick(r, p):
    return click(r, r.uniform(*p.get("f", (500, 1800))), 4, 0.008, 0.04)


def ev_chime(r, p):
    return tone(p.get("timbre", "glass"), hz(r.choice(p["notes"])), p.get("ring", 1.5))


def ev_clank(r, p):
    f = r.uniform(*p.get("f", (150, 420)))
    x = metal(f, 1.2, r, 0.3, 0.9)
    x = x / (np.max(np.abs(x)) + 1e-9)
    x[:n_of(0.01)] += click(r, 1800, 3, 0.004, 0.01)
    return x


def ev_creak(r, p):
    d = r.uniform(*p.get("dur", (0.5, 1.4)))
    n = n_of(d)
    f0 = r.uniform(*p.get("f", (250, 600)))
    pts = [(0, f0), (d * 0.5, f0 * r.uniform(1.1, 1.6)), (d, f0 * r.uniform(0.8, 1.2))]
    x = sweep_noise(r, n, pts, p.get("q", 14.0)) * env_pts(n, [(0, 0), (d * 0.3, 1), (d * 0.7, 0.7), (d, 0)])
    x *= 1 + 0.5 * np.sin(2 * np.pi * r.uniform(18, 40) * tt(n))                         # stick-slip
    return x


def ev_gust(r, p):
    d = r.uniform(*p.get("dur", (3.0, 5.0)))
    c = r.uniform(*p.get("f", (300, 900)))
    return nbp(r, n_of(d), c, c * 2.2) * np.sin(np.pi * np.arange(n_of(d)) / n_of(d)) ** 2


def ev_steam(r, p):
    d = r.uniform(*p.get("dur", (0.6, 1.6)))
    n = n_of(d)
    lo = p.get("f", (2500, 7000))
    return nbp(r, n, lo[0], lo[1]) * env_pts(n, [(0, 0), (0.05, 1), (d * 0.5, 0.7), (d, 0)])


def ev_wave(r, p):
    d = r.uniform(*p.get("dur", (6.0, 8.0)))
    n = n_of(d)
    e = np.sin(np.pi * np.arange(n) / n) ** 2.5
    body = loop_lp(brown(n, r), 300, 2) * 1.2 + nbp(r, n, 300, 2200) * 0.5
    foam = loop_hp(white(n, r), 3500, 2) * 0.18 * np.roll(e, int(n * 0.12)) ** 2
    return (body * e + foam)


def ev_pop(r, p):
    f = np.exp(r.uniform(np.log(900), np.log(5200)))
    return click(r, f, r.uniform(5, 18), r.uniform(0.002, 0.009), 0.05)


def ev_bubble(r, p):
    f = r.uniform(*p.get("f", (70, 200)))
    m = n_of(0.3)
    t = tt(m)
    fr = f * (1 + 0.6 * (1 - np.exp(-t / 0.06)))
    return np.sin(2 * np.pi * np.cumsum(fr) / SR) * ex(m, 0.07, 0.004)


def ev_thump(r, p):
    return thud(r.uniform(70, 110), 38, 0.12, 0.6, 0.06, 1.2)


def ev_whisper(r, p):
    d = r.uniform(*p.get("dur", (0.8, 1.6)))
    n = n_of(d)
    f1, f2 = r.choice([(500, 1100), (350, 2200), (700, 1200), (400, 800)])
    src = r.standard_normal(n)
    from dsp import reson
    x = reson(src, f1, 8) + 0.7 * reson(src, f2, 10)
    k = int(r.integers(2, 5))
    e = bump_env(n, [d * i / k for i in range(k)], [d / k * 0.9] * k, [r.uniform(0.5, 1) for _ in range(k)])
    return x * e


def ev_howl(r, p):
    d = r.uniform(1.8, 2.6)
    n = n_of(d)
    f0 = cv(n, [(0, 220), (d * 0.3, 360), (d * 0.7, 330), (d, 200)], True)
    v = voice(r, f0, [(np.full(n, 600.0), 6, 1.0), (np.full(n, 1100.0), 8, 0.5)], rough=0.1, breath=0.15, tilt=2500)
    return v * env_pts(n, [(0, 0), (0.35, 1), (d - 0.5, 0.8), (d, 0)])


def ev_caw(r, p):
    n = n_of(0.35)
    f0 = cv(n, [(0, 520), (0.12, 600), (0.35, 380)], True)
    v = voice(r, f0, [(np.full(n, 900.0), 5, 1.0), (np.full(n, 1700.0), 7, 0.6)], rough=0.6, rough_hz=70, breath=0.3, tilt=4000)
    return v * env_pts(n, [(0, 0), (0.02, 1), (0.2, 0.7), (0.35, 0)])


def ev_gull(r, p):
    d = 0.7
    n = n_of(d)
    f0 = cv(n, [(0, 1500), (0.12, 2100), (0.3, 1800), (0.7, 1300)], True)
    v = voice(r, f0, [(np.full(n, 2200.0), 8, 1.0), (np.full(n, 3300.0), 10, 0.4)], rough=0.2, rough_hz=40, breath=0.1, tilt=6000)
    return v * env_pts(n, [(0, 0), (0.05, 1), (0.4, 0.8), (d, 0)])


def ev_rustle(r, p):
    d = r.uniform(0.15, 0.5)
    n = n_of(d)
    x = nbp(r, n, 2500, 9000) * env_pts(n, [(0, 0), (0.03, 1), (d * 0.5, 0.4), (d, 0)])
    return x * (0.5 + 0.5 * (r.random(n) > 0.6))


def ev_ratchet(r, p):
    out = np.zeros(n_of(1.2))
    t, gap = 0.0, 0.11
    for _ in range(int(r.integers(6, 12))):
        add_at(out, n_of(t), click(r, r.uniform(1800, 2600), 6, 0.003, 0.02) * 0.8)
        t += gap
        gap *= 0.9
    return out


def ev_tap(r, p):
    out = np.zeros(n_of(1.5))
    t = 0.0
    gap = r.uniform(0.18, 0.3)
    for _ in range(int(r.integers(3, 7))):
        add_at(out, n_of(t), click(r, r.uniform(1200, 2200), 8, 0.006, 0.03))
        t += gap
    return out


def ev_choirfar(r, p):
    note = r.choice(p["notes"])
    return choir(hz(note), 5.0, r, "o", 2.0, 2.5) * 0.5


def ev_toll(r, p):
    return bell(hz(r.choice(p["notes"])), 6.0, r, 0.6, 2.0)


def ev_heart(r, p):
    out = np.zeros(n_of(1.0))
    add_at(out, 0, thud(85, 50, 0.07, 0.4, 0.03, 1.0))
    add_at(out, n_of(0.32), thud(75, 46, 0.06, 0.4, 0.03, 1.0) * 0.6)
    return out


def ev_flap(r, p):
    d = r.uniform(0.6, 1.4)
    n = n_of(d)
    return nbp(r, n, 300, 2000) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * r.uniform(6, 10) * tt(n)))) * env_pts(n, [(0, 0), (0.1, 1), (d - 0.2, 0.5), (d, 0)])


def ev_shatter(r, p):
    return shards(r, 0.35, 8, 2500, 7500, 0.03, 0.2, 1.0)[:n_of(0.8)]


EV = {k[3:]: v for k, v in globals().items() if k.startswith("ev_")}


# ---- the builder -----------------------------------------------------------------------------

def amb(name: str, layers: list, dur: float = AMB_DUR, rms: float = -26.0, wet: float = 0.5) -> np.ndarray:
    r = R(name)
    n = n_of(dur)
    x = np.zeros(n)
    wetbuf = np.zeros(n)
    for L in layers:
        k = L["k"]
        g = L.get("g", 1.0)
        if k == "bed":
            f = {"pink": pink, "brown": brown, "white": white}[L.get("noise", "pink")]
            if L.get("hp"):
                y = loop_hp(f(n, r), L["hp"], 2)
            else:
                y = loop_bp(f(n, r), L["lo"], L["hi"], 2)
            lf = L.get("lfo", (0.04, 0.2))
            x += g * y * (L.get("base", 0.55) + (1 - L.get("base", 0.55)) * smooth_mod(n, r, *lf))
        elif k == "hum":
            y = sum(w * circ_sine(f, n, 0.13 * i) for i, (f, w) in enumerate(L["f"]))
            y = y * (1 + L.get("depth", 0.4) * smooth_mod(n, r, 0.03, 0.12))
            x += g * y
        elif k == "whistle":
            y = np.zeros(n)
            for f, q, a in L["f"]:
                mod = np.clip(0.15 + 0.85 * smooth_mod(n, r, 0.05, 0.35), 0, None) ** 2
                y += a * loop_reson(white(n, r), f, q) * mod
            x += g * y
        elif k == "ev":
            gen = EV[L["e"]]
            count = L["n"]
            buf = np.zeros(n)
            lo, hi = L.get("span", (0.8, dur - 0.8))
            for _ in range(count):
                s = gen(r, L)
                add_circ(buf, int(r.uniform(lo, hi) * SR), s * r.uniform(*L.get("amp", (0.25, 0.8))))
            send = L.get("send", 0.4)
            x += g * buf * (1 - send * 0.5)
            wetbuf += g * buf * send
        else:
            raise KeyError(k)
    x += loop_conv(wetbuf, IR_HALL) * wet
    x += loop_hp(white(n, r), 3000, 2) * 0.008                              # a hiss floor, as in cave_ambience
    return finish_loop(x, rms_db=rms, rotate=False)


AMB: list = []   # (name, layers, desc, event)


def ambience(name, desc, event, layers, **kw):
    AMB.append((name, layers, desc, event, kw))


# floors ---------------------------------------------------------------------------------------
ambience("ambience_floor2", "Floor 2, the False Sky: a huge dark cavern, slow air, faint glass twinkles from the roof, a far howl and stones underfoot",
         "floor 2 entered (pair with music_floor2_false_sky)", [
    dict(k="bed", noise="brown", lo=40, hi=260, g=1.0),
    dict(k="bed", lo=180, hi=900, g=0.45, lfo=(0.04, 0.2)),
    dict(k="bed", lo=900, hi=2600, g=0.06, lfo=(0.05, 0.3)),
    dict(k="ev", e="chime", n=26, notes=["D6", "F6", "A6", "C7"], ring=1.0, timbre="glass", amp=(0.04, 0.16), send=0.8),
    dict(k="ev", e="howl", n=2, amp=(0.15, 0.22), send=0.9, span=(2, 20)),
    dict(k="ev", e="tick", n=12, amp=(0.1, 0.4), send=0.5),
    dict(k="ev", e="drip", n=4, amp=(0.2, 0.4), f=[880, 1175, 1480], send=0.6),
])
ambience("ambience_floor3", "Floor 3, the Long Walk: dry wind through dead trees, branch creaks, a far crow, rustling leaves and a faint hag-lantern hum",
         "floor 3 entered (pair with music_floor3_long_walk)", [
    dict(k="bed", lo=150, hi=900, g=0.7, lfo=(0.05, 0.3)),
    dict(k="bed", lo=900, hi=3200, g=0.18, lfo=(0.1, 0.5)),
    dict(k="whistle", f=[(780, 26, 1.0), (1240, 30, 0.6)], g=0.35),
    dict(k="hum", f=[(223.0, 0.5), (224.3, 0.4)], g=0.03, depth=0.5),
    dict(k="ev", e="creak", n=6, f=(220, 520), amp=(0.2, 0.5), send=0.4),
    dict(k="ev", e="rustle", n=26, amp=(0.05, 0.2), send=0.2),
    dict(k="ev", e="caw", n=2, amp=(0.08, 0.14), send=0.9, span=(3, 20)),
    dict(k="ev", e="gust", n=3, f=(250, 700), amp=(0.5, 0.9), send=0.2),
])
ambience("ambience_floor4", "Floor 4, the Stair: stone tower air with a rising updraught, a deep room tone, far chain clanks and dripping",
         "floor 4 entered (pair with music_floor4_stair)", [
    dict(k="bed", noise="brown", lo=40, hi=240, g=1.0),
    dict(k="bed", lo=200, hi=1400, g=0.4, lfo=(0.05, 0.25)),
    dict(k="hum", f=[(55.0, 0.5), (110.4, 0.2)], g=0.15),
    dict(k="whistle", f=[(520, 22, 0.8), (1040, 26, 0.4)], g=0.3),
    dict(k="ev", e="clank", n=6, f=(250, 700), amp=(0.1, 0.35), send=0.9),
    dict(k="ev", e="drip", n=8, amp=(0.2, 0.55), send=0.7),
    dict(k="ev", e="tick", n=10, amp=(0.1, 0.4), send=0.8),
    dict(k="ev", e="gust", n=2, f=(200, 500), amp=(0.4, 0.7), send=0.6),
])
ambience("ambience_floor5", "Floor 5, the Cinder Reach: lava bubbling, a heavy rumble, ash wind, popping embers and a far boom",
         "floor 5 entered (pair with music_floor5_cinder_reach)", [
    dict(k="bed", noise="brown", lo=40, hi=200, g=1.1, lfo=(0.03, 0.15)),
    dict(k="bed", lo=150, hi=1100, g=0.45, lfo=(0.05, 0.25)),
    dict(k="bed", hp=4500, g=0.04),
    dict(k="whistle", f=[(640, 20, 0.7), (1700, 22, 0.35)], g=0.25),
    dict(k="ev", e="bubble", n=30, f=(60, 220), amp=(0.2, 0.7), send=0.3),
    dict(k="ev", e="pop", n=90, amp=(0.03, 0.4), send=0.2),
    dict(k="ev", e="thump", n=3, amp=(0.5, 0.9), send=0.8),
    dict(k="ev", e="gust", n=3, f=(300, 900), amp=(0.5, 0.9), send=0.2),
])
ambience("ambience_floor6", "Floor 6, the Saltdeep: sea swells with foam, a creaking hull and rigging, gulls, flapping canvas and a far buoy bell",
         "floor 6 entered (pair with music_floor6_saltdeep)", [
    dict(k="bed", noise="brown", lo=40, hi=300, g=0.7, lfo=(0.05, 0.2)),
    dict(k="bed", lo=300, hi=1800, g=0.18, lfo=(0.08, 0.3)),
    dict(k="ev", e="wave", n=4, dur=(6.0, 8.0), amp=(0.8, 1.2), span=(0, 24), send=0.1),
    dict(k="ev", e="creak", n=8, f=(160, 420), dur=(0.6, 1.8), amp=(0.2, 0.55), send=0.4),
    dict(k="ev", e="gull", n=4, amp=(0.08, 0.2), send=0.5, span=(2, 22)),
    dict(k="ev", e="flap", n=4, amp=(0.1, 0.3), send=0.2),
    dict(k="ev", e="toll", n=2, notes=["F4", "A4"], amp=(0.04, 0.07), send=0.9, span=(3, 20)),
])
ambience("ambience_floor7", "Floor 7, the Blackshelf: total dark; a sub rumble, a far machine thrum, steam venting, dead branches and ice creaking",
         "floor 7 entered (pair with music_floor7_blackshelf)", [
    dict(k="bed", noise="brown", lo=35, hi=180, g=1.2, lfo=(0.03, 0.12)),
    dict(k="hum", f=[(49.0, 0.5), (98.1, 0.25), (147.2, 0.1)], g=0.2, depth=0.6),
    dict(k="bed", lo=200, hi=1000, g=0.25),
    dict(k="ev", e="steam", n=6, f=(2500, 7000), amp=(0.1, 0.35), send=0.4),
    dict(k="ev", e="clank", n=6, f=(120, 380), amp=(0.1, 0.35), send=0.95),
    dict(k="ev", e="creak", n=6, f=(180, 480), dur=(0.8, 2.0), amp=(0.2, 0.45), send=0.6),
    dict(k="ev", e="thump", n=4, amp=(0.3, 0.7), send=0.9),
    dict(k="ev", e="shatter", n=3, amp=(0.05, 0.12), send=0.8),
])
ambience("ambience_floor8", "Floor 8, First Light: a warm low air, a faint D major hum, wind chimes and a trickle at the Sunwell",
         "floor 8 entered (pair with music_floor8_first_light)", [
    dict(k="bed", noise="brown", lo=40, hi=240, g=0.7),
    dict(k="bed", lo=200, hi=1200, g=0.3, lfo=(0.04, 0.2)),
    dict(k="bed", hp=4000, g=0.05, lfo=(0.05, 0.3)),
    dict(k="hum", f=[(146.83, 0.5), (220.0, 0.35), (369.99, 0.15)], g=0.08, depth=0.5),
    dict(k="ev", e="chime", n=14, notes=["D5", "E5", "F#5", "A5", "B5", "D6"], ring=2.5, timbre="glass", amp=(0.08, 0.3), send=0.7),
    dict(k="ev", e="drip", n=14, f=[1480, 1760, 2093], amp=(0.05, 0.15), send=0.8),
    dict(k="ev", e="gust", n=2, f=(500, 1400), amp=(0.3, 0.6), send=0.3),
])
ambience("ambience_floor9", "Floor 9, the Star Cairns: cold wind over stones, pebbles shifting, a far toll and a thin high ringing from the stars",
         "floor 9 entered (pair with music_floor9_star_cairns)", [
    dict(k="bed", lo=100, hi=700, g=0.7, lfo=(0.05, 0.25)),
    dict(k="bed", lo=700, hi=3000, g=0.15, lfo=(0.08, 0.4)),
    dict(k="whistle", f=[(900, 30, 0.8), (1500, 34, 0.5), (2300, 28, 0.3)], g=0.3),
    dict(k="hum", f=[(2093.0, 0.2), (2099.0, 0.2)], g=0.01, depth=0.8),
    dict(k="hum", f=[(36.7, 0.5)], g=0.3),
    dict(k="ev", e="tick", n=22, f=(900, 2600), amp=(0.1, 0.5), send=0.4),
    dict(k="ev", e="toll", n=2, notes=["D3", "A3"], amp=(0.06, 0.1), send=0.9, span=(2, 20)),
    dict(k="ev", e="gust", n=3, f=(350, 900), amp=(0.5, 0.9), send=0.3),
])
ambience("ambience_floor10", "Floor 10, the Last Door: a vast low hum with beating partials, pressure, a far heartbeat, whispers and a door that groans",
         "floor 10 entered and beyond the Door (pair with music_floor10_last_door)", [
    dict(k="hum", f=[(36.71, 0.6), (36.95, 0.5), (73.42, 0.3), (110.1, 0.15)], g=0.5, depth=0.5),
    dict(k="bed", noise="brown", lo=30, hi=160, g=0.8),
    dict(k="bed", lo=300, hi=1500, g=0.12, lfo=(0.03, 0.1)),
    dict(k="ev", e="heart", n=4, amp=(0.25, 0.4), send=0.8),
    dict(k="ev", e="whisper", n=7, amp=(0.04, 0.1), send=0.9),
    dict(k="ev", e="creak", n=2, f=(55, 110), dur=(2.5, 4.0), q=10.0, amp=(0.4, 0.7), send=0.9),
    dict(k="ev", e="choirfar", n=2, notes=["D3", "A3"], amp=(0.05, 0.1), send=0.9, span=(2, 12)),
])
ambience("ambience_floorb1", "Floor B1, the Undercroft: dry still air, a slow clock and a second faster one, paper, whispers and dust",
         "floor B1 entered (pair with music_floorb1_undercroft)", [
    dict(k="bed", noise="brown", lo=40, hi=200, g=0.5),
    dict(k="bed", lo=300, hi=1500, g=0.1),
    dict(k="bed", hp=5000, g=0.05, lfo=(0.05, 0.2)),
    dict(k="ev", e="tick", n=30, f=(1800, 2400), amp=(0.1, 0.3), send=0.3, span=(0.4, 23.6)),
    dict(k="ev", e="rustle", n=10, amp=(0.05, 0.18), send=0.4),
    dict(k="ev", e="whisper", n=9, amp=(0.04, 0.12), send=0.7),
    dict(k="ev", e="drip", n=3, f=[880, 1320], amp=(0.1, 0.2), send=0.8),
])

# rifts ----------------------------------------------------------------------------------------
ambience("ambience_rift_bastion_of_echoes", "Bastion of Echoes: a long stone maze with a faint whistle, footfalls and murmurs that come back, walls grinding somewhere",
         "inside the Bastion of Echoes rift", [
    dict(k="bed", noise="brown", lo=40, hi=250, g=0.8),
    dict(k="bed", lo=300, hi=1400, g=0.18),
    dict(k="whistle", f=[(980, 30, 0.7), (1480, 34, 0.4)], g=0.25),
    dict(k="ev", e="tick", n=16, f=(500, 1500), amp=(0.2, 0.6), send=0.95),
    dict(k="ev", e="whisper", n=8, amp=(0.06, 0.16), send=0.95),
    dict(k="ev", e="creak", n=3, f=(60, 140), dur=(2.0, 3.5), q=8.0, amp=(0.5, 0.8), send=0.8),
    dict(k="ev", e="clank", n=3, f=(200, 500), amp=(0.1, 0.25), send=1.0),
], wet=0.9)
ambience("ambience_rift_sanguine_bastion", "Sanguine Bastion: crypt air, slow dark drips, a rattle of chains, bat-wing flutter and a far organ note",
         "inside the Sanguine Bastion rift", [
    dict(k="bed", noise="brown", lo=40, hi=220, g=0.8),
    dict(k="bed", lo=200, hi=1000, g=0.25),
    dict(k="ev", e="drip", n=9, f=[330, 440, 587, 740], amp=(0.3, 0.7), send=0.7),
    dict(k="ev", e="ratchet", n=3, amp=(0.1, 0.25), send=0.7),
    dict(k="ev", e="flap", n=5, amp=(0.05, 0.15), send=0.5),
    dict(k="ev", e="heart", n=3, amp=(0.15, 0.25), send=0.8),
    dict(k="ev", e="choirfar", n=2, notes=["D3", "A2"], amp=(0.06, 0.1), send=0.9, span=(2, 14)),
    dict(k="ev", e="toll", n=1, notes=["D3"], amp=(0.08, 0.1), send=0.9, span=(8, 14)),
], wet=0.6)
ambience("ambience_rift_burning_court", "The Burning Court: a furnace roar, heavy pops, a heat hiss and metal ticking as it expands",
         "inside the Burning Court rift", [
    dict(k="bed", noise="pink", lo=70, hi=700, g=1.0, lfo=(0.3, 1.5), base=0.5),
    dict(k="bed", noise="brown", lo=35, hi=160, g=0.8),
    dict(k="bed", hp=5000, g=0.07, lfo=(0.5, 3.0)),
    dict(k="ev", e="pop", n=130, amp=(0.03, 0.5), send=0.2),
    dict(k="ev", e="clank", n=10, f=(500, 1500), amp=(0.04, 0.12), send=0.6),
    dict(k="ev", e="steam", n=5, f=(2000, 6000), amp=(0.1, 0.3), send=0.3),
    dict(k="ev", e="thump", n=3, amp=(0.3, 0.6), send=0.6),
], wet=0.3, rms=-27.0)
ambience("ambience_rift_gilded_ruin", "The Gilded Ruin: soft air in a palace of gold leaf, falling dust chimes, tiny glass cracks and a far harp-like ring",
         "inside the Gilded Ruin rift", [
    dict(k="bed", lo=200, hi=1000, g=0.4),
    dict(k="bed", hp=4500, g=0.05, lfo=(0.05, 0.3)),
    dict(k="hum", f=[(293.66, 0.3), (440.0, 0.2)], g=0.05, depth=0.7),
    dict(k="ev", e="chime", n=30, notes=["D6", "F6", "A6", "C7", "D7"], timbre="metal", ring=1.0, amp=(0.03, 0.14), send=0.8),
    dict(k="ev", e="chime", n=8, notes=["D4", "A4", "F5"], timbre="glass", ring=3.0, amp=(0.05, 0.14), send=0.9),
    dict(k="ev", e="shatter", n=5, amp=(0.04, 0.12), send=0.8),
    dict(k="ev", e="rustle", n=8, amp=(0.04, 0.1), send=0.4),
], wet=0.7)
ambience("ambience_rift_iron_barrow", "The Iron Barrow: far hammer-thuds and anvil rings, two close hum tones beating like a lodestone, iron creaks and a dragged chain",
         "inside the Iron Barrow rift", [
    dict(k="bed", noise="brown", lo=40, hi=220, g=0.9),
    dict(k="hum", f=[(73.42, 0.5), (73.9, 0.5), (146.8, 0.2)], g=0.25, depth=0.3),
    dict(k="bed", lo=300, hi=1200, g=0.15),
    dict(k="ev", e="thump", n=9, amp=(0.25, 0.6), send=0.8),
    dict(k="ev", e="clank", n=7, f=(300, 900), amp=(0.1, 0.35), send=0.9),
    dict(k="ev", e="creak", n=5, f=(90, 260), dur=(0.8, 2.0), q=12.0, amp=(0.25, 0.55), send=0.7),
    dict(k="ev", e="ratchet", n=2, amp=(0.1, 0.2), send=0.8),
], wet=0.6)
ambience("ambience_rift_pale_sanctum", "The Pale Sanctum: a deep hush, a faint choir from far away, candle flutter, and the slow ring of a hanging bell",
         "inside the Pale Sanctum rift", [
    dict(k="bed", noise="brown", lo=40, hi=200, g=0.5),
    dict(k="bed", lo=300, hi=1600, g=0.1),
    dict(k="ev", e="choirfar", n=4, notes=["D3", "F3", "A3", "C4"], amp=(0.08, 0.16), send=0.9, span=(0, 22)),
    dict(k="ev", e="toll", n=2, notes=["D4", "A4"], amp=(0.05, 0.09), send=0.9, span=(3, 18)),
    dict(k="ev", e="flap", n=5, amp=(0.04, 0.1), send=0.3),
    dict(k="ev", e="drip", n=5, f=[1175, 1480, 1760], amp=(0.08, 0.2), send=0.9),
    dict(k="ev", e="whisper", n=3, amp=(0.03, 0.07), send=0.95),
], wet=0.8, rms=-27.0)
ambience("ambience_rift_verdigris_shaft", "The Verdigris Shaft: bright copper water drips, a far minecart ratchet, pick taps, creaking timber and a thin gas hiss",
         "inside the Verdigris Shaft rift", [
    dict(k="bed", noise="brown", lo=40, hi=220, g=0.7),
    dict(k="bed", lo=300, hi=1300, g=0.15),
    dict(k="bed", hp=5500, g=0.05, lfo=(0.1, 0.6)),
    dict(k="ev", e="drip", n=22, f=[988, 1319, 1568, 1976, 2349], amp=(0.2, 0.6), send=0.6),
    dict(k="ev", e="ratchet", n=2, amp=(0.12, 0.25), send=0.8),
    dict(k="ev", e="tap", n=3, amp=(0.1, 0.3), send=0.9),
    dict(k="ev", e="creak", n=5, f=(120, 330), dur=(0.6, 1.6), amp=(0.2, 0.5), send=0.6),
    dict(k="ev", e="steam", n=3, f=(4000, 9000), dur=(1.0, 2.0), amp=(0.05, 0.12), send=0.3),
], wet=0.5)
ambience("ambience_rift_winter_court", "The Winter Court: a thin high icy wind, ice cracking, glass pings and a deep frozen hum, with blown snow",
         "inside the Winter Court rift", [
    dict(k="bed", lo=300, hi=1500, g=0.4, lfo=(0.05, 0.3)),
    dict(k="bed", hp=3500, g=0.07, lfo=(0.1, 0.6)),
    dict(k="hum", f=[(49.0, 0.5), (49.4, 0.4)], g=0.2, depth=0.3),
    dict(k="whistle", f=[(1250, 30, 0.8), (1900, 34, 0.6), (2800, 28, 0.4), (3900, 22, 0.25)], g=0.45),
    dict(k="ev", e="chime", n=18, notes=["D6", "F6", "A6", "C7"], timbre="glass", ring=1.5, amp=(0.03, 0.12), send=0.9),
    dict(k="ev", e="shatter", n=6, amp=(0.06, 0.2), send=0.7),
    dict(k="ev", e="gust", n=4, f=(500, 1300), amp=(0.4, 0.8), send=0.3),
], wet=0.6)


def build_ambience(names=None) -> None:
    n = 0
    for name, layers, desc, event, kw in AMB:
        if names and name not in names:
            continue
        write_ogg(name, amb(name, layers, **kw), True, desc, "loops", event, G_AMB, quality=0.62)
        n += 1
    print(f"ambience_full: {n} loops")


# ==========================================================================================
# City and economy one-shots
# ==========================================================================================
CITY: list = []


def city(event: str, peak_db: float = -3.0, lufs_t: float = -17.0, fout: float = 0.02):
    def deco(fn):
        CITY.append((fn.__name__, event, peak_db, lufs_t, fout, fn))
        return fn
    return deco


def buf(sec: float) -> np.ndarray:
    return np.zeros(n_of(sec))


def put(b: np.ndarray, t: float, s: np.ndarray, g: float = 1.0) -> None:
    add_at(b, n_of(t), s * g)


def coin(r, f: float = 3100, ring: float = 0.5) -> np.ndarray:
    """A coin on a coin: a short bronze ring plus a ting."""
    m = metal(f, ring, r, ring * 0.35, 1.0)
    m = m / (np.max(np.abs(m)) + 1e-9)
    add_at(m, 0, 0.5 * click(r, f * 1.3, 8, 0.003, 0.012))
    return m


def paper(r, dur: float, lo: float = 1500, hi: float = 7000) -> np.ndarray:
    n = n_of(dur)
    x = nbp(r, n, lo, hi) * env_pts(n, [(0, 0), (dur * 0.2, 1), (dur * 0.6, 0.5), (dur, 0)])
    return x * (0.5 + 0.5 * (r.random(n) > 0.4))


@city("market: an item is bought (coins leave the purse)", -6.0, -20.0)
def market_buy(r):
    b = buf(0.7)
    for i, (t, f) in enumerate(((0.0, 3000), (0.07, 3400), (0.15, 2800))):
        put(b, t, coin(r, f, 0.35), 0.7 - 0.12 * i)
    put(b, 0.2, thud(210, 120, 0.03, 0.12), 0.35)                      # the goods set down
    put(b, 0.24, tone("glass", hz("D5"), 0.4), 0.3)
    put(b, 0.32, tone("glass", hz("A5"), 0.45), 0.35)
    return reverb(b, IR_SHORT, 0.2)


@city("market: an item is sold (coins arrive)", -6.0, -20.0)
def market_sell(r):
    b = buf(0.8)
    put(b, 0.0, thud(230, 130, 0.03, 0.1), 0.3)
    for i, (t, f) in enumerate(((0.05, 2700), (0.11, 3000), (0.17, 3300), (0.24, 3700))):
        put(b, t, coin(r, f, 0.4), 0.5 + 0.1 * i)
    put(b, 0.3, tone("glass", hz("D5"), 0.5), 0.3)
    put(b, 0.3, tone("glass", hz("A5"), 0.6), 0.4)
    put(b, 0.3, tone("glass", hz("D6"), 0.6), 0.25)
    return reverb(b, IR_SHORT, 0.2)


@city("bank: the vault door opens or a deposit is locked away")
def bank_vault(r):
    b = buf(3.2)
    for i, t in enumerate((0.0, 0.22)):                                # two bolts
        put(b, t, thud(150, 70, 0.04, 0.3, 0.02, 1.4), 0.8)
        put(b, t, click(r, 1400, 3, 0.006, 0.04), 0.7)
        put(b, t, metal(260, 0.5, r, 0.12, 1.0) / 2, 0.3)
    n = n_of(1.0)                                                       # the wheel turning: a ratchet of heavy ticks
    for k in range(14):
        put(b, 0.5 + k * 0.06 * (1 + 0.02 * k), click(r, 1900 + 80 * (k % 3), 6, 0.004, 0.025), 0.35)
    put(b, 0.5, sweep_noise(r, n, [(0, 120), (1.0, 260)], 2.0) * env_pts(n, [(0, 0), (0.1, 1), (0.8, 0.6), (1.0, 0)]), 0.25)
    put(b, 1.6, thud(90, 40, 0.15, 0.9, 0.05, 1.8), 1.0)               # the door swings home
    put(b, 1.6, nbp(r, n_of(0.2), 100, 2500) * ex(n_of(0.2), 0.05), 0.5)
    put(b, 1.62, bell(hz("D3"), 2.2, r, 0.4, 1.4), 0.35)
    put(b, 1.62, bell(hz("A3"), 2.0, r, 0.4, 1.2), 0.18)
    return reverb(b, IR_ROOM, 0.3)


@city("temple: a blessing is received or a death is mourned")
def temple(r):
    b = buf(3.6)
    put(b, 0.0, bell(hz("D4"), 3.0, r, 0.8, 1.4), 0.6)
    put(b, 0.0, bell(hz("A3"), 3.0, r, 0.4, 1.4), 0.3)
    for j, (nme, t) in enumerate((("D3", 0.1), ("A3", 0.2), ("D4", 0.3), ("F4", 0.4))):
        put(b, t, choir(hz(nme), 2.4, r, "o", 0.5, 1.2), 0.2)
    put(b, 0.6, shards(r, 1.5, 22, 3000, 8000, 0.08, 0.4, 0.6), 0.2)   # incense, a glimmer
    return reverb(b, IR_HALL, 0.4)


@city("guild board: a contract is posted or accepted")
def guild_board(r):
    b = buf(1.2)
    put(b, 0.0, paper(r, 0.18), 0.6)                                   # parchment lifted
    put(b, 0.14, click(r, 700, 3, 0.008, 0.04), 0.9)                   # the pin
    put(b, 0.14, thud(260, 140, 0.03, 0.12), 0.7)                      # into the board
    put(b, 0.3, tone("bell", hz("D5"), 1.0), 0.35)
    put(b, 0.3, tone("bell", hz("A5"), 1.0), 0.2)
    put(b, 0.5, paper(r, 0.1), 0.2)
    return reverb(b, IR_SHORT, 0.25)


@city("the Tithe is paid (the weekly sum leaves the account)")
def tithe_paid(r):
    b = buf(3.4)
    put(b, 0.0, thud(120, 50, 0.1, 0.6, 0.04, 1.5), 0.9)               # a chest lid
    for i in range(9):                                                 # coins pour
        put(b, 0.1 + i * 0.045 + r.random() * 0.02, coin(r, r.uniform(2400, 3900), 0.35), 0.4 + 0.4 * r.random())
    put(b, 0.7, bell(hz("D3"), 3.0, r, 0.6, 1.6), 0.7)                 # the toll, released not warning
    put(b, 0.7, bell(hz("A3"), 2.8, r, 0.5, 1.5), 0.4)
    put(b, 0.7, bell(hz("F4"), 2.6, r, 0.6, 1.3), 0.3)
    put(b, 1.4, tone("glass", hz("D5"), 1.6), 0.25)
    return reverb(b, IR_HALL, 0.3)


@city("clan: a delver joins a clan (the banner is raised)")
def clan_join(r):
    b = buf(2.6)
    put(b, 0.0, ev_flap(r, {}), 0.5)                                    # cloth snaps open
    put(b, 0.1, horn(hz("D3"), 0.9, r, 0.08, 0.4, 1400, 0.03), 0.5)
    put(b, 0.1, horn(hz("A3"), 0.9, r, 0.08, 0.4, 1400, 0.03), 0.3)
    put(b, 0.0, thud(90, 50, 0.08, 0.4, 0.03, 1.6), 0.7)
    put(b, 0.3, thud(100, 50, 0.08, 0.4, 0.03, 1.6), 0.6)
    put(b, 0.5, bell(hz("D5"), 2.0, r, 0.9, 1.0), 0.4)
    put(b, 0.7, bell(hz("F5"), 1.8, r, 0.9, 1.0), 0.3)
    put(b, 0.9, bell(hz("A5"), 1.6, r, 0.9, 1.0), 0.35)
    return reverb(b, IR_ROOM, 0.3)


@city("Codex: a page is added or turned", -3.0, -19.0)
def codex_page(r):
    b = buf(1.5)
    n = n_of(0.35)
    put(b, 0.0, sweep_noise(r, n, [(0, 2500), (0.35, 6500)], 1.5) * env_pts(n, [(0, 0), (0.12, 1), (0.35, 0)]), 0.45)
    put(b, 0.0, paper(r, 0.3, 2000, 8000), 0.4)
    put(b, 0.4, tone("glass", hz("A5"), 1.0), 0.3)                     # the line is written
    put(b, 0.46, tone("glass", hz("D6"), 1.0), 0.25)
    put(b, 0.4, paper(r, 0.25, 4000, 9000), 0.12)                      # a pen's scratch
    return reverb(b, IR_SHORT, 0.25)


def build_city(names=None) -> None:
    n = 0
    for name, event, peak_db, lufs_t, fout, fn in CITY:
        if names and name not in names:
            continue
        x = finish(np.asarray(fn(R(name)), dtype=float), peak_db, fout, lufs_target=lufs_t)
        write_wav(name, x, desc=f"{name} ({G_CITY})", event=event, group=G_CITY, sub="sfx")
        n += 1
    print(f"city: {n} sounds")


def main(argv: list[str] | None = None) -> None:
    names = set(argv or [])
    amb_names = {a[0] for a in AMB}
    city_names = {c[0] for c in CITY}
    if not names or "ambience" in names or names & amb_names:
        build_ambience(None if (not names or "ambience" in names) else names)
    if not names or "city" in names or names & city_names:
        build_city(None if (not names or "city" in names) else names)


if __name__ == "__main__":
    main(sys.argv[1:])
