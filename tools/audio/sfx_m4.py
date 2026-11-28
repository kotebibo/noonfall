"""Milestone 4 one-shots: the four Floor-1 rifts' devices and wardens (the Sanguine Bastion's fonts, curse,
mark and oath; Hollow Mail's rewind and Grusk's rimeblood and smother; the Iron Barrow's lodestone, basin,
anvil and rites; the Verdigris Shaft's lamp, blackdamp and firedamp), the Cartographer's Stele and the
lordstones, the floor lords and the war camp's drums, the race mechanics (the Barbarian's Raw Mark, the
Dragonkin's four Words of the Old Tongue, the Beastfolk's pact beasts and senses, the rainbow orb) and
sixteen more essence actives.

    python tools/audio/sfx_m4.py [name ...]

Mono OGG one-shots in sfx/ with the creature sounds' 12 ms lead and 20 ms tail (voices_full.lead), as
sfx_world. Levels: -17 LUFS, never past -3 dBFS, as the other one-shots; the cue table sets how loud each
is played (a quiet cue such as lord_wake is quiet by its cue's db, not by its file). Every sound is a
seeded function of its name.
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import numpy as np
import soundfile as sf

from dsp import SR, add_at, brown, db, fade, hz, limiter, lp, hp, n_of, phase_of, reson, reverb, sat, svf_sweep, to_db, tt, write_ogg
from instruments import IR_HALL, IR_ROOM, IR_SHORT, click, thud
from instruments import bell as _bell
from music import choir, taiko
from voices import R, crackle, cv, env_pts, ex, finish, nbp, shards, sweep_noise, voice
from voices import glass as _glass, metal as _metal

G_WORLD, G_ESSENCE, G_RACE = "World events", "Essence actives", "Race mechanics"
QUALITY = 0.6
CEIL_DB = -3.0                  # never past this, decoded


def lead(x: np.ndarray) -> np.ndarray:
    return np.concatenate([np.zeros(n_of(0.012)), x, np.zeros(n_of(0.02))])


def buf(sec: float) -> np.ndarray:
    return np.zeros(n_of(sec))


def put(b: np.ndarray, t: float, s: np.ndarray, g: float = 1.0) -> None:
    add_at(b, n_of(t), s * g)


def tame(x: np.ndarray, by_db: float = 6.0) -> np.ndarray:
    """Hold the first strike of a big sound down by_db, so its body can be loud without the peak ceiling
    leaving the whole sound small (a lookahead limiter on the dry mix)."""
    return limiter(norm(x), -by_db, 1.5, 60.0)


def cut(x: np.ndarray, sec: float, fade_s: float = 0.4) -> np.ndarray:
    """End a sound (its reverb tail with it) at sec, with a cosine fade over the last fade_s."""
    y = np.array(x[:min(len(x), n_of(sec))], dtype=float)
    f = min(n_of(fade_s), len(y))
    y[len(y) - f:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(f) / f)
    return y


# ---- building blocks -------------------------------------------------------------------------
# bell, glass and metal from instruments/voices stop dead at their length; these fade them out, so a
# long ring ends without a click inside the mix.

def bell(f: float, length: float, r, bright: float = 1.0, decay: float = 1.0) -> np.ndarray:
    return fade(_bell(f, length, r, bright, decay), 0.0, min(0.25, length * 0.3))


def glass(f: float, length: float, r, tau: float = 0.2, bright: float = 1.0) -> np.ndarray:
    return fade(_glass(f, length, r, tau, bright), 0.0, min(0.2, length * 0.3))


def metal(f: float, length: float, r, tau: float = 0.2, bright: float = 1.0) -> np.ndarray:
    return fade(_metal(f, length, r, tau, bright), 0.0, min(0.2, length * 0.3))


def norm(x: np.ndarray) -> np.ndarray:
    return x / (np.max(np.abs(x)) + 1e-12)


def slow(r, n: int, f: float) -> np.ndarray:
    """Unit-variance noise below f Hz (flicker, stick-slip and flutter gates)."""
    x = lp(r.standard_normal(n), f, 1)
    return x / (np.std(x) + 1e-12)


def chirp(n: int, pts, geo: bool = True) -> np.ndarray:
    """A sine whose frequency follows pts = [(seconds, hz), ...]."""
    return np.sin(2 * np.pi * phase_of(cv(n, pts, geo), n))


def held(f, d: float, harm=((1, 1.0), (2, 0.3), (3, 0.12)), vib=(0.0, 5.0), r=None) -> np.ndarray:
    """A sustained tone (a few harmonics, an optional vibrato); f is a frequency or [(t, hz), ...]."""
    n = n_of(d)
    fr = cv(n, f, True) if isinstance(f, list) else np.full(n, float(f))
    if vib[0]:
        fr = fr * (1 + vib[0] * np.sin(2 * np.pi * vib[1] * tt(n)))
    ph = phase_of(fr, n, r.random() if r is not None else 0.0)
    return sum(a * np.sin(2 * np.pi * k * ph) for k, a in harm)


def knock(r, f: float = 900, low: float = 150, g_low: float = 0.7) -> np.ndarray:
    """A hard knock: a resonant click on a short low body."""
    x = thud(low, low * 0.5, 0.03, 0.2, 0.02, 1.4) * g_low
    add_at(x, 0, click(r, f, 3, 0.008, 0.05))
    return x


def chain(r, d: float, links: int = 16, f_lo: float = 1600, f_hi: float = 4200, curve: float = 1.0) -> np.ndarray:
    """Iron chain: links knocking together, small metal rings each with a hard tick."""
    out = np.zeros(n_of(d + 0.3))
    for _ in range(links):
        t = d * r.random() ** curve
        f = r.uniform(f_lo, f_hi)
        m = norm(metal(f, 0.25, r, 0.035, 0.9))
        add_at(m, 0, click(r, f * 1.3, 6, 0.003, 0.015) * 0.6)
        add_at(out, n_of(t), m * r.uniform(0.3, 1.0))
    return out


def clatter(r, d: float, k: int = 28, curve: float = 1.0, f_metal=(350, 800)) -> np.ndarray:
    """Armour clattering: plates (low metal rings) and buckles and mail (dry clicks)."""
    out = np.zeros(n_of(d + 0.5))
    for i in range(k):
        t = d * r.random() ** curve
        add_at(out, n_of(t), click(r, r.uniform(1500, 4800), r.uniform(4, 10), r.uniform(0.003, 0.01), 0.03) * r.uniform(0.2, 0.9))
        if i % 4 == 0:
            m = norm(metal(r.uniform(*f_metal), 0.5, r, 0.1, 0.9))
            add_at(out, n_of(t), m * r.uniform(0.4, 0.9))
    return out


def flame(r, d: float, lo: float = 120, hi: float = 1600, pops: int = 30, flick: float = 8.0) -> np.ndarray:
    """A burning roar: banded noise that flickers, a low body under it, popping embers on top."""
    n = n_of(d)
    s = slow(r, n, flick)
    body = norm(nbp(r, n, lo, hi)) * np.clip(0.65 + 0.35 * s, 0.1, None)
    body = body + 0.5 * norm(lp(brown(n, r), lo * 1.5, 2))
    out = norm(body)
    for _ in range(pops):
        f = np.exp(r.uniform(np.log(900), np.log(5000)))
        add_at(out, n_of((d - 0.03) * r.random()), click(r, f, r.uniform(5, 15), r.uniform(0.002, 0.008), 0.04) * r.uniform(0.1, 0.5))
    return out


def lap(r, d: float, k: int = 12, lo: float = 300, hi: float = 900) -> np.ndarray:
    """Water lapping: a soft wash in slow waves and small bubbles."""
    n = n_of(d)
    wave = np.clip(0.3 + 0.7 * slow(r, n, 5.0), 0.0, None)
    out = norm(nbp(r, n, 250, 1800)) * wave * env_pts(n, [(0, 0), (0.08, 0.6), (d * 0.7, 0.5), (d, 0)]) * 0.35
    for _ in range(k):
        m = n_of(0.12)
        f0 = r.uniform(lo, hi)
        fr = f0 * (1 + 0.7 * (1 - np.exp(-tt(m) / 0.03)))
        add_at(out, n_of((d - 0.1) * r.random()), np.sin(2 * np.pi * np.cumsum(fr) / SR) * ex(m, 0.03, 0.002) * r.uniform(0.25, 0.8))
    return out


def bubble(r, f0: float, d: float = 0.12, rise: float = 0.8, tau: float = 0.035) -> np.ndarray:
    m = n_of(d)
    fr = f0 * (1 + rise * (1 - np.exp(-tt(m) / 0.03)))
    return np.sin(2 * np.pi * np.cumsum(fr) / SR) * ex(m, tau, 0.002)


def breath(r, d: float, env, f1: float = 700, f2: float = 1500, teeth: float = 0.2) -> np.ndarray:
    """Breath through a throat: noise through two soft resonances, and a little teeth hiss."""
    n = n_of(d)
    s = r.standard_normal(n)
    x = norm(reson(s, f1, 2.5) + 0.6 * reson(s, f2, 3.5))
    x = x + teeth * norm(nbp(r, n, 3000, 8000))
    return x * env_pts(n, env)


def heart(b: np.ndarray, t: float, g: float = 1.0, gap: float = 0.13) -> None:
    """One heartbeat: lub, then a softer dub."""
    put(b, t, thud(85, 48, 0.07, 0.4, 0.03, 1.2), g)
    put(b, t + gap, thud(75, 44, 0.06, 0.4, 0.03, 1.2), g * 0.6)


def wet(r, d: float, c: float = 450, q: float = 3.0, am: float = 16.0) -> np.ndarray:
    """A wet squelch: a sweeping band of noise with a sticky flutter."""
    n = n_of(d)
    x = sweep_noise(r, n, [(0, c), (d * 0.5, c * 2.2), (d, c * 0.8)], q)
    x = norm(x) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * am * tt(n))))
    return x * env_pts(n, [(0, 0), (min(0.02, d * 0.2), 1), (d, 0)])


def gong(r, f: float, d: float, bright: float = 1.0) -> np.ndarray:
    """A bronze gong: inharmonic partials whose upper modes bloom a moment after the strike, and a
    pitch that sags a little as the strike leaves the metal."""
    m = n_of(d)
    t = tt(m)
    bend = 1 + 0.025 * np.exp(-t / 0.12)
    parts = [(1.0, 1.0, 1.0), (1.52, 0.6, 0.8), (2.0, 0.45, 0.6), (2.47, 0.5, 0.5), (3.1, 0.35, 0.38),
             (3.92, 0.3 * bright, 0.28), (5.0, 0.2 * bright, 0.2), (6.3, 0.14 * bright, 0.14)]
    out = np.zeros(m)
    for i, (ra, a, dk) in enumerate(parts):
        if f * ra > SR * 0.45:
            continue
        bloom = 1 - (0.6 if i > 2 else 0.0) * np.exp(-t / 0.25)
        out += a * np.sin(2 * np.pi * phase_of(f * ra * bend, m, r.random())) * np.exp(-t / (dk * d / 2.2)) * bloom
    return fade(out * np.minimum(t / 0.002, 1), 0.0, d * 0.3)


def stone_tone(r, f: float, d: float) -> np.ndarray:
    """A struck stone slab: a few low inharmonic modes, dull and quick, over a grainy rub."""
    m = n_of(d)
    t = tt(m)
    out = np.zeros(m)
    for ra, a, tau in ((1.0, 1.0, 0.5), (1.56, 0.6, 0.35), (2.33, 0.45, 0.25), (3.17, 0.25, 0.16)):
        out += a * np.sin(2 * np.pi * (f * ra * t + r.random())) * np.exp(-t / (tau * d))
    grit = norm(nbp(r, m, 80, 700)) * np.exp(-t / (0.2 * d)) * 0.3
    return fade((out + grit) * np.minimum(t / 0.002, 1), 0.0, d * 0.3)


def roar(r, d: float, f0_pts, f1_pts, f2_pts, env, rough: float = 0.55, rough_hz: float = 28, breath_: float = 0.3,
         sub: float = 0.5, tilt: float = 2200, f3: float = 2300) -> np.ndarray:
    """A beast's voice: the glottal source of voices.py with gliding formants."""
    n = n_of(d)
    f0 = cv(n, f0_pts, True)
    fm = [(cv(n, f1_pts, True), 4, 1.0), (cv(n, f2_pts, True), 5, 0.7), (np.full(n, float(f3)), 8, 0.3)]
    v = voice(r, f0, fm, rough=rough, rough_hz=rough_hz, breath=breath_, tilt=tilt, sub=sub)
    return v * env_pts(n, env)


def rumble(r, d: float, f: float = 140, env=None) -> np.ndarray:
    n = n_of(d)
    x = norm(lp(brown(n, r), f, 4))
    x = sat(x * 1.6, 1.2)
    return x * env_pts(n, env or [(0, 0), (d * 0.25, 1.0), (d * 0.6, 0.8), (d, 0)])


def grind(r, d: float, lo: float = 120, hi: float = 900, slip: float = 14.0, env=None) -> np.ndarray:
    """Stone or iron grinding: banded noise through a stick-slip gate."""
    n = n_of(d)
    x = norm(hp(lp(r.standard_normal(n), hi, 2), lo, 2)) * (0.35 + 0.65 * (slow(r, n, slip) > 0.0))
    return x * env_pts(n, env or [(0, 0), (0.03, 1.0), (d * 0.7, 0.6), (d, 0)])


def hiss(r, d: float, lo: float = 2500, hi: float = 9000, env=None) -> np.ndarray:
    n = n_of(d)
    return norm(nbp(r, n, lo, hi)) * env_pts(n, env or [(0, 0), (0.02, 1.0), (d * 0.4, 0.6), (d, 0)])


def reverse_swell(x: np.ndarray, ir: np.ndarray, wet: float, keep: float) -> np.ndarray:
    """A sound and its reverb played backwards: the swell that grows into the strike. Keeps the last
    `keep` seconds, so it starts quietly but without a long silence."""
    y = reverb(x, ir, wet)[::-1].copy()
    k = n_of(keep)
    y = y[-k:] if len(y) > k else y
    return y * np.minimum(tt(len(y)) / 0.05, 1)


# ---- the Dragonkin's Old Tongue: formant syllables ------------------------------------------
# vowel and nasal formants (Hz) for a man's voice; a dragon's throat is longer, so they are scaled down
VOW = {"a": (730, 1090, 2440), "aw": (590, 880, 2400), "o": (500, 800, 2400), "u": (320, 870, 2240),
       "e": (500, 1750, 2450), "i": (300, 2150, 2950), "er": (490, 1350, 1690), "eh": (580, 1750, 2450),
       "l": (380, 880, 2500), "m": (260, 1000, 2300), "n": (280, 1450, 2500)}


def syllable(r, d: float, f0_pts, segs, env, scale: float = 0.74, rough: float = 0.5, sub: float = 0.55,
             breath_: float = 0.35) -> np.ndarray:
    """One draconic syllable: a deep, rough, sub-octave voice whose formants move through segs =
    [(seconds, vowel), ...]."""
    n = n_of(d)
    f0 = cv(n, f0_pts, True)
    fm = [(cv(n, [(t, VOW[v][k] * scale) for t, v in segs], True), (5, 7, 9)[k], (1.0, 0.75, 0.4)[k]) for k in range(3)]
    v = voice(r, f0, fm, rough=rough, rough_hz=27, breath=breath_, tilt=2400, sub=sub, jitter=0.015)
    return v * env_pts(n, env)


def fric(r, d: float, lo: float, hi: float, env=None) -> np.ndarray:
    """A fricative (s, f, sh): breath noise in a band."""
    n = n_of(d)
    return norm(nbp(r, n, lo, hi)) * env_pts(n, env or [(0, 0), (d * 0.4, 1.0), (d, 0)])


# =============================================================================================
# The Sanguine Bastion
# =============================================================================================

def font_drink(r):
    """A 30-tick sip at a holy font: water lapping, a soft chime, and a dissonance that resolves as the
    curse lifts (a voice a semitone sharp slides down into unison, then the fifth opens above)."""
    b = buf(2.6)
    put(b, 0.0, lap(r, 1.0, 12, 350, 900), 0.8)
    for t, f in ((0.12, 420), (0.42, 380), (0.7, 450)):                  # three sips
        put(b, t, bubble(r, f, 0.14, 0.6, 0.04), 0.35)
    d = 1.55
    base = held(hz("D4"), d, ((1, 1.0), (2, 0.25), (3, 0.08)), (0.003, 5.0), r)
    sharp = held([(0, hz("Eb4")), (0.3, hz("Eb4")), (0.7, hz("D4") * 1.002), (d, hz("D4") * 1.002)], d,
                 ((1, 1.0), (2, 0.25), (3, 0.08)), (0.003, 5.5), r)
    n = n_of(d)
    put(b, 0.04, (base + sharp) * env_pts(n, [(0, 0), (0.25, 0.45), (0.7, 0.5), (1.05, 0.35), (d, 0)]), 0.25)
    fifth = held(hz("A4"), 1.0, ((1, 1.0), (2, 0.2)), (0.003, 5.2), r)
    put(b, 0.72, fifth * env_pts(n_of(1.0), [(0, 0), (0.12, 0.6), (1.0, 0)]), 0.22)
    put(b, 0.7, glass(hz("D6"), 1.1, r, 0.45, 0.8), 0.22)               # the soft chime as it lifts
    put(b, 0.78, glass(hz("A6"), 1.0, r, 0.35, 0.6), 0.12)
    put(b, 0.78, shards(r, 0.6, 10, 3000, 8000, 0.04, 0.15, 1.2), 0.08)
    return cut(reverb(b, IR_HALL, 0.28), 1.95, 0.5)


def curse_stage(r):
    """The Forsworn Curse deepens: an iron chain snatched tight and a low minor bell cluster."""
    b = buf(3.0)
    put(b, 0.0, chain(r, 0.5, 20, 1400, 4000, 1.6), 0.55)
    put(b, 0.0, thud(110, 50, 0.05, 0.35, 0.03, 1.6), 0.55)
    put(b, 0.02, grind(r, 0.3, 600, 3500, 30.0, [(0, 0), (0.02, 1), (0.3, 0)]), 0.12)
    for t, note, g in ((0.12, "D3", 0.55), (0.15, "F3", 0.4), (0.18, "A3", 0.3), (0.21, "Eb3", 0.22)):
        put(b, t, bell(hz(note), 2.0, r, 0.55, 0.9), g)
    put(b, 0.12, thud(70, 36, 0.12, 0.6, 0.05, 1.4), 0.45)
    return cut(reverb(b, IR_HALL, 0.3), 2.1, 0.5)


def lasting_mark(r):
    """The Forsworn Mark brands the delver: hot iron hisses on skin, then a low dissonant toll."""
    b = buf(3.0)
    put(b, 0.0, knock(r, 1200, 160, 0.6), 0.5)                          # the brand meets skin
    n = n_of(0.9)
    sz = hiss(r, 0.9, 2500, 9500, [(0, 0), (0.01, 1.0), (0.25, 0.6), (0.9, 0)]) * (0.75 + 0.25 * np.clip(slow(r, n, 30), -1, 1))
    put(b, 0.0, sz, 0.45)
    put(b, 0.01, crackle(r, 0.6, 40, 3000, 8000, 10, 0.002, 0.006, 1.4), 0.3)
    put(b, 0.18, bell(hz("D3"), 2.6, r, 0.5, 1.1), 0.6)
    put(b, 0.18, bell(hz("Ab3"), 2.4, r, 0.5, 1.0), 0.38)                # the tritone against it
    put(b, 0.18, bell(hz("D2"), 2.6, r, 0.3, 1.2), 0.35)
    put(b, 0.18, thud(65, 32, 0.15, 0.8, 0.05, 1.5), 0.5)
    return cut(reverb(b, IR_HALL, 0.3), 2.3, 0.5)


def oath_break(r):
    """Ser Halrec's Oath is broken: iron cracking, a white flare whooshing up, chains snapping loose."""
    b = buf(2.6)
    put(b, 0.0, click(r, 2600, 2, 0.003, 0.02), 0.9)                     # the crack
    put(b, 0.0, norm(metal(380, 1.0, r, 0.18, 1.0)), 0.5)
    put(b, 0.0, norm(metal(1150, 0.6, r, 0.08, 1.0)), 0.25)
    put(b, 0.0, crackle(r, 0.25, 26, 1500, 6000, 8, 0.002, 0.008, 1.5), 0.5)
    put(b, 0.0, thud(120, 55, 0.07, 0.5, 0.03, 1.8), 0.7)
    n = n_of(0.8)
    put(b, 0.04, sweep_noise(r, n, [(0, 600), (0.45, 6500), (0.8, 4000)], 1.6) * env_pts(n, [(0, 0), (0.35, 1), (0.8, 0)]), 0.5)
    put(b, 0.3, glass(hz("D7"), 1.2, r, 0.4, 0.8), 0.15)                 # the white flare
    put(b, 0.3, shards(r, 0.9, 22, 3500, 9000, 0.04, 0.2, 1.3), 0.18)
    for t in (0.36, 0.5, 0.6):                                           # three chains snap
        put(b, t, click(r, r.uniform(3000, 4000), 4, 0.003, 0.02), 0.6)
        put(b, t, norm(metal(r.uniform(1400, 2400), 0.4, r, 0.06, 1.0)), 0.35)
        put(b, t + 0.02, chain(r, 0.3, 8, 1600, 4200, 0.7), 0.35)
    return cut(reverb(b, IR_HALL, 0.25), 2.0, 0.5)


# =============================================================================================
# Monsters and wardens
# =============================================================================================

def health_rewind(r):
    """The Hollow Mail rewinds its health: a clatter of armour played backwards, swelling into the plate
    that snaps back into place."""
    c = clatter(r, 0.5, 30, 1.8)
    put(c, 0.0, norm(metal(460, 0.8, r, 0.2, 1.0)), 0.8)
    sw = reverse_swell(c, IR_ROOM, 0.6, 0.9)
    b = buf(1.6)
    put(b, 0.0, sw, 1.0)
    put(b, len(sw) / SR - 0.005, norm(metal(520, 0.6, r, 0.12, 0.9)), 0.5)   # the plate seats
    put(b, len(sw) / SR - 0.005, knock(r, 1800, 180, 0.4), 0.5)
    return reverb(b, IR_SHORT, 0.2)


def rimeblood(r):
    """Grusk's frost regeneration: crystalline crackle stitching the wound shut, pitch climbing, a glassy close."""
    b = buf(1.8)
    d = 1.0
    k = 22
    for i in range(k):
        t = d * (i / k) ** 0.85 + r.uniform(-0.01, 0.01)
        f = np.geomspace(1800, 6200, k)[i] * r.uniform(0.95, 1.05)
        put(b, max(0.0, t), glass(f, 0.3, r, 0.05, 0.8), 0.22 + 0.2 * i / k)
        put(b, max(0.0, t), click(r, f * 1.4, 12, 0.003, 0.02), 0.25)
    put(b, 0.0, crackle(r, 1.0, 60, 1800, 7500, 16, 0.003, 0.01, 0.9), 0.4)
    n = n_of(d)
    put(b, 0.0, chirp(n, [(0, 300), (d, 620)]) * env_pts(n, [(0, 0), (0.3, 0.6), (d, 1.0)]) * 0.12, 1.0)
    put(b, 0.98, glass(hz("D6"), 0.9, r, 0.35), 0.3)
    put(b, 0.98, glass(hz("A6"), 0.8, r, 0.3), 0.2)
    return cut(reverb(b, IR_ROOM, 0.3), 1.6, 0.35)


def smother_hiss(r):
    """Grusk smothers a brazier: a slushy body-thump, a burst of steam and the flame choking out."""
    b = buf(2.0)
    put(b, 0.0, thud(80, 38, 0.1, 0.6, 0.04, 1.6), 0.7)
    n = n_of(0.25)
    put(b, 0.0, norm(lp(r.standard_normal(n), 900, 2)) * ex(n, 0.06), 0.5)  # slush
    put(b, 0.0, wet(r, 0.25, 350, 2.5, 22), 0.35)
    n = n_of(1.0)
    fire = flame(r, 1.0, 150, 1500, 20, 10)
    sputter = (slow(r, n, 18) > np.linspace(-0.8, 1.6, n)).astype(float)   # gaps widen as it chokes
    sputter = np.convolve(sputter, np.ones(90) / 90, "same")
    put(b, 0.0, fire * sputter * env_pts(n, [(0, 0.8), (0.6, 0.4), (1.0, 0)]), 0.55)
    put(b, 0.04, hiss(r, 1.5, 2200, 9000, [(0, 0), (0.06, 1.0), (0.5, 0.6), (1.5, 0)]), 0.8)
    put(b, 0.04, hiss(r, 1.0, 900, 2500, [(0, 0), (0.05, 1.0), (1.0, 0)]), 0.2)
    return reverb(b, IR_ROOM, 0.2)


def monster_sealed(r):
    """The Rimeseal ring seals a monster: a frost lock clamps shut and ice grows over it."""
    b = buf(1.8)
    put(b, 0.0, knock(r, 1900, 160, 0.8), 0.8)                         # the clamp
    put(b, 0.0, norm(metal(880, 0.5, r, 0.1, 0.9)), 0.25)
    put(b, 0.0, glass(hz("D6"), 0.8, r, 0.25), 0.25)
    put(b, 0.06, crackle(r, 0.8, 55, 1800, 7500, 16, 0.003, 0.012, 0.6), 0.45)   # ice forming, thickening
    put(b, 0.1, shards(r, 0.7, 18, 2500, 8000, 0.04, 0.2, 0.7), 0.25)
    n = n_of(0.8)
    put(b, 0.06, sweep_noise(r, n, [(0, 1500), (0.8, 6000)], 3.0) * env_pts(n, [(0, 0), (0.6, 1), (0.8, 0)]), 0.18)
    put(b, 0.82, glass(hz("A6"), 0.8, r, 0.3), 0.3)
    put(b, 0.82, click(r, 3500, 6, 0.003, 0.02), 0.3)
    return cut(reverb(b, IR_ROOM, 0.3), 1.5, 0.35)


# =============================================================================================
# The Iron Barrow
# =============================================================================================

def lodestone_hum(r):
    """The lodestone (about 1.2 s): a magnetic hum that rises for a second, then a short grinding slide
    and a metal thunk as the delvers are dragged in."""
    d = 1.0
    n = n_of(d)
    f = cv(n, [(0, 52), (d, 98)], True)
    hum = sat(np.sin(2 * np.pi * phase_of(f, n)) * 2.5, 2.5)            # a buzzing, saturated hum
    hum = hum + 0.6 * np.sin(2 * np.pi * phase_of(f * 1.012, n))         # a second coil beating against it
    hum = lp(hum, 2200, 2)
    whine = chirp(n, [(0, 900), (d, 1800)]) * 0.12
    e = env_pts(n, [(0, 0), (0.2, 0.3), (0.9, 1.0), (d, 0.9)])
    b = buf(1.8)
    put(b, 0.0, (hum + whine) * e, 0.42)
    put(b, 0.0, hiss(r, d, 3000, 8000, [(0, 0), (0.8, 1), (d, 0)]) * 0.06, 1.0)
    put(b, 0.98, grind(r, 0.18, 300, 2500, 40.0, [(0, 0), (0.02, 1), (0.18, 0.3)]), 0.4)   # dragged across the floor
    put(b, 1.14, thud(120, 55, 0.06, 0.4, 0.03, 1.8), 0.9)
    put(b, 1.14, norm(metal(310, 0.6, r, 0.1, 1.0)), 0.55)
    put(b, 1.14, click(r, 2200, 4, 0.004, 0.02), 0.4)
    return cut(reverb(b, IR_ROOM, 0.2), 1.65, 0.35)


def basin_drink(r):
    """The Quicksilver Draught: a heavy metallic gulp, a searing shimmer, a resonant ring."""
    b = buf(2.4)
    for t, f in ((0.0, 230), (0.2, 200)):                              # two gulps of a heavy, bright liquid
        put(b, t, bubble(r, f, 0.16, 0.9, 0.04), 0.6)
        put(b, t, norm(metal(1350, 0.25, r, 0.05, 0.8)), 0.18)
        put(b, t, thud(160, 90, 0.025, 0.12, 0.02, 1.2), 0.4)
    n = n_of(1.0)
    sear = norm(nbp(r, n, 4000, 10000)) * (0.6 + 0.4 * np.sin(2 * np.pi * 19 * tt(n))) * env_pts(n, [(0, 0), (0.08, 1), (0.4, 0.5), (1.0, 0)])
    put(b, 0.36, sear, 0.25)
    put(b, 0.36, shards(r, 0.6, 16, 4000, 9000, 0.03, 0.12, 1.2), 0.18)
    put(b, 0.4, norm(metal(hz("D4"), 1.8, r, 0.5, 0.8)), 0.4)            # the ring through the body
    put(b, 0.4, bell(hz("D5"), 1.6, r, 0.7, 0.8), 0.25)
    put(b, 0.42, glass(hz("A5"), 1.2, r, 0.4), 0.15)
    return cut(reverb(b, IR_ROOM, 0.3), 1.8, 0.35)


def anvil_hammer(r):
    """The drop-hammer lands on the anvil: a massive clang and its boom, then the chain running out."""
    b = buf(2.8)
    put(b, 0.0, thud(95, 38, 0.18, 1.0, 0.05, 2.2), 1.0)
    put(b, 0.0, click(r, 3000, 2, 0.003, 0.02), 0.8)
    put(b, 0.0, norm(metal(640, 2.2, r, 0.7, 1.0)), 0.8)                # the anvil's ring
    put(b, 0.0, norm(metal(1480, 1.6, r, 0.45, 0.9)), 0.45)
    put(b, 0.0, norm(nbp(r, n_of(0.25), 200, 5000)) * ex(n_of(0.25), 0.05), 0.5)
    put(b, 0.12, chain(r, 0.75, 30, 1300, 3600, 0.8), 0.45)               # the chain released, running
    put(b, 0.9, knock(r, 1500, 200, 0.5), 0.3)
    return cut(reverb(b, IR_HALL, 0.25), 2.2, 0.5)


def rite_taken(r):
    """A rite taken for life: a struck stone tone, with a deep chord swelling under it."""
    b = buf(3.4)
    put(b, 0.0, stone_tone(r, 110, 1.6), 0.6)
    put(b, 0.0, knock(r, 700, 120, 0.8), 0.5)
    for t, note, g in ((0.05, "D2", 0.35), (0.1, "A2", 0.3), (0.15, "D3", 0.28), (0.2, "F3", 0.22), (0.25, "A3", 0.18)):
        put(b, t, choir(hz(note), 1.3, r, "o", 0.6, 0.8), g)
    put(b, 0.7, bell(hz("D4"), 2.2, r, 0.5, 1.0), 0.25)
    return cut(reverb(b, IR_HALL, 0.35), 2.8, 0.5)


def rite_refused(r):
    """A rite refused: a muffled thunk and a low tone falling away."""
    b = buf(1.4)
    k = knock(r, 500, 110, 1.0)
    put(b, 0.0, lp(k, 900, 2), 0.9)
    n = n_of(0.8)
    tone = held([(0, hz("A2")), (0.15, hz("A2")), (0.8, hz("D2"))], 0.8, ((1, 1.0), (2, 0.4), (3, 0.15)))
    put(b, 0.04, lp(tone, 700, 2) * env_pts(n, [(0, 0), (0.05, 1), (0.4, 0.6), (0.8, 0)]), 0.4)
    return reverb(b, IR_ROOM, 0.25)


def boss_exposed(r):
    """Ferrun's rivets blow open: a string of metallic pops and a hiss of escaping steam."""
    b = buf(1.7)
    for i, t in enumerate((0.0, 0.07, 0.13, 0.22, 0.27, 0.36)):
        put(b, t, click(r, r.uniform(2500, 4000), 3, 0.003, 0.02), 0.7)
        put(b, t, norm(metal(r.uniform(900, 1800), 0.35, r, 0.06, 1.0)), 0.3)
        put(b, t, thud(220, 110, 0.015, 0.08, 0.01, 1.4), 0.4)
    put(b, 0.02, hiss(r, 1.3, 1800, 8500, [(0, 0), (0.04, 1.0), (0.4, 0.7), (1.3, 0)]), 0.45)
    n = n_of(0.9)
    put(b, 0.05, chirp(n, [(0, 2400), (0.9, 1700)]) * env_pts(n, [(0, 0), (0.1, 1), (0.9, 0)]) * 0.06, 1.0)
    return reverb(b, IR_ROOM, 0.2)


def boss_hallowed(r):
    """The boss is hallowed: a holy shimmer that falls and settles round him like a ward."""
    b = buf(2.8)
    for i, note in enumerate(("D7", "A6", "F#6", "D6", "A5")):
        put(b, 0.09 * i, glass(hz(note), 1.2, r, 0.45, 0.8), 0.22 + 0.03 * i)
    n = n_of(1.0)
    put(b, 0.0, sweep_noise(r, n, [(0, 9000), (1.0, 2500)], 2.0) * env_pts(n, [(0, 0), (0.1, 1), (1.0, 0)]), 0.15)
    put(b, 0.0, shards(r, 0.8, 18, 3500, 9000, 0.05, 0.25, 0.8), 0.15)
    for note, g in (("D4", 0.2), ("F#4", 0.16), ("A4", 0.14)):
        put(b, 0.1, choir(hz(note), 1.0, r, "a", 0.4, 0.9), g)
    put(b, 0.45, bell(hz("D4"), 2.0, r, 0.6, 1.0), 0.35)                 # the ward set
    put(b, 0.45, thud(110, 60, 0.05, 0.3, 0.03, 1.2), 0.3)
    return cut(reverb(b, IR_HALL, 0.35), 2.4, 0.5)


# =============================================================================================
# The Verdigris Shaft
# =============================================================================================

def lamp_lit(r):
    """The lamp is lit: two strikes of flint on steel, then the wick catching into a small flame."""
    b = buf(1.2)
    for t in (0.0, 0.13):
        n = n_of(0.05)
        put(b, t, sweep_noise(r, n, [(0, 2500), (0.05, 6000)], 2.0) * ex(n, 0.015), 0.6)
        put(b, t, click(r, 3500, 8, 0.002, 0.01), 0.5)
        for _ in range(5):                                             # sparks
            put(b, t + r.uniform(0.0, 0.05), click(r, r.uniform(5000, 9000), 10, 0.002, 0.01), r.uniform(0.15, 0.35))
    n = n_of(0.8)
    whoomp = norm(sweep_noise(r, n, [(0, 300), (0.08, 1100), (0.8, 600)], 0.8)) * env_pts(n, [(0, 0), (0.05, 1.0), (0.2, 0.45), (0.8, 0)])
    put(b, 0.2, whoomp, 0.45)
    put(b, 0.2, flame(r, 0.8, 250, 2500, 12, 12) * env_pts(n, [(0, 0), (0.08, 0.6), (0.8, 0)]), 0.25)
    put(b, 0.2, thud(150, 80, 0.02, 0.1, 0.02, 1.0), 0.25)
    return reverb(b, IR_SHORT, 0.25)


def lamp_out(r):
    """The lamp gutters and puffs out: a choking flicker, a small puff and a wisp of smoke."""
    b = buf(1.0)
    n = n_of(0.5)
    gate = (slow(r, n, 22) > np.linspace(-0.6, 1.0, n)).astype(float)
    gate = np.convolve(gate, np.ones(60) / 60, "same")
    put(b, 0.0, flame(r, 0.5, 200, 1800, 10, 16) * gate * env_pts(n, [(0, 0), (0.02, 0.8), (0.5, 0.3)]), 0.45)
    m = n_of(0.16)
    put(b, 0.48, sweep_noise(r, m, [(0, 1800), (0.16, 500)], 1.2) * env_pts(m, [(0, 0), (0.01, 1), (0.16, 0)]), 0.6)
    put(b, 0.48, thud(170, 90, 0.015, 0.08, 0.01, 1.0), 0.3)
    put(b, 0.52, hiss(r, 0.35, 2500, 7000, [(0, 0), (0.05, 1), (0.35, 0)]), 0.05)
    return reverb(b, IR_SHORT, 0.25)


def lamp_shutter(r):
    """The lamp's tin shutter slides across and clicks home."""
    b = buf(0.5)
    n = n_of(0.15)
    slide = norm(sweep_noise(r, n, [(0, 2600), (0.15, 3800)], 7.0)) * env_pts(n, [(0, 0), (0.02, 0.8), (0.12, 1.0), (0.15, 0.3)])
    put(b, 0.0, slide * (0.6 + 0.4 * (slow(r, n, 60) > 0)), 0.5)
    put(b, 0.0, norm(metal(2900, 0.2, r, 0.04, 0.6)), 0.12)
    put(b, 0.15, click(r, 2300, 6, 0.004, 0.02), 0.9)
    put(b, 0.15, norm(metal(2100, 0.25, r, 0.04, 0.8)), 0.3)
    put(b, 0.15, thud(260, 150, 0.01, 0.06, 0.01, 1.0), 0.3)
    return reverb(b, IR_SHORT, 0.2)


def lamp_fill(r):
    """Oil glugs from a keg into the lamp."""
    b = buf(1.5)
    put(b, 0.0, knock(r, 800, 200, 0.6), 0.5)                          # the keg tipped against the lamp
    for i, t in enumerate((0.1, 0.27, 0.42, 0.56, 0.71, 0.86)):
        f = 150 + 25 * i + r.uniform(-10, 10)                           # the lamp fills, the glug rises
        put(b, t, bubble(r, f, 0.14, 1.0, 0.045), 0.6)
        m = n_of(0.08)
        put(b, t, norm(reson(r.standard_normal(m), f * 2.6, 6)) * ex(m, 0.02), 0.2)
    n = n_of(0.95)
    put(b, 0.1, norm(nbp(r, n, 500, 2800)) * (0.5 + 0.5 * np.abs(slow(r, n, 14))) * env_pts(n, [(0, 0), (0.05, 1), (0.8, 0.7), (0.95, 0)]), 0.12)
    return reverb(b, IR_SHORT, 0.25)


def blackdamp_cloud(r):
    """A heavy cloud of blackdamp lands: a dull thump and a low hiss spreading outward."""
    b = buf(2.0)
    put(b, 0.0, thud(75, 36, 0.1, 0.6, 0.04, 1.4), 0.6)
    m = n_of(0.2)
    put(b, 0.0, norm(lp(r.standard_normal(m), 600, 2)) * ex(m, 0.05), 0.5)
    n = n_of(1.7)
    spread = sweep_noise(r, n, [(0, 400), (0.5, 1000), (1.7, 1600)], 0.9)
    put(b, 0.01, norm(spread) * env_pts(n, [(0, 0), (0.12, 1.0), (0.6, 0.7), (1.7, 0)]) * (0.7 + 0.3 * slow(r, n, 4)), 0.9)
    put(b, 0.01, hiss(r, 1.4, 2000, 6000, [(0, 0), (0.2, 1), (1.4, 0)]), 0.15)
    return reverb(b, IR_ROOM, 0.25)


def firedamp(r):
    """Firedamp ignites: a whoomp, a roar of flame and a rumble through the rock. Big."""
    b = buf(3.2)
    put(b, 0.0, thud(110, 36, 0.22, 1.2, 0.06, 2.2), 0.8)
    n = n_of(0.35)
    put(b, 0.0, sweep_noise(r, n, [(0, 250), (0.12, 2200), (0.35, 700)], 0.8) * env_pts(n, [(0, 0), (0.03, 1), (0.35, 0)]), 0.6)
    put(b, 0.0, crackle(r, 0.15, 20, 1000, 5000, 6, 0.003, 0.01, 1.5), 0.5)
    n = n_of(2.3)
    put(b, 0.02, flame(r, 2.3, 90, 2200, 70, 7) * env_pts(n, [(0, 0), (0.06, 1.0), (0.8, 0.75), (2.3, 0)]), 0.9)
    put(b, 0.0, rumble(r, 2.6, 120, [(0, 0), (0.1, 1.0), (1.0, 0.6), (2.6, 0)]), 0.8)
    for _ in range(14):
        put(b, r.uniform(0.2, 2.0), click(r, r.uniform(500, 1400), 4, r.uniform(0.01, 0.03), 0.08), r.uniform(0.05, 0.15))
    return cut(reverb(tame(b, 6.0), IR_HALL, 0.25), 3.0, 0.5)


# =============================================================================================
# The Cartographer's Stele and the lordstones
# =============================================================================================

def stele_offering(r):
    """An offering laid on the Stele: a deep stone hum, a shard dissolving into light, a chord rising."""
    b = buf(3.6)
    d = 2.8
    n = n_of(d)
    f = hz("D2")
    hum = (np.sin(2 * np.pi * f * tt(n)) + 0.5 * np.sin(2 * np.pi * 2.003 * f * tt(n)) + 0.3 * np.sin(2 * np.pi * 3 * f * tt(n)))
    put(b, 0.0, hum * env_pts(n, [(0, 0), (0.25, 1), (1.8, 0.7), (d, 0)]), 0.35)
    put(b, 0.0, grind(r, d, 60, 500, 8.0, [(0, 0), (0.2, 1), (1.5, 0.5), (d, 0)]), 0.1)
    put(b, 0.0, knock(r, 1600, 200, 0.4), 0.4)                         # the shard set down
    put(b, 0.02, glass(hz("A6"), 0.8, r, 0.3), 0.25)
    put(b, 0.15, shards(r, 0.9, 34, 2500, 9000, 0.03, 0.15, 0.7), 0.25)  # dissolving
    m = n_of(1.0)
    put(b, 0.15, sweep_noise(r, m, [(0, 1500), (1.0, 7000)], 2.5) * env_pts(m, [(0, 0), (0.6, 1), (1.0, 0)]), 0.15)
    for i, (note, g) in enumerate((("D3", 0.45), ("A3", 0.4), ("D4", 0.35), ("F#4", 0.3), ("A4", 0.28))):
        put(b, 0.5 + 0.2 * i, bell(hz(note), 2.0, r, 0.8, 0.9), g)
    put(b, 0.7, choir(hz("D3"), 1.3, r, "o", 0.6, 1.0), 0.15)
    put(b, 0.7, choir(hz("A3"), 1.3, r, "o", 0.6, 1.0), 0.12)
    return cut(reverb(b, IR_HALL, 0.35), 3.0, 0.5)


def stele_refused(r):
    """The Stele refuses: a cold stone knock and a tone falling away."""
    b = buf(1.4)
    put(b, 0.0, knock(r, 650, 140, 0.9), 0.9)
    put(b, 0.0, stone_tone(r, 190, 0.5), 0.5)
    n = n_of(0.8)
    tone = held([(0, hz("A4")), (0.1, hz("A4")), (0.8, hz("D4"))], 0.8, ((1, 1.0), (2, 0.2), (3, 0.06)))
    put(b, 0.05, tone * env_pts(n, [(0, 0), (0.03, 1), (0.3, 0.5), (0.8, 0)]), 0.4)
    return reverb(b, IR_ROOM, 0.3)


def lordstone_keyed(r):
    """A lordstone opens a rift: a deep resonant boom and a tear in the air climbing out of it."""
    b = buf(3.4)
    put(b, 0.0, thud(70, 30, 0.3, 1.5, 0.08, 2.2), 0.8)
    put(b, 0.0, bell(hz("D2"), 2.8, r, 0.4, 1.4), 0.7)
    put(b, 0.0, bell(hz("A2"), 2.4, r, 0.4, 1.2), 0.3)
    put(b, 0.0, norm(nbp(r, n_of(0.3), 80, 2000)) * ex(n_of(0.3), 0.07), 0.4)
    n = n_of(1.6)
    tear = sweep_noise(r, n, [(0, 200), (1.6, 5500)], 3.5) * (0.6 + 0.4 * (slow(r, n, 50) > 0))
    put(b, 0.15, norm(tear) * env_pts(n, [(0, 0), (0.3, 0.4), (1.45, 1.0), (1.6, 0)]), 0.7)
    put(b, 0.15, chirp(n, [(0, hz("D3")), (1.6, hz("D5"))]) * env_pts(n, [(0, 0), (1.3, 0.5), (1.6, 0)]), 0.12)
    put(b, 1.72, glass(hz("D6"), 1.0, r, 0.4), 0.25)
    put(b, 1.72, shards(r, 0.5, 14, 3000, 8000, 0.04, 0.2, 1.2), 0.2)
    return cut(reverb(b, IR_HALL, 0.3), 3.0, 0.5)


# =============================================================================================
# Floor lords and the war camp
# =============================================================================================

def lord_wake(r):
    """At a run's start, a lord is awake on this floor: a far, low bell and a distant rumble. Ominous;
    the cue plays it quietly."""
    b = buf(3.6)
    put(b, 0.0, lp(bell(hz("D2"), 3.2, r, 0.4, 1.4), 1400, 2), 0.6)
    put(b, 0.0, lp(bell(hz("Ab2"), 2.8, r, 0.3, 1.2), 1200, 2), 0.22)
    put(b, 0.0, rumble(r, 3.0, 90, [(0, 0), (0.6, 1.0), (1.8, 0.7), (3.0, 0)]), 0.35)
    for _ in range(6):
        put(b, r.uniform(0.6, 2.4), lp(click(r, r.uniform(400, 900), 4, 0.02, 0.08), 1200, 2), r.uniform(0.04, 0.1))
    return cut(reverb(b, IR_HALL, 0.6, 0.6), 3.0, 0.5)


def lord_rise(r):
    """A lord rises (about 3 s): a deep rumble swells and a huge roar breaks over it."""
    b = buf(4.2)
    put(b, 0.0, rumble(r, 3.2, 130, [(0, 0), (1.0, 0.8), (1.8, 1.0), (3.2, 0)]), 0.7)
    put(b, 0.0, thud(60, 30, 0.3, 1.2, 0.08, 1.8), 0.3)
    for _ in range(18):
        put(b, r.uniform(0.3, 2.6), click(r, r.uniform(500, 1500), 4, r.uniform(0.01, 0.03), 0.08), r.uniform(0.06, 0.2))
    v = roar(r, 2.2, [(0, 48), (0.4, 82), (1.4, 74), (2.2, 40)], [(0, 400), (0.6, 680), (2.2, 380)], [(0, 760), (0.6, 1050), (2.2, 700)],
             [(0, 0), (0.2, 0.8), (0.6, 1.0), (1.6, 0.8), (2.2, 0)], rough=0.6, rough_hz=24, breath_=0.35, sub=0.6, tilt=2000)
    put(b, 0.75, v, 0.75)
    n = n_of(2.2)
    put(b, 0.75, sweep_noise(r, n, [(0, 400), (0.8, 1500), (2.2, 500)], 1.0) * env_pts(n, [(0, 0), (0.5, 1), (2.2, 0)]), 0.2)
    return cut(reverb(b, IR_HALL, 0.35), 3.4, 0.5)


def lord_leave(r):
    """A lord sinks away: a rumble falling in pitch and a rush of air fading after it."""
    b = buf(3.0)
    d = 2.4
    n = n_of(d)
    rum = brown(n, r)
    fc = cv(n, [(0, 420), (d, 60)], True)
    rum = norm(svf_sweep(rum, fc, 0.8, "lp")) * env_pts(n, [(0, 0), (0.15, 1.0), (1.0, 0.7), (d, 0)])
    put(b, 0.0, sat(rum * 1.4, 1.2), 0.7)
    put(b, 0.0, sweep_noise(r, n, [(0, 2600), (d, 220)], 1.4) * env_pts(n, [(0, 0), (0.1, 1.0), (1.4, 0.4), (d, 0)]), 0.35)
    put(b, 0.0, chirp(n, [(0, hz("D2")), (d, hz("A1"))]) * env_pts(n, [(0, 0), (0.2, 0.6), (d, 0)]), 0.25)
    put(b, 0.0, thud(80, 40, 0.1, 0.6, 0.05, 1.4), 0.35)
    return cut(reverb(b, IR_HALL, 0.3), 2.8, 0.5)


def lord_toll(r):
    """A toll is paid (fixed damage on the lord): a deep gong struck hard, with a crack in it."""
    b = buf(3.2)
    put(b, 0.0, gong(r, 98, 2.8), 0.8)
    put(b, 0.0, gong(r, 147.5, 2.0, 0.8), 0.25)
    put(b, 0.0, click(r, 2400, 2, 0.003, 0.02), 0.8)                      # the crack
    put(b, 0.0, norm(nbp(r, n_of(0.12), 1500, 9000)) * ex(n_of(0.12), 0.025), 0.45)
    put(b, 0.0, crackle(r, 0.12, 16, 1500, 6000, 6, 0.002, 0.008, 1.5), 0.4)
    put(b, 0.0, thud(80, 40, 0.12, 0.6, 0.04, 1.8), 0.7)
    return cut(reverb(b, IR_HALL, 0.3), 3.0, 0.5)


def lord_reeling(r):
    """The lord reels: a heavy armoured rattle as it staggers, and a dazed ringing hanging over it."""
    b = buf(2.2)
    put(b, 0.0, clatter(r, 0.6, 30, 1.8, (220, 520)), 0.9)
    put(b, 0.0, thud(80, 40, 0.1, 0.5, 0.04, 1.8), 0.7)
    put(b, 0.3, thud(70, 36, 0.08, 0.4, 0.04, 1.6), 0.45)
    n = n_of(1.5)
    t = tt(n)
    ring = (np.sin(2 * np.pi * 2350 * t) + 0.8 * np.sin(2 * np.pi * 2410 * t)) * (1 + 0.3 * np.sin(2 * np.pi * 3.2 * t))
    put(b, 0.15, ring * env_pts(n, [(0, 0), (0.25, 1.0), (0.9, 0.7), (1.5, 0)]), 0.1)
    wob = chirp(n, [(0, 600), (1.5, 420)]) * (1 + 0.5 * np.sin(2 * np.pi * 4.5 * t))
    put(b, 0.15, wob * env_pts(n, [(0, 0), (0.3, 1.0), (1.5, 0)]), 0.05)
    return reverb(b, IR_ROOM, 0.25)


def war_drum(r):
    """One beat of an orc war drum, a double stroke: BOOM-boom."""
    b = buf(2.0)
    for t, s, g in ((0.0, 1.5, 1.0), (0.2, 1.3, 0.7)):
        put(b, t, taiko(r, s), g)
        put(b, t, thud(68, 32, 0.15, 0.8, 0.05, 1.8), 0.6 * g)
        put(b, t, norm(nbp(r, n_of(0.1), 150, 1200)) * ex(n_of(0.1), 0.025), 0.35 * g)   # the hide
        put(b, t, click(r, 600, 3, 0.008, 0.03), 0.25 * g)                  # the stick's wood
    return cut(reverb(b, IR_HALL, 0.25), 1.8, 0.35)


def war_drum_break(r):
    """A war drum is broken: the skin tears open and the wooden shell splinters."""
    b = buf(1.8)
    put(b, 0.0, thud(150, 70, 0.05, 0.3, 0.02, 1.6), 0.8)                # the skin gives
    n = n_of(0.35)
    rip = norm(nbp(r, n, 700, 5000)) * (0.25 + 0.75 * (slow(r, n, 90) > 0.3)) * env_pts(n, [(0, 0), (0.01, 1), (0.25, 0.6), (0.35, 0)])
    put(b, 0.0, rip, 0.55)
    put(b, 0.12, crackle(r, 0.5, 40, 400, 2600, 5, 0.006, 0.02, 1.3), 0.7)   # the shell splitting
    m = n_of(0.4)
    put(b, 0.14, sweep_noise(r, m, [(0, 320), (0.2, 560), (0.4, 380)], 12.0) * env_pts(m, [(0, 0), (0.05, 1), (0.4, 0)]), 0.3)
    put(b, 0.2, thud(110, 55, 0.05, 0.3, 0.02, 1.4), 0.5)
    for t in (0.55, 0.68, 0.76):                                         # pieces falling
        put(b, t, knock(r, r.uniform(500, 900), 160, 0.4), r.uniform(0.2, 0.35))
    return reverb(b, IR_ROOM, 0.25)


# =============================================================================================
# Race mechanics
# =============================================================================================

def raw_mark(r):
    """A Barbarian's mark sets: an ember sizzles on the skin and a growl leaves the chest."""
    b = buf(1.3)
    n = n_of(0.7)
    put(b, 0.0, hiss(r, 0.7, 3000, 9500, [(0, 0), (0.01, 1.0), (0.25, 0.5), (0.7, 0)]) * (0.75 + 0.25 * np.clip(slow(r, n, 30), -1, 1)), 0.35)
    put(b, 0.0, crackle(r, 0.6, 30, 2000, 7000, 10, 0.002, 0.006, 1.3), 0.4)
    put(b, 0.0, thud(130, 70, 0.03, 0.2, 0.02, 1.2), 0.4)
    g = roar(r, 0.85, [(0, 92), (0.2, 108), (0.85, 78)], [(0, 520), (0.3, 620), (0.85, 480)], [(0, 1000), (0.85, 950)],
             [(0, 0), (0.1, 0.9), (0.4, 1.0), (0.85, 0)], rough=0.8, rough_hz=32, breath_=0.8, sub=0.3, tilt=2400)
    put(b, 0.08, g, 0.7)
    return reverb(b, IR_ROOM, 0.2)


def word_stay(r):
    """The Old Tongue: Stay. A deep draconic 'STAY', and a binding chime that locks in place."""
    b = buf(2.0)
    put(b, 0.0, fric(r, 0.11, 3800, 9000, [(0, 0), (0.07, 1), (0.11, 0.2)]), 0.3)          # s
    put(b, 0.1, click(r, 2600, 2, 0.004, 0.02), 0.35)                                      # t
    put(b, 0.1, fric(r, 0.03, 2000, 6000), 0.2)
    v = syllable(r, 0.5, [(0, 82), (0.15, 78), (0.5, 66)], [(0, "e"), (0.25, "e"), (0.5, "i")], [(0, 0), (0.04, 1.0), (0.35, 0.85), (0.5, 0)])
    put(b, 0.12, v, 0.8)
    put(b, 0.36, glass(hz("D6"), 1.2, r, 0.5), 0.3)                                        # the binding
    put(b, 0.36, glass(hz("A5"), 1.2, r, 0.5), 0.25)
    put(b, 0.36, bell(hz("D5"), 1.3, r, 0.8, 0.8), 0.25)
    put(b, 0.6, click(r, 3200, 6, 0.004, 0.02), 0.35)                                      # it locks
    put(b, 0.6, norm(metal(1700, 0.4, r, 0.08, 0.8)), 0.15)
    n = n_of(0.8)
    put(b, 0.6, (glass(hz("D6"), 0.8, r, 0.8) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * tt(n))))[:n], 0.12)
    return cut(reverb(b, IR_HALL, 0.3), 2.0, 0.5)


def word_fall(r):
    """The Old Tongue: Fall. A deep 'FALL', and a heavy thudding shove."""
    b = buf(2.0)
    put(b, 0.0, fric(r, 0.12, 1400, 6500, [(0, 0), (0.08, 1), (0.12, 0.3)]), 0.25)          # f
    v = syllable(r, 0.55, [(0, 76), (0.2, 72), (0.55, 56)], [(0, "aw"), (0.3, "aw"), (0.45, "l"), (0.55, "l")],
                 [(0, 0), (0.04, 1.0), (0.35, 0.9), (0.45, 0.55), (0.55, 0)])
    put(b, 0.1, v, 0.8)
    n = n_of(0.35)
    put(b, 0.38, sweep_noise(r, n, [(0, 250), (0.25, 1100), (0.35, 400)], 1.1) * env_pts(n, [(0, 0), (0.22, 1), (0.35, 0.2)]), 0.5)
    put(b, 0.6, thud(85, 34, 0.16, 0.9, 0.05, 2.0), 1.0)                                   # the shove lands
    put(b, 0.6, norm(nbp(r, n_of(0.2), 80, 1500)) * ex(n_of(0.2), 0.05), 0.5)
    put(b, 0.7, thud(70, 34, 0.08, 0.4, 0.04, 1.6), 0.45)
    put(b, 0.6, crackle(r, 0.35, 12, 600, 2500, 5, 0.006, 0.02, 1.2), 0.3)
    return cut(reverb(b, IR_HALL, 0.25), 1.8, 0.35)


def word_burn(r):
    """The Old Tongue: Burn. A deep 'BURN', and a roar of fire rushing out along a line."""
    b = buf(2.4)
    put(b, 0.0, thud(150, 80, 0.015, 0.06, 0.01, 1.0), 0.4)                                # b
    v = syllable(r, 0.55, [(0, 80), (0.2, 76), (0.55, 62)], [(0, "er"), (0.35, "er"), (0.45, "n"), (0.55, "n")],
                 [(0, 0), (0.03, 1.0), (0.35, 0.9), (0.45, 0.5), (0.55, 0)])
    put(b, 0.02, v, 0.8)
    d = 1.3
    n = n_of(d)
    line = sweep_noise(r, n, [(0, 250), (0.3, 2600), (0.7, 1400), (d, 600)], 1.6)                       # the fire travels down the line
    put(b, 0.35, norm(line) * env_pts(n, [(0, 0), (0.06, 0.6), (0.3, 1.0), (0.7, 0.6), (d, 0)]), 0.6)
    put(b, 0.35, flame(r, d, 100, 2200, 40, 9) * env_pts(n, [(0, 0), (0.08, 1.0), (0.7, 0.6), (d, 0)]), 0.55)
    put(b, 0.35, thud(100, 45, 0.08, 0.5, 0.04, 1.6), 0.6)
    return cut(reverb(b, IR_HALL, 0.25), 2.2, 0.5)


def word_mend(r):
    """The Old Tongue: Mend. A deep, hummed 'MEND', and a warm healing chord."""
    b = buf(2.8)
    v = syllable(r, 0.62, [(0, 70), (0.2, 74), (0.62, 62)], [(0, "m"), (0.1, "m"), (0.2, "eh"), (0.42, "eh"), (0.52, "n"), (0.62, "n")],
                 [(0, 0), (0.04, 0.45), (0.12, 0.5), (0.2, 1.0), (0.42, 0.85), (0.52, 0.45), (0.62, 0)], breath_=0.25)
    put(b, 0.0, v, 0.8)
    put(b, 0.6, click(r, 1600, 3, 0.006, 0.03), 0.2)                                       # d
    for note, g in (("D3", 0.25), ("A3", 0.22), ("D4", 0.2), ("F#4", 0.18)):
        put(b, 0.38, choir(hz(note), 1.2, r, "o", 0.35, 0.9), g)
    for i, note in enumerate(("D5", "F#5", "A5")):
        put(b, 0.45 + 0.08 * i, bell(hz(note), 1.5, r, 0.6, 0.8), 0.25)
    put(b, 0.55, shards(r, 0.7, 10, 2500, 6000, 0.03, 0.12, 1.2), 0.1)
    return cut(reverb(b, IR_HALL, 0.3), 2.4, 0.5)


def beast_call_ember_lynx(r):
    """A Beastfolk calls its Ember Lynx: a low growl that breaks into a yowl, embers crackling about it."""
    b = buf(1.8)
    g = roar(r, 0.35, [(0, 150), (0.35, 165)], [(0, 520), (0.35, 560)], [(0, 1100), (0.35, 1150)],
             [(0, 0), (0.05, 0.7), (0.3, 0.8), (0.35, 0.6)], rough=0.8, rough_hz=36, breath_=0.4, sub=0.2, tilt=3000, f3=2500)
    put(b, 0.0, g, 0.6)
    y = roar(r, 0.95, [(0, 320), (0.25, 560), (0.55, 520), (0.95, 330)], [(0, 600), (0.3, 950), (0.95, 520)],
             [(0, 1200), (0.3, 1700), (0.95, 1000)], [(0, 0), (0.08, 0.9), (0.45, 1.0), (0.95, 0)],
             rough=0.35, rough_hz=40, breath_=0.35, sub=0.0, tilt=3600, f3=2800)
    put(b, 0.3, y, 0.8)
    put(b, 0.1, crackle(r, 1.0, 24, 1500, 6000, 10, 0.002, 0.007, 1.0), 0.18)
    return reverb(b, IR_ROOM, 0.25)


def beast_call_tar_bear(r):
    """A Beastfolk calls its Tar Bear: a deep bear roar with a thick, tarry gurgle in it."""
    b = buf(2.2)
    v = roar(r, 1.4, [(0, 72), (0.3, 112), (0.9, 100), (1.4, 62)], [(0, 450), (0.5, 680), (1.4, 420)],
             [(0, 850), (0.5, 1050), (1.4, 800)], [(0, 0), (0.12, 0.85), (0.4, 1.0), (1.1, 0.8), (1.4, 0)],
             rough=0.6, rough_hz=25, breath_=0.35, sub=0.5, tilt=2000)
    put(b, 0.0, v, 0.85)
    n = n_of(1.4)
    put(b, 0.0, sweep_noise(r, n, [(0, 400), (0.5, 1000), (1.4, 450)], 1.0) * env_pts(n, [(0, 0), (0.4, 1), (1.4, 0)]), 0.15)
    for _ in range(8):                                                   # tar
        put(b, r.uniform(0.1, 1.2), bubble(r, r.uniform(70, 160), 0.2, 0.6, 0.06), r.uniform(0.15, 0.3))
    put(b, 0.0, thud(80, 40, 0.08, 0.4, 0.04, 1.4), 0.35)
    return reverb(b, IR_ROOM, 0.25)


def beast_call_snow_hare(r):
    """A Beastfolk calls its Snow Hare: a thin squeal and a foot thumped on packed snow."""
    b = buf(1.0)
    v = roar(r, 0.28, [(0, 1350), (0.06, 1900), (0.28, 1150)], [(0, 2100), (0.28, 2200)], [(0, 3200), (0.28, 3300)],
             [(0, 0), (0.02, 1.0), (0.15, 0.8), (0.28, 0)], rough=0.3, rough_hz=60, breath_=0.25, sub=0.0, tilt=6000, f3=4500)
    put(b, 0.0, v, 0.6)
    for t, g in ((0.34, 1.0), (0.44, 0.75)):
        put(b, t, thud(130, 65, 0.035, 0.2, 0.015, 1.6), 0.8 * g)
        put(b, t, crackle(r, 0.06, 8, 1500, 5000, 8, 0.002, 0.006, 1.0), 0.3 * g)   # the snow under it
        m = n_of(0.06)
        put(b, t, norm(nbp(r, m, 1500, 6000)) * ex(m, 0.015), 0.2 * g)
    return reverb(b, IR_SHORT, 0.25)


def beast_call_slate_wolf(r):
    """A Beastfolk calls its Slate Wolf: a long wolf howl, grit of slate under its paws."""
    b = buf(2.4)
    d = 1.6
    n = n_of(d)
    t = tt(n)
    f0 = cv(n, [(0, 300), (0.35, 470), (1.1, 450), (d, 330)], True) * (1 + 0.012 * np.sin(2 * np.pi * 5.5 * t))
    v = voice(r, f0, [(cv(n, [(0, 380), (0.5, 620), (d, 400)], True), 6, 1.0), (cv(n, [(0, 850), (0.5, 1150), (d, 820)], True), 8, 0.5)],
              rough=0.1, rough_hz=30, breath=0.25, jitter=0.01)
    e = env_pts(n, [(0, 0), (0.25, 0.9), (1.1, 1.0), (d, 0)])
    put(b, 0.0, v * e, 0.8)
    put(b, 0.0, sweep_noise(r, n, [(0, 700), (0.6, 1800), (d, 900)], 1.2) * e, 0.15)
    put(b, 0.0, grind(r, 0.3, 300, 2500, 40.0, [(0, 0), (0.02, 1), (0.3, 0)]), 0.15)
    return cut(reverb(b, IR_HALL, 0.3), 2.4, 0.5)


def beast_empower(r):
    """The pact beast merges into its owner: a roar and a rushing whoosh that ends in the body."""
    b = buf(2.0)
    v = roar(r, 0.8, [(0, 105), (0.2, 150), (0.8, 85)], [(0, 500), (0.3, 750), (0.8, 450)], [(0, 1000), (0.3, 1250), (0.8, 900)],
             [(0, 0), (0.08, 1.0), (0.5, 0.8), (0.8, 0)], rough=0.6, rough_hz=30, breath_=0.4, sub=0.4)
    put(b, 0.0, v, 0.75)
    n = n_of(0.75)
    put(b, 0.25, sweep_noise(r, n, [(0, 4500), (0.6, 600), (0.75, 300)], 1.4) * env_pts(n, [(0, 0), (0.55, 1.0), (0.75, 0)]), 0.6)
    put(b, 0.98, thud(100, 45, 0.1, 0.6, 0.04, 1.8), 0.85)                 # into the owner
    put(b, 0.98, bell(hz("D3"), 1.2, r, 0.4, 0.8), 0.2)
    return cut(reverb(b, IR_ROOM, 0.3), 1.8, 0.35)


def bp_band(r, n: int, lo: float, hi: float) -> np.ndarray:
    return norm(nbp(r, n, lo, hi))


def beast_sense(r):
    """A beast sense: two sharp sniffs and the shimmer of an ear flicking up."""
    b = buf(0.9)
    for t, g in ((0.0, 0.8), (0.1, 1.0)):
        m = n_of(0.07)
        s = r.standard_normal(m)
        x = norm(reson(s, 2600, 2.0) + 0.5 * bp_band(r, m, 4000, 8000)) * env_pts(m, [(0, 0), (0.05, 1.0), (0.07, 0)])
        put(b, t, x, 0.6 * g)
    m = n_of(0.08)
    put(b, 0.24, norm(nbp(r, m, 1500, 6000)) * (0.5 + 0.5 * np.sin(2 * np.pi * 45 * tt(m))) * ex(m, 0.03), 0.3)   # the ear flick
    put(b, 0.25, glass(hz("A6"), 0.45, r, 0.15), 0.2)
    m = n_of(0.3)
    put(b, 0.25, chirp(m, [(0, 2900), (0.3, 4400)]) * ex(m, 0.1), 0.08)
    return reverb(b, IR_SHORT, 0.25)


def clan_sense(r):
    """A clan sense opens: a slow breath out and a soft shimmer rising."""
    b = buf(1.8)
    put(b, 0.0, breath(r, 0.7, [(0, 0), (0.15, 1.0), (0.7, 0)], 650, 1300, 0.3), 0.35)
    n = n_of(1.0)
    put(b, 0.1, sweep_noise(r, n, [(0, 1500), (1.0, 6500)], 3.0) * env_pts(n, [(0, 0), (0.6, 1.0), (1.0, 0)]), 0.15)
    for i, note in enumerate(("A5", "D6", "F6")):
        put(b, 0.25 + 0.15 * i, glass(hz(note), 1.0, r, 0.45, 0.8), 0.22)
    put(b, 0.4, shards(r, 0.6, 10, 3500, 8000, 0.05, 0.2, 1.0), 0.08)
    return cut(reverb(b, IR_HALL, 0.3), 1.8, 0.35)


def upgrade(r):
    """A rainbow orb upgrades an essence in place: a shimmering arpeggio climbing two octaves."""
    b = buf(2.0)
    notes = ("D5", "E5", "F#5", "A5", "B5", "D6", "E6", "F#6", "A6")
    for i, note in enumerate(notes):
        f = hz(note)
        put(b, 0.055 * i, glass(f, 0.9, r, 0.35, 0.9), 0.3)
        put(b, 0.055 * i, glass(f * 1.004, 0.9, r, 0.3, 0.6), 0.12)                 # a prism's doubled edge
    put(b, 0.5, bell(hz("D6"), 1.3, r, 0.8, 0.8), 0.25)
    put(b, 0.5, bell(hz("A5"), 1.3, r, 0.8, 0.8), 0.18)
    n = n_of(0.6)
    put(b, 0.0, norm(nbp(r, n, 5000, 11000)) * (0.6 + 0.4 * np.sin(2 * np.pi * 22 * tt(n))) * env_pts(n, [(0, 0), (0.45, 1.0), (0.6, 0)]), 0.1)
    put(b, 0.5, shards(r, 0.6, 18, 3500, 9000, 0.05, 0.25, 1.2), 0.15)
    return cut(reverb(b, IR_HALL, 0.3), 2.0, 0.5)


# =============================================================================================
# Essence actives
# =============================================================================================

def rewind(r):
    """Rewind: clockwork whirring backwards, ticks racing and slowing, a bell played in reverse."""
    b = buf(1.5)
    d = 0.95
    rate = lambda t: 9 + 26 * np.sin(np.pi * min(t / d, 1.0)) ** 1.5
    t, k = 0.0, 0
    while t < d:
        put(b, t, click(r, 2900 if k % 2 else 1900, 8, 0.003, 0.02), 0.45)
        t += 1.0 / rate(t)
        k += 1
    n = n_of(d)
    whirr = chirp(n, [(0, 900), (d * 0.5, 620), (d, 380)]) + 0.4 * chirp(n, [(0, 1800), (d * 0.5, 1240), (d, 760)])
    put(b, 0.0, whirr * env_pts(n, [(0, 0), (0.15, 0.6), (0.7, 1.0), (d, 0)]) * (0.7 + 0.3 * np.sin(2 * np.pi * 30 * tt(n))), 0.12)
    rb = reverse_swell(glass(hz("A5"), 0.8, r, 0.3), IR_ROOM, 0.3, 0.7)
    put(b, d - len(rb) / SR + 0.02, rb, 0.4)
    put(b, d + 0.02, click(r, 2200, 4, 0.005, 0.03), 0.5)                    # caught
    put(b, d + 0.02, thud(200, 100, 0.02, 0.1, 0.01, 1.2), 0.3)
    return reverb(b, IR_SHORT, 0.2)


def flesh_burst(r):
    """Flesh Burst: a wet, bursting blast and spatter."""
    b = buf(1.3)
    put(b, 0.0, thud(95, 40, 0.1, 0.6, 0.04, 2.0), 0.75)
    n = n_of(0.3)
    put(b, 0.0, norm(lp(r.standard_normal(n), 1400, 2)) * ex(n, 0.07), 0.8)
    put(b, 0.0, wet(r, 0.35, 380, 2.0, 18), 0.8)
    for i in range(16):                                                     # spatter
        put(b, r.uniform(0.04, 0.6) * (1 + i / 32), bubble(r, r.uniform(250, 700), 0.08, 1.2, 0.02), r.uniform(0.25, 0.5))
    put(b, 0.05, crackle(r, 0.4, 14, 600, 2500, 4, 0.004, 0.012, 1.4), 0.25)
    return reverb(tame(b, 4.0), IR_ROOM, 0.2)


def leech_strike(r):
    """Leech Strike: a hit, then a draining slurp swelling as the blood is drawn back."""
    b = buf(1.3)
    put(b, 0.0, thud(130, 60, 0.04, 0.3, 0.02, 1.6), 0.7)
    m = n_of(0.08)
    put(b, 0.0, norm(nbp(r, m, 300, 2500)) * ex(m, 0.02), 0.5)
    d = 0.6
    n = n_of(d)
    slurp = sweep_noise(r, n, [(0, 300), (0.45, 1300), (d, 800)], 4.0)
    slurp = norm(slurp) * (0.45 + 0.55 * np.abs(np.sin(2 * np.pi * phase_of(cv(n, [(0, 10), (d, 20)]), n))))
    put(b, 0.08, slurp * env_pts(n, [(0, 0), (0.45, 1.0), (d, 0)]), 0.55)
    put(b, 0.08, chirp(n, [(0, 160), (d, 520)]) * env_pts(n, [(0, 0), (0.45, 1), (d, 0)]), 0.15)
    put(b, 0.66, bubble(r, 280, 0.14, 0.8, 0.04), 0.4)                       # the gulp
    put(b, 0.68, thud(110, 60, 0.03, 0.2, 0.02, 1.2), 0.3)
    return reverb(b, IR_ROOM, 0.2)


def marrow_lance(r):
    """Marrow Lance: a bone lance thrust out and a hard crack."""
    b = buf(1.0)
    n = n_of(0.18)
    put(b, 0.0, sweep_noise(r, n, [(0, 600), (0.14, 3500), (0.18, 2200)], 1.5) * env_pts(n, [(0, 0), (0.15, 1), (0.18, 0.3)]), 0.6)
    put(b, 0.16, click(r, 3200, 2, 0.002, 0.012), 0.9)
    put(b, 0.16, click(r, 1500, 4, 0.006, 0.03), 0.6)
    put(b, 0.16, crackle(r, 0.1, 14, 1500, 6000, 6, 0.002, 0.008, 1.5), 0.5)
    put(b, 0.16, thud(170, 80, 0.03, 0.2, 0.02, 1.4), 0.6)
    for _ in range(6):                                                      # splinters settling
        put(b, 0.2 + r.uniform(0.0, 0.25), click(r, r.uniform(1800, 4000), 6, 0.003, 0.02), r.uniform(0.1, 0.25))
    return reverb(b, IR_SHORT, 0.2)


def bone_ward(r):
    """Bone Ward: bones clatter in from all sides and lock into a shield with a hollow knock."""
    b = buf(1.6)
    d = 0.55
    put(b, 0.0, click(r, 2600, 6, 0.006, 0.03), 0.45)                     # the first bone
    for _ in range(36):
        t = d * r.random() ** 0.6                                           # gathering, faster towards the end
        put(b, t, click(r, r.uniform(1500, 4000), r.uniform(4, 8), r.uniform(0.004, 0.01), 0.03), r.uniform(0.2, 0.6))
    for _ in range(8):
        put(b, d * r.random() ** 0.7, click(r, r.uniform(800, 1300), 5, 0.012, 0.05), r.uniform(0.2, 0.5))
    for k in range(4):                                                      # they lock together
        put(b, d + 0.012 * k, click(r, r.uniform(1200, 2600), 5, 0.008, 0.04), 0.6)
    put(b, d, thud(150, 75, 0.05, 0.3, 0.02, 1.4), 0.7)
    n = n_of(0.7)
    ward = held(hz("D3"), 0.7, ((1, 1.0), (2, 0.4), (3, 0.2))) + 0.6 * held(hz("A3"), 0.7, ((1, 1.0), (2, 0.3)))
    put(b, d, ward * env_pts(n, [(0, 0), (0.05, 1.0), (0.7, 0)]), 0.12)
    put(b, d, glass(hz("D5"), 0.8, r, 0.3), 0.15)
    return cut(reverb(b, IR_ROOM, 0.25), 1.4, 0.35)


def frost_fangs(r):
    """Frost Fangs: two icy jaws snapping shut."""
    b = buf(1.1)
    m = n_of(0.12)
    put(b, 0.0, norm(nbp(r, m, 3000, 9000)) * env_pts(m, [(0, 0), (0.1, 1), (0.12, 0)]), 0.15)   # a cold breath in
    for t, g in ((0.1, 0.85), (0.28, 1.0)):
        put(b, t, click(r, 2800, 3, 0.004, 0.02), 0.8 * g)
        put(b, t, thud(230, 110, 0.02, 0.12, 0.01, 1.4), 0.6 * g)
        put(b, t, crackle(r, 0.12, 14, 2500, 8000, 14, 0.003, 0.01, 1.2), 0.5 * g)
        put(b, t, shards(r, 0.2, 7, 3000, 8000, 0.03, 0.12, 1.2), 0.3 * g)
    put(b, 0.3, glass(hz("D7"), 0.6, r, 0.25), 0.12)
    return reverb(b, IR_ROOM, 0.2)


def snowveil_skill(r):
    """Snowveil: a dash in a whoosh of powder snow, with a cold crackle behind it."""
    b = buf(1.2)
    n = n_of(0.5)
    put(b, 0.0, sweep_noise(r, n, [(0, 600), (0.2, 2600), (0.5, 900)], 1.2) * env_pts(n, [(0, 0), (0.15, 1.0), (0.5, 0)]), 0.75)
    m = n_of(0.6)
    powder = norm(nbp(r, m, 4000, 10000)) * (0.4 + 0.6 * (r.random(m) > 0.6)) * env_pts(m, [(0, 0), (0.12, 1.0), (0.6, 0)])
    put(b, 0.03, lp(powder, 9000, 2), 0.2)
    put(b, 0.12, crackle(r, 0.5, 22, 2000, 7000, 16, 0.003, 0.01, 0.9), 0.35)
    put(b, 0.3, glass(hz("D6"), 0.7, r, 0.3), 0.12)
    return reverb(b, IR_ROOM, 0.25)


def frenzy(r):
    """Frenzy: a raging roar over a racing heartbeat."""
    b = buf(1.9)
    for i in range(6):
        heart(b, 0.26 * i, 0.5 + 0.08 * i, 0.1)
    v = roar(r, 1.2, [(0, 130), (0.25, 195), (0.8, 175), (1.2, 120)], [(0, 650), (0.3, 780), (1.2, 600)],
             [(0, 1100), (0.3, 1250), (1.2, 1050)], [(0, 0), (0.08, 0.9), (0.4, 1.0), (0.9, 0.8), (1.2, 0)],
             rough=0.75, rough_hz=34, breath_=0.45, sub=0.25, tilt=2600, f3=2500)
    put(b, 0.1, v, 0.7)
    return cut(reverb(b, IR_ROOM, 0.2), 1.8, 0.35)


def knit_flesh(r):
    """Knit Flesh: wet stitches pulling the wound together, under a warm swell."""
    b = buf(1.8)
    for i, t in enumerate((0.0, 0.13, 0.24, 0.37, 0.5, 0.62, 0.76)):
        d = r.uniform(0.07, 0.1)
        put(b, t, wet(r, d, r.uniform(280, 420), 4.0, 30), 0.45)
        put(b, t + d * 0.6, bubble(r, r.uniform(220, 400), 0.07, 0.8, 0.02), 0.2)
    n = n_of(1.3)
    warm = held(hz("D3"), 1.3, ((1, 1.0), (2, 0.35), (3, 0.1)), (0.003, 4.5), r) + 0.7 * held(hz("A3"), 1.3, ((1, 1.0), (2, 0.25)), (0.003, 5.0), r)
    put(b, 0.0, lp(warm, 1200, 2) * env_pts(n, [(0, 0), (0.5, 0.7), (0.9, 0.6), (1.3, 0)]), 0.18)
    put(b, 0.8, bell(hz("D4"), 1.0, r, 0.5, 0.8), 0.2)
    return cut(reverb(b, IR_ROOM, 0.25), 1.7, 0.35)


def skewer_shot(r):
    """Skewer Shot: a heavy bolt whips through the air and punches through flesh."""
    b = buf(1.0)
    n = n_of(0.16)
    put(b, 0.0, sweep_noise(r, n, [(0, 1200), (0.12, 4500), (0.16, 2600)], 2.0) * env_pts(n, [(0, 0), (0.13, 1), (0.16, 0.2)]), 0.55)
    put(b, 0.0, chirp(n, [(0, 1900), (0.16, 1200)]) * env_pts(n, [(0, 0), (0.12, 1), (0.16, 0)]), 0.06)
    put(b, 0.15, thud(160, 70, 0.04, 0.3, 0.02, 1.8), 0.85)
    m = n_of(0.06)
    put(b, 0.15, norm(lp(r.standard_normal(m), 1000, 2)) * ex(m, 0.02), 0.6)
    put(b, 0.15, wet(r, 0.12, 600, 2.5, 25), 0.35)
    put(b, 0.2, wet(r, 0.1, 450, 3.0, 30), 0.25)                            # out the other side
    return reverb(b, IR_SHORT, 0.2)


def scree_burst(r):
    """Scree Burst: rock bursts out and scree rattles down after it."""
    b = buf(1.5)
    put(b, 0.0, thud(90, 40, 0.12, 0.7, 0.04, 1.8), 0.6)
    m = n_of(0.3)
    put(b, 0.0, norm(nbp(r, m, 80, 3000)) * ex(m, 0.07), 0.6)
    for _ in range(10):
        put(b, r.uniform(0.0, 0.3), click(r, r.uniform(400, 1200), 4, 0.012, 0.05), r.uniform(0.3, 0.7))
    for _ in range(60):
        put(b, 1.0 * r.random() ** 1.6, click(r, r.uniform(1200, 5000), 5, 0.004, 0.02), r.uniform(0.15, 0.5))
    n = n_of(1.0)
    put(b, 0.02, grind(r, 1.0, 600, 4000, 35.0, [(0, 0), (0.03, 1.0), (0.4, 0.4), (1.0, 0)]), 0.45)
    return reverb(tame(b, 6.0), IR_ROOM, 0.2)


def weak_point(r):
    """Weak Point: a sharp marking ping and a whisper of steel being drawn."""
    b = buf(1.1)
    put(b, 0.0, click(r, 5200, 8, 0.002, 0.012), 0.5)
    put(b, 0.0, glass(hz("A6"), 0.9, r, 0.35), 0.5)
    put(b, 0.0, glass(hz("E7"), 0.6, r, 0.2), 0.15)
    n = n_of(0.42)
    steel = norm(sweep_noise(r, n, [(0, 3500), (0.42, 7500)], 6.0)) * env_pts(n, [(0, 0), (0.1, 1.0), (0.3, 0.7), (0.42, 0)])
    put(b, 0.07, steel, 0.25)
    put(b, 0.1, norm(metal(3300, 0.5, r, 0.15, 0.6)), 0.08)
    return reverb(b, IR_ROOM, 0.25)


def rooted_stance(r):
    """Rooted Stance: a stamp, stone grinding round the feet, a settling thud."""
    b = buf(1.7)
    put(b, 0.0, thud(105, 45, 0.08, 0.5, 0.03, 1.8), 0.7)
    put(b, 0.0, click(r, 900, 3, 0.008, 0.04), 0.5)
    m = n_of(0.15)
    put(b, 0.0, norm(nbp(r, m, 200, 3000)) * ex(m, 0.04), 0.3)
    put(b, 0.1, grind(r, 0.7, 100, 800, 14.0, [(0, 0), (0.08, 1.0), (0.5, 0.7), (0.7, 0)]), 0.7)
    for _ in range(10):
        put(b, r.uniform(0.1, 0.8), click(r, r.uniform(500, 2000), 5, 0.01, 0.05), r.uniform(0.1, 0.3))
    put(b, 0.82, thud(72, 34, 0.14, 0.8, 0.05, 1.8), 0.7)
    put(b, 0.82, norm(nbp(r, n_of(0.1), 100, 900)) * ex(n_of(0.1), 0.03), 0.35)
    return reverb(tame(b, 4.0), IR_ROOM, 0.2)


def blood_mark(r):
    """Blood Mark: a wet slap and the sting of a sigil burning in."""
    b = buf(1.2)
    put(b, 0.0, wet(r, 0.2, 420, 3.0, 20), 0.6)
    put(b, 0.0, thud(120, 60, 0.03, 0.2, 0.02, 1.4), 0.5)
    put(b, 0.04, glass(hz("D6"), 0.9, r, 0.35), 0.3)
    put(b, 0.04, glass(hz("Eb6"), 0.9, r, 0.3), 0.22)                       # the sting: a semitone rub
    put(b, 0.04, hiss(r, 0.45, 3000, 8000, [(0, 0), (0.02, 1), (0.45, 0)]), 0.18)
    put(b, 0.06, thud(70, 40, 0.08, 0.4, 0.04, 1.2), 0.3)
    return reverb(b, IR_ROOM, 0.25)


def red_thirst(r):
    """Red Thirst: a low heartbeat swelling as a hungry breath is drawn in."""
    b = buf(1.9)
    for t, g in ((0.0, 0.55), (0.48, 0.75), (0.92, 1.0)):
        heart(b, t, g, 0.14)
    put(b, 0.1, breath(r, 1.1, [(0, 0), (0.8, 1.0), (1.0, 0.7), (1.1, 0)], 750, 1500, 0.35), 0.3)
    g = roar(r, 1.0, [(0, 70), (1.0, 82)], [(0, 450), (1.0, 520)], [(0, 900), (1.0, 950)],
             [(0, 0), (0.7, 1.0), (1.0, 0)], rough=0.7, rough_hz=26, breath_=0.6, sub=0.4, tilt=1800)
    put(b, 0.2, g, 0.2)
    return reverb(b, IR_ROOM, 0.25)


def borrowed_blood(r):
    """Borrowed Blood: a hiss played backwards into a pull."""
    b = buf(1.4)
    h = hiss(r, 0.6, 2500, 8000, [(0, 0), (0.01, 1.0), (0.6, 0)]) * ex(n_of(0.6), 0.15)
    put(h, 0, wet(r, 0.3, 500, 3.0, 20), 0.4)
    rh = reverse_swell(h, IR_ROOM, 0.5, 0.45)
    put(b, 0.0, rh, 0.7)
    t0 = len(rh) / SR
    n = n_of(0.4)
    put(b, t0 - 0.02, sweep_noise(r, n, [(0, 1200), (0.4, 220)], 1.4) * env_pts(n, [(0, 0), (0.03, 1.0), (0.4, 0)]), 0.5)
    put(b, t0 - 0.02, chirp(n, [(0, 600), (0.4, 180)]) * env_pts(n, [(0, 0), (0.03, 1.0), (0.4, 0)]), 0.15)
    put(b, t0 + 0.12, thud(100, 50, 0.05, 0.3, 0.03, 1.5), 0.6)
    return reverb(b, IR_ROOM, 0.2)


# =============================================================================================

SOUNDS = [
    # the Sanguine Bastion
    ("font_drink", font_drink, "A sip at a holy font: water, a soft chime, a dissonance resolving", "the device event, kind font: a delver drinks at a holy font (the 30-tick sip) and the Forsworn Curse lifts", G_WORLD),
    ("curse_stage", curse_stage, "The Forsworn Curse deepens: a chain rattle and a low minor bell cluster", "the curse_stage event: the Forsworn Curse reaches its next stage", G_WORLD),
    ("lasting_mark", lasting_mark, "The Forsworn Mark: a hissing brand and a low dissonant toll", "the lasting_mark event: the Forsworn Mark brands the delver for life", G_WORLD),
    ("oath_break", oath_break, "Ser Halrec's Oath broken: iron cracking, a white flare, chains snapping", "Ser Halrec's Oath is broken (his oath phase ends)", G_WORLD),
    # monsters and wardens
    ("health_rewind", health_rewind, "Hollow Mail rewinds its health: armour clatter played backwards", "the health_rewind event: a Hollow Mail under a third of its health rewinds once", G_WORLD),
    ("rimeblood", rimeblood, "Grusk's rimeblood: crystalline crackle knitting the wound", "the rimeblood event: Grusk the Unthawed regenerates in the cold", G_WORLD),
    ("smother_hiss", smother_hiss, "Grusk smothers a brazier: slush thump, steam hiss, the flame choking", "the smother event: Grusk falls on a burning brazier and puts it out", G_WORLD),
    ("monster_sealed", monster_sealed, "The Rimeseal ring: a frost lock clamping and ice forming", "the monster_sealed event: the Rimeseal ring seals a monster", G_WORLD),
    # the Iron Barrow
    ("lodestone_hum", lodestone_hum, "The lodestone: a magnetic hum rising, a grinding slide and a thunk", "the hum event: the lodestone hums for 1 s, then drags the delvers (about 1.2 s in all)", G_WORLD),
    ("basin_drink", basin_drink, "The Quicksilver Draught: a metallic gulp, a searing shimmer, a ring", "a delver drinks the Quicksilver Draught at the basin", G_WORLD),
    ("anvil_hammer", anvil_hammer, "The drop-hammer lands on the anvil: a massive clang, the chain running out", "the drop-hammer lands on the anvil (the anvil rite)", G_WORLD),
    ("rite_taken", rite_taken, "A rite taken for life: a stone tone over a deep chord swell", "the rite event: a delver takes a rite for life", G_WORLD),
    ("rite_refused", rite_refused, "A rite refused: a muffled thunk and a low falling tone", "the rite_refused event", G_WORLD),
    ("boss_exposed", boss_exposed, "Ferrun's rivets blow open: metallic pops and a steam hiss", "the boss_state event, state exposed: Ferrun's rivets blow open", G_WORLD),
    ("boss_hallowed", boss_hallowed, "The boss hallowed: a holy shimmer settling like a ward", "the boss_state event, state hallowed", G_WORLD),
    # the Verdigris Shaft
    ("lamp_lit", lamp_lit, "The lamp lit: flint on steel and a wick catching", "the lamp event, what lit", G_WORLD),
    ("lamp_out", lamp_out, "The lamp out: a gutter and a puff", "the lamp event, what out (the oil is gone or the lamp is put out)", G_WORLD),
    ("lamp_shutter", lamp_shutter, "The lamp shutter: tin sliding and a click", "the lamp event, what open or shut", G_WORLD),
    ("lamp_fill", lamp_fill, "The lamp filled: oil glugging from a keg", "the lamp event, what filled (oil from a keg)", G_WORLD),
    ("blackdamp_cloud", blackdamp_cloud, "Blackdamp: a heavy gas cloud lands with a dull thump and a low spreading hiss", "the cloud event: a blackdamp cloud lands", G_WORLD),
    ("firedamp", firedamp, "Firedamp: gas igniting, a whoomp, a roar of flame and a rumble", "the firedamp event: the gas ignites", G_WORLD),
    # the Stele and the lordstones
    ("stele_offering", stele_offering, "An offering on the Stele: a stone hum, a shard dissolving, a chord rising", "the stele event: an offering is laid on the Cartographer's Stele", G_WORLD),
    ("stele_refused", stele_refused, "The Stele refuses: a cold stone knock and a falling tone", "the stele_refused event", G_WORLD),
    ("lordstone_keyed", lordstone_keyed, "A lordstone keyed: a deep resonant boom and a rising tear in the air", "the keyed event: a lordstone opens a rift", G_WORLD),
    # floor lords and the war camp
    ("lord_wake", lord_wake, "A lord is awake: a far low bell and a distant rumble", "the lord_wake event, at a run's start when a lord is awake on this floor (play it quietly)", G_WORLD),
    ("lord_rise", lord_rise, "A lord rises: a deep swelling rumble and a roar", "the lord_rise event", G_WORLD),
    ("lord_leave", lord_leave, "A lord sinks away: a falling rumble and a fading rush", "the lord_leave event (leashed, or at noonfall)", G_WORLD),
    ("lord_toll", lord_toll, "A toll paid: a deep gong strike with a crack", "the toll event: a toll is paid, fixed damage on the lord", G_WORLD),
    ("lord_reeling", lord_reeling, "The lord reels: a heavy armoured rattle and a dazed ringing", "the reeling event", G_WORLD),
    ("war_drum", war_drum, "An orc war drum: one booming double stroke", "a war-camp drum beats (three in 2,700 ticks call the hidden bosses)", G_WORLD),
    ("war_drum_break", war_drum_break, "A war drum broken: the skin tearing, the wood splintering", "a war-camp drum is broken", G_WORLD),
    # race mechanics
    ("raw_mark", raw_mark, "Barbarian Raw Mark: an ember sizzle and a growled breath", "the mark event: a Barbarian's mark sets", G_RACE),
    ("word_stay", word_stay, "Dragonkin Word, Stay: a draconic syllable and a binding chime", "a Dragonkin speaks the Word Stay", G_RACE),
    ("word_fall", word_fall, "Dragonkin Word, Fall: a draconic syllable and a heavy thudding shove", "a Dragonkin speaks the Word Fall", G_RACE),
    ("word_burn", word_burn, "Dragonkin Word, Burn: a draconic syllable and a roar of fire along a line", "a Dragonkin speaks the Word Burn", G_RACE),
    ("word_mend", word_mend, "Dragonkin Word, Mend: a draconic syllable and a warm healing chord", "a Dragonkin speaks the Word Mend", G_RACE),
    ("beast_call_ember_lynx", beast_call_ember_lynx, "Beastfolk pact beast: the Ember Lynx's yowl-growl", "a Beastfolk calls its pact beast, an Ember Lynx", G_RACE),
    ("beast_call_tar_bear", beast_call_tar_bear, "Beastfolk pact beast: the Tar Bear's deep roar", "a Beastfolk calls its pact beast, a Tar Bear", G_RACE),
    ("beast_call_snow_hare", beast_call_snow_hare, "Beastfolk pact beast: the Snow Hare's squeal and foot thump", "a Beastfolk calls its pact beast, a Snow Hare", G_RACE),
    ("beast_call_slate_wolf", beast_call_slate_wolf, "Beastfolk pact beast: the Slate Wolf's howl", "a Beastfolk calls its pact beast, a Slate Wolf", G_RACE),
    ("beast_empower", beast_empower, "The pact beast merges into its owner: a roar and a rushing whoosh", "a Beastfolk's pact beast merges into its owner", G_RACE),
    ("beast_sense", beast_sense, "A beast sense: a sharp sniff and an ear-flick shimmer", "a Beastfolk's beast sense picks something up", G_RACE),
    ("clan_sense", clan_sense, "A clan sense opens: a soft rising shimmer with a breath", "a Beastfolk's clan sense opens", G_RACE),
    ("upgrade", upgrade, "A rainbow orb upgrades an essence: a shimmering ascending arpeggio", "a rainbow orb upgrades an essence in place", G_RACE),
    # essence actives (named by the skill id)
    ("rewind", rewind, "Essence active Rewind: clockwork whirring backwards", "essence active: rewind", G_ESSENCE),
    ("flesh_burst", flesh_burst, "Essence active Flesh Burst: a wet bursting blast", "essence active: flesh_burst", G_ESSENCE),
    ("leech_strike", leech_strike, "Essence active Leech Strike: a draining slurp swell", "essence active: leech_strike", G_ESSENCE),
    ("marrow_lance", marrow_lance, "Essence active Marrow Lance: a bone lance thrust and a crack", "essence active: marrow_lance", G_ESSENCE),
    ("bone_ward", bone_ward, "Essence active Bone Ward: bones clattering into a shield", "essence active: bone_ward", G_ESSENCE),
    ("frost_fangs", frost_fangs, "Essence active Frost Fangs: an icy snapping bite", "essence active: frost_fangs", G_ESSENCE),
    ("snowveil_skill", snowveil_skill, "Essence active Snowveil: a snow-dash whoosh and a cold crackle", "essence active: snowveil_skill", G_ESSENCE),
    ("frenzy", frenzy, "Essence active Frenzy: a raging roar over a racing heartbeat", "essence active: frenzy", G_ESSENCE),
    ("knit_flesh", knit_flesh, "Essence active Knit Flesh: wet, warm knitting", "essence active: knit_flesh", G_ESSENCE),
    ("skewer_shot", skewer_shot, "Essence active Skewer Shot: a heavy bolt whipping through flesh", "essence active: skewer_shot", G_ESSENCE),
    ("scree_burst", scree_burst, "Essence active Scree Burst: a burst of rock and rattling scree", "essence active: scree_burst", G_ESSENCE),
    ("weak_point", weak_point, "Essence active Weak Point: a sharp marking ping and a whisper of steel", "essence active: weak_point", G_ESSENCE),
    ("rooted_stance", rooted_stance, "Essence active Rooted Stance: a stamp, stone grinding, a settling thud", "essence active: rooted_stance", G_ESSENCE),
    ("blood_mark", blood_mark, "Essence active Blood Mark: a wet sigil sting", "essence active: blood_mark", G_ESSENCE),
    ("red_thirst", red_thirst, "Essence active Red Thirst: a low heartbeat swelling with a hungry breath", "essence active: red_thirst", G_ESSENCE),
    ("borrowed_blood", borrowed_blood, "Essence active Borrowed Blood: a reversed hiss and a pull", "essence active: borrowed_blood", G_ESSENCE),
]


def main(argv: list[str] | None = None) -> None:
    names = set(argv or [])
    done = 0
    for name, fn, desc, event, group in SOUNDS:
        if names and name not in names:
            continue
        x = lead(finish(fn(R(name)), -3.5, 0.03, lufs_target=-17.0))      # -3.5: room for the codec's overshoot
        for _ in range(4):                                  # a sharp click can still overshoot: check the decoded file
            path = write_ogg(name, x, False, desc, "sfx", event, group, quality=QUALITY)
            over = to_db(np.max(np.abs(sf.read(str(path), dtype="float64")[0]))) - CEIL_DB
            if over <= 0:
                break
            x = x * db(-(over + 0.1))
        done += 1
    print(f"sfx_m4: {done} sounds")


if __name__ == "__main__":
    main(sys.argv[1:])
