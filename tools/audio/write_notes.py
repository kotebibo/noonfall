"""Writes game/assets/audio/AUDIO_NOTES.md from manifest.json (which the generators fill in).

    python tools/audio/write_notes.py
"""
from __future__ import annotations

import json
import sys

sys.dont_write_bytecode = True

from dsp import MANIFEST, OUT_DIR

HEAD = """# Noonfall audio

Every sound here is synthesised by `tools/audio/*.py` (numpy and scipy only) with fixed seeds.
There are no samples, no downloads and no licences to track. Rebuild everything, deterministically:

    python tools/audio/build_all.py

(about 40 s). It also runs `check_audio.py` and writes a waveform and spectrogram PNG per file to
`tools/audio/checks/`. `python tools/audio/sfx.py hit_flesh` rebuilds one sound,
`python tools/audio/music.py caves` one piece. `manifest.json` here maps every file to its
description and the game event that plays it.

These sounds were designed from the physics of each source and checked with numbers (peak, RMS,
LUFS, DC, clicks, loop seams) and spectrograms. Nobody has listened to them yet. Listen in the game
and describe what is wrong; `references/audio.md` of the game-assets skill turns words like "harsh"
or "thin" into parameter changes.

## Format and levels

* One-shots: 44.1 kHz mono 16-bit WAV in `sfx/`. 22 Hz high-pass, tail trimmed at -54 dB, 0.8 ms fade
  in, 15 ms fade out, crest limited to 14 dB. Loudness target **-17 LUFS** (UI **-20 LUFS**), but
  never past the peak ceiling: **-3 dBFS** (UI **-6 dBFS**; hover -10, click -8). Short spiky sounds
  (footsteps, hits, bow, sling) stop at the ceiling and sit a few LU under the target.
* Loops: OGG Vorbis in `loops/` (mono, **-26 dBFS RMS**, brazier **-29**) and `music/` (stereo,
  **-19 LUFS**, linked peak limiter at -1.5 dBFS). They are rendered circularly and are a whole number of
  bars (music) or exact cycles (drones), so the seam has no click and needs no crossfade. OGG
  has no loop points: in the importer set `loop=true` (Godot: select the file, Import dock, Loop on), or
  set `AudioStreamOggVorbis.loop = true` in code.
* The mix between categories belongs to the bus volumes, not the files. Suggested start: SFX bus 0 dB,
  Ambience -6 dB, Music -4 dB (the music is already about 2 LU quieter than the one-shots), UI -2 dB.
* **Web export:** `project.godot` needs `audio/general/default_playback_type.web=0` (Stream), as in Pit
  Wall, or the browser is silent. Pit Wall also needed make-up gain on the buses in the browser.
* Footsteps come in three variants per surface: pick one at random and avoid the same one twice in a row;
  vary pitch by +-4% for the rest.

## Where the sounds go

"""

GROUP_ORDER = ["UI", "Movement and combat", "Class actives", "Essence actives", "Monsters", "Hoarfang",
               "Character moments", "End states", "Ambience loops", "Music loops"]


def main() -> None:
    m = json.loads(MANIFEST.read_text(encoding="utf-8"))
    out = [HEAD]
    groups: dict[str, list] = {}
    for rel, e in m.items():
        groups.setdefault(e.get("group") or "Other", []).append((rel, e))
    order = [g for g in GROUP_ORDER if g in groups] + [g for g in groups if g not in GROUP_ORDER]
    total = 0
    for g in order:
        out.append(f"### {g}\n")
        out.append("| File | Seconds | Plays when |")
        out.append("|---|---|---|")
        for rel, e in sorted(groups[g]):
            total += 1
            loop = " (loop)" if e["loop"] else ""
            out.append(f"| `{rel}` | {e['seconds']:.2f}{loop} | {e['event']}. {e['desc'].split(' (')[0] if e['kind'] == 'ogg' else ''} |")
        out.append("")
    out.append(f"{total} files.\n")
    out.append("""## Notes for wiring

* Telegraph cues are keyed by warning class: `telegraph_heavy` (rising tick), `telegraph_crushing`
  (two-note horn), `telegraph_lethal` (low rising drone). Start the cue on the first tick the shape is
  visible. Keep them on a bus that is never ducked by combat.
* `snare_trap_arm` plays when the trap is set and `snare_trap_snap` when it roots something. `winter_howl`
  is the player's essence skill; `hoarfang_winter_howl` is the warden's, longer and lower.
* `first_kill` is for the first kill of each monster type only; `level_up` and `death_sting` are never
  stacked with `first_kill` in the same tick (play `level_up` after it).
* Music: `music_lobby` for character and lobby, `music_caves` on Floor 1 over `cave_ambience`,
  `music_rimehollow` from the warden's wake, with `rimehollow_wind` underneath. Crossfade music on scene
  changes over about 1.5 s; stop `music_rimehollow` on `rift_clear` or `wipe`.
* Effects come from `Sim.events`, not from polling state.
""")
    (OUT_DIR / "AUDIO_NOTES.md").write_text("\n".join(out), encoding="utf-8")
    print(f"AUDIO_NOTES.md: {total} files")


if __name__ == "__main__":
    main()
