"""Building blocks for Noonfall's one-shots: curves, noise sweeps, glass and metal, creature voices.

Sound world: dark, cold, lanterns in the dark. Glass and bronze bells, stone, frost, leather and
wood, low breathy beasts. The UI key is D minor (D F A C), so every tonal cue agrees.
"""
from __future__ import annotations

import zlib

import numpy as np

from dsp import (lufs, SR, add_at, additive, bp, db, env_exp, fade, hp, limiter, lp, n_of, osc, peak, peak_of,
                 phase_of, reson, rng, rms_of, sat, svf_sweep, tt, to_db, normalize, hp as _hp, trim_tail)
from instruments import IR_HALL, IR_ROOM, IR_SHORT, bell, blip, click, mix, nz, pluck, thud
from dsp import reverb



def R(name: str) -> np.random.Generator:
    """A stable seed per sound name, so every sound is deterministic and independent."""
    return rng(zlib.crc32(name.encode()))


def cv(n: int, pts, geo: bool = False) -> np.ndarray:
    """Piecewise-linear control curve over n samples; pts = [(seconds, value), ...]."""
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    t = tt(n)
    if geo:
        return np.exp(np.interp(t, xs, np.log(ys)))
    return np.interp(t, xs, ys)


def smooth(x: np.ndarray, ms: float = 2.0) -> np.ndarray:
    from scipy import ndimage
    w = max(1, n_of(ms / 1000.0))
    return ndimage.uniform_filter1d(x, size=w, mode="nearest")


def bump_env(n: int, centres, widths, amps=None) -> np.ndarray:
    """Sum of raised-cosine bumps (syllables, pulses)."""
    t = tt(n)
    e = np.zeros(n)
    for i, (c, w) in enumerate(zip(centres, widths)):
        a = 1.0 if amps is None else amps[i]
        u = np.clip((t - c) / w, 0, 1)
        e += a * np.sin(np.pi * u) ** 2 * ((t >= c) & (t <= c + w))
    return e


def nbp(r, n: int, lo: float, hi: float, order: int = 2) -> np.ndarray:
    return bp(r.standard_normal(n), lo, hi, order)


def sweep_noise(r, n: int, pts, q: float = 3.0) -> np.ndarray:
    """Band-passed noise whose centre follows pts = [(t, hz)...] (geometric)."""
    fc = cv(n, pts, True)
    return svf_sweep(r.standard_normal(n), fc, q, "bp")


def ex(n: int, tau: float, attack: float = 0.0008) -> np.ndarray:
    return env_exp(n, tau, attack)


def glass(f: float, length: float, r, tau: float = 0.2, bright: float = 1.0) -> np.ndarray:
    """A lantern-glass tone: near-harmonic, bright, quick."""
    m = n_of(length)
    parts = [(1.0, 1.0, tau), (2.0, 0.28 * bright, tau * 0.6), (3.01, 0.12 * bright, tau * 0.35),
             (4.2, 0.05 * bright, tau * 0.18)]
    return additive(f, m, parts, r) * env_exp(m, 10.0, 0.0015)


METAL = [(1.0, 1.0, 1.0), (2.32, 0.7, 0.62), (4.25, 0.5, 0.4), (6.63, 0.35, 0.26), (9.38, 0.2, 0.17)]


def metal(f: float, length: float, r, tau: float = 0.2, bright: float = 1.0) -> np.ndarray:
    """Struck bronze or steel: inharmonic partials with faster-decaying highs."""
    m = n_of(length)
    parts = [(ra, a * (bright if i else 1.0), tau * d) for i, (ra, a, d) in enumerate(METAL)]
    return additive(f, m, parts, r) * env_exp(m, 10.0, 0.0006)


def shards(r, dur: float, count: int, f_lo: float, f_hi: float, tau_lo: float = 0.02, tau_hi: float = 0.12,
           curve: float = 1.0, gain: float = 1.0) -> np.ndarray:
    """A scatter of tiny glass/ice/coin chimes, density biased early (curve > 1) or late (< 1)."""
    n = n_of(dur + 0.4)
    out = np.zeros(n)
    for _ in range(count):
        t = dur * r.random() ** curve
        f = np.exp(r.uniform(np.log(f_lo), np.log(f_hi)))
        tau = r.uniform(tau_lo, tau_hi)
        m = n_of(tau * 6)
        s = additive(f, m, [(1.0, 1.0, tau), (2.71, 0.4, tau * 0.5), (5.1, 0.2, tau * 0.25)], r) * env_exp(m, 10, 0.0004)
        add_at(out, n_of(t), s * r.uniform(0.25, 1.0) * gain)
    return out


def crackle(r, dur: float, count: int, f_lo: float = 1500, f_hi: float = 6000, q: float = 14,
            tau_lo: float = 0.003, tau_hi: float = 0.012, curve: float = 1.0) -> np.ndarray:
    """Dry resonant clicks: ice cracking, fire popping, grit."""
    n = n_of(dur + 0.05)
    out = np.zeros(n)
    for _ in range(count):
        t = (dur - 0.02) * r.random() ** curve
        f = np.exp(r.uniform(np.log(f_lo), np.log(f_hi)))
        c = click(r, f, q * r.uniform(0.6, 1.4), r.uniform(tau_lo, tau_hi), 0.03)
        add_at(out, n_of(t), c * r.uniform(0.2, 1.0))
    return out


def horn(f: float, length: float, r, attack: float = 0.05, release: float = 0.12, lp_hz: float = 1300,
         scoop: float = 0.0) -> np.ndarray:
    """A low brass-like note: saw through a low-pass and a 'bell' resonance, a short upward scoop."""
    m = n_of(length)
    t = tt(m)
    fr = f * (1 - scoop * np.exp(-t / 0.05))
    x = osc("saw", fr, m, r.random()) + 0.6 * osc("square", fr * 0.5, m, r.random())
    x = lp(x, lp_hz, 2) + 0.5 * reson(x, f * 3.2, 4)
    e = np.minimum(t / attack, 1.0) ** 1.5 * np.where(t > length - release, np.clip((length - t) / release, 0, 1), 1.0)
    return x * e


def voice(r, f0: np.ndarray, formants, rough: float = 0.0, rough_hz: float = 40.0, breath: float = 0.0,
          jitter: float = 0.012, tilt: float = 2500.0, sub: float = 0.0) -> np.ndarray:
    """Creature voice: a band-limited saw glottal source with jitter and growl (amplitude roughness),
    breath noise, and formant filters that can glide. formants = [(f_curve, q, gain), ...]."""
    n = len(f0)
    t = tt(n)
    j = lp(r.standard_normal(n), 40, 1)
    j = j / (np.std(j) + 1e-12)
    fr = f0 * (1 + jitter * j)
    src = osc("saw", fr, n, r.random())
    if sub > 0:
        src = src + sub * osc("saw", fr * 0.5, n, r.random())
    src = lp(src, tilt, 1)
    if rough > 0:
        wob = lp(r.standard_normal(n), 25, 1)
        wob = wob / (np.std(wob) + 1e-12)
        am = 1 + rough * np.sin(2 * np.pi * (rough_hz * t + 0.15 * np.cumsum(wob) / SR * 40))
        src = src * np.clip(am, 0, None)
    if breath > 0:
        src = src + breath * bp(r.standard_normal(n), 400, 6500, 2) * (np.max(np.abs(src)) + 1e-9)
    out = 0.15 * src
    for fc, q, g in formants:
        out = out + g * svf_sweep(src, fc, q, "bp")
    return out / (np.max(np.abs(out)) + 1e-12)


def env_pts(n: int, pts) -> np.ndarray:
    return smooth(cv(n, pts), 3.0)


def crest_limit(x: np.ndarray, max_db: float = 14.0) -> np.ndarray:
    """Very spiky sounds are limited so they do not sound tiny next to the others."""
    r = rms_of(x[np.abs(x) > 0.02 * peak_of(x)]) if peak_of(x) > 0 else 0
    if r <= 0:
        return x
    ceil = r * db(max_db)
    if peak_of(x) <= ceil:
        return x
    return limiter(x, to_db(ceil), 1.0, 30.0)


def finish(x: np.ndarray, peak_db: float = -3.0, fout: float = 0.015, hp_hz: float = 22.0,
           lufs_target: float | None = -17.0, trim_db: float = -54.0) -> np.ndarray:
    """One-shot finish: 22 Hz high-pass, tail trimmed at -54 dB, 0.8 ms in / 15 ms out fades,
    crest limited to 14 dB, then scaled to the loudness target (gated LUFS) but never past the
    peak ceiling: the loudest sounds are loudness-matched, spiky ones stop at the ceiling."""
    y = hp(np.asarray(x, dtype=float), hp_hz, 2)
    y = trim_tail(y, trim_db)
    y = crest_limit(y)
    y = fade(y, 0.0008, min(fout, len(y) / SR * 0.5))
    g_peak = db(peak_db) / peak_of(y)
    if lufs_target is None:
        return y * g_peak
    g_loud = db(lufs_target - lufs(y))
    return y * min(g_peak, g_loud)
