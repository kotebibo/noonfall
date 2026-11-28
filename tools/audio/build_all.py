"""Rebuild every sound, check them and rewrite AUDIO_NOTES.md.

    python tools/audio/build_all.py

Needs numpy, scipy, soundfile and Pillow. Output is deterministic. Spectrogram and waveform PNGs
for every file go to tools/audio/checks/.
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import time
from pathlib import Path

import ambience
import check_audio
import music
import music_full
import sfx
import sfx_full
import sfx_m4
import sfx_world
import voices_full
import write_cues
import write_notes
from dsp import MANIFEST, OUT_DIR

CHECKS = Path(__file__).resolve().parent / "checks"


def main(argv: list[str]) -> int:
    t0 = time.time()
    for sub in ("sfx", "loops", "music"):                 # no stale files
        for f in list((OUT_DIR / sub).glob("*.wav")) + list((OUT_DIR / sub).glob("*.ogg")):
            f.unlink()
    if MANIFEST.exists():
        MANIFEST.unlink()
    sfx.main()
    voices_full.main()            # creature voices and boss sounds
    sfx_full.main()               # floor and rift ambience, city and economy one-shots
    sfx_world.main()              # the Bell's world events: toll, quake, mouth, channel, collapse, rolls
    sfx_m4.main()                 # M4: Floor-1 rift devices, Stele, lords, war drums, race mechanics, more essences
    ambience.main()
    music.main()
    music_full.main()             # city, floors, rifts, fights, stingers
    print(f"rendered in {time.time() - t0:.1f} s")
    for old in CHECKS.glob("*.png"):
        old.unlink()
    status = check_audio.main(["--png", str(CHECKS)])
    write_cues.main()             # cues.json: what the client plays for each monster, place and event
    write_notes.main()
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
