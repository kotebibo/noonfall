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
import sfx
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
    ambience.main()
    music.main()
    print(f"rendered in {time.time() - t0:.1f} s")
    for old in CHECKS.glob("*.png"):
        old.unlink()
    status = check_audio.main(["--png", str(CHECKS)])
    write_notes.main()
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
