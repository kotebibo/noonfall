# Noonfall audio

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


### UI

| File | Seconds | Plays when |
|---|---|---|
| `sfx/character_reveal.wav` | 4.55 | the reveal of a newly rolled character.  |
| `sfx/class_confirm.wav` | 1.00 | a class is chosen (Vanguard, Striker or Ranger).  |
| `sfx/payout_coins.wav` | 1.26 | pool pays out: coins into the wallet.  |
| `sfx/roll_seal.wav` | 2.19 | the roll is sealed on chain (slot hash committed).  |
| `sfx/stamp_verified.wav` | 1.07 | VERIFIED stamp lands: the server re-run agreed.  |
| `sfx/stamp_written.wav` | 1.94 | WRITTEN stamp lands: the result is on the chain.  |
| `sfx/training_point.wav` | 0.42 | a training point is spent.  |
| `sfx/ui_back.wav` | 0.30 | back, cancel, close a window.  |
| `sfx/ui_click.wav` | 0.06 | any button pressed.  |
| `sfx/ui_confirm.wav` | 0.58 | a choice is accepted (Continue, Accept, Join).  |
| `sfx/ui_error.wav` | 0.33 | refused action: wrong input, not enough, not allowed.  |
| `sfx/ui_hover.wav` | 0.12 | pointer enters a button or list row.  |

### Movement and combat

| File | Seconds | Plays when |
|---|---|---|
| `sfx/arrow_hit.wav` | 0.29 | arrow hits (flesh, wood or ground).  |
| `sfx/axe_swing.wav` | 0.41 | Vanguard axe swing.  |
| `sfx/bow_draw.wav` | 0.56 | Ranger draws the bow (wood creak, string tension).  |
| `sfx/bow_release.wav` | 0.31 | Ranger looses the arrow.  |
| `sfx/dodge_roll.wav` | 0.44 | dodge roll starts.  |
| `sfx/footstep_snow_1.wav` | 0.17 | walking on snow in the Rimehollow (pick one of three at random).  |
| `sfx/footstep_snow_2.wav` | 0.18 | walking on snow in the Rimehollow (pick one of three at random).  |
| `sfx/footstep_snow_3.wav` | 0.18 | walking on snow in the Rimehollow (pick one of three at random).  |
| `sfx/footstep_stone_1.wav` | 0.24 | delver or monster walks on stone (pick one of three at random).  |
| `sfx/footstep_stone_2.wav` | 0.24 | delver or monster walks on stone (pick one of three at random).  |
| `sfx/footstep_stone_3.wav` | 0.24 | delver or monster walks on stone (pick one of three at random).  |
| `sfx/guard_block.wav` | 0.35 | Guard blocks a hit (shield takes it).  |
| `sfx/hit_armour.wav` | 0.71 | a blow lands on armour (steel clang).  |
| `sfx/hit_flesh.wav` | 0.27 | a blow lands on flesh.  |
| `sfx/sling_stone.wav` | 0.39 | sling stone released.  |
| `sfx/telegraph_crushing.wav` | 1.25 | telegraph cue, crushing hit: a two-note horn.  |
| `sfx/telegraph_heavy.wav` | 0.60 | telegraph cue, heavy hit: a rising tick.  |
| `sfx/telegraph_lethal.wav` | 1.55 | telegraph cue, lethal hit: a low rising drone.  |
| `sfx/twinblade_swing.wav` | 0.21 | Striker twin-blade swing (two quick cuts).  |

### Class actives

| File | Seconds | Plays when |
|---|---|---|
| `sfx/pinning_shot.wav` | 0.65 | Ranger Pinning Shot (shot that fixes a target).  |
| `sfx/shield_bash.wav` | 0.67 | Vanguard Shield Bash.  |
| `sfx/sidestep.wav` | 0.23 | Striker Sidestep.  |

### Essence actives

| File | Seconds | Plays when |
|---|---|---|
| `sfx/frost_slam.wav` | 1.17 | Yeti essence: Frost Slam (white shock, 40 px).  |
| `sfx/glacier_charge.wav` | 1.06 | Hoarfang essence: Glacier Charge (96 px dash, knockback).  |
| `sfx/lunge.wav` | 0.39 | Razorhound essence: Lunge (red dash and slash).  |
| `sfx/snare_trap_arm.wav` | 0.56 | Goblin essence: Snare Trap is set (arms after 30 ticks).  |
| `sfx/snare_trap_snap.wav` | 0.40 | Snare Trap springs and roots an enemy.  |
| `sfx/soft_step.wav` | 1.24 | Goblin Slinger essence: Soft Step (unseen).  |
| `sfx/winter_howl.wav` | 2.94 | Hoarfang essence: Winter Howl (48 px, stuns normal monsters).  |

### Monsters

| File | Seconds | Plays when |
|---|---|---|
| `sfx/goblin_alert.wav` | 0.53 | goblin notices a delver.  |
| `sfx/goblin_attack.wav` | 0.30 | goblin attacks (swing or stab).  |
| `sfx/goblin_death.wav` | 0.86 | goblin dies.  |
| `sfx/goblin_hurt.wav` | 0.32 | goblin is hurt.  |
| `sfx/razorhound_alert.wav` | 0.75 | razorhound notices a delver (growl into a bark).  |
| `sfx/razorhound_attack.wav` | 0.33 | razorhound snaps or lunges.  |
| `sfx/razorhound_death.wav` | 1.01 | razorhound dies (a falling whine).  |
| `sfx/razorhound_hurt.wav` | 0.30 | razorhound is hurt (a yelp).  |
| `sfx/slinger_alert.wav` | 0.50 | goblin slinger notices a delver.  |
| `sfx/slinger_attack.wav` | 0.28 | goblin slinger throws or slings.  |
| `sfx/slinger_death.wav` | 0.81 | goblin slinger dies.  |
| `sfx/slinger_hurt.wav` | 0.30 | goblin slinger is hurt.  |
| `sfx/yeti_alert.wav` | 1.45 | yeti notices a delver (low roar).  |
| `sfx/yeti_attack.wav` | 0.36 | yeti attacks (grunt and heavy swing).  |
| `sfx/yeti_death.wav` | 2.16 | yeti dies (long fall and thud).  |
| `sfx/yeti_hurt.wav` | 0.50 | yeti is hurt (a groan).  |

### Hoarfang

| File | Seconds | Plays when |
|---|---|---|
| `sfx/hoarfang_charge.wav` | 1.72 | Hoarfang Charge (line, crushing).  |
| `sfx/hoarfang_cleave.wav` | 0.96 | Hoarfang Cleave (cone, heavy).  |
| `sfx/hoarfang_death.wav` | 5.51 | Hoarfang dies (the rift is won).  |
| `sfx/hoarfang_icefall.wav` | 4.14 | Hoarfang Icefall (ring and field, lethal).  |
| `sfx/hoarfang_roar.wav` | 3.53 | Hoarfang roars (phase start and aggro).  |
| `sfx/hoarfang_stagger.wav` | 1.43 | Hoarfang is staggered (interrupted).  |
| `sfx/hoarfang_winter_howl.wav` | 3.92 | Hoarfang Winter Howl (48 px lethal: interrupt it or leave).  |

### Character moments

| File | Seconds | Plays when |
|---|---|---|
| `sfx/death_sting.wav` | 4.46 | your character dies (death sting).  |
| `sfx/essence_absorb.wav` | 2.11 | the orb is absorbed (taken into the character).  |
| `sfx/essence_orb_appear.wav` | 2.64 | an essence orb appears from a kill.  |
| `sfx/first_kill.wav` | 1.89 | the first kill of a monster type (XP milestone).  |
| `sfx/level_up.wav` | 3.01 | level up.  |
| `sfx/spoils_open.wav` | 1.90 | the spoils window opens (loot and results).  |

### End states

| File | Seconds | Plays when |
|---|---|---|
| `sfx/enrage.wav` | 3.56 | Hoarfang enrages (the fight turns lethal).  |
| `sfx/rift_clear.wav` | 4.48 | the rift is cleared (victory).  |
| `sfx/wipe.wav` | 5.73 | the party is wiped (defeat).  |

### Ambience loops

| File | Seconds | Plays when |
|---|---|---|
| `loops/brazier_crackle.ogg` | 14.00 (loop) | attached to each brazier or lit lantern in view. a burning brazier: fire roar, pops and sparks; position it on the lit prop |
| `loops/cave_ambience.ogg` | 24.00 (loop) | floor 1 entered (play while on Floor 1). Lantern Caves floor: low breath, cold draught, distant drips and stones |
| `loops/rimehollow_wind.ogg` | 28.00 (loop) | inside the Rimehollow rift. Rimehollow: wind with a whistle, gusts and blown snow |

### Music loops

| File | Seconds | Plays when |
|---|---|---|
| `music/music_caves.ogg` | 68.57 (loop) | Floor 1 run (cave_ambience plays beneath it, quietly). Lantern Caves: a D drone, sparse dulcimer ostinato, tapping ticks, a low horn and dripping bells; tension builds from bar 17 |
| `music/music_lobby.ogg` | 60.95 (loop) | character screen and lobby scenes (stop when a run starts). Character screen, roll reveal and lobby: slow D minor, lantern bells over a bowed pad, a bass choir and a heartbeat arriving in the second half |
| `music/music_rimehollow.ogg` | 54.86 (loop) | inside the Rimehollow from the warden's wake until clear or wipe. The Rimehollow boss fight: 140 BPM taiko and toms, ice-crack snares, pulsing bass, brass and choir, the lantern motif shouted by bells |

79 files.

## Notes for wiring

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
