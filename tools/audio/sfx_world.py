"""World events of a Bell descent (C1 as amended for M2): the floor clock's toll, the quake, the rift's
mouth, the 90-tick channel, passing through a mouth, the collapse's pulse and the warden's three rolls, a
trap's tell; and the M2 classes and essences: the Mender's hammer and Mend, the Caster's focus and Spark,
the Slime's Mire and the Burrow Gnome's Stonecloak.

    python tools/audio/sfx_world.py [name ...]

Mono OGG one-shots in sfx/ with the creature sounds' 12 ms lead and 20 ms tail (voices_full.lead), so
they are small in the web build's first load. Levels: -17 LUFS, never past -3 dBFS, as the other
one-shots. Every sound is a seeded function of its name.
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import numpy as np

from dsp import add_at, brown, hz, lp, hp, n_of, reverb, sat, tt, write_ogg
from instruments import IR_HALL, IR_ROOM, bell, click, mix, thud
from voices import R, cv, ex, finish, glass, nbp, shards, sweep_noise

G_WORLD = "World events"
QUALITY = 0.6


def lead(x: np.ndarray) -> np.ndarray:
    return np.concatenate([np.zeros(n_of(0.012)), x, np.zeros(n_of(0.02))])


def buf(sec: float) -> np.ndarray:
    return np.zeros(n_of(sec))


def put(b: np.ndarray, t: float, s: np.ndarray, g: float = 1.0) -> None:
    add_at(b, n_of(t), s * g)


def bell_toll(r):
    """One bronze toll, the last ten seconds of a floor: the Bell's own bell (stinger_bell_tolls),
    shorter, so ten in a row each ring out under the next."""
    b = buf(2.4)
    put(b, 0.0, bell(hz("D3"), 2.3, r, 0.7, 1.0), 0.7)
    put(b, 0.0, bell(hz("D3") * 1.004, 2.3, r, 0.4, 0.9), 0.4)       # the beat of an imperfect casting
    put(b, 0.0, bell(hz("A2"), 2.0, r, 0.3, 1.1), 0.3)
    put(b, 0.0, click(r, 900, 3, 0.006, 0.03), 0.25)                  # the clapper
    return reverb(b, IR_HALL, 0.25)[:n_of(2.6)]


def quake_rumble(r):
    """The quake that opens a rift (90 ticks): a deep rumble that swells and settles, stones knocking."""
    d = 3.0
    n = n_of(d)
    body = lp(brown(n, r), 140, 4) * cv(n, [(0, 0), (0.25, 1.0), (1.6, 0.85), (d, 0)])
    body = sat(body / (np.max(np.abs(body)) + 1e-12) * 1.6, 1.2)
    b = buf(d + 0.5)
    put(b, 0.0, body, 0.9)
    put(b, 0.0, thud(70, 34, 0.35, 1.2, 0.05, 1.2), 0.7)
    stones = np.zeros(n)
    for _ in range(26):
        t = r.uniform(0.1, 2.6)
        s = click(r, r.uniform(500, 1400), 4, r.uniform(0.01, 0.03), 0.08)
        add_at(stones, n_of(t), s * r.uniform(0.08, 0.25))
    put(b, 0.0, stones, 1.0)
    return reverb(b, IR_ROOM, 0.2)


def rift_mouth(r):
    """A rift's mouth shows at the edge of sight: a low tear in the air and a cold glass shimmer."""
    d = 2.4
    n = n_of(d)
    tear = sweep_noise(r, n, [(0, 200), (0.5, 900), (d, 300)], 4.0) * cv(n, [(0, 0), (0.15, 1), (1.2, 0.6), (d, 0)])
    hum = np.sin(2 * np.pi * hz("D2") * tt(n)) * cv(n, [(0, 0), (0.4, 0.6), (d, 0)])
    b = buf(d + 0.6)
    put(b, 0.0, tear, 0.5)
    put(b, 0.0, hum, 0.5)
    put(b, 0.3, shards(r, 1.6, 22, 2400, 7000, 0.04, 0.2, 1.4), 0.35)
    put(b, 0.2, glass(hz("A5"), 1.8, r, 0.5), 0.25)
    return reverb(b, IR_HALL, 0.35)


def rift_channel(r):
    """The 90-tick channel at a mouth (three seconds): a rising draw of air and bells building to the step."""
    d = 3.0
    n = n_of(d)
    draw = sweep_noise(r, n, [(0, 250), (d, 3200)], 3.0) * cv(n, [(0, 0), (0.3, 0.4), (d - 0.15, 1.0), (d, 0)])
    rise = np.sin(2 * np.pi * np.cumsum(cv(n, [(0, hz("D3")), (d, hz("D4"))], True)) / 44100.0)
    rise = rise * cv(n, [(0, 0), (1.0, 0.3), (d, 0.7)])
    b = buf(d + 0.8)
    put(b, 0.0, draw, 0.6)
    put(b, 0.0, rise, 0.35)
    for k, (t, note) in enumerate(((0.6, "D5"), (1.3, "F5"), (1.9, "A5"), (2.45, "D6"))):
        put(b, t, bell(hz(note), 1.2, r, 0.8, 0.6), 0.18 + 0.05 * k)
    return reverb(b, IR_HALL, 0.3)


def rift_pass(r):
    """Through a mouth, in or out: a rush of air that closes behind."""
    d = 1.3
    n = n_of(d)
    rush = sweep_noise(r, n, [(0, 3000), (0.35, 900), (d, 200)], 2.5) * cv(n, [(0, 0), (0.08, 1.0), (0.6, 0.5), (d, 0)])
    b = buf(d + 0.4)
    put(b, 0.0, rush, 0.8)
    put(b, 0.05, thud(90, 45, 0.18, 0.6, 0.04, 0.8), 0.45)
    put(b, 0.1, glass(hz("D5"), 0.9, r, 0.3), 0.15)
    return reverb(b, IR_ROOM, 0.25)


def rift_collapse(r):
    """One pulse of a rift's collapse (fixed damage to everyone inside): stone grinding shut and a hard knock."""
    d = 1.4
    n = n_of(d)
    grind = hp(lp(r.standard_normal(n), 900, 2), 120, 2) * cv(n, [(0, 0), (0.05, 1.0), (0.5, 0.4), (d, 0)])
    b = buf(d + 0.4)
    put(b, 0.0, grind, 0.5)
    put(b, 0.0, thud(80, 38, 0.25, 0.9, 0.04, 1.4), 0.9)
    put(b, 0.02, click(r, 600, 3, 0.02, 0.06), 0.4)
    put(b, 0.05, nbp(r, n_of(0.5), 1500, 5000) * ex(n_of(0.5), 0.08), 0.2)
    return reverb(b, IR_ROOM, 0.2)


def warden_roll(r):
    """The warden's three rolls revealed (the relay's stamp): three soft chimes, rising."""
    b = buf(1.8)
    for i, note in enumerate(("D5", "A5", "D6")):
        put(b, 0.18 * i, glass(hz(note), 1.0, r, 0.35), 0.5)
        put(b, 0.18 * i, bell(hz(note), 1.0, r, 0.6, 0.5), 0.2)
    return reverb(b, IR_HALL, 0.3)


def trap_tell(r):
    """A trap's tell before it springs: a dry ratchet and a rising tick, short enough for 15 ticks."""
    b = buf(0.6)
    for k in range(4):
        put(b, 0.07 * k, click(r, 1800 + 300 * k, 6, 0.006, 0.03), 0.5)
    m = n_of(0.35)
    rise = np.sin(2 * np.pi * np.cumsum(cv(m, [(0, 700), (0.35, 1400)], True)) / 44100.0) * ex(m, 0.12)
    put(b, 0.2, rise, 0.4)
    return b


def hammer_swing(r):
    """The Mender's hammer: a heavy, slower whoosh and the weight landing."""
    d = 0.55
    n = n_of(d)
    whoosh = sweep_noise(r, n, [(0, 300), (0.25, 900), (d, 250)], 2.0) * cv(n, [(0, 0), (0.18, 1.0), (0.4, 0.3), (d, 0)])
    b = buf(d + 0.3)
    put(b, 0.0, whoosh, 0.8)
    put(b, 0.22, thud(95, 50, 0.12, 0.4, 0.03, 1.0), 0.5)
    return reverb(b, IR_ROOM, 0.15)


def focus_bolt(r):
    """The Caster's focus looses a bolt: a bright rising zap with a glassy tail."""
    d = 0.45
    n = n_of(d)
    f = cv(n, [(0, 600), (0.08, 1800), (d, 1200)], True)
    zap = np.sin(2 * np.pi * np.cumsum(f) / 44100.0) * ex(n, 0.12)
    b = buf(d + 0.4)
    put(b, 0.0, zap, 0.6)
    put(b, 0.0, nbp(r, n, 2500, 8000) * ex(n, 0.05), 0.35)
    put(b, 0.04, glass(hz("A6"), 0.5, r, 0.12), 0.25)
    return reverb(b, IR_ROOM, 0.2)


def mend(r):
    """Mend: lantern light settling on a wound, warm bells over a soft swell."""
    d = 1.3
    n = n_of(d)
    swell = np.sin(2 * np.pi * hz("D4") * tt(n)) * cv(n, [(0, 0), (0.3, 0.5), (d, 0)])
    b = buf(d + 0.8)
    put(b, 0.0, swell, 0.35)
    for k, note in enumerate(("D5", "F#5", "A5")):
        put(b, 0.08 * k, bell(hz(note), 1.2, r, 0.6, 0.7), 0.3)
    put(b, 0.2, shards(r, 0.8, 10, 2500, 6000, 0.03, 0.12, 1.2), 0.12)
    return reverb(b, IR_HALL, 0.3)


def spark(r):
    """Spark: a crackling bolt that snaps out and lands."""
    d = 0.7
    n = n_of(d)
    crack = nbp(r, n, 1800, 9000) * cv(n, [(0, 0), (0.02, 1.0), (0.12, 0.4), (0.3, 0.6), (d, 0)])
    hum = np.sin(2 * np.pi * np.cumsum(cv(n, [(0, 220), (d, 330)], True)) / 44100.0) * ex(n, 0.25)
    b = buf(d + 0.3)
    put(b, 0.0, crack, 0.55)
    put(b, 0.0, hum, 0.4)
    for _ in range(9):
        put(b, r.uniform(0.0, 0.4), click(r, r.uniform(2500, 6000), 8, 0.004, 0.02), r.uniform(0.2, 0.5))
    return reverb(b, IR_ROOM, 0.15)


def mire(r):
    """The Slime's Mire: a pool of jelly spreading with a wet slap and bubbles."""
    d = 1.1
    n = n_of(d)
    slap = lp(r.standard_normal(n), 700, 2) * cv(n, [(0, 0), (0.02, 1.0), (0.25, 0.3), (d, 0)])
    b = buf(d + 0.3)
    put(b, 0.0, slap, 0.7)
    for _ in range(10):
        m = n_of(0.08)
        f0 = r.uniform(180, 420)
        bub = np.sin(2 * np.pi * np.cumsum(cv(m, [(0, f0), (0.08, f0 * 1.8)], True)) / 44100.0) * ex(m, 0.03)
        put(b, r.uniform(0.1, 0.9), bub, r.uniform(0.15, 0.35))
    return reverb(b, IR_ROOM, 0.2)


def stonecloak(r):
    """The Burrow Gnome's Stonecloak: grit settling over the body, then a hush."""
    d = 1.1
    n = n_of(d)
    grit = hp(lp(r.standard_normal(n), 2400, 2), 300, 2) * cv(n, [(0, 0), (0.1, 0.8), (0.6, 0.3), (d, 0)])
    b = buf(d + 0.3)
    put(b, 0.0, grit, 0.6)
    put(b, 0.0, thud(70, 45, 0.15, 0.5, 0.04, 0.6), 0.3)
    for _ in range(14):
        put(b, r.uniform(0.0, 0.7), click(r, r.uniform(700, 1800), 5, 0.006, 0.03), r.uniform(0.08, 0.2))
    return reverb(b, IR_ROOM, 0.2)


SOUNDS = [
    ("bell_toll", bell_toll, "One bronze toll of the floor clock", "each second of the last 300 ticks before a floor closes (the floor clock)"),
    ("quake_rumble", quake_rumble, "The quake: a deep rumble, stones knocking", "the quake event: a rift is about to open on this floor (90 ticks)"),
    ("rift_mouth", rift_mouth, "A rift's mouth: a tear in the air and a cold shimmer", "the mouth event: a rift's mouth shows at the edge of sight"),
    ("rift_channel", rift_channel, "The 90-tick channel at a mouth: air drawn in, bells building", "the party starts the 90-tick channel at a rift's mouth"),
    ("rift_pass", rift_pass, "Through a mouth: a rush of air closing behind", "the rift_enter and rift_leave events"),
    ("rift_collapse", rift_collapse, "A collapse pulse: stone grinding shut and a hard knock", "the collapse event: each pulse of a rift's collapse (fixed damage)"),
    ("warden_roll", warden_roll, "The warden's rolls: three soft rising chimes", "the warden_roll event: the warden's three rolls are revealed"),
    ("trap_tell", trap_tell, "A trap's tell: a dry ratchet and a rising tick", "a trap is stepped on and warns before it springs"),
]
G_MOVE, G_CLASS, G_ESSENCE = "Movement and combat", "Class actives", "Essence actives"
# (name, maker, description, plays when, group): the M2 classes and the Floor-1 essences.
SOUNDS_M2 = [
    ("hammer_swing", hammer_swing, "Mender hammer swing: a heavy whoosh and the weight landing", "Mender hammer swing", G_MOVE),
    ("focus_bolt", focus_bolt, "Caster focus bolt: a bright rising zap", "Caster focus bolt is loosed", G_MOVE),
    ("mend", mend, "Mender Mend: warm bells settling", "Mender Mend (a heal on the target)", G_CLASS),
    ("spark", spark, "Caster Spark: a crackling bolt", "Caster Spark (120 px bolt)", G_CLASS),
    ("mire", mire, "Slime essence: Mire, a pool of jelly spreading", "Slime essence: Mire (a 32 px pool)", G_ESSENCE),
    ("stonecloak", stonecloak, "Burrow Gnome essence: Stonecloak, grit settling, then a hush", "Burrow Gnome essence: Stonecloak (unseen)", G_ESSENCE),
]


def main(argv: list[str] | None = None) -> None:
    names = set(argv or [])
    done = 0
    for name, fn, desc, event, group in [s + (G_WORLD,) for s in SOUNDS] + SOUNDS_M2:
        if names and name not in names:
            continue
        x = lead(finish(fn(R(name)), -3.5, 0.03, lufs_target=-17.0))      # -3.5: room for the codec's overshoot
        write_ogg(name, x, False, desc, "sfx", event, group, quality=QUALITY)
        done += 1
    print(f"sfx_world: {done} sounds")


if __name__ == "__main__":
    main(sys.argv[1:])
