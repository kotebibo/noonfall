"""Seamless ambience loops (OGG Vorbis, mono) in game/assets/audio/loops/.

    python tools/audio/ambience.py

Rendered circularly: noise is made in the frequency domain, events wrap past the end (add_circ),
filters and reverb are FFT circular convolutions, so the last sample flows into the first with
no crossfade. Levels are set by RMS (-26 dBFS; the brazier, a small local source, -29).
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import numpy as np

from dsp import (SR, add_circ, brown, db, finish_loop, loop_bp, loop_conv, loop_hp, loop_lp, loop_reson, loop_reverb,
                 n_of, pink, smooth_mod, tt, white, write_ogg)
from instruments import IR_HALL, click
from voices import R, bump_env, ex

CAVE_DUR, WIND_DUR, BRAZIER_DUR = 24.0, 28.0, 14.0


def circ_sine(f: float, n: int, phase: float = 0.0) -> np.ndarray:
    """A sine with a whole number of cycles in the loop, so it wraps cleanly."""
    k = max(1, round(f * n / SR))
    return np.sin(2 * np.pi * (k * np.arange(n) / n + phase))


def cave_ambience() -> np.ndarray:
    r = R("cave_ambience")
    n = n_of(CAVE_DUR)
    base = loop_lp(brown(n, r), 260, 2) * 1.0                                      # the mountain's low breath
    air = loop_bp(pink(n, r), 180, 950, 2) * (0.35 + 0.25 * smooth_mod(n, r, 0.04, 0.2))
    air2 = loop_bp(pink(n, r), 900, 2600, 2) * (0.07 + 0.05 * smooth_mod(n, r, 0.05, 0.3))   # cold draught
    hum = circ_sine(41.2, n) * 0.07 + circ_sine(61.8, n, 0.3) * 0.03
    hum *= 1 + 0.4 * smooth_mod(n, r, 0.03, 0.1)
    drips = np.zeros(n)
    for _ in range(9):
        t0 = r.uniform(1.0, CAVE_DUR - 1.0)   # keep events off the seam
        f = r.choice([740, 880, 1175, 1480, 1760]) * r.uniform(0.98, 1.02)
        m = n_of(0.35)
        tm = tt(m)
        fr = f * (1 + 0.4 * np.exp(-tm / 0.012))                                    # the drop's pitch flicks up
        d = np.sin(2 * np.pi * np.cumsum(fr) / SR) * ex(m, 0.045, 0.0004) + 0.3 * np.sin(2 * np.pi * np.cumsum(fr * 2.7) / SR) * ex(m, 0.02, 0.0004)
        add_circ(drips, int(t0 * SR), d * r.uniform(0.25, 0.7))
    ticks = np.zeros(n)
    for _ in range(14):
        add_circ(ticks, int(r.uniform(1.0, CAVE_DUR - 1.0) * SR), click(r, r.uniform(500, 1800), 4, 0.008, 0.04) * r.uniform(0.1, 0.5))
    rumble = np.zeros(n)
    for _ in range(2):
        d = int(r.uniform(5, 8) * SR)
        e = np.sin(np.pi * np.arange(d) / d) ** 2
        add_circ(rumble, int(r.uniform(0, CAVE_DUR) * SR), loop_lp(brown(d, r), 90, 2) * e * 1.6)
    wet = loop_reverb(drips * 0.9 + ticks * 0.8, IR_HALL, 1.0, 0.25)
    dust = loop_hp(white(n, r), 2500, 2) * 0.012                                # a faint hiss floor so the codec's noise matches across the seam
    x = base * 0.9 + air * 0.55 + air2 * 0.5 + hum + wet + rumble * 0.4 + dust
    return finish_loop(x, rms_db=-26.0, rotate=False)


def rimehollow_wind() -> np.ndarray:
    r = R("rimehollow_wind")
    n = n_of(WIND_DUR)
    low = loop_bp(pink(n, r), 90, 420, 2) * (0.55 + 0.4 * smooth_mod(n, r, 0.04, 0.25))
    mid = loop_bp(pink(n, r), 420, 1500, 2) * (0.3 + 0.28 * smooth_mod(n, r, 0.05, 0.3))
    whistle = np.zeros(n)
    for f, q, a in ((870, 30, 1.0), (1330, 34, 0.8), (2050, 28, 0.55), (3100, 22, 0.3)):
        w = loop_reson(white(n, r), f, q)
        mod = np.clip(0.15 + 0.85 * smooth_mod(n, r, 0.06, 0.4), 0, None) ** 2
        whistle += a * w * mod * (1 + 0.04 * circ_sine(5.3, n))                     # a little flutter
    snow = loop_hp(white(n, r), 3500, 2) * (0.05 + 0.04 * smooth_mod(n, r, 0.1, 0.6))
    gusts = np.zeros(n)
    for i in range(6):
        d = int(r.uniform(3.0, 5.0) * SR)
        e = np.sin(np.pi * np.arange(d) / d) ** 2
        c = r.uniform(300, 900)
        g = loop_bp(white(d, r), c, c * 2.2, 2) * e
        add_circ(gusts, int((i + r.random() * 0.8) * WIND_DUR / 6 * SR), g * r.uniform(0.7, 1.4))
    x = low * 0.9 + mid * 0.7 + whistle * 0.9 + snow + gusts * 0.55
    return finish_loop(x, rms_db=-26.0, rotate=False)


def brazier_crackle() -> np.ndarray:
    r = R("brazier_crackle")
    n = n_of(BRAZIER_DUR)
    roar = loop_bp(pink(n, r), 70, 700, 2) * (0.5 + 0.35 * smooth_mod(n, r, 0.3, 2.0))
    hiss = loop_hp(white(n, r), 5000, 2) * (0.03 + 0.03 * smooth_mod(n, r, 1.0, 8.0))
    pops = np.zeros(n)
    for _ in range(int(BRAZIER_DUR * 9)):
        a = r.random() ** 3 * 0.9 + 0.03
        f = np.exp(r.uniform(np.log(900), np.log(5200)))
        add_circ(pops, int(r.uniform(0, BRAZIER_DUR) * SR), click(r, f, r.uniform(5, 18), r.uniform(0.002, 0.009), 0.05) * a)
    for _ in range(int(BRAZIER_DUR * 0.7)):                                          # bigger snaps with a thump
        t0 = int(r.uniform(0, BRAZIER_DUR) * SR)
        add_circ(pops, t0, click(r, r.uniform(700, 1800), 4, 0.012, 0.06) * r.uniform(0.6, 1.0))
        add_circ(pops, t0, click(r, r.uniform(150, 300), 3, 0.02, 0.08) * 0.5)
    for _ in range(int(BRAZIER_DUR * 0.5)):                                          # sparks: a quick run of tiny ticks
        t0 = r.uniform(0, BRAZIER_DUR)
        for k in range(r.integers(4, 9)):
            add_circ(pops, int((t0 + k * r.uniform(0.004, 0.012)) * SR), click(r, r.uniform(3000, 7000), 10, 0.002, 0.015) * r.uniform(0.1, 0.35))
    x = roar * 1.0 + hiss + pops * 0.9
    return finish_loop(x, rms_db=-29.0, rotate=False)


LOOPS = [
    ("cave_ambience", cave_ambience, "Lantern Caves floor: low breath, cold draught, distant drips and stones", "floor 1 entered (play while on Floor 1)", CAVE_DUR),
    ("rimehollow_wind", rimehollow_wind, "Rimehollow: wind with a whistle, gusts and blown snow", "inside the Rimehollow rift", WIND_DUR),
    ("brazier_crackle", brazier_crackle, "a burning brazier: fire roar, pops and sparks; position it on the lit prop", "attached to each brazier or lit lantern in view", BRAZIER_DUR),
]


def main(argv: list[str] | None = None) -> None:
    names = set(argv or [])
    for name, fn, desc, event, _ in LOOPS:
        if names and name not in names:
            continue
        write_ogg(name, fn(), True, desc, "loops", event, "Ambience loops", quality=0.4)
    print(f"ambience: {len(LOOPS)} loops")


if __name__ == "__main__":
    main(sys.argv[1:])
