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

(about 9 minutes). It also runs `check_audio.py` and writes a waveform and spectrogram PNG per file to
`tools/audio/checks/`. `python tools/audio/sfx.py hit_flesh` rebuilds one sound,
`python tools/audio/music.py caves` one piece, `python tools/audio/music_full.py floor4_stair` one of the
later pieces, `python tools/audio/voices_full.py troll_alert grusk_roar` single creature or boss sounds and
`python tools/audio/sfx_full.py ambience` or `city` a group. `manifest.json` here maps every file to its
description and the game event that plays it.

These sounds were designed from the physics of each source and checked with numbers (peak, RMS,
LUFS, DC, clicks, loop seams) and spectrograms. Nobody has listened to them yet. Listen in the game
and describe what is wrong; `references/audio.md` of the game-assets skill turns words like "harsh"
or "thin" into parameter changes.

## Format and levels

* One-shots: 44.1 kHz mono 16-bit WAV in `sfx/`, except the creature, boss and stinger sounds, which are OGG Vorbis
  (mono; the stingers stereo) to keep the web build small, with 12 ms of silence before and 20 ms after so the
  codec starts and ends clean. 22 Hz high-pass, tail trimmed at -54 dB, 0.8 ms fade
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

GROUP_ORDER = ["UI", "Movement and combat", "Class actives", "Essence actives", "Monsters", "Hoarfang", "Bosses",
               "City and economy", "Character moments", "End states", "Ambience loops", "Music loops", "Music: city",
               "Music: floors", "Music: rifts", "Music: fights", "Music: stingers"]


def sizes() -> str:
    parts, grand = [], 0
    for sub in ("music", "loops", "sfx"):
        b = sum(f.stat().st_size for f in (OUT_DIR / sub).glob("*") if f.suffix in (".wav", ".ogg"))
        grand += b
        parts.append(f"{sub}/ {b / 1e6:.1f} MB")
    return f"{grand / 1e6:.1f} MB in all ({', '.join(parts)})"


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
            stem = rel.rsplit("/", 1)[-1].rsplit(".", 1)[0]
            d = e["desc"].split(" (")[0] if e["kind"] == "ogg" and not e["desc"].startswith(stem) else ""
            out.append(f"| `{rel}` | {e['seconds']:.2f}{loop} | {e['event']}. {d} |")
        out.append("")
    out.append(f"{total} files, {sizes()}.\n")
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

### Music and ambience by place

* City: `music_dunmarrow_day`, then `music_dunmarrow_eve` as the Bell nears (crossfade about 4 s); `stinger_noonfall_closing`
  at the end of the Noonfall countdown, `stinger_bell_tolls` when the Bell rings, `stinger_tithe_due` when the Tithe falls
  due, `stinger_character_rolled` on the roll reveal, `stinger_epitaph` when an epitaph is written or read at a cairn.
  Stingers duck the music bus by about 6 dB for their length.
* Floors: `music_floorN_*` with `ambience_floorN` beneath it (floor 1 keeps `music_caves` and `cave_ambience`), and the
  rift pair `music_rift_*` with `ambience_rift_*` (the Rimehollow keeps `music_rimehollow` and `rimehollow_wind`).
* Fights: `music_warden_a` and `music_raid_a` are intensity 1, `music_warden_b` and `music_raid_b` intensity 2. Each pair
  has the same tempo, key and bar length, so start both together (b muted) and crossfade over one bar by playhead;
  never restart b from zero.
* Seams: the loops are circular. Where a loop begins with a bell or a downbeat the onset is intended.

### Monsters and bosses

* Creatures: `<set>_alert`, `_attack`, `_hurt`, `_death`. Types that share a set play it at the `pitch_scale` named in the
  manifest event (Ogre = troll at 0.78, Orc Raider = orc at 1.0, and so on); give each instance +-3% on top.
  Goblin Hornblower and Goblin Sapper use the goblin set at 0.9 and 1.08 and their own alert (`goblin_hornblower_alert`,
  `goblin_sapper_alert`). The existing goblin, goblin slinger, razorhound and yeti sets are in sfx.py.
* Bosses: `<boss>_roar` at aggro and at each phase start, `<boss>_<attack>` on the first tick of the telegraph (the
  Winter Howl style long ones begin on the telegraph and are meant to be heard before the hit lands), `<boss>_death` on
  the kill. Attacks borrowed from other monsters reuse their sounds: the Curator's Snare Trap, Lunge, Frost Slam and
  Winter Howl are `snare_trap_arm`/`snare_trap_snap`, `lunge`, `frost_slam` and `winter_howl`; the Likeness's Basic and
  Special use the sound of the class or essence it is copying.
* Ocul's eight eye sounds are `ocul_warding`, `_searing`, `_blinking`, `_stone_gaze`, `_draining`, `_mirror`, `_stilling`
  and `_lash`; each is distinct by timbre (shield hum, beam, vanish, grind, falling tone, doubled chime, hush, whip), as the
  design asks for one colour, one sound and one answer per eye.
""")
    (OUT_DIR / "AUDIO_NOTES.md").write_text("\n".join(out), encoding="utf-8")
    print(f"AUDIO_NOTES.md: {total} files")


if __name__ == "__main__":
    main()
