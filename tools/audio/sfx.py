"""Every one-shot sound effect (16-bit mono WAV in game/assets/audio/sfx/).

    python tools/audio/sfx.py [name ...]

Each sound is a function of a seeded generator (seed = crc32 of its name), so the output is
identical on every run. Levels: UI cues peak at -6 dBFS (hover -10, click -8), everything else
at -3 dBFS, after a 14 dB crest limit. The mix between categories is for the engine buses.
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import numpy as np

from dsp import hz, midi, n_of, write_wav
from voices import *  # noqa: F401,F403

SPECS: list = []


def snd(group: str, event: str, peak_db: float = -3.0, fout: float = 0.015):
    def deco(fn):
        SPECS.append((fn.__name__, group, event, peak_db, fout, fn))
        return fn
    return deco


def buf(sec: float) -> np.ndarray:
    return np.zeros(n_of(sec))


def put(b: np.ndarray, t: float, s: np.ndarray, g: float = 1.0) -> None:
    add_at(b, n_of(t), s * g)


# ======================================================================================
# UI  (D minor, glass and bronze)
# ======================================================================================
UI = "UI"


@snd(UI, "pointer enters a button or list row", -10)
def ui_hover(r):
    return mix(glass(hz("A5"), 0.12, r, 0.03) * 0.8, click(r, 5200, 6, 0.004, 0.02) * 0.2)


@snd(UI, "any button pressed", -8)
def ui_click(r):
    return mix(click(r, 2300, 3.0, 0.006, 0.04) * 0.9, thud(260, 160, 0.02, 0.06) * 0.35)


@snd(UI, "a choice is accepted (Continue, Accept, Join)", -6)
def ui_confirm(r):
    b = buf(0.5)
    put(b, 0.0, glass(hz("D5"), 0.35, r, 0.13))
    put(b, 0.075, glass(hz("A5"), 0.4, r, 0.18))
    put(b, 0.0, click(r, 3200, 4, 0.004, 0.02), 0.3)
    return reverb(b, IR_SHORT, 0.25)


@snd(UI, "back, cancel, close a window", -6)
def ui_back(r):
    b = buf(0.3)
    put(b, 0.0, glass(hz("A4"), 0.2, r, 0.06))
    put(b, 0.065, glass(hz("E4"), 0.25, r, 0.09), 0.9)
    return b


@snd(UI, "refused action: wrong input, not enough, not allowed", -6)
def ui_error(r):
    b = buf(0.35)
    put(b, 0.0, thud(150, 85, 0.06, 0.22, 0.04, 1.5), 1.0)
    a = lp(blip(hz("F3"), hz("F3"), 0.13, 0.08, "saw"), 700, 2)
    c = lp(blip(hz("E3"), hz("E3"), 0.2, 0.1, "saw"), 600, 2)
    put(b, 0.0, a, 0.55)
    put(b, 0.11, c, 0.55)
    return b


@snd(UI, "the roll is sealed on chain (slot hash committed)", -6)
def roll_seal(r):
    b = buf(1.8)
    n = n_of(0.5)
    t = tt(n)
    f = np.geomspace(500, 2600, n)
    sh = np.sin(2 * np.pi * phase_of(f, n)) + 0.4 * np.sin(2 * np.pi * phase_of(f * 1.5, n))
    sh *= (1 + 0.5 * np.sin(2 * np.pi * 22 * t)) * (t / 0.5) ** 2 * 0.5
    put(b, 0.0, sh * 0.6)
    put(b, 0.0, sweep_noise(r, n, [(0, 800), (0.5, 5000)], 2.0) * (t / 0.5) ** 2, 0.25)
    put(b, 0.5, thud(130, 52, 0.09, 0.35, 0.03, 1.5))                  # the seal pressed
    put(b, 0.5, lp(nz(n_of(0.08), r), 700, 2) * ex(n_of(0.08), 0.02), 0.5)  # wax squelch
    put(b, 0.5, click(r, 1400, 3, 0.006, 0.03), 0.5)
    put(b, 0.52, bell(hz("D5"), 1.2, r, 0.9, 1.0), 0.6)
    put(b, 0.52, bell(hz("A4"), 1.2, r, 0.5, 1.2), 0.4)
    return reverb(b, IR_ROOM, 0.3)


@snd(UI, "the reveal of a newly rolled character", -6)
def character_reveal(r):
    b = buf(3.4)
    n = n_of(2.4)
    t = tt(n)
    pad = sum(osc("saw", hz(nme) * (1 + c / 1200), n, r.random()) for nme in ("D2", "A2", "D3") for c in (-8, 8))
    pad = lp(pad, 700, 2) * (np.clip(t / 1.2, 0, 1) ** 2) * np.where(t > 2.0, np.clip((2.4 - t) / 0.4, 0, 1), 1) * 0.12
    put(b, 0.0, pad)
    for i, nme in enumerate(("D4", "F4", "A4", "C5", "D5")):
        put(b, 0.9 + 0.11 * i, glass(hz(nme), 0.9, r, 0.3), 0.55)
    put(b, 1.55, bell(hz("D5"), 1.8, r, 0.8, 1.4), 0.7)
    put(b, 1.55, bell(hz("A5"), 1.8, r, 0.6, 1.0), 0.35)
    put(b, 1.55, thud(80, 42, 0.12, 0.6, 0.05, 1.2), 0.6)
    return reverb(b, IR_HALL, 0.4)


@snd(UI, "a class is chosen (Vanguard, Striker or Ranger)", -6)
def class_confirm(r):
    b = buf(1.0)
    put(b, 0.0, nbp(r, n_of(0.25), 3000, 9000) * ex(n_of(0.25), 0.04), 0.3)   # steel shing
    put(b, 0.0, metal(1900, 0.5, r, 0.14), 0.4)
    put(b, 0.02, thud(110, 55, 0.07, 0.3, 0.03, 1.4), 0.9)
    put(b, 0.08, glass(hz("D4"), 0.8, r, 0.35), 0.5)
    put(b, 0.08, glass(hz("A4"), 0.8, r, 0.4), 0.45)
    return reverb(b, IR_SHORT, 0.25)


@snd(UI, "a training point is spent", -6)
def training_point(r):
    b = buf(0.5)
    put(b, 0.0, pluck(hz("D5"), 0.3, r, 0.12, 0.8, 12))
    put(b, 0.06, pluck(hz("A5"), 0.35, r, 0.15, 0.8, 12), 0.9)
    put(b, 0.0, click(r, 4200, 6, 0.003, 0.02), 0.25)
    return b


@snd(UI, "VERIFIED stamp lands: the server re-run agreed", -6)
def stamp_verified(r):
    b = buf(1.1)
    put(b, 0.0, thud(165, 62, 0.07, 0.3, 0.03, 1.6))
    put(b, 0.0, click(r, 800, 2.5, 0.01, 0.05), 0.6)
    put(b, 0.0, nbp(r, n_of(0.06), 300, 2500) * ex(n_of(0.06), 0.015), 0.5)
    put(b, 0.07, glass(hz("A5"), 0.9, r, 0.4), 0.8)
    put(b, 0.07, glass(hz("E6"), 0.8, r, 0.3), 0.4)
    put(b, 0.07, glass(hz("D5"), 0.9, r, 0.45), 0.5)
    return reverb(b, IR_SHORT, 0.25)


@snd(UI, "WRITTEN stamp lands: the result is on the chain", -6)
def stamp_written(r):
    b = buf(1.4)
    put(b, 0.0, sweep_noise(r, n_of(0.16), [(0, 2200), (0.16, 4200)], 1.2) * env_pts(n_of(0.16), [(0, 0), (.03, 1), (.16, 0)]), 0.35)  # nib
    put(b, 0.18, thud(120, 46, 0.09, 0.4, 0.03, 1.6))
    put(b, 0.18, click(r, 600, 2.5, 0.012, 0.05), 0.55)
    put(b, 0.2, bell(hz("D3"), 1.2, r, 0.5, 1.3), 0.7)
    put(b, 0.2, glass(hz("F4"), 0.9, r, 0.3), 0.35)
    return reverb(b, IR_ROOM, 0.25)


@snd(UI, "pool pays out: coins into the wallet", -6)
def payout_coins(r):
    b = buf(1.7)
    for _ in range(34):
        t = 1.0 * r.random() ** 1.5
        f = r.choice([2300, 2800, 3400, 4100, 5000]) * r.uniform(0.97, 1.03)
        m = n_of(0.3)
        s = additive(f, m, [(1, 1, 0.05), (2.76, 0.6, 0.03), (5.4, 0.3, 0.02)], r) * ex(m, 10, 0.0003)
        put(b, t, s, r.uniform(0.25, 0.9))
        put(b, t, click(r, 7000, 4, 0.002, 0.01), 0.2)
    for t in (0.02, 0.15, 0.42):
        put(b, t, thud(210, 120, 0.02, 0.1), 0.35)
    return reverb(b, IR_SHORT, 0.3)


# ======================================================================================
# Movement and combat
# ======================================================================================
MV = "Movement and combat"


def _step_stone(r, k):
    p = 1 + 0.07 * (k - 1)
    b = buf(0.3)
    put(b, 0.0, click(r, 1700 * p, 2.2, 0.004, 0.03), 0.8)
    put(b, 0.0, thud(120 * p, 66, 0.045, 0.2, 0.03, 1.2), 0.9)
    put(b, 0.004, nbp(r, n_of(0.09), 700, 3200) * ex(n_of(0.09), 0.03), 0.35)
    put(b, 0.02, crackle(r, 0.07, 4, 2500, 7000, 10), 0.15)   # grit
    return reverb(b, IR_SHORT, 0.15)


def _step_snow(r, k):
    p = 1 + 0.06 * (k - 1)
    b = buf(0.3)
    put(b, 0.0, thud(95 * p, 55, 0.04, 0.2, 0.03, 1.0), 0.45)
    put(b, 0.0, nbp(r, n_of(0.04), 400, 1500) * ex(n_of(0.04), 0.012), 0.5)
    dur = 0.14
    cr = crackle(r, dur, 36, 2800, 7500, 6, 0.0015, 0.006, 0.9)         # packed-snow crunch
    put(b, 0.01, cr, 0.55)
    put(b, 0.02, nbp(r, n_of(0.1), 3500, 8000) * env_pts(n_of(0.1), [(0, 0), (.02, 1), (.1, 0)]), 0.12)
    return b


for _k in (1, 2, 3):
    SPECS.append((f"footstep_stone_{_k}", MV, "delver or monster walks on stone (pick one of three at random)", -3, 0.015,
                  (lambda r, k=_k: _step_stone(r, k))))
    SPECS.append((f"footstep_snow_{_k}", MV, "walking on snow in the Rimehollow (pick one of three at random)", -3, 0.015,
                  (lambda r, k=_k: _step_snow(r, k))))


@snd(MV, "dodge roll starts", -3)
def dodge_roll(r):
    b = buf(0.5)
    n = n_of(0.32)
    w = sweep_noise(r, n, [(0, 350), (0.18, 1500), (0.32, 700)], 1.4)
    put(b, 0.0, w * env_pts(n, [(0, 0), (.08, .8), (.18, 1), (.32, 0)]), 0.8)    # cloth and leather
    put(b, 0.0, lp(nz(n, r), 4000, 1) * env_pts(n, [(0, 0), (.12, .3), (.32, 0)]), 0.12)
    put(b, 0.28, thud(110, 60, 0.04, 0.15, 0.03), 0.55)                       # land and scuff
    put(b, 0.28, nbp(r, n_of(0.06), 800, 3500) * ex(n_of(0.06), 0.02), 0.3)
    return b


@snd(MV, "Vanguard axe swing", -3)
def axe_swing(r):
    b = buf(0.5)
    n = n_of(0.4)
    w = sweep_noise(r, n, [(0, 220), (0.18, 900), (0.4, 300)], 1.2)
    put(b, 0.0, w * env_pts(n, [(0, 0), (.1, .5), (.19, 1), (.4, 0)]), 1.0)
    put(b, 0.0, np.sin(2 * np.pi * phase_of(cv(n, [(0, 90), (.2, 140), (.4, 80)]), n)) * env_pts(n, [(0, 0), (.15, .4), (.4, 0)]), 0.4)
    return b


@snd(MV, "Striker twin-blade swing (two quick cuts)", -3)
def twinblade_swing(r):
    b = buf(0.4)
    for t0, up in ((0.0, 1.0), (0.085, 1.15)):
        n = n_of(0.12)
        w = sweep_noise(r, n, [(0, 1500 * up), (0.06, 3600 * up), (0.12, 2200 * up)], 2.0)
        put(b, t0, w * env_pts(n, [(0, 0), (.03, 1), (.12, 0)]), 0.9)
        put(b, t0 + 0.01, metal(5200 * up, 0.12, r, 0.03, 0.6), 0.06)       # a hint of steel
    return b


@snd(MV, "Ranger draws the bow (wood creak, string tension)", -3)
def bow_draw(r):
    b = buf(0.7)
    n = n_of(0.55)
    t = tt(n)
    stick = (np.sin(2 * np.pi * np.cumsum(cv(n, [(0, 14), (.55, 32)])) / SR) > 0.3).astype(float)
    cr = sweep_noise(r, n, [(0, 380), (0.55, 760)], 5.0) * smooth(stick, 3) * env_pts(n, [(0, 0), (.05, 1), (.5, 1), (.55, 0)])
    put(b, 0.0, cr, 0.7)
    ten = np.sin(2 * np.pi * phase_of(cv(n, [(0, 140), (.55, 210)]), n)) * (t / 0.55) * 0.15
    put(b, 0.0, ten * env_pts(n, [(0, 0), (.1, 1), (.5, 1), (.55, 0)]))
    put(b, 0.0, click(r, 700, 4, 0.01, 0.04), 0.25)
    return b


@snd(MV, "Ranger looses the arrow", -3)
def bow_release(r):
    b = buf(0.5)
    n = n_of(0.4)
    m = n_of(0.3)
    tw = additive(165, m, [(1, 1, 0.12), (2.01, 0.5, 0.07), (3.04, 0.3, 0.04), (4.1, 0.18, 0.025)], r) * ex(m, 10, 0.0006)
    put(b, 0.0, tw, 0.8)
    put(b, 0.0, hp(nz(n_of(0.03), r), 1800, 2) * ex(n_of(0.03), 0.008), 0.6)
    put(b, 0.005, sweep_noise(r, n_of(0.18), [(0, 3800), (0.18, 1500)], 2.5) * env_pts(n_of(0.18), [(0, 0), (.02, 1), (.18, 0)]), 0.45)
    return b


@snd(MV, "arrow hits (flesh, wood or ground)", -3)
def arrow_hit(r):
    b = buf(0.5)
    put(b, 0.0, thud(170, 85, 0.035, 0.2, 0.02, 1.3), 0.9)
    put(b, 0.0, click(r, 1300, 2.5, 0.005, 0.03), 0.7)
    m = n_of(0.3)
    t = tt(m)
    sh = np.sin(2 * np.pi * phase_of(720 * (1 + 0.02 * np.sin(2 * np.pi * 38 * t)), m)) * ex(m, 0.06, 0.001)   # shaft quivers
    put(b, 0.01, sh, 0.25)
    return b


@snd(MV, "sling stone released", -3)
def sling_stone(r):
    b = buf(0.5)
    n = n_of(0.22)
    t = tt(n)
    whirr = sweep_noise(r, n, [(0, 500), (0.2, 1100)], 4) * (1 + 0.6 * np.sin(2 * np.pi * 36 * t)) * env_pts(n, [(0, 0), (.1, .7), (.2, 1), (.22, 0)])
    put(b, 0.0, whirr, 0.5)
    put(b, 0.22, click(r, 2500, 2.5, 0.006, 0.03), 0.8)                  # leather snap
    put(b, 0.22, hp(nz(n_of(0.02), r), 2000, 2) * ex(n_of(0.02), 0.005), 0.5)
    put(b, 0.23, sweep_noise(r, n_of(0.15), [(0, 4500), (0.15, 2000)], 3) * ex(n_of(0.15), 0.05), 0.35)
    return b


@snd(MV, "a blow lands on flesh", -3)
def hit_flesh(r):
    b = buf(0.4)
    put(b, 0.0, thud(150, 58, 0.06, 0.3, 0.04, 1.4), 1.0)
    put(b, 0.0, lp(nz(n_of(0.1), r), 1600, 2) * ex(n_of(0.1), 0.035), 0.55)
    put(b, 0.0, click(r, 950, 2.0, 0.008, 0.04), 0.5)
    return b


@snd(MV, "a blow lands on armour (steel clang)", -3)
def hit_armour(r):
    b = buf(0.8)
    put(b, 0.0, metal(760, 0.7, r, 0.16, 1.0), 0.8)
    put(b, 0.0, click(r, 3200, 3, 0.004, 0.03), 0.7)
    put(b, 0.0, thud(180, 90, 0.03, 0.15, 0.02), 0.6)
    return reverb(b, IR_SHORT, 0.15)


@snd(MV, "Guard blocks a hit (shield takes it)", -3)
def guard_block(r):
    b = buf(0.5)
    put(b, 0.0, thud(105, 52, 0.07, 0.3, 0.03, 1.6), 1.0)
    put(b, 0.0, metal(420, 0.35, r, 0.07, 0.8), 0.55)
    put(b, 0.0, nbp(r, n_of(0.04), 500, 2500) * ex(n_of(0.04), 0.01), 0.7)
    put(b, 0.0, click(r, 1600, 3, 0.005, 0.03), 0.5)
    return b


@snd(MV, "telegraph cue, heavy hit: a rising tick", -3)
def telegraph_heavy(r):
    b = buf(0.8)
    times = [0.0, 0.15, 0.28, 0.385, 0.47, 0.54]
    for i, t in enumerate(times):
        f = 1100 * (1900 / 1100) ** (i / (len(times) - 1))
        m = n_of(0.05)
        s = mix(np.sin(2 * np.pi * phase_of(f, m)) * ex(m, 0.011, 0.0005), 0.5 * click(r, f * 1.5, 8, 0.004, 0.03))
        put(b, t, s, 0.55 + 0.09 * i)
    return b


@snd(MV, "telegraph cue, crushing hit: a two-note horn", -3)
def telegraph_crushing(r):
    b = buf(1.4)
    put(b, 0.0, horn(hz("A2"), 0.4, r, 0.05, 0.05), 0.8)
    put(b, 0.44, horn(hz("D3"), 0.7, r, 0.05, 0.14, 1300, 0.02), 1.0)
    put(b, 0.0, np.sin(2 * np.pi * phase_of(hz("A1"), n_of(0.4))) * 0.5, 0.5)
    put(b, 0.44, np.sin(2 * np.pi * phase_of(hz("D2"), n_of(0.7))) * env_pts(n_of(0.7), [(0, 0), (.05, 1), (.6, 1), (.7, 0)]), 0.5)
    return reverb(b, IR_SHORT, 0.15)


@snd(MV, "telegraph cue, lethal hit: a low rising drone", -3)
def telegraph_lethal(r):
    n = n_of(1.55)
    t = tt(n)
    f = cv(n, [(0, 55), (1.5, 112)], True)
    d = osc("saw", f, n, 0.0)
    d = sat(lp(d, 600, 2), 2.0)
    d += 0.9 * np.sin(2 * np.pi * phase_of(f * 0.5, n))
    trem = 1 + 0.35 * np.sin(2 * np.pi * np.cumsum(cv(n, [(0, 3), (1.5, 13)])) / SR)
    sh = sweep_noise(r, n, [(0, 300), (1.5, 2500)], 6) * (t / 1.5) ** 2
    e = env_pts(n, [(0, 0), (.15, .45), (1.4, 1), (1.55, 0.1)])
    return (d * trem * 0.7 + sh * 0.5) * e


# ---- class actives ----------------------------------------------------------------
CA = "Class actives"


@snd(CA, "Vanguard Shield Bash", -3)
def shield_bash(r):
    b = buf(0.8)
    n = n_of(0.18)
    put(b, 0.0, sweep_noise(r, n, [(0, 250), (0.18, 1100)], 1.5) * env_pts(n, [(0, 0), (.1, .8), (.18, 1)]), 0.6)   # rush
    put(b, 0.17, thud(95, 46, 0.09, 0.45, 0.03, 1.8), 1.0)
    put(b, 0.17, metal(520, 0.5, r, 0.1, 0.9), 0.6)
    put(b, 0.17, click(r, 1400, 2, 0.008, 0.05), 0.6)
    put(b, 0.17, nbp(r, n_of(0.06), 500, 3000) * ex(n_of(0.06), 0.015), 0.6)
    return reverb(b, IR_SHORT, 0.15)


@snd(CA, "Striker Sidestep", -3)
def sidestep(r):
    b = buf(0.3)
    n = n_of(0.17)
    put(b, 0.0, sweep_noise(r, n, [(0, 900), (0.1, 2800), (0.17, 1800)], 1.6) * env_pts(n, [(0, 0), (.05, 1), (.17, 0)]), 0.7)
    put(b, 0.12, nbp(r, n_of(0.06), 700, 3000) * ex(n_of(0.06), 0.018), 0.4)
    put(b, 0.12, thud(130, 80, 0.025, 0.1), 0.3)
    return b


@snd(CA, "Ranger Pinning Shot (shot that fixes a target)", -3)
def pinning_shot(r):
    b = buf(0.8)
    m = n_of(0.3)
    put(b, 0.0, additive(210, m, [(1, 1, 0.1), (2.01, 0.5, 0.06), (3.05, 0.3, 0.04)], r) * ex(m, 10, 0.0006), 0.7)
    put(b, 0.0, hp(nz(n_of(0.03), r), 1800, 2) * ex(n_of(0.03), 0.008), 0.5)
    put(b, 0.02, sweep_noise(r, n_of(0.12), [(0, 4200), (0.12, 1800)], 2.5) * ex(n_of(0.12), 0.04), 0.35)
    put(b, 0.14, thud(200, 90, 0.03, 0.12, 0.02), 0.7)            # bites in
    put(b, 0.14, metal(2300, 0.5, r, 0.12, 0.7), 0.35)            # the pin rings
    put(b, 0.14, click(r, 2800, 3, 0.004, 0.03), 0.5)
    return b


# ---- essence actives --------------------------------------------------------------
EA = "Essence actives"


@snd(EA, "Goblin essence: Snare Trap is set (arms after 30 ticks)", -3)
def snare_trap_arm(r):
    b = buf(0.8)
    for i, t in enumerate((0.0, 0.07, 0.13, 0.18)):                # ratchet
        put(b, t, click(r, 1800 + 350 * i, 5, 0.006, 0.03), 0.7)
        put(b, t, thud(240, 160, 0.01, 0.04), 0.3)
    m = n_of(0.35)
    put(b, 0.2, additive(310, m, [(1, 1, 0.12), (2.02, 0.4, 0.07)], r) * ex(m, 10, 0.001), 0.22)   # spring settling
    put(b, 0.22, nbp(r, n_of(0.12), 2500, 6000) * ex(n_of(0.12), 0.04), 0.12)                        # leaf dust
    return b


@snd(EA, "Snare Trap springs and roots an enemy", -3)
def snare_trap_snap(r):
    b = buf(0.6)
    put(b, 0.0, click(r, 2200, 3, 0.008, 0.05), 1.0)
    put(b, 0.0, metal(1500, 0.4, r, 0.06, 0.9), 0.6)
    put(b, 0.0, thud(170, 70, 0.04, 0.2, 0.03, 1.3), 0.8)
    put(b, 0.01, sweep_noise(r, n_of(0.1), [(0, 5000), (0.1, 1800)], 2) * ex(n_of(0.1), 0.03), 0.5)    # rope whip
    m = n_of(0.35)
    put(b, 0.04, additive(280, m, [(1, 1, 0.1), (2.3, 0.5, 0.06)], r) * ex(m, 10, 0.001), 0.3)
    return b


@snd(EA, "Goblin Slinger essence: Soft Step (unseen)", -3)
def soft_step(r):
    b = buf(0.9)
    n = n_of(0.7)
    t = tt(n)
    br = sweep_noise(r, n, [(0, 2600), (0.7, 500)], 1.0) * env_pts(n, [(0, 0), (.08, 1), (.35, .5), (.7, 0)])
    put(b, 0.0, br, 0.6)
    f = cv(n, [(0, 420), (0.7, 110)], True)
    put(b, 0.0, np.sin(2 * np.pi * phase_of(f, n)) * env_pts(n, [(0, 0), (.1, 1), (.7, 0)]), 0.35)
    put(b, 0.0, lp(np.sin(2 * np.pi * phase_of(f * 1.5, n)), 900, 1) * env_pts(n, [(0, 0), (.2, .5), (.7, 0)]), 0.15)
    return reverb(b, IR_ROOM, 0.3)


@snd(EA, "Razorhound essence: Lunge (red dash and slash)", -3)
def lunge(r):
    b = buf(0.5)
    n = n_of(0.2)
    put(b, 0.0, sweep_noise(r, n, [(0, 300), (0.15, 2800), (0.2, 3500)], 1.8) * env_pts(n, [(0, 0), (.1, .7), (.19, 1), (.2, 0)]), 0.9)
    put(b, 0.17, nbp(r, n_of(0.12), 2500, 9000) * ex(n_of(0.12), 0.03), 0.7)               # the slash
    put(b, 0.17, metal(2900, 0.3, r, 0.05, 0.5), 0.2)
    put(b, 0.17, thud(140, 70, 0.04, 0.2), 0.7)
    return b


@snd(EA, "Yeti essence: Frost Slam (white shock, 40 px)", -3)
def frost_slam(r):
    b = buf(1.5)
    put(b, 0.0, thud(80, 38, 0.14, 0.7, 0.05, 1.8), 1.0)
    put(b, 0.0, nbp(r, n_of(0.12), 80, 800) * ex(n_of(0.12), 0.04), 0.8)
    put(b, 0.01, crackle(r, 0.4, 30, 1800, 8000, 18, 0.004, 0.02, 0.8), 0.7)            # ice cracking out
    put(b, 0.02, shards(r, 0.5, 18, 2200, 7000, 0.04, 0.2, 1.0), 0.45)
    put(b, 0.04, glass(hz("D6"), 1.0, r, 0.5), 0.12)
    return reverb(b, IR_ROOM, 0.3)


def _howl(r, dur, f_lo, f_hi, vib_hz=5.5):
    n = n_of(dur)
    t = tt(n)
    f0 = cv(n, [(0, f_lo), (dur * 0.3, f_hi), (dur * 0.7, f_hi * 0.95), (dur, f_lo * 0.8)], True)
    f0 = f0 * (1 + 0.015 * np.sin(2 * np.pi * vib_hz * t))
    v = voice(r, f0, [(cv(n, [(0, 400), (dur * 0.4, 600), (dur, 380)], True), 6, 1.0),
                      (cv(n, [(0, 900), (dur * 0.4, 1100), (dur, 800)], True), 8, 0.5)], rough=0.12, rough_hz=30, breath=0.25, jitter=0.01)
    e = env_pts(n, [(0, 0), (dur * 0.2, 1), (dur * 0.7, 0.85), (dur, 0)])
    wind = sweep_noise(r, n, [(0, 700), (dur * 0.5, 1800), (dur, 900)], 1.2) * e
    return v * e, wind


@snd(EA, "Hoarfang essence: Winter Howl (48 px, stuns normal monsters)", -3)
def winter_howl(r):
    v, w = _howl(r, 1.3, 330, 520)
    b = v * 0.8 + w * 0.45
    b = np.concatenate([b, np.zeros(n_of(0.8))])
    sh = shards(r, 1.0, 14, 3000, 8000, 0.05, 0.2, 1.4)
    b[:len(sh)] += sh[:len(b)] * 0.15
    return reverb(b, IR_HALL, 0.28)


@snd(EA, "Hoarfang essence: Glacier Charge (96 px dash, knockback)", -3)
def glacier_charge(r):
    b = buf(1.0)
    n = n_of(0.5)
    t = tt(n)
    f = cv(n, [(0, 50), (0.35, 130), (0.5, 90)], True)
    rum = sat(lp(osc("saw", f, n, 0.0), 500, 2), 2.0) * env_pts(n, [(0, 0), (.1, .8), (.4, 1), (.5, 0)])
    put(b, 0.0, rum, 0.7)
    put(b, 0.0, sweep_noise(r, n, [(0, 400), (0.4, 3500)], 1.4) * env_pts(n, [(0, 0), (.25, .6), (.42, 1), (.5, 0)]), 0.6)   # ice scrape
    put(b, 0.0, crackle(r, 0.45, 24, 2000, 7000, 16, 0.003, 0.012, 1.0), 0.4)
    put(b, 0.44, thud(90, 42, 0.1, 0.5, 0.04, 1.7), 0.9)                                 # impact
    put(b, 0.44, shards(r, 0.3, 10, 2500, 7000, 0.04, 0.15, 1.2), 0.4)
    return reverb(b, IR_SHORT, 0.2)


# ======================================================================================
# Monsters: goblin (small, nasal), slinger (thin, sly), razorhound (bark and snarl), yeti (deep chest)
# ======================================================================================
MO = "Monsters"


def mk(r, dur, f0pts, fmts, env, **kw):
    n = n_of(dur)
    f0 = cv(n, f0pts, True)
    fm = [(cv(n, pts, True), q, g) for pts, q, g in fmts]
    v = voice(r, f0, fm, **kw)
    e = env(n) if callable(env) else env_pts(n, env)
    return v * e


GOB = [([(0, 700), (1, 700)], 6, 1.0), ([(0, 1700), (1, 1700)], 8, 0.7), ([(0, 2600), (1, 2600)], 10, 0.4)]


def _gob(a, b_, c):
    return [([(0, a), (1, a)], 6, 1.0), ([(0, b_), (1, b_)], 8, 0.7), ([(0, c), (1, c)], 10, 0.4)]


@snd(MO, "goblin notices a delver", -3)
def goblin_alert(r):
    f = [(0, 300), (.1, 380), (.18, 320), (.3, 420), (.4, 350), (.55, 450)]
    e = lambda n: bump_env(n, [0.0, 0.17, 0.33], [0.13, 0.13, 0.2], [0.9, 0.8, 1.0])
    return mk(r, 0.55, f, GOB, e, rough=0.4, rough_hz=55, breath=0.08, tilt=3000)


@snd(MO, "goblin attacks (swing or stab)", -3)
def goblin_attack(r):
    v = mk(r, 0.3, [(0, 340), (.1, 300), (.3, 200)], _gob(500, 1500, 2500), [(0, 0), (.02, 1), (.14, .8), (.3, 0)], rough=0.5, rough_hz=60, breath=0.2)
    return v


@snd(MO, "goblin is hurt", -3)
def goblin_hurt(r):
    return mk(r, 0.32, [(0, 380), (.08, 420), (.32, 230)], _gob(650, 1900, 2700), [(0, 0), (.02, 1), (.12, .9), (.32, 0)], rough=0.35, rough_hz=48, breath=0.1)


@snd(MO, "goblin dies", -3)
def goblin_death(r):
    v = mk(r, 0.85, [(0, 330), (.15, 360), (.5, 150), (.85, 80)], _gob(700, 1500, 2500), [(0, 0), (.03, 1), (.35, .8), (.85, 0)], rough=0.5, rough_hz=36, breath=0.25)
    b = np.concatenate([v, np.zeros(n_of(0.2))])
    put(b, 0.7, thud(110, 60, 0.04, 0.15), 0.3)
    return b


SLG = lambda a, b_, c: [([(0, a), (1, a)], 7, 1.0), ([(0, b_), (1, b_)], 9, 0.8), ([(0, c), (1, c)], 11, 0.5)]


@snd(MO, "goblin slinger notices a delver", -3)
def slinger_alert(r):
    f = [(0, 400), (.1, 470), (.2, 420), (.34, 520), (.5, 440)]
    e = lambda n: bump_env(n, [0.0, 0.16, 0.3], [0.12, 0.12, 0.2], [0.8, 0.9, 1.0])
    v = mk(r, 0.5, f, SLG(380, 2300, 3100), e, rough=0.35, rough_hz=62, breath=0.25, tilt=3500)
    return v


@snd(MO, "goblin slinger throws or slings", -3)
def slinger_attack(r):
    return mk(r, 0.28, [(0, 450), (.1, 520), (.28, 330)], SLG(450, 2100, 3000), [(0, 0), (.02, 1), (.12, .8), (.28, 0)], rough=0.4, rough_hz=70, breath=0.25)


@snd(MO, "goblin slinger is hurt", -3)
def slinger_hurt(r):
    return mk(r, 0.3, [(0, 500), (.07, 560), (.3, 320)], SLG(420, 2200, 3000), [(0, 0), (.02, 1), (.1, .9), (.3, 0)], rough=0.3, rough_hz=55, breath=0.12)


@snd(MO, "goblin slinger dies", -3)
def slinger_death(r):
    v = mk(r, 0.8, [(0, 480), (.15, 520), (.5, 220), (.8, 110)], SLG(450, 2000, 2800), [(0, 0), (.03, 1), (.35, .7), (.8, 0)], rough=0.45, rough_hz=40, breath=0.3)
    b = np.concatenate([v, np.zeros(n_of(0.2))])
    put(b, 0.68, thud(120, 65, 0.035, 0.12), 0.25)
    return b


HND = lambda a, b_, c: [([(0, a), (1, a)], 4, 1.0), ([(0, b_), (1, b_)], 6, 0.7), ([(0, c), (1, c)], 8, 0.4)]


@snd(MO, "razorhound notices a delver (growl into a bark)", -3)
def razorhound_alert(r):
    n = n_of(0.75)
    f0 = [(0, 120), (.3, 135), (.42, 260), (.5, 190), (.75, 150)]
    fm = [([(0, 450), (.4, 450), (.45, 850), (.75, 600)], 5, 1.0), ([(0, 1100), (.45, 1300), (.75, 1000)], 7, 0.6), ([(0, 2400), (.75, 2400)], 9, 0.3)]
    e = lambda n: env_pts(n, [(0, 0), (.04, .5), (.3, .6), (.4, .7), (.45, 1), (.62, .5), (.75, 0)])
    return mk(r, 0.75, f0, fm, e, rough=0.65, rough_hz=38, breath=0.3, tilt=3000, sub=0.3)


@snd(MO, "razorhound snaps or lunges", -3)
def razorhound_attack(r):
    v = mk(r, 0.32, [(0, 210), (.06, 280), (.32, 160)], HND(800, 1300, 2500), [(0, 0), (.015, 1), (.12, .75), (.32, 0)], rough=0.6, rough_hz=42, breath=0.4)
    b = np.concatenate([v, np.zeros(n_of(0.1))])
    put(b, 0.0, click(r, 3500, 5, 0.004, 0.03), 0.35)      # teeth
    return b


@snd(MO, "razorhound is hurt (a yelp)", -3)
def razorhound_hurt(r):
    return mk(r, 0.3, [(0, 700), (.06, 820), (.3, 480)], HND(900, 1800, 3000), [(0, 0), (.015, 1), (.12, .9), (.3, 0)], rough=0.2, rough_hz=50, breath=0.1)


@snd(MO, "razorhound dies (a falling whine)", -3)
def razorhound_death(r):
    n = n_of(0.9)
    v = mk(r, 0.9, [(0, 650), (.1, 700), (.5, 380), (.9, 150)], HND(800, 1600, 2800), [(0, 0), (.03, 1), (.35, .75), (.9, 0)], rough=0.25, rough_hz=30, breath=0.35)
    b = np.concatenate([v, np.zeros(n_of(0.2))])
    put(b, 0.8, thud(100, 55, 0.05, 0.2), 0.4)
    return b


YET = lambda a, b_, c: [([(0, a), (1, a)], 4, 1.0), ([(0, b_), (1, b_)], 5, 0.7), ([(0, c), (1, c)], 8, 0.3)]


@snd(MO, "yeti notices a delver (low roar)", -3)
def yeti_alert(r):
    n = n_of(1.0)
    fm = [([(0, 450), (.5, 650), (1.0, 420)], 4, 1.0), ([(0, 850), (.5, 1000), (1.0, 800)], 5, 0.7), ([(0, 2300), (1, 2300)], 8, 0.3)]
    v = mk(r, 1.0, [(0, 70), (.3, 105), (.7, 95), (1.0, 62)], fm, [(0, 0), (.1, .8), (.35, 1), (.8, .8), (1.0, 0)], rough=0.45, rough_hz=26, breath=0.3, tilt=2000, sub=0.4)
    b = v + 0.2 * sweep_noise(r, n, [(0, 400), (1, 900)], 1.0) * env_pts(n, [(0, 0), (.3, 1), (1, 0)])
    return reverb(b, IR_ROOM, 0.2)


@snd(MO, "yeti attacks (grunt and heavy swing)", -3)
def yeti_attack(r):
    b = buf(0.7)
    v = mk(r, 0.35, [(0, 105), (.1, 120), (.35, 70)], YET(550, 900, 2300), [(0, 0), (.03, 1), (.15, .8), (.35, 0)], rough=0.4, rough_hz=30, breath=0.3, sub=0.4)
    put(b, 0.0, v, 0.8)
    n = n_of(0.3)
    put(b, 0.05, sweep_noise(r, n, [(0, 180), (0.15, 700), (0.3, 250)], 1.2) * env_pts(n, [(0, 0), (.15, 1), (.3, 0)]), 0.7)
    return b


@snd(MO, "yeti is hurt (a groan)", -3)
def yeti_hurt(r):
    return mk(r, 0.5, [(0, 120), (.1, 130), (.5, 70)], YET(500, 850, 2300), [(0, 0), (.03, 1), (.2, .9), (.5, 0)], rough=0.35, rough_hz=28, breath=0.25, sub=0.35)


@snd(MO, "yeti dies (long fall and thud)", -3)
def yeti_death(r):
    v = mk(r, 1.4, [(0, 110), (.2, 125), (.8, 60), (1.4, 38)], YET(500, 800, 2200), [(0, 0), (.05, 1), (.6, .8), (1.4, 0)], rough=0.55, rough_hz=24, breath=0.35, sub=0.4)
    b = np.concatenate([v, np.zeros(n_of(0.6))])
    put(b, 1.2, thud(70, 36, 0.14, 0.6, 0.05, 1.8), 1.0)
    put(b, 1.2, nbp(r, n_of(0.1), 100, 900) * ex(n_of(0.1), 0.04), 0.5)
    return reverb(b, IR_ROOM, 0.2)


# ======================================================================================
# Hoarfang the Tyrant
# ======================================================================================
HF = "Hoarfang"


def _beast(r, dur, f0pts, f1pts, f2pts, env, rough=0.6, rough_hz=28, breath=0.25, sub=0.6):
    n = n_of(dur)
    f0 = cv(n, f0pts, True)
    fm = [(cv(n, f1pts, True), 4, 1.0), (cv(n, f2pts, True), 5, 0.7), (np.full(n, 2400.0), 8, 0.3)]
    v = voice(r, f0, fm, rough=rough, rough_hz=rough_hz, breath=breath, tilt=2200, sub=sub)
    return v * env_pts(n, env)


@snd(HF, "Hoarfang roars (phase start and aggro)", -3)
def hoarfang_roar(r):
    dur = 2.0
    v = _beast(r, dur, [(0, 55), (.3, 95), (1.0, 85), (2.0, 42)], [(0, 500), (.6, 900), (2.0, 400)],
               [(0, 1100), (.6, 1300), (2.0, 800)], [(0, 0), (.15, .9), (.5, 1), (1.5, .8), (2.0, 0)])
    n = len(v)
    w = sweep_noise(r, n, [(0, 500), (0.8, 1800), (2.0, 600)], 1.0) * env_pts(n, [(0, 0), (.3, .8), (1.3, .7), (2.0, 0)])
    b = np.concatenate([v * 0.8 + w * 0.2, np.zeros(n_of(1.0))])
    put(b, 0.3, crackle(r, 1.2, 22, 2000, 6000, 14, 0.004, 0.015, 1.0), 0.25)
    return reverb(b, IR_HALL, 0.35)


@snd(HF, "Hoarfang Cleave (cone, heavy)", -3)
def hoarfang_cleave(r):
    b = buf(1.0)
    n = n_of(0.35)
    put(b, 0.0, sweep_noise(r, n, [(0, 160), (0.18, 800), (0.35, 250)], 1.1) * env_pts(n, [(0, 0), (.12, .7), (.2, 1), (.35, 0)]), 1.0)
    for i, t in enumerate((0.15, 0.185, 0.22)):                                      # three claws raking
        m = n_of(0.1)
        put(b, t, sweep_noise(r, m, [(0, 4500), (0.1, 2000)], 2.5) * ex(m, 0.03), 0.4)
    put(b, 0.22, thud(100, 50, 0.07, 0.4, 0.03, 1.8), 1.0)
    put(b, 0.22, nbp(r, n_of(0.08), 300, 2500) * ex(n_of(0.08), 0.02), 0.6)
    return reverb(b, IR_ROOM, 0.2)


@snd(HF, "Hoarfang Charge (line, crushing)", -3)
def hoarfang_charge(r):
    b = buf(1.5)
    g = _beast(r, 0.7, [(0, 70), (.4, 110), (.7, 90)], [(0, 450), (.7, 700)], [(0, 900), (.7, 1100)], [(0, 0), (.1, 1), (.5, 1), (.7, 0)], rough=0.55)
    put(b, 0.0, g, 0.7)
    for t in (0.2, 0.38, 0.52, 0.64, 0.75, 0.84):                                  # accelerating stomps
        put(b, t, thud(85, 42, 0.07, 0.3, 0.03, 1.6), 0.55 + 0.4 * t)
    n = n_of(0.9)
    put(b, 0.0, sweep_noise(r, n, [(0, 300), (0.7, 2500), (0.9, 800)], 1.3) * env_pts(n, [(0, 0), (.4, .6), (.7, 1), (.9, 0)]), 0.5)
    put(b, 0.85, thud(80, 36, 0.12, 0.6, 0.05, 1.9), 0.9)
    return reverb(b, IR_ROOM, 0.2)


@snd(HF, "Hoarfang Icefall (ring and field, lethal)", -3)
def hoarfang_icefall(r):
    b = buf(3.0)
    put(b, 0.0, shards(r, 1.5, 70, 1800, 7500, 0.04, 0.3, 1.2), 0.5)                 # glass rain building
    put(b, 0.0, crackle(r, 1.6, 55, 1500, 6500, 16, 0.004, 0.02, 0.7), 0.35)
    n = n_of(1.6)
    put(b, 0.0, sweep_noise(r, n, [(0, 600), (1.5, 3500)], 1.5) * env_pts(n, [(0, 0), (1.4, 1), (1.6, .2)]) , 0.3)
    put(b, 0.0, sat(lp(osc("saw", cv(n, [(0, 45), (1.5, 80)], True), n, 0.0), 400, 2), 2) * env_pts(n, [(0, 0), (1.4, 1), (1.6, 0)]), 0.45)
    put(b, 1.55, thud(70, 32, 0.2, 1.0, 0.06, 2.0), 1.0)                           # the crash
    put(b, 1.55, nbp(r, n_of(0.3), 100, 3000) * ex(n_of(0.3), 0.08), 0.7)
    put(b, 1.55, shards(r, 0.9, 50, 1500, 8000, 0.05, 0.25, 1.0), 0.6)
    put(b, 1.58, crackle(r, 0.8, 40, 1500, 7000, 16, 0.004, 0.02, 1.0), 0.4)
    put(b, 1.6, bell(hz("D4"), 1.4, r, 0.3, 1.4), 0.15)
    return reverb(b, IR_HALL, 0.3)


@snd(HF, "Hoarfang Winter Howl (48 px lethal: interrupt it or leave)", -3)
def hoarfang_winter_howl(r):
    dur = 2.4
    n = n_of(dur)
    t = tt(n)
    f0 = cv(n, [(0, 90), (.5, 175), (1.7, 170), (2.4, 75)], True) * (1 + 0.012 * np.sin(2 * np.pi * 5 * t))
    fm = [(cv(n, [(0, 380), (.8, 620), (2.4, 360)], True), 5, 1.0), (cv(n, [(0, 850), (.8, 1100), (2.4, 750)], True), 6, 0.6)]
    v = voice(r, f0, fm, rough=0.35, rough_hz=24, breath=0.3, tilt=2000, sub=0.7)
    e = env_pts(n, [(0, 0), (.3, 1), (1.8, .9), (2.4, 0)])
    wind = sweep_noise(r, n, [(0, 500), (1.0, 2200), (2.4, 800)], 1.0) * e
    sh = shards(r, 2.0, 20, 3000, 8500, 0.06, 0.25, 0.8)
    b = np.concatenate([v * e * 0.8 + wind * 0.5, np.zeros(n_of(1.2))])
    b += sh[:len(b)] * 0.18 if len(sh) >= len(b) else np.pad(sh, (0, len(b) - len(sh))) * 0.18
    return reverb(b, IR_HALL, 0.4)


@snd(HF, "Hoarfang is staggered (interrupted)", -3)
def hoarfang_stagger(r):
    v = _beast(r, 0.9, [(0, 130), (.1, 150), (.9, 55)], [(0, 520), (.9, 380)], [(0, 1000), (.9, 800)], [(0, 0), (.04, 1), (.4, .8), (.9, 0)], rough=0.5, breath=0.3)
    b = np.concatenate([v, np.zeros(n_of(0.7))])
    put(b, 0.0, thud(90, 44, 0.1, 0.5, 0.04, 1.7), 0.9)
    put(b, 0.0, crackle(r, 0.5, 18, 1500, 5500, 14, 0.004, 0.02, 1.3), 0.4)
    put(b, 0.55, thud(70, 36, 0.12, 0.5, 0.05, 1.8), 0.7)               # knee drops
    return reverb(b, IR_ROOM, 0.25)


@snd(HF, "Hoarfang dies (the rift is won)", -3)
def hoarfang_death(r):
    dur = 2.8
    v = _beast(r, dur, [(0, 100), (.2, 110), (1.2, 55), (2.8, 28)], [(0, 520), (2.8, 300)], [(0, 1000), (2.8, 600)],
               [(0, 0), (.06, 1), (1.2, .85), (2.8, 0)], rough=0.6, rough_hz=22, breath=0.35)
    b = np.concatenate([v * 0.9, np.zeros(n_of(2.0))])
    put(b, 2.2, thud(60, 30, 0.25, 1.2, 0.08, 2.0), 1.0)                          # the fall
    put(b, 2.2, nbp(r, n_of(0.4), 80, 2500) * ex(n_of(0.4), 0.1), 0.6)
    put(b, 2.3, shards(r, 1.5, 70, 1500, 8000, 0.06, 0.3, 0.8), 0.5)              # frost shatters
    put(b, 2.3, crackle(r, 1.0, 40, 1500, 6000, 16, 0.004, 0.02, 0.8), 0.35)
    put(b, 2.5, bell(hz("D3"), 2.0, r, 0.3, 1.8), 0.2)
    return reverb(b, IR_HALL, 0.35)


# ======================================================================================
# Character moments
# ======================================================================================
CM = "Character moments"


@snd(CM, "the first kill of a monster type (XP milestone)", -3)
def first_kill(r):
    b = buf(1.5)
    put(b, 0.0, thud(120, 60, 0.05, 0.25, 0.03, 1.3), 0.5)
    put(b, 0.08, bell(hz("D5"), 1.2, r, 0.9, 0.9), 0.75)
    put(b, 0.22, bell(hz("A5"), 1.2, r, 0.9, 0.9), 0.75)
    put(b, 0.22, glass(hz("F6"), 0.8, r, 0.25), 0.15)
    return reverb(b, IR_ROOM, 0.3)


@snd(CM, "an essence orb appears from a kill", -3)
def essence_orb_appear(r):
    b = buf(1.6)
    n = n_of(0.9)
    t = tt(n)
    f = np.geomspace(500, 2400, n)
    sh = (np.sin(2 * np.pi * phase_of(f, n)) + 0.3 * np.sin(2 * np.pi * phase_of(f * 2.01, n))) * (1 + 0.4 * np.sin(2 * np.pi * 9 * t)) * env_pts(n, [(0, 0), (.5, .6), (.85, 1), (.9, 0)])
    put(b, 0.0, sh, 0.35)
    for i, nme in enumerate(("A5", "D6", "F6")):
        put(b, 0.55 + 0.1 * i, glass(hz(nme), 0.9, r, 0.4), 0.45)
    put(b, 0.55, shards(r, 0.5, 14, 3500, 8000, 0.05, 0.2, 1.0), 0.2)
    return reverb(b, IR_HALL, 0.35)


@snd(CM, "the orb is absorbed (taken into the character)", -3)
def essence_absorb(r):
    b = buf(1.5)
    n = n_of(0.55)
    t = tt(n)
    f = np.geomspace(3000, 420, n)
    s = (np.sin(2 * np.pi * phase_of(f, n)) + 0.3 * np.sin(2 * np.pi * phase_of(f * 1.5, n))) * (1 + 0.3 * np.sin(2 * np.pi * 14 * t)) * env_pts(n, [(0, 0), (.45, 1), (.55, 0.6)])
    put(b, 0.0, s, 0.4)
    put(b, 0.0, sweep_noise(r, n, [(0, 6000), (0.55, 700)], 2.5) * env_pts(n, [(0, 0), (.45, 1), (.55, 0)]), 0.25)
    put(b, 0.55, thud(110, 55, 0.07, 0.4, 0.03, 1.4), 0.85)
    put(b, 0.56, bell(hz("D4"), 1.0, r, 0.6, 1.1), 0.5)
    put(b, 0.56, bell(hz("A4"), 1.0, r, 0.6, 1.0), 0.35)
    return reverb(b, IR_ROOM, 0.3)


@snd(CM, "level up", -3)
def level_up(r):
    b = buf(2.0)
    for i, nme in enumerate(("D4", "F4", "A4", "D5")):
        put(b, 0.09 * i, pluck(hz(nme), 0.5, r, 0.2, 0.8, 14), 0.7)
        put(b, 0.09 * i, bell(hz(nme) * 2, 0.7, r, 0.7, 0.5), 0.35)
    put(b, 0.4, bell(hz("D5"), 1.5, r, 0.9, 1.3), 0.7)
    put(b, 0.4, bell(hz("A5"), 1.5, r, 0.9, 1.1), 0.5)
    put(b, 0.4, bell(hz("F6"), 1.2, r, 0.7, 0.8), 0.2)
    put(b, 0.4, thud(100, 50, 0.08, 0.5, 0.04, 1.3), 0.5)
    put(b, 0.4, shards(r, 0.9, 20, 3500, 9000, 0.05, 0.25, 1.0), 0.2)
    return reverb(b, IR_HALL, 0.3)


@snd(CM, "your character dies (death sting)", -3)
def death_sting(r):
    b = buf(3.8)
    n = n_of(3.0)
    pad = sum(osc("saw", hz(nme) * (1 + c / 1200), n, r.random()) for nme in ("D2", "Ab2") for c in (-9, 9))   # D and A-flat: a tritone
    pad = lp(pad, 500, 2) * env_pts(n, [(0, 0), (.08, 1), (1.0, .7), (3.0, 0)]) * 0.12
    put(b, 0.0, pad)
    put(b, 0.0, thud(70, 33, 0.2, 1.0, 0.05, 2.0), 1.0)
    put(b, 0.02, bell(hz("D3"), 3.4, r, 0.35, 2.0), 0.7)
    put(b, 0.02, bell(hz("Ab3"), 3.0, r, 0.25, 1.6), 0.3)
    put(b, 0.0, nbp(r, n_of(0.3), 60, 600) * ex(n_of(0.3), 0.08), 0.5)
    return reverb(b, IR_HALL, 0.4)


@snd(CM, "the spoils window opens (loot and results)", -3)
def spoils_open(r):
    b = buf(1.8)
    n = n_of(0.35)
    cr = sweep_noise(r, n, [(0, 300), (0.35, 650)], 5) * smooth((np.sin(2 * np.pi * np.cumsum(cv(n, [(0, 10), (.35, 22)])) / SR) > 0.2).astype(float), 3) * env_pts(n, [(0, 0), (.04, 1), (.3, 1), (.35, 0)])
    put(b, 0.0, cr, 0.5)                                             # the lid creaks open
    put(b, 0.33, thud(130, 70, 0.04, 0.2, 0.03), 0.5)                 # latch
    put(b, 0.33, click(r, 2600, 3, 0.005, 0.03), 0.5)
    put(b, 0.36, shards(r, 0.7, 26, 2500, 7500, 0.05, 0.25, 1.2), 0.5)
    for i, nme in enumerate(("D4", "A4", "D5", "F5")):
        put(b, 0.4 + 0.03 * i, glass(hz(nme), 1.1, r, 0.5), 0.35)
    return reverb(b, IR_ROOM, 0.3)


# ======================================================================================
# End states
# ======================================================================================
ES = "End states"


@snd(ES, "the rift is cleared (victory)", -3)
def rift_clear(r):
    b = buf(4.5)
    n = n_of(3.2)
    chord = sum(osc("saw", hz(nme) * (1 + c / 1200), n, r.random()) for nme in ("D3", "A3", "D4", "F#4") for c in (-7, 7))
    chord = lp(chord, 1500, 2) * env_pts(n, [(0, 0), (.25, 1), (1.6, .8), (3.2, 0)]) * 0.08
    put(b, 0.0, chord)
    put(b, 0.0, horn(hz("D3"), 1.3, r, 0.08, 0.2, 1500, 0.02), 0.5)
    put(b, 0.5, horn(hz("A3"), 1.2, r, 0.08, 0.3, 1500, 0.02), 0.5)
    put(b, 0.0, thud(90, 44, 0.12, 0.6, 0.04, 1.5), 0.8)
    for i, nme in enumerate(("D5", "F#5", "A5", "D6")):
        put(b, 0.7 + 0.14 * i, bell(hz(nme), 2.5, r, 0.9, 1.4), 0.55)
    put(b, 1.3, shards(r, 1.5, 36, 3000, 9000, 0.06, 0.3, 0.9), 0.3)
    return reverb(b, IR_HALL, 0.4)


@snd(ES, "the party is wiped (defeat)", -3)
def wipe(r):
    b = buf(4.5)
    n = n_of(3.5)
    pad = sum(osc("saw", hz(nme) * (1 + c / 1200), n, r.random()) for nme in ("D2", "A2", "C3") for c in (-10, 10))
    pad = lp(pad, 380, 2) * env_pts(n, [(0, 0), (.2, 1), (1.2, .8), (3.5, 0)]) * 0.14
    put(b, 0.0, pad)
    for i, (nme, t) in enumerate((("D3", 0.0), ("A2", 0.85), ("D2", 1.8))):          # a falling toll
        put(b, t, bell(hz(nme), 3.0, r, 0.25, 2.0), 0.75)
        put(b, t, thud(hz(nme), hz(nme) * 0.5, 0.12, 0.6, 0.05, 1.3), 0.5)
    put(b, 0.0, sweep_noise(r, n, [(0, 900), (3.5, 200)], 1.0) * env_pts(n, [(0, 0), (.3, 1), (3.5, 0)]), 0.12)
    return reverb(b, IR_HALL, 0.45)


@snd(ES, "Hoarfang enrages (the fight turns lethal)", -3)
def enrage(r):
    b = buf(3.0)
    h = horn(hz("D2"), 1.4, r, 0.1, 0.25, 1100, 0.03)
    put(b, 0.0, h, 0.9)
    put(b, 0.0, horn(hz("Ab2"), 1.4, r, 0.1, 0.25, 1100, 0.03), 0.6)                  # tritone horn pair
    v = _beast(r, 1.6, [(0, 60), (.4, 100), (1.2, 92), (1.6, 52)], [(0, 520), (.6, 950), (1.6, 450)], [(0, 1100), (.6, 1350), (1.6, 850)],
               [(0, 0), (.2, .9), (.5, 1), (1.2, .9), (1.6, 0)], rough=0.7)
    put(b, 0.25, v, 0.8)
    for i, t in enumerate((0.0, 0.5, 0.95, 1.3, 1.6)):                                # drum hits accelerating
        put(b, t, thud(90, 44, 0.1, 0.5, 0.04, 1.8), 0.9 - 0.04 * i)
    put(b, 0.2, crackle(r, 1.4, 30, 1500, 6000, 14, 0.004, 0.02, 1.0), 0.25)
    return reverb(b, IR_HALL, 0.3)


# ======================================================================================

def main(argv: list[str] | None = None) -> None:
    names = set(argv or [])
    for name, group, event, peak_db, fout, fn in SPECS:
        if names and name not in names:
            continue
        x = fn(R(name))
        x = finish(np.asarray(x, dtype=float), peak_db, fout, lufs_target=-20.0 if group == UI else -17.0)
        write_wav(name, x, desc=f"{name} ({group})", event=event, group=group, sub="sfx")
    print(f"sfx: {len(SPECS)} sounds")


if __name__ == "__main__":
    main(sys.argv[1:])
