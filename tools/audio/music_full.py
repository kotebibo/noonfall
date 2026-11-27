"""The rest of the score: Dunmarrow, floors 2 to 10 and B1, eight rifts, the warden and floor-lord fights,
and five stingers.

    python tools/audio/music_full.py [name ...]

Same sound world as music.py (D minor, bronze lantern-bells, bowed pads, a low horn, bass choir, frame
drums) and the same lantern motif (A F E D), re-voiced for every place: made major for the city by day,
phrygian and brazen on the Cinder Reach, mirrored into a canon in the Gilded Ruin, echoed in the Bastion.

Every loop is data: a tempo (a beat is a whole number of samples), a chord list and a stack of layers
(pads, bass, arpeggios, percussion, motif, drones, beds) composed by `build`. Everything is rendered
circularly, so each loop is seamless with no crossfade. The fight themes come in two intensities with
the same tempo, key and bar grid, so the game can crossfade the two in sync.

Loops are stereo OGG Vorbis (quality 0.3, about 45 to 90 s), normalised to -19 LUFS with a peak limiter at
-1.5 dBFS. Stingers are stereo OGG one-shots in sfx/ at -17 LUFS.
"""
from __future__ import annotations

import re
import sys

sys.dont_write_bytecode = True

import numpy as np

from dsp import (SR, add_circ, add_at, db, env_adsr, fade, hz, limiter, loop_bp, loop_conv, loop_hp, loop_lp, lufs,
                 make_ir, midi, n_of, nm, pink, brown, smooth_mod, tt, white, write_ogg)
from instruments import bell, click, pluck
from music import (Mix, bass, choir, circ_sine, crash, frame_drum, kick, master, pad, riser, shaker, snare, stab,
                   swell, taiko, tick)
from voices import R, glass, horn, metal, nbp

QUALITY = 0.85
QUALITY_OVERRIDE: dict = {}
G_CITY, G_FLOOR, G_RIFT, G_FIGHT, G_STING = "Music: city", "Music: floors", "Music: rifts", "Music: fights", "Music: stingers"

# ---- harmony ---------------------------------------------------------------------------------

_PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
_THIRD = {"": 4, "m": 3, "m7": 3, "7": 4, "M7": 4, "sus2": 2, "sus4": 5, "5": 7, "dim": 3, "m9": 3}
_SEV = {"m7": 10, "7": 10, "M7": 11, "m9": 10}


def chord(name: str) -> dict:
    m = re.match(r"([A-G][#b]?)(.*)$", name)
    root, q = m.group(1), m.group(2)
    pc = _PC[root[0]] + (1 if "#" in root else -1 if "b" in root else 0)
    b = 29 + ((pc - 29) % 12)                       # bass root between F1 and E2
    third = _THIRD[q]
    fifth = 6 if q == "dim" else 7
    top = b + 24 + _SEV[q] if q in _SEV else b + 36
    return dict(name=name, bass=b, pad=[b + 12, b + 12 + fifth, b + 24, b + 24 + third],
                arp=[b + 24, b + 24 + third, b + 24 + fifth, top])


def parse_prog(s: str, bars: int, per: int = 2):
    toks = []
    for t in s.split():
        n, _, ln = t.partition(":")
        toks.append((n, int(ln) if ln else per))
    segs, bar, i = [], 0, 0
    while bar < bars:
        n, ln = toks[i % len(toks)]
        ln = min(ln, bars - bar)
        segs.append((bar, ln, chord(n)))
        bar += ln
        i += 1
    return segs


# ---- timbres ---------------------------------------------------------------------------------

_TONES: dict = {}


def tone(kind: str, f: float, ln: float) -> np.ndarray:
    key = (kind, round(f, 1), round(ln, 2))
    if key in _TONES:
        return _TONES[key]
    r = R(f"tone_{kind}_{round(f, 1)}_{round(ln, 2)}")
    if kind == "pluck":
        x = pluck(f, ln, r, 0.45, 0.8, 14)
    elif kind == "harp":
        x = pluck(f, ln, r, 0.9, 0.85, 16)
    elif kind == "pizz":
        x = pluck(f, ln, r, 0.12, 0.6, 10)
    elif kind == "harpsi":
        x = pluck(f, ln, r, 0.22, 1.0, 22)
        x[:n_of(0.004)] += 0.6 * click(r, 2800, 3, 0.002, 0.004)
    elif kind == "glass":
        x = glass(f, ln, r, max(0.25, ln * 0.4), 1.0)
    elif kind == "box":
        m = n_of(ln)
        t = tt(m)
        x = (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 3.97 * t) + 0.12 * np.sin(2 * np.pi * f * 7.9 * t)
             * np.exp(-t / 0.08)) * np.exp(-t / max(0.2, ln * 0.3)) * np.minimum(t / 0.0015, 1)
    elif kind == "bell":
        x = bell(f, ln, r, 0.9, max(0.5, ln / 3))
    elif kind == "metal":
        x = metal(f, ln, r, max(0.3, ln / 4), 1.0)
    else:
        raise KeyError(kind)
    x = x / (np.max(np.abs(x)) + 1e-12)
    _TONES[key] = x
    return x


def organ(f, dur, r, att=0.5, rel=1.2):
    m = n_of(dur + rel)
    t = tt(m)
    x = sum(a * np.sin(2 * np.pi * (f * k * t + r.random())) for k, a in ((1, 1.0), (2, 0.7), (3, 0.5), (4, 0.32), (6, 0.18), (8, 0.08)))
    x = x * (1 + 0.07 * np.sin(2 * np.pi * (5.3 * t + r.random())))
    return x * env_adsr(m, att, 1.0, 0.9, rel * 0.5, dur) * 0.35


def shimmer(f, dur, r, att=2.0, rel=3.2):
    m = n_of(dur + rel)
    t = tt(m)
    x = np.zeros(m)
    for c, rate in ((0.9965, 0.13), (1.0, 0.09), (1.0042, 0.17), (2.0, 0.11), (2.006, 0.07)):
        x += np.sin(2 * np.pi * (f * c * t + r.random())) * (0.6 + 0.4 * np.sin(2 * np.pi * (rate * t + r.random())))
    return x * env_adsr(m, att, 1.0, 0.85, rel * 0.5, dur) * 0.3


_PERC: dict = {}


def perc_voice(kind: str, i: int) -> np.ndarray:
    key = (kind, i % 4)
    if key in _PERC:
        return _PERC[key]
    r = R(f"perc_{kind}_{i % 4}")
    if kind == "frame":
        x = frame_drum(r, 1.0 - 0.07 * (i % 4))
    elif kind == "taiko":
        x = taiko(r, 1.0)
    elif kind == "kick":
        x = kick(r)
    elif kind == "snare":
        x = snare(r)
    elif kind == "tick":
        x = tick(r, 3600 + 350 * (i % 4))
    elif kind == "shaker":
        x = shaker(r)
    elif kind == "anvil":
        f = (420, 505, 380, 560)[i % 4]
        x = metal(f, 0.9, r, 0.22, 1.0)
        x = x / (np.max(np.abs(x)) + 1e-9)
        x[:n_of(0.01)] += 0.8 * click(r, 2600, 3, 0.003, 0.01)
    elif kind == "gong":
        x = metal(110, 3.5, r, 0.9, 0.8)
        x = x / (np.max(np.abs(x)) + 1e-9)
    elif kind == "clock":
        x = click(r, 2200 + 250 * (i % 4), 9, 0.004, 0.02)
    else:
        raise KeyError(kind)
    _PERC[key] = x
    return x


# ---- composer --------------------------------------------------------------------------------

class Ctx:
    def __init__(self, name: str, bpm: int, bars: int, prog: str, per: int, intensity: int):
        self.name, self.bpm, self.bars, self.i = name, bpm, bars, intensity
        self.BEAT = SR * 60 // bpm
        assert self.BEAT * bpm == SR * 60, f"{name}: {bpm} BPM gives a fractional beat"
        self.N = self.BEAT * 4 * bars
        self.mx = Mix(self.N)
        self.r = R("music_" + name)
        self.segs = parse_prog(prog, bars, per)
        self.bar_chord = {}
        for s, ln, ch in self.segs:
            for b in range(s, s + ln):
                self.bar_chord[b] = ch

    def at(self, beats: float) -> int:
        return int(round(beats * self.BEAT))

    def sec(self, beats: float) -> float:
        return beats * 60.0 / self.bpm


def _rng_bars(c: Ctx, L: dict):
    b0, b1 = L.get("b", (0, c.bars))
    return b0, b1


def _echo(c: Ctx, L: dict, sig, start, pan, gain, send):
    c.mx.add(sig, start, pan, gain, send)
    e = L.get("echo")
    if e:
        d, fb, taps = e
        for k in range(1, taps + 1):
            c.mx.add(sig, start + int(k * d * c.BEAT), -pan if pan else (0.3 if k % 2 else -0.3), gain * fb ** k, send)


def L_pad(c: Ctx, L):
    b0, b1 = _rng_bars(c, L)
    mode, n, oc = L.get("mode", "saw"), L.get("n", 4), L.get("oct", 0)
    lvl, send = L.get("lvl", 0.15), L.get("send", 0.5)
    for s, ln, ch in c.segs:
        if not (b0 <= s < b1):
            continue
        dur = c.sec(min(ln, b1 - s) * 4)
        for j in range(n):
            f = midi(ch["pad"][j % 4] + oc + (12 if j >= 4 else 0))
            pan = -0.6 + 1.2 * j / max(n - 1, 1)
            if mode == "saw":
                x = pad(f, dur, c.r, L.get("lpf", 900) + 90 * j, L.get("att", 1.6), L.get("rel", 2.6))
            elif mode == "choir":
                x = choir(f, dur, c.r, L.get("vowel", "o"), L.get("att", 1.0), L.get("rel", 1.6))
            elif mode == "organ":
                x = organ(f, dur, c.r, L.get("att", 0.5), L.get("rel", 1.2))
            elif mode == "shimmer":
                x = shimmer(f, dur, c.r, L.get("att", 2.0), L.get("rel", 3.2))
            else:
                raise KeyError(mode)
            c.mx.add(x, c.at(s * 4), pan, lvl, send)


def L_bass(c: Ctx, L):
    b0, b1 = _rng_bars(c, L)
    lvl, lpf = L.get("lvl", 0.4), L.get("lpf", 300)
    for bar in range(b0, b1):
        ch = c.bar_chord[bar]
        for bt, ln, g, om in L["pat"]:
            x = bass(midi(ch["bass"]) * om, c.sec(ln), c.r, lpf, L.get("rel", 0.2))
            c.mx.add(x, c.at(bar * 4 + bt), 0, lvl * g, L.get("send", 0.0))


def L_arp(c: Ctx, L):
    b0, b1 = _rng_bars(c, L)
    step, pat, timbre = L.get("step", 0.5), L["pat"], L.get("timbre", "pluck")
    spb = int(round(4 / step))
    lvl, ring, send = L.get("lvl", 0.13), L.get("ring", 1.0), L.get("send", 0.5)
    acc = L.get("acc")
    for bar in range(b0, b1):
        ch = c.bar_chord[bar]
        for s in range(spb):
            k = (bar * spb + s) if L.get("global") else s
            idx = pat[k % len(pat)]
            if idx is None:
                continue
            m = ch["arp"][idx % 4] + 12 * (idx // 4) + L.get("oct", 0)
            a = acc[s % len(acc)] if acc else (1.0 if s % 4 == 0 else 0.7)
            x = tone(timbre, midi(m), ring)
            pan = L.get("pan", 0.45) * (1 if s % 2 else -1)
            _echo(c, L, x, c.at(bar * 4 + s * step), pan, lvl * a, send)


def L_perc(c: Ctx, L):
    b0, b1 = _rng_bars(c, L)
    mod = L.get("mod")
    for bar in range(b0, b1):
        if mod and (bar % mod[0]) not in mod[1]:
            continue
        for j, (bt, g) in enumerate(L["pat"]):
            x = perc_voice(L["kind"], bar * 7 + j)
            c.mx.add(x, c.at(bar * 4 + bt), L.get("pan", 0.0) * (1 if j % 2 else -1), L.get("lvl", 0.3) * g, L.get("send", 0.3))


def L_motif(c: Ctx, L):
    notes = L["notes"]
    stretch, tr = L.get("stretch", 1.0), L.get("tr", 0)
    top = max(b for b, _, _ in notes)
    for bar in L["at"]:
        for b, name, ring in notes:
            bt = (top - b) if L.get("rev") else b
            f = midi(nm(name) + tr)
            x = tone(L.get("timbre", "bell"), f, ring)
            _echo(c, L, x, c.at(bar * 4 + bt * stretch), L.get("pan", 0.35) * (1 if int(bt * 2) % 2 else -1),
                  L.get("lvl", 0.3), L.get("send", 0.7))


def L_ev(c: Ctx, L):
    """Explicit events: (bar, beat, note, ring, gain, pan)."""
    for bar, bt, name, ring, g, pan in L["items"]:
        x = tone(L.get("timbre", "bell"), hz(name), ring)
        _echo(c, L, x, c.at(bar * 4 + bt), pan, L.get("lvl", 0.3) * g, L.get("send", 0.7))


def L_horn(c: Ctx, L):
    for bar, name, ln in L["items"]:
        x = horn(hz(name), c.sec(ln * 4), c.r, L.get("att", 0.7), L.get("rel", 1.2), L.get("lpf", 700), 0.0)
        c.mx.add(x, c.at(bar * 4), 0, L.get("lvl", 0.3), L.get("send", 0.5))


def L_choir(c: Ctx, L):
    for bar, name, ln in L["items"]:
        x = choir(hz(name), c.sec(ln * 4), c.r, L.get("vowel", "o"), L.get("att", 1.2), L.get("rel", 1.8))
        c.mx.add(x, c.at(bar * 4), L.get("pan", 0.0), L.get("lvl", 0.2), 0.6)


def L_swell(c: Ctx, L):
    for bar, ln in L["items"]:
        c.mx.add(swell(c.r, c.sec(ln * 4), L.get("lo", 250), L.get("hi", 1800), L.get("peak", 0.75)),
                 c.at(bar * 4), 0, L.get("lvl", 0.14), 0.5)


def L_riser(c: Ctx, L):
    for bar, ln in L["items"]:
        c.mx.add(riser(c.r, c.sec(ln * 4), L.get("lo", 300), L.get("hi", 7000)), c.at(bar * 4), 0, L.get("lvl", 0.3), 0.3)


def L_crash(c: Ctx, L):
    for bar in L["at"]:
        c.mx.add(crash(c.r, L.get("dur", 3.0)), c.at(bar * 4), 0, L.get("lvl", 0.4), 0.5)


def L_rain(c: Ctx, L):
    b0, b1 = _rng_bars(c, L)
    r = R(f"rain_{c.name}_{L.get('seed', 0)}")
    notes = [hz(n) for n in L["notes"]]
    for _ in range(L.get("n", 20)):
        pos = int(r.uniform(b0 * 4 * c.BEAT, b1 * 4 * c.BEAT))
        x = tone(L.get("timbre", "glass"), notes[int(r.integers(len(notes)))], L.get("ring", 1.2))
        c.mx.add(x, pos, r.uniform(-0.8, 0.8), L.get("lvl", 0.08) * (0.4 + 0.6 * r.random()), L.get("send", 0.8))


def L_pops(c: Ctx, L):
    r = R(f"pops_{c.name}")
    b0, b1 = _rng_bars(c, L)
    for _ in range(L.get("n", 60)):
        pos = int(r.uniform(b0 * 4 * c.BEAT, b1 * 4 * c.BEAT))
        f = np.exp(r.uniform(np.log(L.get("flo", 900)), np.log(L.get("fhi", 5200))))
        c.mx.add(click(r, f, r.uniform(5, 16), r.uniform(0.002, 0.008), 0.04), pos, r.uniform(-0.7, 0.7),
                 L.get("lvl", 0.07) * (r.random() ** 2 + 0.1), 0.3)


def L_bed(c: Ctx, L):
    r = c.r
    f = pink if L.get("noise", "pink") == "pink" else brown
    x = loop_bp(f(c.N, r), L.get("lo", 150), L.get("hi", 900), 2)
    lf = L.get("lfo", (0.03, 0.1))
    x = x * (0.55 + 0.45 * smooth_mod(c.N, r, *lf))
    c.mx.add(x, 0, 0, L.get("lvl", 0.05))


def L_drone(c: Ctx, L):
    r = c.r
    x = np.zeros(c.N)
    for i, (name, w) in enumerate(L["notes"]):
        x += w * circ_sine(hz(name) + L.get("detune", 0.0) * (i % 2), c.N, 0.17 * i)
    x *= 0.6 + 0.4 * smooth_mod(c.N, r, 0.02, 0.1)
    if L.get("grit", 0):
        x += L["grit"] * loop_bp(white(c.N, r), 50, 230, 2) * 0.3
    c.mx.add(x, 0, 0, L.get("lvl", 0.5))


KINDS = {"pad": L_pad, "bass": L_bass, "arp": L_arp, "perc": L_perc, "motif": L_motif, "ev": L_ev, "horn": L_horn,
         "choir": L_choir, "swell": L_swell, "riser": L_riser, "crash": L_crash, "rain": L_rain, "pops": L_pops,
         "bed": L_bed, "drone": L_drone}


def build(name: str, bpm: int, bars: int, prog: str, layers: list, per: int = 2, wet: float = 0.35,
          decays=(3.2, 2.7, 1.9, 1.0), secs: float = 3.6, intensity: int = 1, shift: float = 0.0) -> np.ndarray:
    c = Ctx(name, bpm, bars, prog, per, intensity)
    for L in layers:
        if L.get("i", 1) > intensity:
            continue
        if L.get("only") and L["only"] != intensity:
            continue
        KINDS[L["k"]](c, L)
    st = master(c.mx.render(wet, decays, secs))
    # `shift` (in beats) rolls the loop so that a downbeat onset does not sit exactly on the file's seam
    return np.roll(st, int(round(shift * c.BEAT)), axis=0) if shift else st


# ---- shorthand -------------------------------------------------------------------------------

def lant(names=("A4", "F5", "E5", "D5"), off=(0, 1.5, 2.5, 3.5), ring=3.0):
    return [(o, n, ring) for o, n in zip(off, names)]


LANT_MIN = lant()
LANT_MAJ = lant(("A4", "F#5", "E5", "D5"))
LANT_PHR = lant(("A4", "F5", "Eb5", "D5"))
LANT_UP = lant(("D5", "E5", "F#5", "A5"), (0, 1, 2, 3.5))
LANT_LOW = lant(("A3", "F4", "E4", "D4"), ring=4.0)
LANT_HI = lant(("A5", "F5", "E5", "D5"), ring=2.5)

STEADY8 = [(i * 0.5, 1.0 if i % 4 == 0 else 0.6) for i in range(8)]
STEADY16 = [(i * 0.25, 1.0 if i % 4 == 0 else 0.5 if i % 2 == 0 else 0.3) for i in range(16)]


# ---- the pieces ------------------------------------------------------------------------------

PIECES: list = []     # (name, fn, desc, event, group)


def piece(name, bpm, bars, prog, layers, desc, event, group, intensity=1, **kw):
    seed = re.sub(r"_[ab]$", "", name)               # a fight's two intensities share one seed
    PIECES.append((name, (lambda: build(seed, bpm, bars, prog, layers, intensity=intensity, **kw)), desc, event, group))


# Dunmarrow by day: D dorian, dulcimer and shaker, the motif made major, a murmur of market
piece("music_dunmarrow_day", 90, 24, "Dm G Am Dm F C G A Dm G Bb A", [
    dict(k="pad", lvl=0.14, lpf=1500, att=0.8, send=0.4),
    dict(k="bass", pat=[(0, 1.5, 1.0, 1), (2, 0.75, 0.7, 1), (3, 0.5, 0.6, 2)], lvl=0.4, lpf=300, b=(2, 24)),
    dict(k="arp", pat=[0, 1, 2, 1, 3, 2, 1, 2], lvl=0.13, b=(2, 24), ring=1.0),
    dict(k="perc", kind="frame", pat=[(0, 1), (1.5, 0.5), (2, 0.8), (3.5, 0.5)], lvl=0.34, b=(4, 24)),
    dict(k="perc", kind="shaker", pat=STEADY8, lvl=0.08, b=(8, 24), pan=0.4),
    dict(k="perc", kind="tick", pat=[(1, 1), (3, 1)], lvl=0.05, pan=0.5),
    dict(k="motif", notes=LANT_MAJ, at=[4, 12, 20], lvl=0.3, timbre="bell"),
    dict(k="motif", notes=LANT_MAJ, at=[8, 16], lvl=0.14, timbre="pluck", tr=12, pan=0.5),
    dict(k="rain", n=14, notes=["D5", "E5", "F#5", "A5", "B5"], timbre="bell", ring=1.4, lvl=0.07, b=(0, 24)),
    dict(k="bed", lo=350, hi=1600, lvl=0.045, lfo=(0.1, 0.5)),
], "Dunmarrow by day: D dorian, a dulcimer ostinato, frame drum and shaker under a market murmur, the lantern motif in a major colour",
    "city scene by day (before the Bell's eve), stop on descent", G_CITY, wet=0.3)

# Bell-eve: the long toll, a choir, a clock that is almost silent
piece("music_dunmarrow_eve", 60, 16, "Dm Bb Gm A Dm F Gm A", [
    dict(k="drone", notes=[("D2", 0.55), ("A2", 0.35), ("D3", 0.1)], lvl=0.5, grit=1),
    dict(k="pad", lvl=0.15, lpf=700, att=2.0, send=0.6),
    dict(k="pad", mode="choir", lvl=0.17, b=(4, 16), n=3),
    dict(k="bass", pat=[(0, 4, 1.0, 1)], lvl=0.45, lpf=240, rel=0.5),
    dict(k="ev", items=[(0, 0, "D3", 7.0, 1.0, 0), (8, 0, "D3", 7.0, 1.0, 0), (4, 0, "A3", 6.0, 0.55, 0.2), (12, 0, "A3", 6.0, 0.55, -0.2)], lvl=0.5),
    dict(k="perc", kind="frame", pat=[(0, 0.8), (0.75, 0.5)], lvl=0.3, b=(8, 16), mod=(2, (0,))),
    dict(k="perc", kind="clock", pat=[(0, 0.6), (1, 0.4), (2, 0.4), (3, 0.4)], lvl=0.05, pan=0.3),
    dict(k="motif", notes=LANT_MIN, at=[2, 6, 10, 14], stretch=1.5, lvl=0.3),
    dict(k="horn", items=[(12, "A2", 3)], lvl=0.3),
    dict(k="bed", lo=300, hi=1500, lvl=0.05),
], "Dunmarrow on the eve of the Bell: a slow D minor toll with a bass choir, a quiet clock and the motif in long bronze",
    "city scene in the last minutes before the Bell rings (crossfade from music_dunmarrow_day)", G_CITY, wet=0.4)

# Floor 2, the False Sky: a roof of stars, a tom that stalks
piece("music_floor2_false_sky", 72, 20, "Dm Bb Gm Dm A Dm F C Gm A", [
    dict(k="drone", notes=[("D2", 0.6), ("A2", 0.3)], lvl=0.4),
    dict(k="pad", mode="shimmer", oct=12, lvl=0.14, n=4),
    dict(k="pad", lvl=0.12, lpf=600, att=3.0, send=0.6),
    dict(k="rain", n=70, notes=["D5", "F5", "A5", "C6", "D6", "F6"], timbre="glass", ring=1.2, lvl=0.07),
    dict(k="arp", pat=[3, None, 2, None, 1, None, 2, None], step=1.0, timbre="box", lvl=0.13, b=(4, 20), ring=1.6, echo=(0.75, 0.45, 3)),
    dict(k="perc", kind="frame", pat=[(0, 0.7), (2.5, 0.4)], lvl=0.25, b=(10, 20)),
    dict(k="perc", kind="tick", pat=[(1.5, 0.5), (3.5, 0.5)], lvl=0.05, b=(10, 20), pan=0.5),
    dict(k="motif", notes=LANT_MIN, at=[0, 8, 16], stretch=2, timbre="glass", lvl=0.28, tr=12),
    dict(k="swell", items=[(6, 4)], lo=300, hi=2000, lvl=0.1),
    dict(k="horn", items=[(14, "D2", 4)], lvl=0.28),
], "Floor 2, the False Sky: a roof of glittering glass notes over a D drone, a music-box counterline and a soft tom that starts to stalk in the second half",
    "floor 2 run (pair with ambience_floor2)", G_FLOOR, wet=0.45)

# Floor 3, the Long Walk: footfall, hollow fifths, a lullaby for hags
piece("music_floor3_long_walk", 100, 24, "Dm C Bb C Dm Am Gm A Dm C Bb A", [
    dict(k="drone", notes=[("D2", 0.55), ("A2", 0.4)], lvl=0.4),
    dict(k="perc", kind="frame", pat=[(0, 1), (1, 0.55), (2, 0.8), (3, 0.55)], lvl=0.36),
    dict(k="bass", pat=[(0, 2, 1.0, 1), (2, 2, 0.8, 1)], lvl=0.38, lpf=260),
    dict(k="pad", lvl=0.12, lpf=1000, att=1.4),
    dict(k="pad", mode="choir", lvl=0.13, b=(8, 24), n=2),
    dict(k="arp", pat=[3, None, 2, None, 1, 2, None, None], step=1.0, timbre="pluck", lvl=0.16, b=(4, 24), ring=1.4),
    dict(k="motif", notes=LANT_MIN, at=[6, 14, 22], stretch=1.5, lvl=0.26),
    dict(k="rain", n=16, notes=["G5", "A5", "D6", "F5"], timbre="glass", ring=0.9, lvl=0.06),
    dict(k="bed", lo=120, hi=800, lvl=0.05),
], "Floor 3, the Long Walk: a steady footfall on frame drum, bare fifths, a plucked hag's lullaby and a ghost choir after bar 8",
    "floor 3 run (pair with ambience_floor3)", G_FLOOR, wet=0.35)

# Floor 4, the Stair: a climb, every two bars a step higher
piece("music_floor4_stair", 120, 24, "Dm Dm Eb F Gm F Gm A Bb A Bb C", [
    dict(k="arp", pat=[0, 1, 2, 3, 4, 5, 6, 7], lvl=0.13, ring=0.5, acc=[1, 0.6, 0.7, 0.6, 0.9, 0.6, 0.7, 0.6]),
    dict(k="bass", pat=[(i * 0.5, 0.45, 1.0 if i % 4 == 0 else 0.6, 1) for i in range(8)], lvl=0.36, lpf=300, rel=0.08, b=(4, 24)),
    dict(k="pad", lvl=0.14, lpf=1600, att=0.8),
    dict(k="perc", kind="taiko", pat=[(0, 1), (2, 0.7)], lvl=0.5, b=(8, 24)),
    dict(k="perc", kind="shaker", pat=STEADY8, lvl=0.07, b=(12, 24), pan=0.4),
    dict(k="perc", kind="snare", pat=[(1, 0.5), (3, 0.5)], lvl=0.3, b=(16, 24)),
    dict(k="motif", notes=LANT_UP, at=[4, 10, 16, 22], lvl=0.3, timbre="bell"),
    dict(k="ev", items=[(8, 0, "G4", 4.0, 0.7, 0.3), (16, 0, "A4", 4.0, 0.7, -0.3)], lvl=0.3),
    dict(k="riser", items=[(6, 2), (14, 2), (22, 2)], lvl=0.25),
    dict(k="horn", items=[(12, "D3", 4)], lvl=0.3, lpf=1200),
], "Floor 4, the Stair: an ostinato that climbs a chord step every two bars, taiko and a snare entering as the tower rises, bells at the landings",
    "floor 4 run (pair with ambience_floor4)", G_FLOOR, wet=0.25, secs=2.6)

# Floor 5, the Cinder Reach: brass, anvil, lava rumble, phrygian
piece("music_floor5_cinder_reach", 90, 28, "Dm Eb Dm Cm Bb Eb A Dm Dm Eb Gm A Bb A", [
    dict(k="drone", notes=[("D2", 0.5), ("A2", 0.3), ("Eb3", 0.12)], lvl=0.5, grit=1),
    dict(k="bed", noise="brown", lo=40, hi=220, lvl=0.1),
    dict(k="pad", lvl=0.16, lpf=900, att=1.2),
    dict(k="horn", items=[(4, "D3", 4), (12, "Eb3", 4), (20, "G2", 4)], lvl=0.34, lpf=900),
    dict(k="perc", kind="taiko", pat=[(0, 1), (1.5, 0.6), (2, 0.8)], lvl=0.5, b=(4, 28)),
    dict(k="perc", kind="anvil", pat=[(1, 0.5), (3, 0.5)], lvl=0.14, b=(12, 28), pan=0.3),
    dict(k="arp", pat=[0, None, 1, None, 2, None, 1, None], lvl=0.12, b=(8, 28)),
    dict(k="motif", notes=LANT_PHR, at=[8, 16, 24], lvl=0.3),
    dict(k="pops", n=90, lvl=0.07, flo=900, fhi=5200),
], "Floor 5, the Cinder Reach: D phrygian under a burning sky, low brass, anvil strikes, a lava rumble and ember pops",
    "floor 5 run (pair with ambience_floor5)", G_FLOOR, wet=0.33)

# Floor 6, the Saltdeep: a 12/8 rocking arpeggio, waves, a buoy bell
piece("music_floor6_saltdeep", 72, 20, "Dm Bb Gm A Dm F Gm A Bb A", [
    dict(k="arp", pat=[0, 1, 2, 1, 3, 2, 1, 2, 0, 1, 2, 1], step=1 / 3, lvl=0.12, ring=1.4, timbre="harp", acc=[1.0, 0.55, 0.6] * 4),
    dict(k="bass", pat=[(0, 3, 1.0, 1)], lvl=0.38, lpf=260, rel=0.3),
    dict(k="pad", lvl=0.14, lpf=900, att=1.5),
    dict(k="pad", mode="choir", lvl=0.15, b=(4, 20), n=3),
    dict(k="swell", items=[(i, 2) for i in range(0, 20, 2)], lo=200, hi=1800, lvl=0.1, peak=0.5),
    dict(k="perc", kind="frame", pat=[(0, 0.8), (2, 0.5), (3, 0.5)], lvl=0.3, b=(8, 20)),
    dict(k="ev", items=[(b, 1, "F4", 4.5, 0.7, 0.5) for b in (3, 7, 11, 15, 19)], lvl=0.3),
    dict(k="motif", notes=LANT_MIN, at=[6, 14], stretch=1.5, lvl=0.28),
    dict(k="horn", items=[(10, "D2", 2)], lvl=0.3),
    dict(k="bed", noise="brown", lo=60, hi=500, lvl=0.07),
], "Floor 6, the Saltdeep: a rocking 12/8 harp line, slow waves, a buoy bell and a ship's horn across the water",
    "floor 6 run, at sea and on the islands (pair with ambience_floor6)", G_FLOOR, wet=0.4)

# Floor 7, the Blackshelf: no light; sub drone, cold detuned glass, clanks in the dark
piece("music_floor7_blackshelf", 60, 16, "Dm Eb Dm Cm Dm Eb Gm A", [
    dict(k="drone", notes=[("D2", 0.5), ("D1", 0.4), ("A2", 0.2)], lvl=0.55, grit=1),
    dict(k="pad", lvl=0.12, lpf=500, att=3.0, send=0.7),
    dict(k="pad", mode="shimmer", oct=12, lvl=0.09, b=(4, 16)),
    dict(k="rain", n=11, notes=["D3", "A3", "F4", "Eb4"], timbre="metal", ring=3.0, lvl=0.1),
    dict(k="perc", kind="clock", pat=[(0, 0.5), (0.75, 0.3), (1.5, 0.4), (2.25, 0.3)], lvl=0.05, pan=0.5),
    dict(k="perc", kind="frame", pat=[(0, 0.7)], lvl=0.3, b=(8, 16), mod=(2, (0,))),
    dict(k="ev", items=[(0, 0, "D2", 8.0, 1.0, 0), (8, 0, "D2", 8.0, 1.0, 0)], timbre="metal", lvl=0.4),
    dict(k="motif", notes=lant(("A3", "F4", "Eb4", "D4"), ring=4), at=[4, 12], stretch=2, timbre="metal", lvl=0.3),
    dict(k="bed", noise="brown", lo=50, hi=250, lvl=0.1),
    dict(k="bed", lo=2500, hi=9000, lvl=0.012, lfo=(0.05, 0.1)),    # a faint hiss floor, so the codec's noise matches across the seam
], "Floor 7, the Blackshelf: a sub drone and cold detuned glass in total dark, metal clanks far off and a slow toll",
    "floor 7 run (pair with ambience_floor7)", G_FLOOR, wet=0.5, decays=(4.0, 3.4, 2.4, 1.3), secs=4.4, shift=0.25)

# Floor 8, First Light: a dawn that never finishes; the motif turns to D major
piece("music_floor8_first_light", 63, 16, "D A Bm G D A G A", [
    dict(k="pad", lvl=0.16, lpf=1800, att=2.0, send=0.5),
    dict(k="pad", mode="choir", vowel="a", lvl=0.17, b=(4, 16), n=3, att=1.5),
    dict(k="bass", pat=[(0, 4, 1.0, 1)], lvl=0.4, lpf=260, rel=0.4),
    dict(k="arp", pat=[0, 1, 2, 3, 2, 1, 2, 3], lvl=0.13, b=(2, 16), timbre="harp", ring=1.6),
    dict(k="motif", notes=LANT_UP, at=[2, 6, 10, 14], lvl=0.3),
    dict(k="motif", notes=LANT_UP, at=[4, 12], lvl=0.15, tr=12, timbre="glass"),
    dict(k="perc", kind="frame", pat=[(0, 0.7), (2, 0.4)], lvl=0.22, b=(8, 16)),
    dict(k="perc", kind="shaker", pat=[(3, 0.5)], lvl=0.06, b=(8, 16), pan=0.4),
    dict(k="swell", items=[(0, 8), (8, 8)], lo=800, hi=5000, lvl=0.1, peak=0.8),
    dict(k="rain", n=18, notes=["D5", "E5", "F#5", "A5", "B5", "D6"], timbre="glass", lvl=0.06),
], "Floor 8, First Light: the lantern motif turned to D major over a long dawn swell, harp, choir on 'ah' and a soft heartbeat",
    "floor 8 run (pair with ambience_floor8)", G_FLOOR, wet=0.4)

# Floor 9, the Star Cairns: an elegy; the motif echoes and runs backwards
piece("music_floor9_star_cairns", 54, 12, "Dm Bb Gm A", [
    dict(k="drone", notes=[("D2", 0.5), ("A2", 0.3)], lvl=0.4),
    dict(k="pad", mode="shimmer", oct=12, lvl=0.12, n=4),
    dict(k="pad", lvl=0.1, lpf=600, att=4.0, send=0.6),
    dict(k="pad", mode="choir", lvl=0.14, b=(3, 12), n=3, att=2.0),
    dict(k="motif", notes=LANT_MIN, at=[0, 6], stretch=2, lvl=0.3, echo=(2, 0.5, 4), ring=5),
    dict(k="motif", notes=LANT_MIN, at=[3, 9], stretch=2, lvl=0.26, echo=(2, 0.5, 4), rev=True, timbre="glass", tr=12),
    dict(k="ev", items=[(0, 0, "D3", 7.0, 1.0, 0), (6, 0, "D3", 7.0, 0.8, 0)], lvl=0.3),
    dict(k="perc", kind="frame", pat=[(0, 0.5)], lvl=0.22, b=(6, 12)),
    dict(k="rain", n=24, notes=["D5", "F5", "A5", "C6", "E6"], timbre="glass", ring=2.0, lvl=0.07),
], "Floor 9, the Star Cairns: an elegy for the golden era, the lantern motif echoing and once played backwards over shimmering glass",
    "floor 9 run (pair with ambience_floor9)", G_FLOOR, wet=0.5, decays=(4.0, 3.4, 2.4, 1.3), secs=4.4)

# Floor 10, the Last Door: one huge drone, six keys tolling, a pulse
piece("music_floor10_last_door", 45, 16, "Dm:4 Bb:4 Gm:4 A:4", [
    dict(k="drone", notes=[("D2", 0.5), ("A2", 0.35), ("D3", 0.2), ("F3", 0.1)], lvl=0.55, grit=1),
    dict(k="pad", lvl=0.14, lpf=500, att=6.0, rel=4.0, send=0.7),
    dict(k="pad", mode="choir", lvl=0.2, n=3, att=4.0, rel=3.0),
    dict(k="ev", items=[(2 + 2 * i, 0, nme, 6.0, 1.0, -0.7 + 0.28 * i)
                        for i, nme in enumerate(["D3", "F3", "A3", "C4", "E4", "G4"])], lvl=0.3),
    dict(k="ev", items=[(14, 0, n_, 8.0, 0.7, p_) for n_, p_ in (("D4", -0.4), ("A4", 0.0), ("F5", 0.4))], lvl=0.3, timbre="glass"),
    dict(k="perc", kind="frame", pat=[(0, 0.8), (1, 0.45)], lvl=0.34, mod=(2, (0,))),
    dict(k="horn", items=[(8, "D2", 6)], lvl=0.28),
    dict(k="swell", items=[(10, 6)], lo=200, hi=2400, lvl=0.1),
    dict(k="bed", lo=100, hi=700, lvl=0.05),
], "Floor 10, the Last Door: a vast D drone and a bass choir, six bronze keys toll one by one, a slow heartbeat",
    "floor 10 threshold and the encounter beyond it (pair with ambience_floor10)", G_FLOOR, wet=0.5, decays=(4.2, 3.6, 2.6, 1.4), secs=4.6)

# Floor B1, the Undercroft: an archive; harpsichord, music box, a clock, whispers
piece("music_floorb1_undercroft", 80, 20, "Dm Gm A Dm Bb Gm A Dm Gm A", [
    dict(k="arp", pat=[0, 2, 1, 3, 2, 1, 3, 2], lvl=0.15, timbre="harpsi", ring=0.8),
    dict(k="arp", pat=[None, 7, None, 6, None, 5, None, 6], step=1.0, lvl=0.1, timbre="box", ring=1.4, b=(4, 20)),
    dict(k="bass", pat=[(0, 1, 1.0, 1), (2, 1, 0.7, 1)], lvl=0.34, lpf=280, rel=0.12),
    dict(k="pad", lvl=0.1, lpf=700, att=2.0),
    dict(k="pad", mode="choir", vowel="a", lvl=0.1, b=(8, 20), n=2, att=2.0),
    dict(k="perc", kind="clock", pat=STEADY16, lvl=0.035, b=(4, 20), pan=0.5),
    dict(k="motif", notes=LANT_MIN, at=[2, 10, 18], lvl=0.26),
    dict(k="rain", n=20, notes=["D5", "F5", "A5", "C6"], timbre="pizz", ring=0.5, lvl=0.07),
    dict(k="bed", lo=250, hi=1200, lvl=0.035),
], "Floor B1, the Undercroft: a baroque harpsichord line with a music-box counter-voice over a nearly silent clock and whispered choir",
    "floor B1 run (pair with ambience_floorb1)", G_FLOOR, wet=0.3)

# ---- rifts -----------------------------------------------------------------------------------

piece("music_rift_bastion_of_echoes", 84, 20, "Dm Bb Gm A Dm F Gm A Dm Bb", [
    dict(k="arp", pat=[0, 2, 1, 3, 2, 1, 3, 2], lvl=0.12, echo=(0.75, 0.5, 4), ring=0.9),
    dict(k="motif", notes=LANT_MIN, at=[2, 6, 10, 14, 18], lvl=0.28, echo=(1.5, 0.55, 5)),
    dict(k="pad", lvl=0.14, lpf=1000),
    dict(k="bass", pat=[(0, 4, 1.0, 1)], lvl=0.36, lpf=260, rel=0.3),
    dict(k="perc", kind="frame", pat=[(0, 0.8), (2, 0.5)], lvl=0.3, b=(8, 20)),
    dict(k="perc", kind="tick", pat=[(1.5, 0.4)], lvl=0.05, b=(4, 20), pan=0.6),
    dict(k="bed", lo=400, hi=1200, lvl=0.04),
], "Bastion of Echoes: every note answers itself; a dotted-eighth echo on the arpeggio and a motif that comes back five times",
    "inside the Bastion of Echoes rift (until Hael falls)", G_RIFT, wet=0.42)

piece("music_rift_sanguine_bastion", 70, 20, "Dm A Bb A Gm A Dm A Bb A", [
    dict(k="pad", mode="organ", lvl=0.2, att=0.8, rel=1.6),
    dict(k="pad", mode="choir", lvl=0.17, b=(4, 20), n=3),
    dict(k="arp", pat=[0, None, 2, None, 1, None, 3, None], lvl=0.14, timbre="harpsi", ring=0.9, b=(2, 20)),
    dict(k="bass", pat=[(0, 4, 1.0, 1)], lvl=0.45, lpf=240, rel=0.4),
    dict(k="perc", kind="taiko", pat=[(0, 1)], lvl=0.4, b=(8, 20)),
    dict(k="perc", kind="frame", pat=[(2.5, 0.4)], lvl=0.22, b=(8, 20)),
    dict(k="horn", items=[(4, "D2", 4), (12, "A1", 4)], lvl=0.3),
    dict(k="ev", items=[(0, 0, "D3", 7.0, 1.0, 0), (10, 0, "D3", 7.0, 1.0, 0)], lvl=0.4),
    dict(k="motif", notes=LANT_LOW, at=[6, 14], lvl=0.3),
], "Sanguine Bastion: a gothic organ and bass choir over a harpsichord, an A major dominant that never resolves, slow taiko",
    "inside the Sanguine Bastion rift (Ser Halrec or Duke Veyran)", G_RIFT, wet=0.45)

piece("music_rift_burning_court", 105, 28, "Dm:4 Bb:2 C:2 Gm:2 A:2 Dm:4 Eb:2 A:2 Bb:2 C:2 A:4", [
    dict(k="arp", pat=[0, 2, 3, 2, 1, 3, 2], lvl=0.13, ring=0.6, b=(4, 28), **{"global": True}),
    dict(k="bass", pat=[(i * 0.5, 0.45, 1.0 if i % 4 == 0 else 0.6, 1) for i in range(8)], lvl=0.36, lpf=320, rel=0.08, b=(4, 28)),
    dict(k="pad", lvl=0.14, lpf=1800),
    dict(k="pad", mode="choir", vowel="a", lvl=0.15, b=(12, 28), n=3),
    dict(k="horn", items=[(0, "D3", 4), (8, "Bb2", 2), (16, "D3", 4), (24, "A2", 4)], lvl=0.34, lpf=1000),
    dict(k="perc", kind="taiko", pat=[(0, 1), (1.5, 0.7), (2.5, 0.7), (3, 0.5)], lvl=0.5, b=(4, 28)),
    dict(k="perc", kind="snare", pat=[(1, 0.4), (3, 0.4)], lvl=0.28, b=(12, 28)),
    dict(k="perc", kind="shaker", pat=STEADY8, lvl=0.07, b=(8, 28), pan=0.4),
    dict(k="pops", n=100, lvl=0.07),
    dict(k="motif", notes=LANT_PHR, at=[8, 16, 24], lvl=0.3),
    dict(k="ev", items=[(26, 0.5 * i, nme, 1.6, 1.0, -0.6 + 0.2 * i)
                        for i, nme in enumerate(["D5", "E5", "F5", "G5", "A5", "Bb5", "C6"])], timbre="glass", lvl=0.18),
    dict(k="riser", items=[(22, 2)], lvl=0.25),
], "The Burning Court: a furnace of brass and taiko, a seven-note ostinato in a polymeter that only resets at the loop point, seven glass eyes opening",
    "inside the Burning Court rift (Ocul the Seven-Eyed)", G_RIFT, wet=0.3, secs=3.0)

# the canon: three voices (three parties) entering two bars apart; the third plays the tune backwards
CANON = [(0, "A4", 2.0), (1, "D5", 2.0), (2, "F5", 2.0), (3, "D5", 2.0), (4, "C5", 2.0), (5, "D5", 2.0), (6, "A4", 2.5),
         (8, "G4", 2.0), (9, "A4", 2.0), (10, "D5", 2.0), (11, "C5", 2.0), (12, "A4", 2.0), (13, "F4", 2.0), (14, "D4", 3.0)]
piece("music_rift_gilded_ruin", 75, 20, "Dm:4 Bb:4 Gm:4 Am:4 Dm:4", [
    dict(k="motif", notes=CANON, at=[0, 4, 8, 12, 16], timbre="box", lvl=0.2, pan=-0.6),
    dict(k="motif", notes=CANON, at=[2, 6, 10, 14, 18], timbre="glass", lvl=0.15, pan=0.6, tr=12),
    dict(k="motif", notes=CANON, at=[1, 9, 17], timbre="harp", lvl=0.15, pan=0.0, rev=True, tr=-12),
    dict(k="pad", mode="shimmer", oct=12, lvl=0.12),
    dict(k="pad", lvl=0.1, lpf=900, att=2.5),
    dict(k="bass", pat=[(0, 4, 1.0, 1)], lvl=0.32, lpf=260, rel=0.4),
    dict(k="rain", n=40, notes=["D6", "F6", "A6", "C7"], timbre="metal", ring=0.8, lvl=0.04),
    dict(k="perc", kind="frame", pat=[(0, 0.5)], lvl=0.2, b=(8, 20)),
    dict(k="motif", notes=LANT_MIN, at=[4, 12], lvl=0.22, timbre="bell"),
], "The Gilded Ruin: music box, glass and harp playing one tune as a canon (three parties, one palace), the third voice in retrograde, a gold shimmer on top",
    "inside the Gilded Ruin rift (The Likeness)", G_RIFT, wet=0.45, shift=0.25)

piece("music_rift_iron_barrow", 100, 24, "Dm:4 Eb:2 Dm:2 Cm:4 Bb:2 A:2 Dm:4 Eb:2 A:2", [
    dict(k="drone", notes=[("D2", 0.5), ("A2", 0.3)], detune=0.45, lvl=0.5, grit=1),
    dict(k="perc", kind="anvil", pat=[(0, 1), (2, 0.6), (3.5, 0.5)], lvl=0.34),
    dict(k="perc", kind="anvil", pat=[(1.333, 0.4), (2.667, 0.4)], lvl=0.14, b=(8, 24), pan=0.4),
    dict(k="perc", kind="taiko", pat=[(0, 0.8)], lvl=0.4, b=(4, 24)),
    dict(k="bass", pat=[(i * 0.5, 0.45, 1.0 if i % 4 == 0 else 0.6, 1) for i in range(8)], lvl=0.34, lpf=300, rel=0.08, b=(8, 24)),
    dict(k="pad", lvl=0.14, lpf=800),
    dict(k="pad", mode="choir", lvl=0.13, b=(12, 24), n=2),
    dict(k="horn", items=[(4, "D2", 4), (16, "C3", 4)], lvl=0.3),
    dict(k="motif", notes=lant(("A3", "F4", "Eb4", "D4"), ring=3), at=[6, 14, 22], timbre="metal", lvl=0.3),
    dict(k="perc", kind="tick", pat=STEADY8, lvl=0.04, b=(8, 24), pan=0.5),
], "The Iron Barrow: anvil strikes in three against four, a drone whose two sines drag against each other like a lodestone, a low horn",
    "inside the Iron Barrow rift (Ferrun the Rivet Saint)", G_RIFT, wet=0.28, secs=3.0)

piece("music_rift_pale_sanctum", 56, 16, "Dm Bb F C Dm Gm Bb A", [
    dict(k="pad", mode="choir", lvl=0.2, n=4, att=2.0, rel=2.5),
    dict(k="pad", mode="choir", vowel="a", lvl=0.12, oct=12, n=3, b=(4, 16)),
    dict(k="pad", mode="shimmer", lvl=0.1, oct=12),
    dict(k="bass", pat=[(0, 4, 1.0, 1)], lvl=0.34, lpf=250, rel=0.5),
    dict(k="motif", notes=LANT_MIN, at=[2, 6, 10, 14], stretch=1.5, lvl=0.28),
    dict(k="perc", kind="clock", pat=[(i * 0.5, 0.6) for i in range(8)], lvl=0.05, b=(8, 16), pan=0.4),
    dict(k="perc", kind="frame", pat=[(0, 0.6)], lvl=0.24, b=(8, 16)),
    dict(k="swell", items=[(6, 4), (14, 2)], lo=400, hi=3000, lvl=0.1),
    dict(k="rain", n=20, notes=["F5", "A5", "C6", "D6"], timbre="glass", ring=1.6, lvl=0.06),
], "The Pale Sanctum: a hushed high choir, a pale glass shimmer, and from bar 9 a pulse that quickens: the race is on",
    "inside the Pale Sanctum rift (The Last Vigil)", G_RIFT, wet=0.5, decays=(4.0, 3.4, 2.4, 1.3), secs=4.4)

piece("music_rift_verdigris_shaft", 80, 24, "Dm:3 Dm:3 Gm:3 Dm:3 Bb:3 A:3 Gm:3 A:3", [
    dict(k="arp", pat=[0, None, 2, 3, None, 1, None, 2], lvl=0.2, timbre="pizz", ring=0.5),
    dict(k="arp", pat=[None, None, 7, None, None, None, 6, None], lvl=0.1, timbre="metal", ring=1.0, b=(6, 24)),
    dict(k="bass", pat=[(0, 1, 1.0, 1), (1.5, 0.5, 0.6, 1)], lvl=0.34, lpf=280, rel=0.1),
    dict(k="pad", lvl=0.11, lpf=600, att=2.0),
    dict(k="perc", kind="clock", pat=[(i * 0.5, 0.7 if i % 2 else 0.4) for i in range(8)], lvl=0.05, b=(6, 24), pan=0.5),
    dict(k="perc", kind="frame", pat=[(0, 0.7), (2, 0.5)], lvl=0.26, b=(8, 24)),
    dict(k="rain", n=26, notes=["D6", "F6", "A6", "C6"], timbre="bell", ring=0.8, lvl=0.09),
    dict(k="motif", notes=LANT_MIN, at=[4, 12, 20], timbre="metal", lvl=0.24),
    dict(k="bed", noise="brown", lo=50, hi=300, lvl=0.07),
], "The Verdigris Shaft: pizzicato gnome-steps, copper pings, a minecart ratchet and drips; the light thins as the second half begins",
    "inside the Verdigris Shaft rift (The Foreman)", G_RIFT, wet=0.3)

piece("music_rift_winter_court", 50, 16, "Dm Bb Gm Bb Dm F Gm Dm", [
    dict(k="pad", mode="shimmer", oct=12, lvl=0.16, n=4),
    dict(k="pad", mode="shimmer", oct=24, lvl=0.07, n=3),
    dict(k="pad", mode="choir", vowel="a", lvl=0.15, n=3, att=2.5, b=(2, 16)),
    dict(k="arp", pat=[3, None, None, 2, None, 1, None, None], step=1.0, lvl=0.15, timbre="glass", ring=2.2, oct=12, b=(4, 16)),
    dict(k="motif", notes=LANT_HI, at=[2, 8, 14], stretch=2, timbre="glass", lvl=0.26),
    dict(k="ev", items=[(10, 0, "D3", 7.0, 1.0, -0.3), (11, 0, "F3", 7.0, 1.0, 0.0), (12, 0, "A3", 7.0, 1.0, 0.3)], lvl=0.3),
    dict(k="rain", n=45, notes=["D6", "F6", "A6", "C7"], timbre="glass", ring=1.8, lvl=0.07),
    dict(k="perc", kind="frame", pat=[(0, 0.5)], lvl=0.2, b=(8, 16)),
    dict(k="bed", lo=1500, hi=6000, lvl=0.04, lfo=(0.05, 0.3)),
], "The Winter Court: the Rimehollow's cold without a brazier; high glass pads, a thin choir, three rising tolls for the Thrice-Risen",
    "inside the Winter Court rift (the Thrice-Risen)", G_RIFT, wet=0.55, decays=(4.4, 3.8, 2.6, 1.4), secs=4.8)

# ---- fights: two intensities each, same tempo, key and bar grid so they crossfade in sync -----------

def _warden(i):
    return dict(layers=[
        dict(k="bass", pat=[(j * 0.5, 0.4, 1.0 if j in (0, 3, 5) else 0.65, 2 if j in (3, 7) else 1) for j in range(8)], lvl=0.46, lpf=330, rel=0.08),
        dict(k="perc", kind="taiko", pat=[(0, 1.0), (2.5, 0.6)], lvl=0.7),
        dict(k="perc", kind="kick", pat=[(0, 0.8)], lvl=0.55),
        dict(k="perc", kind="snare", pat=[(1, 0.5), (3, 0.5)], lvl=0.4, b=(8, 32)),
        dict(k="pad", lvl=0.14, lpf=1400),
        dict(k="arp", pat=[0, 2, 1, 3, 2, 1, 3, 2], lvl=0.11, ring=0.35, b=(8, 32)),
        dict(k="horn", items=[(b, n, 2) for b, n in ((0, "D3"), (8, "Bb2"), (16, "G2"), (24, "D3"))], lvl=0.36, lpf=1500),
        dict(k="motif", notes=LANT_PHR, at=[4, 12, 20, 28], lvl=0.3),
        dict(k="riser", items=[(14, 2), (30, 2)], lvl=0.3),
        # intensity 2: everything shouted
        dict(k="perc", kind="frame", pat=[(1.5, 0.7), (3, 0.6), (3.5, 0.6)], lvl=0.34, i=2),
        dict(k="perc", kind="taiko", pat=[(1, 0.55), (3.5, 0.55)], lvl=0.5, i=2),
        dict(k="perc", kind="shaker", pat=STEADY16, lvl=0.07, i=2, pan=0.5),
        dict(k="pad", mode="choir", vowel="a", lvl=0.2, i=2, n=3, att=0.4, rel=1.0),
        dict(k="arp", pat=[0, 2, 1, 3, 2, 1, 3, 2, 0, 2, 1, 3, 2, 1, 3, 1], step=0.25, lvl=0.1, ring=0.3, i=2, b=(0, 32)),
        dict(k="motif", notes=LANT_PHR, at=[0, 8, 16, 24], lvl=0.3, i=2, timbre="metal"),
        dict(k="crash", at=[0, 16], lvl=0.4),
        dict(k="perc", kind="snare", pat=[(0.5 + 0.0625 * k * 8, 0.12 + 0.05 * k) for k in range(8)], lvl=0.35, i=2, b=(15, 16)),
    ])


for _i, _suffix, _tag in ((1, "a", "steady"), (2, "b", "enraged")):
    piece(f"music_warden_{_suffix}", 126, 32, "Dm:2 Bb:2 Gm:2 A:2 Dm:2 F:2 C:2 A:2", _warden(_i)["layers"],
          ("Warden fight, intensity 1 (phases 1 and 2): 126 BPM taiko, pulsing bass, ice-crack snares, brass and the motif in bells"
           if _i == 1 else
           "Warden fight, intensity 2 (final phase and enrage): the same bars with galloping toms, sixteenth plucks, choir and a shouted motif"),
          "warden fight start (intensity 1); crossfade to intensity 2 on the last phase, enrage or below 20% health (same bar grid)",
          G_FIGHT, intensity=_i, wet=0.28, decays=(2.6, 2.1, 1.4, 0.8), secs=3.0)


def _raid(i):
    return [
        dict(k="perc", kind="taiko", pat=[(0, 1.0), (2, 0.65)], lvl=0.8),
        dict(k="bass", pat=[(0, 4, 1.0, 1)], lvl=0.5, lpf=260, rel=0.3),
        dict(k="pad", lvl=0.16, lpf=1100, att=1.2),
        dict(k="pad", mode="choir", lvl=0.2, n=3),
        dict(k="horn", items=[(b, n, 4) for b, n in ((0, "D3"), (8, "Bb2"), (16, "D3"), (24, "G2"))], lvl=0.38, lpf=1000, att=0.5),
        dict(k="ev", items=[(b, 0, "D3", 6.0, 1.0, 0) for b in (0, 8, 16, 24)], lvl=0.45),
        dict(k="motif", notes=LANT_LOW, at=[2, 10, 18, 26], stretch=2, lvl=0.3, timbre="bell"),
        dict(k="arp", pat=[0, None, 2, None, 1, None, 3, None], step=1.0, lvl=0.12, ring=1.2, b=(4, 32)),
        dict(k="perc", kind="frame", pat=[(1, 0.5), (3, 0.5)], lvl=0.26, b=(4, 32)),
        # intensity 2
        dict(k="bass", pat=[(j * 0.5, 0.4, 1.0 if j % 2 == 0 else 0.6, 1) for j in range(8)], lvl=0.34, lpf=320, rel=0.08, i=2),
        dict(k="perc", kind="taiko", pat=[(0.5, 0.6), (1, 0.8), (2.5, 0.6), (3, 0.8), (3.5, 0.6)], lvl=0.6, i=2),
        dict(k="perc", kind="snare", pat=[(1, 0.5), (3, 0.5)], lvl=0.4, i=2),
        dict(k="perc", kind="anvil", pat=[(0, 0.6), (2, 0.5)], lvl=0.2, i=2),
        dict(k="pad", mode="choir", vowel="a", lvl=0.22, oct=12, n=3, i=2, att=0.4),
        dict(k="arp", pat=[0, 2, 1, 3, 2, 1, 3, 2], lvl=0.12, ring=0.5, timbre="metal", i=2),
        dict(k="motif", notes=LANT_PHR, at=[0, 8, 16, 24], lvl=0.34, i=2, timbre="metal"),
        dict(k="crash", at=[0, 8, 16, 24], lvl=0.35, i=2, dur=3.0),
        dict(k="riser", items=[(14, 2), (30, 2)], lvl=0.3, i=2),
    ]


for _i, _suffix in ((1, "a"), (2, "b")):
    piece(f"music_raid_{_suffix}", 108, 32, "Dm:4 Bb:4 Gm:2 A:2 Dm:4 F:2 C:2 Bb:2 A:2 Gm:2 A:2", _raid(_i),
          ("Floor-lord raid, intensity 1: slow deep taiko, brass, bass choir and the big bell, the motif in low bells"
           if _i == 1 else
           "Floor-lord raid, intensity 2 (last phase and enrage): the same bars with eighth-note bass, anvil, snare, crashes and a metal motif"),
          "floor-lord raid start (intensity 1); crossfade to intensity 2 at the last phase or enrage (same bar grid)",
          G_FIGHT, intensity=_i, wet=0.35, decays=(3.0, 2.5, 1.7, 0.9), secs=3.4)


# ---- stingers (stereo OGG one-shots, -17 LUFS) -------------------------------------------------

def _sting_finish(L: np.ndarray, R_: np.ndarray, lufs_target: float = -17.0, ceil_db: float = -2.0) -> np.ndarray:
    st = np.stack([L, R_], axis=1)
    keep = np.nonzero(np.max(np.abs(st), axis=1) > db(-60) * np.max(np.abs(st)))[0]
    st = st[:keep[-1] + 1]
    st = np.concatenate([np.zeros((n_of(0.05), 2)), st])      # a codec starts cleanly on silence
    n = len(st)
    f_in, f_out = n_of(0.01), min(n_of(1.0), n // 3)
    st[:f_in] *= (0.5 - 0.5 * np.cos(np.pi * np.arange(f_in) / f_in))[:, None]
    st[-f_out:] *= (0.5 + 0.5 * np.cos(np.pi * np.arange(1, f_out + 1) / f_out))[:, None]
    st = st * db(lufs_target - lufs(st.mean(axis=1)))
    m = np.max(np.abs(st), axis=1)
    if m.max() > db(ceil_db):
        g = limiter(m, ceil_db, 2.0, 120.0) / np.maximum(m, 1e-12)
        st = st * g[:, None]
    st[0] = 0
    st[-1] = 0
    return st


class OneMix:
    def __init__(self, sec: float):
        self.n = n_of(sec)
        self.L, self.R, self.send = np.zeros(self.n), np.zeros(self.n), np.zeros(self.n)

    def add(self, sig, t, pan=0.0, gain=1.0, send=0.0):
        a = (pan + 1) * np.pi / 4
        s = n_of(t)
        add_at(self.L, s, sig * gain * np.cos(a))
        add_at(self.R, s, sig * gain * np.sin(a))
        if send:
            add_at(self.send, s, sig * gain * send)


def _one_render(m: OneMix, wet: float, decays=(3.2, 2.7, 1.9, 1.0), secs: float = 3.4) -> np.ndarray:
    pad_n = n_of(secs)
    from scipy.signal import fftconvolve
    il = make_ir(secs, decays=decays, predelay=0.018, seed=21)
    ir = make_ir(secs, decays=decays, predelay=0.026, seed=22)
    send = np.concatenate([m.send, np.zeros(pad_n)])
    L = np.concatenate([m.L, np.zeros(pad_n)]) + wet * fftconvolve(send, il)[:len(send)]
    R_ = np.concatenate([m.R, np.zeros(pad_n)]) + wet * fftconvolve(send, ir)[:len(send)]
    return _sting_finish(L, R_)


STINGS: list = []


def sting(name: str, desc: str, event: str):
    def deco(fn):
        STINGS.append((name, fn, desc, event))
        return fn
    return deco


@sting("stinger_noonfall_closing", "Noonfall closing: the day's last light going out; the lantern motif falling in bronze, then a low toll", "the Noonfall countdown reaches zero (the floor closes)")
def st_closing():
    r = R("stinger_noonfall_closing")
    m = OneMix(9.0)
    for i, (t, nme) in enumerate(((0.0, "A5"), (1.1, "F5"), (2.1, "E5"), (3.3, "D5"))):
        m.add(bell(hz(nme), 5.0, r, 0.9, 1.4), t, 0.3 if i % 2 else -0.3, 0.45, 0.7)
    m.add(bell(hz("D3"), 8.0, r, 0.3, 2.2), 4.4, 0, 0.7, 0.4)
    m.add(bell(hz("A2"), 8.0, r, 0.2, 2.4), 4.4, 0, 0.35, 0.4)
    for j, nme in enumerate(("D3", "A3", "D4", "F4")):
        m.add(pad(hz(nme), 4.5, r, 700, 1.5, 3.0), 3.8, -0.5 + 0.33 * j, 0.1, 0.6)
    return _one_render(m, 0.45)


@sting("stinger_bell_tolls", "The Bell: three tolls of a great bronze bell with beating partials, the last one longest", "the Bell rings: a new cohort descends")
def st_bell():
    r = R("stinger_bell_tolls")
    m = OneMix(11.0)
    for i, t in enumerate((0.0, 2.6, 5.2)):
        g = (0.8, 0.9, 1.0)[i]
        m.add(bell(hz("D3"), 6.5, r, 0.7, 2.2), t, 0, 0.7 * g, 0.4)
        m.add(bell(hz("D3") * 1.004, 6.5, r, 0.4, 2.0), t, 0.1, 0.4 * g, 0.4)       # the beat of an imperfect casting
        m.add(bell(hz("A2"), 6.0, r, 0.3, 2.4), t, -0.1, 0.35 * g, 0.4)
        m.add(frame_drum(r, 1.2), t, 0, 0.3 * g, 0.2)
    m.add(pad(hz("D2"), 6.0, r, 260, 0.5, 3.5), 5.2, 0, 0.2, 0.3)
    return _one_render(m, 0.4, secs=4.0)


@sting("stinger_tithe_due", "The Tithe is due: two bronze tolls a semitone apart, a dry coin ring and a low horn", "the Tithe falls due in the city")
def st_tithe():
    r = R("stinger_tithe_due")
    m = OneMix(6.5)
    m.add(bell(hz("D3"), 4.0, r, 0.6, 1.6), 0.0, -0.1, 0.7, 0.4)
    m.add(bell(hz("Eb3"), 4.0, r, 0.6, 1.6), 0.0, 0.1, 0.5, 0.4)
    m.add(bell(hz("D3"), 4.0, r, 0.6, 1.6), 1.5, 0, 0.7, 0.4)
    m.add(horn(hz("D2"), 2.6, r, 0.5, 1.0, 700, 0.0), 1.6, 0, 0.35, 0.4)
    for k, t in enumerate((2.9, 3.05, 3.2)):
        m.add(tone("metal", 2400 + 300 * k, 0.8), t, 0.3 - 0.3 * k, 0.22, 0.5)
    m.add(taiko(r, 1.0), 0.0, 0, 0.4, 0.3)
    return _one_render(m, 0.4)


@sting("stinger_character_rolled", "A new character rolled: an ascending run of bells on the lantern motif's chord, resolving on an open D fifth", "character screen: a new character is rolled")
def st_rolled():
    r = R("stinger_character_rolled")
    m = OneMix(5.0)
    for i, nme in enumerate(("D4", "F4", "A4", "D5", "F5", "A5")):
        m.add(tone("glass", hz(nme), 1.4), 0.09 * i, -0.5 + 0.2 * i, 0.4, 0.6)
    m.add(bell(hz("D5"), 3.5, r, 0.9, 1.2), 0.62, 0.15, 0.6, 0.6)
    m.add(bell(hz("A5"), 3.5, r, 0.9, 1.2), 0.62, -0.15, 0.4, 0.6)
    for j, nme in enumerate(("D3", "A3", "D4")):
        m.add(pad(hz(nme), 1.8, r, 1400, 0.3, 1.6), 0.5, -0.4 + 0.4 * j, 0.12, 0.6)
    return _one_render(m, 0.4, secs=3.0)


@sting("stinger_epitaph", "An epitaph: a bass choir and the lantern motif slow in bronze, ending unresolved on the fifth", "a character's epitaph is written (death record) or read at a cairn")
def st_epitaph():
    r = R("stinger_epitaph")
    m = OneMix(11.0)
    for j, nme in enumerate(("D3", "A3", "D4", "F4")):
        m.add(choir(hz(nme), 7.5, r, "o", 1.4, 2.5), 0.0, -0.45 + 0.3 * j, 0.22, 0.6)
    for t, nme in ((0.8, "A4"), (2.8, "F5"), (4.4, "E5"), (6.0, "D5")):
        m.add(bell(hz(nme), 6.0, r, 0.8, 1.6), t, 0.3, 0.45, 0.7)
    m.add(bell(hz("D3"), 8.0, r, 0.3, 2.2), 6.0, 0, 0.5, 0.4)
    return _one_render(m, 0.5, secs=4.0)


for _n, _fn, _d, _e in STINGS:
    PIECES.append((_n, _fn, _d, _e, G_STING))


# ---- build -------------------------------------------------------------------------------------

def main(argv: list[str] | None = None) -> None:
    names = set(argv or [])
    done = 0
    for name, fn, desc, event, group in PIECES:
        key = name.replace("music_", "")
        if names and key not in names and name not in names:
            continue
        x = fn()
        if group == G_STING:
            write_ogg(name, x, False, desc, "sfx", event, group, quality=0.5)
        else:
            write_ogg(name, x, True, desc, "music", event, group, quality=QUALITY_OVERRIDE.get(name, QUALITY))
        done += 1
    print(f"music_full: {done} pieces")


if __name__ == "__main__":
    main(sys.argv[1:])
