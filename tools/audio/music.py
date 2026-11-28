"""Three music loops (stereo OGG Vorbis) in game/assets/audio/music/.

    python tools/audio/music.py [lobby|caves|rimehollow]

Original compositions in one sound world: D minor, cold bronze lantern-bells over low drones,
a dulcimer-like pluck, bowed pads, a low horn, a bass choir and frame drums. The same lantern
motif (A F E D) runs through all three, slowly in the lobby, hushed in the caves and shouted
in the fight. Everything is rendered circularly (notes that run past the end wrap to the start,
the reverb is a circular convolution), and the length is a whole number of bars at a tempo whose
beat is a whole number of samples, so the loops are seamless with no crossfade.

    lobby        63 BPM, 16 bars = 60.95 s  (character screen and lobby: calm, a little ominous)
    caves        84 BPM, 24 bars = 68.57 s  (Lantern Caves: exploring, tense)
    rimehollow  140 BPM, 32 bars = 54.86 s  (the fight with Hoarfang: driving)

Each is normalised to -19 LUFS with a linked peak limiter at -1.5 dBFS.
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import numpy as np

from dsp import (SR, add_circ, db, env_adsr, hp, hz, limiter, loop_bp, loop_conv, loop_hp, lp, lufs, make_ir, n_of,
                 osc, pink, reson, smooth_mod, svf_sweep, tt, write_ogg, white, peak_of, to_db)
from instruments import bell, click, pluck, thud
from voices import R, cv, horn, nbp

TARGET_LUFS = -19.0
CEIL_DB = -1.5


class Mix:
    """Stereo bus with a reverb send. Everything wraps, so tails cross the loop point."""

    def __init__(self, n: int):
        self.n = n
        self.L = np.zeros(n)
        self.R = np.zeros(n)
        self.send = np.zeros(n)

    def add(self, sig: np.ndarray, start: int, pan: float = 0.0, gain: float = 1.0, send: float = 0.0) -> None:
        a = (pan + 1) * np.pi / 4
        add_circ(self.L, start, sig * gain * np.cos(a))
        add_circ(self.R, start, sig * gain * np.sin(a))
        if send:
            add_circ(self.send, start, sig * gain * send)

    def render(self, wet: float, decays=(3.4, 2.8, 2.0, 1.1), seconds: float = 3.6) -> np.ndarray:
        il = make_ir(seconds, decays=decays, predelay=0.018, seed=21)
        ir = make_ir(seconds, decays=decays, predelay=0.026, seed=22)
        L = self.L + wet * loop_conv(self.send, il)
        R = self.R + wet * loop_conv(self.send, ir)
        return np.stack([L, R], axis=1)


def master(st: np.ndarray) -> np.ndarray:
    """DC removal, loudness to TARGET_LUFS, then a circular peak-linked limiter."""
    st = st - st.mean(axis=0)
    for _ in range(2):
        mono = st.mean(axis=1)
        st = st * db(TARGET_LUFS - lufs(mono))
        m = np.max(np.abs(st), axis=1)
        if m.max() > db(CEIL_DB):
            n = len(m)
            tiled = np.tile(m, 2)
            g = limiter(tiled, CEIL_DB, 2.0, 120.0) / np.maximum(tiled, 1e-12)
            st = st * g[n:2 * n, None]
    return st


# ---- voices ---------------------------------------------------------------------------

_CACHE: dict = {}


def cached(key, fn):
    if key not in _CACHE:
        _CACHE[key] = fn()
    return _CACHE[key]


def circ_sine(f: float, n: int, phase: float = 0.0) -> np.ndarray:
    k = max(1, round(f * n / SR))
    return np.sin(2 * np.pi * (k * np.arange(n) / n + phase))


def pad(f: float, dur: float, r, lpf: float = 900.0, att: float = 1.6, rel: float = 2.6, detune=(-9, 0, 9)) -> np.ndarray:
    m = n_of(dur + rel)
    x = sum(osc("saw", f * 2 ** (c / 1200), m, r.random()) for c in detune) / len(detune)
    x = lp(x, lpf, 2)
    return x * env_adsr(m, att, 1.5, 0.85, rel * 0.45, dur)


def bass(f: float, dur: float, r, lpf: float = 380.0, rel: float = 0.25) -> np.ndarray:
    m = n_of(dur + rel * 2)
    t = tt(m)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.5 * lp(osc("saw", f, m, r.random()), lpf, 2)
    return x * env_adsr(m, 0.012, 0.25, 0.75, rel, dur)


def choir(f: float, dur: float, r, vowel: str = "o", att: float = 1.0, rel: float = 1.6) -> np.ndarray:
    m = n_of(dur + rel * 2)
    t = tt(m)
    vib = 1 + 0.004 * np.sin(2 * np.pi * (5.2 * t + r.random())) * np.clip(t / 1.2, 0, 1)
    src = sum(osc("saw", f * vib * 2 ** (c / 1200), m, r.random()) for c in (-12, -4, 5, 13)) / 4
    fm = {"o": ((480, 6, 1.0), (820, 8, 0.5), (2400, 10, 0.12)), "a": ((750, 6, 1.0), (1150, 8, 0.6), (2600, 10, 0.15))}[vowel]
    x = sum(g * reson(src, ff, q) for ff, q, g in fm) + 0.05 * nbp(r, m, 600, 5000)
    return x * env_adsr(m, att, 1.0, 0.9, rel * 0.5, dur)


def stab(fs, dur: float, r, lpf: float = 2600.0) -> np.ndarray:
    m = n_of(dur + 0.12)
    x = sum(osc("saw", f * 2 ** (c / 1200), m, r.random()) for f in fs for c in (-8, 8)) / (len(fs) * 2) ** 0.6
    return lp(x, lpf, 2) * env_adsr(m, 0.006, 0.08, 0.3, 0.06, dur)


def taiko(r, size: float = 1.0) -> np.ndarray:
    m = n_of(0.9 * size)
    b = thud(105, 46, 0.22 * size, 0.9 * size, 0.045, 1.6)
    skin = nbp(r, n_of(0.06), 250, 2200) * np.exp(-tt(n_of(0.06)) / 0.014)
    b[:len(skin)] += 0.6 * skin
    b[:n_of(0.012)] += 0.5 * click(r, 900, 2.5, 0.006, 0.012)
    return b


def frame_drum(r, size: float = 1.0) -> np.ndarray:
    b = thud(80, 52, 0.12, 0.45 * size, 0.03, 1.2)
    skin = nbp(r, n_of(0.05), 200, 1500) * np.exp(-tt(n_of(0.05)) / 0.015)
    b[:len(skin)] += 0.5 * skin
    return b


def kick(r) -> np.ndarray:
    b = thud(135, 44, 0.16, 0.5, 0.03, 1.8)
    b[:n_of(0.008)] += 0.5 * click(r, 1500, 2, 0.004, 0.008)
    return b


def snare(r) -> np.ndarray:
    m = n_of(0.45)
    t = tt(m)
    x = nbp(r, m, 1000, 5500) * np.exp(-t / 0.09) + 0.55 * np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.07) * (1 + 0.5 * np.exp(-t / 0.01))
    return x


def tick(r, f: float = 4500.0) -> np.ndarray:
    return click(r, f, 6, 0.004, 0.02)


def shaker(r) -> np.ndarray:
    m = n_of(0.07)
    return nbp(r, m, 5500, 11000, 2) * np.exp(-tt(m) / 0.018) * np.minimum(tt(m) / 0.004, 1)


def crash(r, dur: float = 3.0) -> np.ndarray:
    m = n_of(dur)
    t = tt(m)
    return (nbp(r, m, 2500, 12000, 2) * np.exp(-t / (dur * 0.25)) + 0.7 * nbp(r, m, 300, 2500, 2) * np.exp(-t / (dur * 0.12))) * np.minimum(t / 0.003, 1)


def riser(r, dur: float, f0: float = 300.0, f1: float = 7000.0) -> np.ndarray:
    m = n_of(dur)
    t = tt(m)
    fc = cv(m, [(0, f0), (dur, f1)], True)
    x = svf_sweep(r.standard_normal(m), fc, 2.0, "bp") * (t / dur) ** 2.2
    return x * np.minimum((dur - t) / 0.01, 1)


def swell(r, dur: float, lo: float, hi: float, peak_at: float = 0.7) -> np.ndarray:
    m = n_of(dur)
    t = tt(m)
    e = np.where(t < dur * peak_at, (t / (dur * peak_at)) ** 1.6, ((dur - t) / (dur * (1 - peak_at))) ** 1.4)
    return nbp(r, m, lo, hi, 2) * e


def noise_wind(n: int, r, lo: float, hi: float, lfo=(0.03, 0.1)) -> np.ndarray:
    return loop_bp(pink(n, r), lo, hi, 2) * (0.55 + 0.45 * smooth_mod(n, r, *lfo))


# ---- pieces ---------------------------------------------------------------------------

def lobby() -> np.ndarray:
    r = R("music_lobby")
    BPM, BARS = 63, 16
    BEAT = SR * 60 // BPM
    assert BEAT * BPM == SR * 60
    N = BEAT * 4 * BARS
    mx = Mix(N)
    at = lambda b: int(round(b * BEAT))
    sec = lambda b: b * 60.0 / BPM

    # name: (bass, pad notes, arp notes)
    CH = {
        "Dm": ("D2", ["D3", "A3", "D4", "F4"], ["D4", "F4", "A4", "D5"]),
        "Bb": ("Bb1", ["Bb2", "F3", "Bb3", "D4"], ["Bb3", "D4", "F4", "Bb4"]),
        "Gm": ("G1", ["G2", "D3", "Bb3", "D4"], ["G3", "Bb3", "D4", "G4"]),
        "A": ("A1", ["A2", "E3", "A3", "C#4", "E4"], ["A3", "C#4", "E4", "A4"]),
        "F": ("F1", ["F2", "C3", "F3", "A3", "C4"], ["F3", "A3", "C4", "F4"]),
    }
    prog = ["Dm", "Bb", "Gm", "A", "Dm", "F", "Gm", "A"]
    for i, name in enumerate(prog):
        b0 = i * 8
        bn, pn, an = CH[name]
        d = sec(8)
        for j, nme in enumerate(pn):
            mx.add(pad(hz(nme), d, r, 800 + 90 * j), at(b0), pan=-0.6 + 0.3 * j, gain=0.2, send=0.5)
        mx.add(bass(hz(bn), d, r, 260), at(b0), 0, 0.55)
        mx.add(bass(hz(bn) * 2, d, r, 260), at(b0), 0, 0.1)
        if i >= 4:                                              # second half: choir, heartbeat, harp
            mx.add(choir(hz(pn[0]), d, r, "o"), at(b0), -0.3, 0.2, 0.6)
            mx.add(choir(hz(pn[1]), d, r, "o"), at(b0), 0.3, 0.16, 0.6)
            for bar in range(2):
                mx.add(frame_drum(r, 1.0), at(b0 + bar * 4), 0, 0.3, 0.3)
                mx.add(frame_drum(r, 0.8), at(b0 + bar * 4 + 2.5), 0, 0.18, 0.3)
            pat = [0, 2, 1, 3, 2, 1, 3, 2]
            for k in range(16):
                nme = an[pat[k % 8]]
                key = ("lp", nme)
                x = cached(key, lambda nme=nme: pluck(hz(nme), 1.6, R("lp" + nme), 0.7, 0.8, 14))
                mx.add(x, at(b0 + k * 0.5), -0.5 if k % 2 else 0.5, 0.11 if k % 4 else 0.15, 0.55)
        else:
            nme = an[0] if i % 2 == 0 else an[2]
            mx.add(pluck(hz(nme), 2.5, r, 1.0, 0.8, 14), at(b0), 0.4, 0.14, 0.6)
    # the lantern motif, high bronze bells
    motif = [(1, "A4", 4), (3.5, "F5", 3), (5, "E5", 3), (6.5, "D5", 3),
             (9, "D5", 3), (11, "F5", 3), (13, "D5", 3), (14.5, "C5", 3),
             (17, "Bb4", 3), (19, "D5", 3), (21, "C5", 3), (22.5, "Bb4", 3),
             (25, "C#5", 3), (27, "E5", 3), (29, "D5", 3), (30.5, "C#5", 4),
             (33, "D5", 3), (35, "F5", 3), (37, "A5", 3), (38.5, "G5", 3),
             (41, "A5", 3), (43, "G5", 3), (45, "F5", 3), (46.5, "E5", 3),
             (49, "D5", 3), (51, "Bb4", 3), (53, "D5", 3), (54.5, "E5", 3),
             (57, "E5", 3), (59, "C#5", 3), (61, "A4", 3), (62.5, "E5", 4)]
    for b, nme, ln in motif:
        mx.add(bell(hz(nme), ln, r, 0.9, 1.15), at(b), pan=0.35 if b % 2 else -0.35, gain=0.3, send=0.7)
    for b in (0, 32):                                            # a low toll at each half
        mx.add(bell(hz("D3"), 6.0, r, 0.3, 2.0), at(b), 0, 0.3, 0.5)
    mx.add(noise_wind(N, r, 300, 1500), 0, 0, 0.05)
    return master(mx.render(0.38))


def caves() -> np.ndarray:
    r = R("music_caves")
    BPM, BARS = 84, 24
    BEAT = SR * 60 // BPM
    assert BEAT * BPM == SR * 60
    N = BEAT * 4 * BARS
    mx = Mix(N)
    at = lambda b: int(round(b * BEAT))
    sec = lambda b: b * 60.0 / BPM

    # the drone is exactly periodic: whole sine cycles in the loop
    drone = (circ_sine(hz("D2"), N) * 0.55 + circ_sine(hz("A2"), N, 0.2) * 0.35 + circ_sine(hz("D3"), N, 0.6) * 0.1)
    drone *= 0.6 + 0.4 * smooth_mod(N, r, 0.03, 0.12)
    saw = loop_bp(white(N, r), 50, 230, 2) * 0.3
    mx.add(drone + saw, 0, 0, 0.6)
    CH = [("Dm", ["D3", "F3", "A3"], ["D3", "A3", "F3", "A3"], "D2"),
          ("Eb", ["Eb3", "G3", "Bb3"], ["Eb3", "Bb3", "G3", "Bb3"], "Eb2"),
          ("Dm", ["D3", "F3", "A3"], ["D3", "A3", "F3", "A3"], "D2"),
          ("Bb", ["Bb2", "D3", "F3"], ["Bb2", "F3", "D3", "F3"], "Bb1"),
          ("Gm", ["G2", "Bb2", "D3"], ["G2", "D3", "Bb2", "D3"], "G1"),
          ("A", ["A2", "C#3", "E3"], ["A2", "E3", "C#3", "E3"], "A1")]
    for ci, (name, pn, arp, root) in enumerate(CH):
        b0 = ci * 16
        for j, nme in enumerate(pn):
            mx.add(pad(hz(nme), sec(16), r, 650, 3.0, 4.0), at(b0), -0.5 + 0.5 * j, 0.2, 0.6)
        bar0 = ci * 4
        for bar in range(4):
            bb = bar0 + bar                                   # absolute bar 0..23
            b = b0 + bar * 4
            if bb >= 2:                                        # heartbeat
                loud = 1.0 if bb >= 16 else 0.65
                mx.add(frame_drum(r, 1.0), at(b), 0, 0.45 * loud, 0.35)
                mx.add(frame_drum(r, 0.8), at(b + 1.5), 0, 0.3 * loud, 0.35)
                if bb >= 16:
                    mx.add(frame_drum(r, 0.9), at(b + 3), 0, 0.28, 0.35)
            if 4 <= bb < 12 or bb >= 16:                         # the dulcimer ostinato
                steps = [0, 2, 3, 5, 6] if bb < 12 else list(range(8))
                if 12 <= bb < 16:
                    steps = [0, 4]
                for s in steps:
                    nme = arp[(s + (bb // 4)) % 4]
                    x = cached(("cp", nme), lambda nme=nme: pluck(hz(nme) * 2, 1.0, R("cp" + nme), 0.45, 0.8, 14))
                    acc = 1.0 if s in (0, 3, 6) else 0.65
                    mx.add(x, at(b + s * 0.5), 0.45 if s % 2 else -0.45, 0.14 * acc * (1.2 if bb >= 16 else 1.0), 0.5)
            if 8 <= bb < 16 or bb >= 20:                         # cold ticks on the offbeats
                for s in (1, 3, 5, 7):
                    mx.add(tick(r, 3800 + 500 * (s % 3)), at(b + s * 0.5), 0.6 if s % 4 == 1 else -0.6, 0.05 + 0.03 * r.random(), 0.4)
            if bb >= 16:
                mx.add(bass(hz(root) , sec(0.5), r, 220), at(b), 0, 0.4)
                mx.add(bass(hz(root), sec(0.5), r, 220), at(b + 2.5), 0, 0.32)
    for b, nme in ((48, "A2"), (80, "D2")):                      # a low horn calls in the dark
        mx.add(horn(hz(nme), sec(8), r, 0.7, 1.2, 700, 0.0), at(b), 0, 0.33, 0.5)
    for b, nme in ((0, "D4"),):
        mx.add(bell(hz(nme), 5.0, r, 0.4, 1.8), at(b), 0, 0.25, 0.6)
    for b0 in (33, 81):                                           # the lantern motif, hushed
        for k, (db_, nme) in enumerate(((0, "A5"), (2, "F5"), (5, "D5"))):
            mx.add(bell(hz(nme), 3.5, r, 0.8, 1.0), at(b0 + db_), 0.5 - 0.5 * k * 0.5, 0.22, 0.8)
    for _ in range(14):                                           # drips
        nme = r.choice(["D5", "F5", "A5", "C6", "E6"])
        mx.add(bell(hz(nme), 2.0, r, 0.9, 0.55), int(r.uniform(0, N - 1)), r.uniform(-0.8, 0.8), 0.1 + 0.1 * r.random(), 0.9)
    for b in (44, 92):                                            # breaths of cave air that lift into a section
        mx.add(swell(r, sec(8), 250, 1800, 0.85), at(b), 0, 0.14, 0.5)
    mx.add(noise_wind(N, r, 150, 900), 0, 0, 0.05)
    return master(mx.render(0.42, (3.8, 3.2, 2.2, 1.2), 4.2))


def rimehollow() -> np.ndarray:
    r = R("music_rimehollow")
    BPM, BARS = 140, 32
    BEAT = SR * 60 // BPM
    assert BEAT * BPM == SR * 60
    N = BEAT * 4 * BARS
    mx = Mix(N)
    at = lambda b: int(round(b * BEAT))
    sec = lambda b: b * 60.0 / BPM
    CH = {"Dm": ("D2", ["D3", "F3", "A3", "D4"]), "Bb": ("Bb1", ["Bb2", "D3", "F3", "Bb3"]),
          "C": ("C2", ["C3", "E3", "G3", "C4"]), "Gm": ("G1", ["G2", "Bb2", "D3", "G3"]),
          "A": ("A1", ["A2", "C#3", "E3", "A3"])}
    cyc = ["Dm", "Dm", "Bb", "C", "Dm", "Dm", "Gm", "A"]
    mel = ["A5", "F5", "D5", "E5", "F5", "A5", "G5", "C#6"]
    for bb in range(BARS):
        name = cyc[bb % 8]
        root, tones = CH[name]
        b = bb * 4
        p = bb // 8
        sixt = lambda s: at(b + s * 0.25)
        # bass: pulsing eighths, accent on 0, 6 and 10 (sixteenth steps)
        for s in range(0, 16, 2):
            f = hz(root) * (2 if s in (6, 14) else 1)
            acc = 1.0 if s in (0, 6, 10) else 0.7
            mx.add(bass(f, sec(0.45), r, 330, 0.08), sixt(s), 0, 0.5 * acc)
        # taiko and kick
        mx.add(taiko(r, 1.0), sixt(0), 0, 0.75, 0.3)
        mx.add(kick(r), sixt(0), 0, 0.6)
        mx.add(taiko(r, 0.8), sixt(6), -0.2, 0.5, 0.3)
        if bb % 2:
            mx.add(taiko(r, 0.7), sixt(10), 0.2, 0.45, 0.3)
        if p >= 1:                                              # galloping toms
            for s in (8, 12, 14):
                mx.add(frame_drum(r, 0.9), sixt(s), 0.35 if s == 12 else -0.35, 0.34, 0.25)
        if bb >= 4:                                             # the crack of ice on 2 and 4
            for s in (4, 12):
                mx.add(snare(r), sixt(s), 0, 0.42, 0.4)
        if bb in (15, 31):                                      # snare fill into the turn
            for k in range(8):
                mx.add(snare(r), sixt(8 + k), 0, 0.12 + 0.05 * k, 0.4)
        if bb >= 8:                                             # frost shaker
            for s in range(16):
                a = 1.0 if s % 4 == 2 else (0.55 if s % 2 == 0 else 0.3)
                mx.add(shaker(r), sixt(s), 0.5 if s % 2 else -0.5, 0.07 * a)
        if bb >= 8:                                             # plucked ostinato, sixteenths
            patt = [0, 2, 1, 3, 2, 1, 3, 2, 0, 2, 1, 3, 2, 1, 3, 1]
            for s in range(16):
                nme = tones[patt[s]]
                x = cached(("rp", nme), lambda nme=nme: pluck(hz(nme) * 2, 0.35, R("rp" + nme), 0.14, 0.7, 12))
                mx.add(x, sixt(s), 0.6 if s % 2 else -0.6, (0.17 if s % 4 == 0 else 0.1) * (1.2 if bb >= 16 else 1.0), 0.25)
        if bb % 2 == 0 and bb >= 4:                             # horn, two bars at a time
            mx.add(horn(hz(root) * 2, sec(7.6), r, 0.12, 0.5, 1600, 0.02), at(b), 0, 0.45, 0.4)
            mx.add(horn(hz(tones[2]), sec(7.6), r, 0.12, 0.5, 1400, 0.02), at(b), 0, 0.28, 0.4)
        if bb >= 12 and bb % 2 == 0:                            # bass choir
            mx.add(choir(hz(root) * 2, sec(7.5), r, "a", 0.3, 0.9), at(b), -0.3, 0.2, 0.5)
            mx.add(choir(hz(tones[1]), sec(7.5), r, "a", 0.3, 0.9), at(b), 0.3, 0.16, 0.5)
        if bb >= 16 and bb % 8 < 4 or bb >= 16 and bb % 8 == 7:   # lantern motif, shouted
            idx = bb % 8
            mx.add(bell(hz(mel[idx]), 2.2, r, 1.0, 0.8), at(b), 0.3 if idx % 2 else -0.3, 0.3, 0.6)
            mx.add(stab([hz(t) * 2 for t in tones], sec(0.4), r), at(b), 0, 0.22, 0.3)
        if bb % 8 == 0 and bb in (0, 16):
            mx.add(crash(r), at(b), 0, 0.4, 0.5)
        if bb in (14, 30):                                       # risers into the turn and the wrap
            mx.add(riser(r, sec(8), 300, 8000), at(b), 0, 0.3, 0.3)
            mx.add(stab([hz(t) for t in tones], sec(7.8), r, 1200) * np.linspace(0.1, 1.0, n_of(sec(7.8) + 0.12)) ** 2, at(b), 0, 0.2, 0.3)
    for b in (0, 64):
        mx.add(bass(hz("D1"), sec(4), r, 200), at(b), 0, 0.55)
    return master(mx.render(0.3, (2.4, 1.9, 1.3, 0.8), 3.0))


PIECES = [
    ("music_lobby", lobby, "Character screen, roll reveal and lobby: slow D minor, lantern bells over a bowed pad, a bass choir and a heartbeat arriving in the second half", "character screen and lobby scenes (stop when a run starts)"),
    ("music_caves", caves, "Lantern Caves: a D drone, sparse dulcimer ostinato, tapping ticks, a low horn and dripping bells; tension builds from bar 17", "Floor 1 run (cave_ambience plays beneath it, quietly)"),
    ("music_rimehollow", rimehollow, "The Rimehollow boss fight: 140 BPM taiko and toms, ice-crack snares, pulsing bass, brass and choir, the lantern motif shouted by bells", "inside the Rimehollow from the warden's wake until clear or wipe"),
]


def main(argv: list[str] | None = None) -> None:
    names = set(argv or [])
    for name, fn, desc, event in PIECES:
        key = name.replace("music_", "")
        if names and key not in names and name not in names:
            continue
        write_ogg(name, fn(), True, desc, "music", event, "Music loops", quality=0.55)
    print("music done")


if __name__ == "__main__":
    main(sys.argv[1:])
