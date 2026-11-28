# Noonfall audio

Every sound here is synthesised by `tools/audio/*.py` (numpy and scipy only) with fixed seeds.
There are no samples, no downloads and no licences to track. Rebuild everything, deterministically:

    python tools/audio/build_all.py

(about 9 minutes). It also runs `check_audio.py` and writes a waveform and spectrogram PNG per file to
`tools/audio/checks/`. `python tools/audio/sfx.py hit_flesh` rebuilds one sound,
`python tools/audio/music.py caves` one piece, `python tools/audio/music_full.py floor4_stair` one of the
later pieces, `python tools/audio/voices_full.py troll_alert grusk_roar` single creature or boss sounds and
`python tools/audio/sfx_full.py ambience` or `city` a group, `python tools/audio/sfx_world.py` the Bell's
world events. `manifest.json` here maps every file to its description and the game event that plays it;
`cues.json` (`python tools/audio/write_cues.py`) is what the client reads to choose a sound: see
"How the game plays them" below.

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
| `sfx/focus_bolt.ogg` | 0.86 | Caster focus bolt is loosed. Caster focus bolt: a bright rising zap |
| `sfx/footstep_snow_1.wav` | 0.17 | walking on snow in the Rimehollow (pick one of three at random).  |
| `sfx/footstep_snow_2.wav` | 0.18 | walking on snow in the Rimehollow (pick one of three at random).  |
| `sfx/footstep_snow_3.wav` | 0.18 | walking on snow in the Rimehollow (pick one of three at random).  |
| `sfx/footstep_stone_1.wav` | 0.24 | delver or monster walks on stone (pick one of three at random).  |
| `sfx/footstep_stone_2.wav` | 0.24 | delver or monster walks on stone (pick one of three at random).  |
| `sfx/footstep_stone_3.wav` | 0.24 | delver or monster walks on stone (pick one of three at random).  |
| `sfx/guard_block.wav` | 0.35 | Guard blocks a hit (shield takes it).  |
| `sfx/hammer_swing.ogg` | 1.07 | Mender hammer swing. Mender hammer swing: a heavy whoosh and the weight landing |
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
| `sfx/mend.ogg` | 2.61 | Mender Mend (a heal on the target). Mender Mend: warm bells settling |
| `sfx/pinning_shot.wav` | 0.65 | Ranger Pinning Shot (shot that fixes a target).  |
| `sfx/shield_bash.wav` | 0.67 | Vanguard Shield Bash.  |
| `sfx/sidestep.wav` | 0.23 | Striker Sidestep.  |
| `sfx/spark.ogg` | 1.07 | Caster Spark (120 px bolt). Caster Spark: a crackling bolt |

### Essence actives

| File | Seconds | Plays when |
|---|---|---|
| `sfx/frost_slam.wav` | 1.17 | Yeti essence: Frost Slam (white shock, 40 px).  |
| `sfx/glacier_charge.wav` | 1.06 | Hoarfang essence: Glacier Charge (96 px dash, knockback).  |
| `sfx/lunge.wav` | 0.39 | Razorhound essence: Lunge (red dash and slash).  |
| `sfx/mire.ogg` | 1.45 | Slime essence: Mire (a 32 px pool). Slime essence: Mire, a pool of jelly spreading |
| `sfx/snare_trap_arm.wav` | 0.56 | Goblin essence: Snare Trap is set (arms after 30 ticks).  |
| `sfx/snare_trap_snap.wav` | 0.40 | Snare Trap springs and roots an enemy.  |
| `sfx/soft_step.wav` | 1.24 | Goblin Slinger essence: Soft Step (unseen).  |
| `sfx/stonecloak.ogg` | 1.40 | Burrow Gnome essence: Stonecloak (unseen). Burrow Gnome essence: Stonecloak, grit settling, then a hush |
| `sfx/winter_howl.wav` | 2.94 | Hoarfang essence: Winter Howl (48 px, stuns normal monsters).  |

### Monsters

| File | Seconds | Plays when |
|---|---|---|
| `sfx/aegis_wisp_alert.ogg` | 0.83 | aegis wisp notices a delver.  |
| `sfx/aegis_wisp_attack.ogg` | 0.35 | aegis wisp attacks.  |
| `sfx/aegis_wisp_death.ogg` | 1.04 | aegis wisp dies.  |
| `sfx/aegis_wisp_hurt.ogg` | 0.39 | aegis wisp is hurt.  |
| `sfx/blank_idol_alert.ogg` | 0.99 | blank idol notices a delver.  |
| `sfx/blank_idol_attack.ogg` | 0.42 | blank idol attacks.  |
| `sfx/blank_idol_death.ogg` | 1.24 | blank idol dies.  |
| `sfx/blank_idol_hurt.ogg` | 0.46 | blank idol is hurt.  |
| `sfx/boiler_crawler_alert.ogg` | 0.83 | boiler crawler notices a delver.  |
| `sfx/boiler_crawler_attack.ogg` | 0.35 | boiler crawler attacks.  |
| `sfx/boiler_crawler_death.ogg` | 1.05 | boiler crawler dies.  |
| `sfx/boiler_crawler_hurt.ogg` | 0.39 | boiler crawler is hurt.  |
| `sfx/bone_knight_alert.ogg` | 1.32 | ossuary and barrow knight notices a delver; also played for Ossuary Knight at pitch_scale 1.0, Barrow Knight at pitch_scale 0.88.  |
| `sfx/bone_knight_attack.ogg` | 0.90 | ossuary and barrow knight attacks; also played for Ossuary Knight at pitch_scale 1.0, Barrow Knight at pitch_scale 0.88.  |
| `sfx/bone_knight_death.ogg` | 1.44 | ossuary and barrow knight dies; also played for Ossuary Knight at pitch_scale 1.0, Barrow Knight at pitch_scale 0.88.  |
| `sfx/bone_knight_hurt.ogg` | 0.90 | ossuary and barrow knight is hurt; also played for Ossuary Knight at pitch_scale 1.0, Barrow Knight at pitch_scale 0.88.  |
| `sfx/brass_titan_alert.ogg` | 1.78 | brass titan notices a delver.  |
| `sfx/brass_titan_attack.ogg` | 1.12 | brass titan attacks.  |
| `sfx/brass_titan_death.ogg` | 2.21 | brass titan dies.  |
| `sfx/brass_titan_hurt.ogg` | 1.11 | brass titan is hurt.  |
| `sfx/burrow_gnome_alert.ogg` | 0.51 | burrow gnome notices a delver.  |
| `sfx/burrow_gnome_attack.ogg` | 0.22 | burrow gnome attacks.  |
| `sfx/burrow_gnome_death.ogg` | 0.64 | burrow gnome dies.  |
| `sfx/burrow_gnome_hurt.ogg` | 0.25 | burrow gnome is hurt.  |
| `sfx/cairn_golem_alert.ogg` | 0.91 | cairn golem notices a delver.  |
| `sfx/cairn_golem_attack.ogg` | 0.38 | cairn golem attacks.  |
| `sfx/cairn_golem_death.ogg` | 1.14 | cairn golem dies.  |
| `sfx/cairn_golem_hurt.ogg` | 0.43 | cairn golem is hurt.  |
| `sfx/charnel_golem_alert.ogg` | 1.48 | charnel golem notices a delver.  |
| `sfx/charnel_golem_attack.ogg` | 1.00 | charnel golem attacks.  |
| `sfx/charnel_golem_death.ogg` | 1.87 | charnel golem dies.  |
| `sfx/charnel_golem_hurt.ogg` | 1.01 | charnel golem is hurt.  |
| `sfx/cinder_dead_alert.ogg` | 0.83 | cinder dead notices a delver.  |
| `sfx/cinder_dead_attack.ogg` | 0.35 | cinder dead attacks.  |
| `sfx/cinder_dead_death.ogg` | 1.04 | cinder dead dies.  |
| `sfx/cinder_dead_hurt.ogg` | 0.39 | cinder dead is hurt.  |
| `sfx/cogling_alert.ogg` | 0.67 | cogling notices a delver.  |
| `sfx/cogling_attack.ogg` | 0.29 | cogling attacks.  |
| `sfx/cogling_death.ogg` | 0.84 | cogling dies.  |
| `sfx/cogling_hurt.ogg` | 0.32 | cogling is hurt.  |
| `sfx/drake_alert.ogg` | 1.45 | drake notices a delver; also played for Hoardscale at pitch_scale 0.8, Slatehide at pitch_scale 0.65.  |
| `sfx/drake_attack.ogg` | 0.83 | drake attacks; also played for Hoardscale at pitch_scale 0.8, Slatehide at pitch_scale 0.65.  |
| `sfx/drake_death.ogg` | 1.95 | drake dies; also played for Hoardscale at pitch_scale 0.8, Slatehide at pitch_scale 0.65.  |
| `sfx/drake_hurt.ogg` | 0.87 | drake is hurt; also played for Hoardscale at pitch_scale 0.8, Slatehide at pitch_scale 0.65.  |
| `sfx/dryad_alert.ogg` | 1.57 | dryad notices a delver.  |
| `sfx/dryad_attack.ogg` | 0.89 | dryad attacks.  |
| `sfx/dryad_death.ogg` | 1.45 | dryad dies.  |
| `sfx/dryad_hurt.ogg` | 0.96 | dryad is hurt.  |
| `sfx/ghoul_alert.ogg` | 0.83 | ghoul notices a delver; also played for Gravefiend at pitch_scale 0.78.  |
| `sfx/ghoul_attack.ogg` | 0.35 | ghoul attacks; also played for Gravefiend at pitch_scale 0.78.  |
| `sfx/ghoul_death.ogg` | 1.04 | ghoul dies; also played for Gravefiend at pitch_scale 0.78.  |
| `sfx/ghoul_hurt.ogg` | 0.39 | ghoul is hurt; also played for Gravefiend at pitch_scale 0.78.  |
| `sfx/goblin_alert.wav` | 0.53 | goblin notices a delver.  |
| `sfx/goblin_attack.wav` | 0.30 | goblin attacks (swing or stab).  |
| `sfx/goblin_death.wav` | 0.86 | goblin dies.  |
| `sfx/goblin_hornblower_alert.ogg` | 1.57 | goblin hornblower notices a delver; its other sounds are the goblin set at pitch_scale 0.9.  |
| `sfx/goblin_hurt.wav` | 0.32 | goblin is hurt.  |
| `sfx/goblin_sapper_alert.ogg` | 1.04 | goblin sapper notices a delver; its other sounds are the goblin set at pitch_scale 1.08.  |
| `sfx/gorgon_alert.ogg` | 0.91 | gorgon notices a delver.  |
| `sfx/gorgon_attack.ogg` | 0.38 | gorgon attacks.  |
| `sfx/gorgon_death.ogg` | 1.14 | gorgon dies.  |
| `sfx/gorgon_hurt.ogg` | 0.43 | gorgon is hurt.  |
| `sfx/grave_regent_alert.ogg` | 3.38 | grave regent notices a delver; also played for The Thrice-Risen at pitch_scale 1.1.  |
| `sfx/grave_regent_attack.ogg` | 2.17 | grave regent attacks; also played for The Thrice-Risen at pitch_scale 1.1.  |
| `sfx/grave_regent_death.ogg` | 3.43 | grave regent dies; also played for The Thrice-Risen at pitch_scale 1.1.  |
| `sfx/grave_regent_hurt.ogg` | 2.24 | grave regent is hurt; also played for The Thrice-Risen at pitch_scale 1.1.  |
| `sfx/hag_lantern_alert.ogg` | 1.62 | hag-lantern notices a delver.  |
| `sfx/hag_lantern_attack.ogg` | 0.99 | hag-lantern attacks.  |
| `sfx/hag_lantern_death.ogg` | 1.59 | hag-lantern dies.  |
| `sfx/hag_lantern_hurt.ogg` | 1.02 | hag-lantern is hurt.  |
| `sfx/hollow_mail_alert.ogg` | 1.37 | hollow mail notices a delver; also played for Oathbinder at pitch_scale 0.8.  |
| `sfx/hollow_mail_attack.ogg` | 0.87 | hollow mail attacks; also played for Oathbinder at pitch_scale 0.8.  |
| `sfx/hollow_mail_death.ogg` | 1.51 | hollow mail dies; also played for Oathbinder at pitch_scale 0.8.  |
| `sfx/hollow_mail_hurt.ogg` | 0.94 | hollow mail is hurt; also played for Oathbinder at pitch_scale 0.8.  |
| `sfx/homunculus_alert.ogg` | 0.59 | homunculus notices a delver.  |
| `sfx/homunculus_attack.ogg` | 0.26 | homunculus attacks.  |
| `sfx/homunculus_death.ogg` | 0.74 | homunculus dies.  |
| `sfx/homunculus_hurt.ogg` | 0.28 | homunculus is hurt.  |
| `sfx/ifrit_alert.ogg` | 1.54 | ifrit notices a delver.  |
| `sfx/ifrit_attack.ogg` | 0.90 | ifrit attacks.  |
| `sfx/ifrit_death.ogg` | 1.70 | ifrit dies.  |
| `sfx/ifrit_hurt.ogg` | 0.94 | ifrit is hurt.  |
| `sfx/jinx_sovereign_alert.ogg` | 3.01 | jinx sovereign notices a delver.  |
| `sfx/jinx_sovereign_attack.ogg` | 2.24 | jinx sovereign attacks.  |
| `sfx/jinx_sovereign_death.ogg` | 2.94 | jinx sovereign dies.  |
| `sfx/jinx_sovereign_hurt.ogg` | 2.22 | jinx sovereign is hurt.  |
| `sfx/manticore_alert.ogg` | 1.54 | manticore notices a delver.  |
| `sfx/manticore_attack.ogg` | 0.87 | manticore attacks.  |
| `sfx/manticore_death.ogg` | 1.74 | manticore dies.  |
| `sfx/manticore_hurt.ogg` | 0.88 | manticore is hurt.  |
| `sfx/marionettist_alert.ogg` | 0.75 | marionettist notices a delver.  |
| `sfx/marionettist_attack.ogg` | 0.32 | marionettist attacks.  |
| `sfx/marionettist_death.ogg` | 0.94 | marionettist dies.  |
| `sfx/marionettist_hurt.ogg` | 0.36 | marionettist is hurt.  |
| `sfx/mimic_alert.ogg` | 0.83 | mimic notices a delver.  |
| `sfx/mimic_attack.ogg` | 0.35 | mimic attacks.  |
| `sfx/mimic_death.ogg` | 1.03 | mimic dies.  |
| `sfx/mimic_hurt.ogg` | 0.39 | mimic is hurt.  |
| `sfx/omen_crow_alert.ogg` | 0.67 | omen crow notices a delver.  |
| `sfx/omen_crow_attack.ogg` | 0.29 | omen crow attacks.  |
| `sfx/omen_crow_death.ogg` | 0.84 | omen crow dies.  |
| `sfx/omen_crow_hurt.ogg` | 0.32 | omen crow is hurt.  |
| `sfx/orc_alert.ogg` | 0.83 | orc notices a delver; also played for Orc Javelineer at pitch_scale 1.12, Orc Raider at pitch_scale 1.0, Orc Bonebreaker at pitch_scale 0.84, Orc Overlord at pitch_scale 0.72.  |
| `sfx/orc_attack.ogg` | 0.35 | orc attacks; also played for Orc Javelineer at pitch_scale 1.12, Orc Raider at pitch_scale 1.0, Orc Bonebreaker at pitch_scale 0.84, Orc Overlord at pitch_scale 0.72.  |
| `sfx/orc_death.ogg` | 1.36 | orc dies; also played for Orc Javelineer at pitch_scale 1.12, Orc Raider at pitch_scale 1.0, Orc Bonebreaker at pitch_scale 0.84, Orc Overlord at pitch_scale 0.72.  |
| `sfx/orc_hurt.ogg` | 0.39 | orc is hurt; also played for Orc Javelineer at pitch_scale 1.12, Orc Raider at pitch_scale 1.0, Orc Bonebreaker at pitch_scale 0.84, Orc Overlord at pitch_scale 0.72.  |
| `sfx/orc_shaman_alert.ogg` | 1.15 | orc shaman notices a delver.  |
| `sfx/orc_shaman_attack.ogg` | 0.35 | orc shaman attacks.  |
| `sfx/orc_shaman_death.ogg` | 1.04 | orc shaman dies.  |
| `sfx/orc_shaman_hurt.ogg` | 0.39 | orc shaman is hurt.  |
| `sfx/pyre_wisp_alert.ogg` | 0.83 | pyre wisp notices a delver.  |
| `sfx/pyre_wisp_attack.ogg` | 0.35 | pyre wisp attacks.  |
| `sfx/pyre_wisp_death.ogg` | 1.04 | pyre wisp dies.  |
| `sfx/pyre_wisp_hurt.ogg` | 0.39 | pyre wisp is hurt.  |
| `sfx/ramhorn_alert.ogg` | 0.75 | ramhorn notices a delver.  |
| `sfx/ramhorn_attack.ogg` | 0.35 | ramhorn attacks.  |
| `sfx/ramhorn_death.ogg` | 1.38 | ramhorn dies.  |
| `sfx/ramhorn_hurt.ogg` | 0.39 | ramhorn is hurt.  |
| `sfx/razorhound_alert.wav` | 0.75 | razorhound notices a delver (growl into a bark).  |
| `sfx/razorhound_attack.wav` | 0.33 | razorhound snaps or lunges.  |
| `sfx/razorhound_death.wav` | 1.01 | razorhound dies (a falling whine).  |
| `sfx/razorhound_hurt.wav` | 0.30 | razorhound is hurt (a yelp).  |
| `sfx/redbellow_alert.ogg` | 1.23 | redbellow notices a delver.  |
| `sfx/redbellow_attack.ogg` | 0.35 | redbellow attacks.  |
| `sfx/redbellow_death.ogg` | 1.64 | redbellow dies.  |
| `sfx/redbellow_hurt.ogg` | 0.39 | redbellow is hurt.  |
| `sfx/rimefox_alert.ogg` | 0.59 | rimefox notices a delver.  |
| `sfx/rimefox_attack.ogg` | 0.26 | rimefox attacks.  |
| `sfx/rimefox_death.ogg` | 0.74 | rimefox dies.  |
| `sfx/rimefox_hurt.ogg` | 0.28 | rimefox is hurt.  |
| `sfx/rotgull_serpent_alert.ogg` | 0.75 | rotgull serpent notices a delver.  |
| `sfx/rotgull_serpent_attack.ogg` | 0.32 | rotgull serpent attacks.  |
| `sfx/rotgull_serpent_death.ogg` | 0.94 | rotgull serpent dies.  |
| `sfx/rotgull_serpent_hurt.ogg` | 0.36 | rotgull serpent is hurt.  |
| `sfx/ruin_sentry_alert.ogg` | 0.91 | ruin sentry notices a delver.  |
| `sfx/ruin_sentry_attack.ogg` | 0.38 | ruin sentry attacks.  |
| `sfx/ruin_sentry_death.ogg` | 1.14 | ruin sentry dies.  |
| `sfx/ruin_sentry_hurt.ogg` | 0.43 | ruin sentry is hurt.  |
| `sfx/sabre_cat_alert.ogg` | 0.83 | sabre cat notices a delver; also played for Ridge Stalker at pitch_scale 0.85.  |
| `sfx/sabre_cat_attack.ogg` | 0.35 | sabre cat attacks; also played for Ridge Stalker at pitch_scale 0.85.  |
| `sfx/sabre_cat_death.ogg` | 1.04 | sabre cat dies; also played for Ridge Stalker at pitch_scale 0.85.  |
| `sfx/sabre_cat_hurt.ogg` | 0.39 | sabre cat is hurt; also played for Ridge Stalker at pitch_scale 0.85.  |
| `sfx/saurian_scout_alert.ogg` | 0.83 | saurian scout notices a delver.  |
| `sfx/saurian_scout_attack.ogg` | 0.35 | saurian scout attacks.  |
| `sfx/saurian_scout_death.ogg` | 1.04 | saurian scout dies.  |
| `sfx/saurian_scout_hurt.ogg` | 0.39 | saurian scout is hurt.  |
| `sfx/shale_wyrm_alert.ogg` | 1.57 | shale wyrm notices a delver.  |
| `sfx/shale_wyrm_attack.ogg` | 0.98 | shale wyrm attacks.  |
| `sfx/shale_wyrm_death.ogg` | 1.75 | shale wyrm dies.  |
| `sfx/shale_wyrm_hurt.ogg` | 0.97 | shale wyrm is hurt.  |
| `sfx/siren_queen_alert.ogg` | 3.06 | siren queen notices a delver.  |
| `sfx/siren_queen_attack.ogg` | 2.16 | siren queen attacks.  |
| `sfx/siren_queen_death.ogg` | 3.04 | siren queen dies.  |
| `sfx/siren_queen_hurt.ogg` | 2.15 | siren queen is hurt.  |
| `sfx/slime_alert.ogg` | 0.75 | slime notices a delver.  |
| `sfx/slime_attack.ogg` | 0.32 | slime attacks.  |
| `sfx/slime_death.ogg` | 1.12 | slime dies.  |
| `sfx/slime_hurt.ogg` | 0.36 | slime is hurt.  |
| `sfx/slinger_alert.wav` | 0.50 | goblin slinger notices a delver.  |
| `sfx/slinger_attack.wav` | 0.28 | goblin slinger throws or slings.  |
| `sfx/slinger_death.wav` | 0.81 | goblin slinger dies.  |
| `sfx/slinger_hurt.wav` | 0.30 | goblin slinger is hurt.  |
| `sfx/sprite_alert.ogg` | 0.51 | sprite notices a delver.  |
| `sfx/sprite_attack.ogg` | 0.22 | sprite attacks.  |
| `sfx/sprite_death.ogg` | 0.65 | sprite dies.  |
| `sfx/sprite_hurt.ogg` | 0.25 | sprite is hurt.  |
| `sfx/squallmaw_alert.ogg` | 1.07 | squallmaw notices a delver.  |
| `sfx/squallmaw_attack.ogg` | 0.35 | squallmaw attacks.  |
| `sfx/squallmaw_death.ogg` | 1.67 | squallmaw dies.  |
| `sfx/squallmaw_hurt.ogg` | 0.39 | squallmaw is hurt.  |
| `sfx/stormcoil_alert.ogg` | 0.83 | stormcoil notices a delver.  |
| `sfx/stormcoil_attack.ogg` | 0.35 | stormcoil attacks.  |
| `sfx/stormcoil_death.ogg` | 1.04 | stormcoil dies.  |
| `sfx/stormcoil_hurt.ogg` | 0.39 | stormcoil is hurt.  |
| `sfx/strigbear_alert.ogg` | 1.40 | strigbear notices a delver.  |
| `sfx/strigbear_attack.ogg` | 0.83 | strigbear attacks.  |
| `sfx/strigbear_death.ogg` | 1.71 | strigbear dies.  |
| `sfx/strigbear_hurt.ogg` | 0.83 | strigbear is hurt.  |
| `sfx/tainted_shade_alert.ogg` | 2.66 | tainted shade notices a delver.  |
| `sfx/tainted_shade_attack.ogg` | 2.15 | tainted shade attacks.  |
| `sfx/tainted_shade_death.ogg` | 2.69 | tainted shade dies.  |
| `sfx/tainted_shade_hurt.ogg` | 2.32 | tainted shade is hurt.  |
| `sfx/tide_broker_alert.ogg` | 0.83 | tide broker notices a delver.  |
| `sfx/tide_broker_attack.ogg` | 0.35 | tide broker attacks.  |
| `sfx/tide_broker_death.ogg` | 1.04 | tide broker dies.  |
| `sfx/tide_broker_hurt.ogg` | 0.39 | tide broker is hurt.  |
| `sfx/trench_colossus_alert.ogg` | 3.47 | trench colossus notices a delver; also played for Brinefather at pitch_scale 0.7.  |
| `sfx/trench_colossus_attack.ogg` | 2.08 | trench colossus attacks; also played for Brinefather at pitch_scale 0.7.  |
| `sfx/trench_colossus_death.ogg` | 4.23 | trench colossus dies; also played for Brinefather at pitch_scale 0.7.  |
| `sfx/trench_colossus_hurt.ogg` | 2.20 | trench colossus is hurt; also played for Brinefather at pitch_scale 0.7.  |
| `sfx/troll_alert.ogg` | 1.30 | troll notices a delver; also played for Ogre at pitch_scale 0.78.  |
| `sfx/troll_attack.ogg` | 0.83 | troll attacks; also played for Ogre at pitch_scale 0.78.  |
| `sfx/troll_death.ogg` | 1.71 | troll dies; also played for Ogre at pitch_scale 0.78.  |
| `sfx/troll_hurt.ogg` | 0.82 | troll is hurt; also played for Ogre at pitch_scale 0.78.  |
| `sfx/vampire_alert.ogg` | 1.33 | vampire notices a delver.  |
| `sfx/vampire_attack.ogg` | 0.89 | vampire attacks.  |
| `sfx/vampire_death.ogg` | 1.41 | vampire dies.  |
| `sfx/vampire_hurt.ogg` | 0.97 | vampire is hurt.  |
| `sfx/wailwing_alert.ogg` | 1.73 | wailwing notices a delver.  |
| `sfx/wailwing_attack.ogg` | 0.87 | wailwing attacks.  |
| `sfx/wailwing_death.ogg` | 1.74 | wailwing dies.  |
| `sfx/wailwing_hurt.ogg` | 0.92 | wailwing is hurt.  |
| `sfx/werewolf_alert.ogg` | 1.68 | werewolf notices a delver.  |
| `sfx/werewolf_attack.ogg` | 0.82 | werewolf attacks.  |
| `sfx/werewolf_death.ogg` | 1.69 | werewolf dies.  |
| `sfx/werewolf_hurt.ogg` | 0.85 | werewolf is hurt.  |
| `sfx/wraith_alert.ogg` | 2.93 | wraith notices a delver.  |
| `sfx/wraith_attack.ogg` | 2.21 | wraith attacks.  |
| `sfx/wraith_death.ogg` | 2.94 | wraith dies.  |
| `sfx/wraith_hurt.ogg` | 2.14 | wraith is hurt.  |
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

### Bosses

| File | Seconds | Plays when |
|---|---|---|
| `sfx/curator_death.ogg` | 4.79 | The Curator dies (the rift or raid is won).  |
| `sfx/curator_index.ogg` | 1.13 | The Curator: Index, 90 degree cone.  |
| `sfx/curator_roar.ogg` | 3.61 | The Curator roars (aggro and each phase start).  |
| `sfx/curator_shelve.ogg` | 2.15 | The Curator: Shelve: a bookcase falls.  |
| `sfx/dawnkeeper_death.ogg` | 5.09 | The Dawnkeeper dies (the rift or raid is won).  |
| `sfx/dawnkeeper_gloria.ogg` | 2.58 | The Dawnkeeper: Gloria: a ring of light.  |
| `sfx/dawnkeeper_lance_of_morning.ogg` | 1.68 | The Dawnkeeper: Lance of Morning, a line from the gnomon.  |
| `sfx/dawnkeeper_mercy.ogg` | 3.42 | The Dawnkeeper: Mercy: three circles on the hour marks.  |
| `sfx/dawnkeeper_noonfall.ogg` | 4.54 | The Dawnkeeper: Noonfall: the dial outside the shadow.  |
| `sfx/dawnkeeper_roar.ogg` | 3.66 | The Dawnkeeper roars (aggro and each phase start).  |
| `sfx/dawnkeeper_second_sun.ogg` | 3.57 | The Dawnkeeper: Second Sun: a glare wedge turns.  |
| `sfx/duke_veyran_crimson_arc.ogg` | 1.29 | Duke Veyran: Crimson Arc, 120 degree cone.  |
| `sfx/duke_veyran_death.ogg` | 4.69 | Duke Veyran dies (the rift or raid is won).  |
| `sfx/duke_veyran_feast.ogg` | 4.06 | Duke Veyran: Feast: the Thralls' blood lines drain into him.  |
| `sfx/duke_veyran_mist_step.ogg` | 1.79 | Duke Veyran: Mist Step: he dissolves, then lands on the mark.  |
| `sfx/duke_veyran_rapier_thrusts.ogg` | 1.16 | Duke Veyran: three fast rapier thrusts, 20 ticks apart.  |
| `sfx/duke_veyran_roar.ogg` | 3.61 | Duke Veyran roars (aggro and each phase start).  |
| `sfx/ferrun_anvil_verdict.ogg` | 1.78 | Ferrun the Rivet Saint: Anvil Verdict: the anvil's circle.  |
| `sfx/ferrun_death.ogg` | 5.09 | Ferrun the Rivet Saint dies (the rift or raid is won).  |
| `sfx/ferrun_forge_brand.ogg` | 1.73 | Ferrun the Rivet Saint: Forge Brand: a ring of heat round him.  |
| `sfx/ferrun_lodestar_hammer.ogg` | 1.88 | Ferrun the Rivet Saint: Lodestar Hammer: the pull, then the blow.  |
| `sfx/ferrun_rivet_hammer.ogg` | 1.32 | Ferrun the Rivet Saint: Rivet Hammer, 90 degree cone.  |
| `sfx/ferrun_rivet_volley.ogg` | 1.57 | Ferrun the Rivet Saint: Rivet Volley: four rivets down a line.  |
| `sfx/ferrun_roar.ogg` | 3.65 | Ferrun the Rivet Saint roars (aggro and each phase start).  |
| `sfx/foreman_blackdamp.ogg` | 1.37 | The Foreman: Blackdamp: gas pours out.  |
| `sfx/foreman_cave_in.ogg` | 1.83 | The Foreman: Cave-in: a circle on the target.  |
| `sfx/foreman_death.ogg` | 4.78 | The Foreman dies (the rift or raid is won).  |
| `sfx/foreman_firedamp.ogg` | 2.64 | The Foreman: Firedamp: the gas ignites.  |
| `sfx/foreman_pick_swing.ogg` | 1.25 | The Foreman: Pick Swing, 90 degree cone.  |
| `sfx/foreman_roar.ogg` | 3.54 | The Foreman roars (aggro and each phase start).  |
| `sfx/foreman_shift_change.ogg` | 3.11 | The Foreman: Shift Change: the whistle calls gnomes.  |
| `sfx/grusk_club_sweep.ogg` | 1.39 | Grusk the Unthawed: Club Sweep, 120 degree cone.  |
| `sfx/grusk_death.ogg` | 5.02 | Grusk the Unthawed dies (the rift or raid is won).  |
| `sfx/grusk_deep_cold.ogg` | 4.13 | Grusk the Unthawed: Deep Cold: the hall freezes.  |
| `sfx/grusk_floe_toss.ogg` | 1.66 | Grusk the Unthawed: Floe Toss: an ice floe thrown on a mark.  |
| `sfx/grusk_rime_breath.ogg` | 1.96 | Grusk the Unthawed: Rime Breath, a narrow cone of frost.  |
| `sfx/grusk_roar.ogg` | 3.64 | Grusk the Unthawed roars (aggro and each phase start).  |
| `sfx/grusk_smother.ogg` | 1.53 | Grusk the Unthawed: Smother: he falls on the burning brazier.  |
| `sfx/hael_death.ogg` | 4.79 | Hael the Mazewright dies (the rift or raid is won).  |
| `sfx/hael_echo_lance.ogg` | 1.49 | Hael the Mazewright: Echo Lance: a line that rings back from the wall.  |
| `sfx/hael_masons_strike.ogg` | 1.30 | Hael the Mazewright: Mason's Strike, 90 degree cone.  |
| `sfx/hael_resonant_toll.ogg` | 4.22 | Hael the Mazewright: Resonant Toll: the whole court rings.  |
| `sfx/hael_rising_wall.ogg` | 2.17 | Hael the Mazewright: a wall segment rises.  |
| `sfx/hael_roar.ogg` | 3.67 | Hael the Mazewright roars (aggro and each phase start).  |
| `sfx/hael_sentinel_bolt.ogg` | 1.06 | Hael the Mazewright: a Sentinel's bolt.  |
| `sfx/halrec_death.ogg` | 4.79 | Ser Halrec the Forsworn dies (the rift or raid is won).  |
| `sfx/halrec_oath_of_ruin.ogg` | 4.56 | Ser Halrec the Forsworn: Oath of Ruin: the oath sworn again.  |
| `sfx/halrec_oathblade_cut.ogg` | 1.28 | Ser Halrec the Forsworn: Oathblade Cut, 90 degree cone.  |
| `sfx/halrec_perjury_lunge.ogg` | 1.25 | Ser Halrec the Forsworn: Perjury Lunge, a 160 px line.  |
| `sfx/halrec_roar.ogg` | 3.71 | Ser Halrec the Forsworn roars (aggro and each phase start).  |
| `sfx/halrec_shackle_ring.ogg` | 1.59 | Ser Halrec the Forsworn: Shackle Ring: chains snap out in a ring.  |
| `sfx/hollowmaw_death.ogg` | 5.50 | Old Hollowmaw dies (the rift or raid is won).  |
| `sfx/hollowmaw_disgorge.ogg` | 1.67 | Old Hollowmaw: Disgorge: spew on every delver.  |
| `sfx/hollowmaw_inhale.ogg` | 4.77 | Old Hollowmaw: Inhale: the whole shelf pulls in.  |
| `sfx/hollowmaw_rim_snap.ogg` | 1.14 | Old Hollowmaw: Rim Snap: the pit's edge closes.  |
| `sfx/hollowmaw_roar.ogg` | 4.54 | Old Hollowmaw roars (aggro and each phase start).  |
| `sfx/hollowmaw_shelf_break.ogg` | 3.70 | Old Hollowmaw: Shelf Break: the ring round the pit collapses.  |
| `sfx/hollowmaw_tongue_lash.ogg` | 1.41 | Old Hollowmaw: Tongue Lash: a long line from the maw.  |
| `sfx/last_vigil_death.ogg` | 4.74 | The Last Vigil dies (the rift or raid is won).  |
| `sfx/last_vigil_grave_lance.ogg` | 1.49 | The Last Vigil: Grave Lance, a line to the wall.  |
| `sfx/last_vigil_hilt_strike.ogg` | 1.12 | The Last Vigil: Hilt Strike, a short blunt blow.  |
| `sfx/last_vigil_lunge.ogg` | 1.21 | The Last Vigil: Lunge at the Grudge.  |
| `sfx/last_vigil_roar.ogg` | 3.88 | The Last Vigil roars (aggro and each phase start).  |
| `sfx/last_vigil_vesper_toll.ogg` | 3.95 | The Last Vigil: Vesper Toll: a ring of bell.  |
| `sfx/last_vigil_vigil_cut.ogg` | 1.31 | The Last Vigil: Vigil Cut, 90 degree cone.  |
| `sfx/leagueswallow_boarding_coil.ogg` | 1.64 | Leagueswallow: Boarding Coil across the deck.  |
| `sfx/leagueswallow_death.ogg` | 6.40 | Leagueswallow dies (the rift or raid is won).  |
| `sfx/leagueswallow_ram.ogg` | 3.15 | Leagueswallow: Ram: the whole ship is struck.  |
| `sfx/leagueswallow_roar.ogg` | 4.70 | Leagueswallow roars (aggro and each phase start).  |
| `sfx/leagueswallow_spout.ogg` | 1.53 | Leagueswallow: Spout: jets on the helm, ballista and pump.  |
| `sfx/leagueswallow_swallow.ogg` | 3.84 | Leagueswallow: Swallow: the lanes are taken into the maw.  |
| `sfx/leagueswallow_tail_sweep.ogg` | 1.64 | Leagueswallow: Tail Sweep across the deck.  |
| `sfx/leagueswallow_undertow.ogg` | 4.28 | Leagueswallow: Undertow drags the ship.  |
| `sfx/likeness_crystallise.ogg` | 1.79 | The Likeness: Crystallise: the shell forms.  |
| `sfx/likeness_death.ogg` | 4.67 | The Likeness dies (the rift or raid is won).  |
| `sfx/likeness_face_turn.ogg` | 1.55 | The Likeness: Face Turn: it wears another face.  |
| `sfx/likeness_roar.ogg` | 3.57 | The Likeness roars (aggro and each phase start).  |
| `sfx/likeness_shatterglass.ogg` | 2.64 | The Likeness: Shatterglass: the shell breaks into a ring.  |
| `sfx/morrowgrim_death.ogg` | 4.79 | Morrowgrim dies (the rift or raid is won).  |
| `sfx/morrowgrim_doubts.ogg` | 1.54 | Morrowgrim: Doubts: false shapes.  |
| `sfx/morrowgrim_dread_howl.ogg` | 4.35 | Morrowgrim: Dread Howl: fear in a ring.  |
| `sfx/morrowgrim_lope.ogg` | 1.60 | Morrowgrim: Lope: a bounding run.  |
| `sfx/morrowgrim_rake.ogg` | 1.26 | Morrowgrim: Rake, 120 degree cone.  |
| `sfx/morrowgrim_roar.ogg` | 3.99 | Morrowgrim roars (aggro and each phase start).  |
| `sfx/morrowgrim_shroud_of_doubt.ogg` | 4.06 | Morrowgrim: Shroud of Doubt: whispers in wedges.  |
| `sfx/mute_sovereign_court_of_ash.ogg` | 2.75 | The Mute Sovereign: Court of Ash: four circles.  |
| `sfx/mute_sovereign_death.ogg` | 4.75 | The Mute Sovereign dies (the rift or raid is won).  |
| `sfx/mute_sovereign_decree.ogg` | 3.46 | The Mute Sovereign: Decree: everything inside the Hush.  |
| `sfx/mute_sovereign_edict.ogg` | 1.51 | The Mute Sovereign: Edict: a line through the farthest delver.  |
| `sfx/mute_sovereign_roar.ogg` | 3.86 | The Mute Sovereign roars (aggro and each phase start).  |
| `sfx/mute_sovereign_sceptre_arc.ogg` | 1.31 | The Mute Sovereign: Sceptre Arc, 120 degree cone.  |
| `sfx/mute_sovereign_the_breath.ogg` | 3.65 | The Mute Sovereign: The Breath: the Hush shrinks.  |
| `sfx/nightfather_death.ogg` | 5.40 | Nightfather dies (the rift or raid is won).  |
| `sfx/nightfather_discord.ogg` | 3.05 | Nightfather: Discord: a thread between two delvers.  |
| `sfx/nightfather_grasp.ogg` | 1.69 | Nightfather: Grasp: hands rise under the unlit.  |
| `sfx/nightfather_long_dark.ogg` | 5.03 | Nightfather: Long Dark: the bowl dims.  |
| `sfx/nightfather_reaping_arm.ogg` | 1.39 | Nightfather: Reaping Arm, 140 degree cone.  |
| `sfx/nightfather_roar.ogg` | 4.29 | Nightfather roars (aggro and each phase start).  |
| `sfx/nightfather_snuff.ogg` | 1.04 | Nightfather: Snuff: a brazier is put out.  |
| `sfx/nightfather_total_night.ogg` | 4.50 | Nightfather: Total Night: all but the lit circles.  |
| `sfx/ocul_blinking.ogg` | 1.78 | Ocul the Seven-Eyed: Blinking eye (blue): he vanishes and lands.  |
| `sfx/ocul_death.ogg` | 5.20 | Ocul the Seven-Eyed dies (the rift or raid is won).  |
| `sfx/ocul_draining.ogg` | 1.76 | Ocul the Seven-Eyed: Draining eye (violet): soul power drawn off.  |
| `sfx/ocul_lash.ogg` | 1.18 | Ocul the Seven-Eyed: Lash: a short fiery cone.  |
| `sfx/ocul_mirror.ogg` | 2.41 | Ocul the Seven-Eyed: Mirror eye (green): two images.  |
| `sfx/ocul_roar.ogg` | 3.83 | Ocul the Seven-Eyed roars (aggro and each phase start).  |
| `sfx/ocul_searing.ogg` | 1.68 | Ocul the Seven-Eyed: Searing eye (orange): a line of fire.  |
| `sfx/ocul_stilling.ogg` | 2.61 | Ocul the Seven-Eyed: Stilling eye (grey): the court freezes.  |
| `sfx/ocul_stone_gaze.ogg` | 1.94 | Ocul the Seven-Eyed: Stone Gaze (yellow): a petrifying cone.  |
| `sfx/ocul_warding.ogg` | 1.80 | Ocul the Seven-Eyed: Warding eye (white): a shield from his front.  |
| `sfx/orc_warchief_cleave.ogg` | 1.29 | The Orc Warchief: Cleave, 150 degree cone.  |
| `sfx/orc_warchief_death.ogg` | 4.79 | The Orc Warchief dies (the rift or raid is won).  |
| `sfx/orc_warchief_loom.ogg` | 3.17 | The Orc Warchief: Loom: he swells to a greater size.  |
| `sfx/orc_warchief_roar.ogg` | 3.08 | The Orc Warchief roars (aggro and each phase start).  |
| `sfx/orc_warchief_shaman_ward.ogg` | 3.93 | The Orc Warchief: Shaman ward: a chant over the Warchief.  |
| `sfx/orc_warchief_skull_splitter.ogg` | 1.52 | The Orc Warchief: Skull Splitter: an overhead on the mark.  |
| `sfx/orc_warchief_war_banner.ogg` | 3.15 | The Orc Warchief: War Banner: planted in front of him.  |
| `sfx/orc_warchief_war_cry.ogg` | 3.52 | The Orc Warchief: War Cry: a ring round him.  |
| `sfx/vhal_censer_swing.ogg` | 1.41 | Vhal the Blighted Pilgrim: Censer Swing, a 180 degree arc.  |
| `sfx/vhal_death.ogg` | 4.74 | Vhal the Blighted Pilgrim dies (the rift or raid is won).  |
| `sfx/vhal_last_rite.ogg` | 4.18 | Vhal the Blighted Pilgrim: Last Rite: the whole crossing.  |
| `sfx/vhal_litany.ogg` | 2.97 | Vhal the Blighted Pilgrim: Litany: a ring of chant and bells.  |
| `sfx/vhal_procession.ogg` | 4.16 | Vhal the Blighted Pilgrim: Procession: he walks across the crossing.  |
| `sfx/vhal_roar.ogg` | 3.76 | Vhal the Blighted Pilgrim roars (aggro and each phase start).  |
| `sfx/vhal_staff_fall.ogg` | 1.46 | Vhal the Blighted Pilgrim: Staff Fall: a line on the target.  |

### City and economy

| File | Seconds | Plays when |
|---|---|---|
| `sfx/bank_vault.wav` | 3.64 | bank: the vault door opens or a deposit is locked away.  |
| `sfx/clan_join.wav` | 2.88 | clan: a delver joins a clan (the banner is raised).  |
| `sfx/codex_page.wav` | 1.52 | Codex: a page is added or turned.  |
| `sfx/guild_board.wav` | 1.28 | guild board: a contract is posted or accepted.  |
| `sfx/market_buy.wav` | 0.81 | market: an item is bought (coins leave the purse).  |
| `sfx/market_sell.wav` | 0.90 | market: an item is sold (coins arrive).  |
| `sfx/temple.wav` | 4.35 | temple: a blessing is received or a death is mourned.  |
| `sfx/tithe_paid.wav` | 4.70 | the Tithe is paid (the weekly sum leaves the account).  |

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

### World events

| File | Seconds | Plays when |
|---|---|---|
| `sfx/bell_toll.ogg` | 2.63 | each second of the last 300 ticks before a floor closes (the floor clock). One bronze toll of the floor clock |
| `sfx/quake_rumble.ogg` | 3.37 | the quake event: a rift is about to open on this floor (90 ticks). The quake: a deep rumble, stones knocking |
| `sfx/rift_channel.ogg` | 4.94 | the party starts the 90-tick channel at a rift's mouth. The 90-tick channel at a mouth: air drawn in, bells building |
| `sfx/rift_collapse.ogg` | 1.49 | the collapse event: each pulse of a rift's collapse (fixed damage). A collapse pulse: stone grinding shut and a hard knock |
| `sfx/rift_mouth.ogg` | 3.46 | the mouth event: a rift's mouth shows at the edge of sight. A rift's mouth: a tear in the air and a cold shimmer |
| `sfx/rift_pass.ogg` | 1.51 | the rift_enter and rift_leave events. Through a mouth: a rush of air closing behind |
| `sfx/trap_tell.ogg` | 0.59 | a trap is stepped on and warns before it springs. A trap's tell: a dry ratchet and a rising tick |
| `sfx/warden_roll.ogg` | 2.38 | the warden_roll event: the warden's three rolls are revealed. The warden's rolls: three soft rising chimes |

### Ambience loops

| File | Seconds | Plays when |
|---|---|---|
| `loops/ambience_floor10.ogg` | 24.00 (loop) | floor 10 entered and beyond the Door (pair with music_floor10_last_door). Floor 10, the Last Door: a vast low hum with beating partials, pressure, a far heartbeat, whispers and a door that groans |
| `loops/ambience_floor2.ogg` | 24.00 (loop) | floor 2 entered (pair with music_floor2_false_sky). Floor 2, the False Sky: a huge dark cavern, slow air, faint glass twinkles from the roof, a far howl and stones underfoot |
| `loops/ambience_floor3.ogg` | 24.00 (loop) | floor 3 entered (pair with music_floor3_long_walk). Floor 3, the Long Walk: dry wind through dead trees, branch creaks, a far crow, rustling leaves and a faint hag-lantern hum |
| `loops/ambience_floor4.ogg` | 24.00 (loop) | floor 4 entered (pair with music_floor4_stair). Floor 4, the Stair: stone tower air with a rising updraught, a deep room tone, far chain clanks and dripping |
| `loops/ambience_floor5.ogg` | 24.00 (loop) | floor 5 entered (pair with music_floor5_cinder_reach). Floor 5, the Cinder Reach: lava bubbling, a heavy rumble, ash wind, popping embers and a far boom |
| `loops/ambience_floor6.ogg` | 24.00 (loop) | floor 6 entered (pair with music_floor6_saltdeep). Floor 6, the Saltdeep: sea swells with foam, a creaking hull and rigging, gulls, flapping canvas and a far buoy bell |
| `loops/ambience_floor7.ogg` | 24.00 (loop) | floor 7 entered (pair with music_floor7_blackshelf). Floor 7, the Blackshelf: total dark; a sub rumble, a far machine thrum, steam venting, dead branches and ice creaking |
| `loops/ambience_floor8.ogg` | 24.00 (loop) | floor 8 entered (pair with music_floor8_first_light). Floor 8, First Light: a warm low air, a faint D major hum, wind chimes and a trickle at the Sunwell |
| `loops/ambience_floor9.ogg` | 24.00 (loop) | floor 9 entered (pair with music_floor9_star_cairns). Floor 9, the Star Cairns: cold wind over stones, pebbles shifting, a far toll and a thin high ringing from the stars |
| `loops/ambience_floorb1.ogg` | 24.00 (loop) | floor B1 entered (pair with music_floorb1_undercroft). Floor B1, the Undercroft: dry still air, a slow clock and a second faster one, paper, whispers and dust |
| `loops/ambience_rift_bastion_of_echoes.ogg` | 24.00 (loop) | inside the Bastion of Echoes rift. Bastion of Echoes: a long stone maze with a faint whistle, footfalls and murmurs that come back, walls grinding somewhere |
| `loops/ambience_rift_burning_court.ogg` | 24.00 (loop) | inside the Burning Court rift. The Burning Court: a furnace roar, heavy pops, a heat hiss and metal ticking as it expands |
| `loops/ambience_rift_gilded_ruin.ogg` | 24.00 (loop) | inside the Gilded Ruin rift. The Gilded Ruin: soft air in a palace of gold leaf, falling dust chimes, tiny glass cracks and a far harp-like ring |
| `loops/ambience_rift_iron_barrow.ogg` | 24.00 (loop) | inside the Iron Barrow rift. The Iron Barrow: far hammer-thuds and anvil rings, two close hum tones beating like a lodestone, iron creaks and a dragged chain |
| `loops/ambience_rift_pale_sanctum.ogg` | 24.00 (loop) | inside the Pale Sanctum rift. The Pale Sanctum: a deep hush, a faint choir from far away, candle flutter, and the slow ring of a hanging bell |
| `loops/ambience_rift_sanguine_bastion.ogg` | 24.00 (loop) | inside the Sanguine Bastion rift. Sanguine Bastion: crypt air, slow dark drips, a rattle of chains, bat-wing flutter and a far organ note |
| `loops/ambience_rift_verdigris_shaft.ogg` | 24.00 (loop) | inside the Verdigris Shaft rift. The Verdigris Shaft: bright copper water drips, a far minecart ratchet, pick taps, creaking timber and a thin gas hiss |
| `loops/ambience_rift_winter_court.ogg` | 24.00 (loop) | inside the Winter Court rift. The Winter Court: a thin high icy wind, ice cracking, glass pings and a deep frozen hum, with blown snow |
| `loops/brazier_crackle.ogg` | 14.00 (loop) | attached to each brazier or lit lantern in view. a burning brazier: fire roar, pops and sparks; position it on the lit prop |
| `loops/cave_ambience.ogg` | 24.00 (loop) | floor 1 entered (play while on Floor 1). Lantern Caves floor: low breath, cold draught, distant drips and stones |
| `loops/rimehollow_wind.ogg` | 28.00 (loop) | inside the Rimehollow rift. Rimehollow: wind with a whistle, gusts and blown snow |

### Music loops

| File | Seconds | Plays when |
|---|---|---|
| `music/music_caves.ogg` | 68.57 (loop) | Floor 1 run (cave_ambience plays beneath it, quietly). Lantern Caves: a D drone, sparse dulcimer ostinato, tapping ticks, a low horn and dripping bells; tension builds from bar 17 |
| `music/music_lobby.ogg` | 60.95 (loop) | character screen and lobby scenes (stop when a run starts). Character screen, roll reveal and lobby: slow D minor, lantern bells over a bowed pad, a bass choir and a heartbeat arriving in the second half |
| `music/music_rimehollow.ogg` | 54.86 (loop) | inside the Rimehollow from the warden's wake until clear or wipe. The Rimehollow boss fight: 140 BPM taiko and toms, ice-crack snares, pulsing bass, brass and choir, the lantern motif shouted by bells |

### Music: city

| File | Seconds | Plays when |
|---|---|---|
| `music/music_dunmarrow_day.ogg` | 64.00 (loop) | city scene by day (before the Bell's eve), stop on descent. Dunmarrow by day: D dorian, a dulcimer ostinato, frame drum and shaker under a market murmur, the lantern motif in a major colour |
| `music/music_dunmarrow_eve.ogg` | 64.00 (loop) | city scene in the last minutes before the Bell rings (crossfade from music_dunmarrow_day). Dunmarrow on the eve of the Bell: a slow D minor toll with a bass choir, a quiet clock and the motif in long bronze |

### Music: floors

| File | Seconds | Plays when |
|---|---|---|
| `music/music_floor10_last_door.ogg` | 85.33 (loop) | floor 10 threshold and the encounter beyond it (pair with ambience_floor10). Floor 10, the Last Door: a vast D drone and a bass choir, six bronze keys toll one by one, a slow heartbeat |
| `music/music_floor2_false_sky.ogg` | 66.67 (loop) | floor 2 run (pair with ambience_floor2). Floor 2, the False Sky: a roof of glittering glass notes over a D drone, a music-box counterline and a soft tom that starts to stalk in the second half |
| `music/music_floor3_long_walk.ogg` | 57.60 (loop) | floor 3 run (pair with ambience_floor3). Floor 3, the Long Walk: a steady footfall on frame drum, bare fifths, a plucked hag's lullaby and a ghost choir after bar 8 |
| `music/music_floor4_stair.ogg` | 48.00 (loop) | floor 4 run (pair with ambience_floor4). Floor 4, the Stair: an ostinato that climbs a chord step every two bars, taiko and a snare entering as the tower rises, bells at the landings |
| `music/music_floor5_cinder_reach.ogg` | 74.67 (loop) | floor 5 run (pair with ambience_floor5). Floor 5, the Cinder Reach: D phrygian under a burning sky, low brass, anvil strikes, a lava rumble and ember pops |
| `music/music_floor6_saltdeep.ogg` | 66.67 (loop) | floor 6 run, at sea and on the islands (pair with ambience_floor6). Floor 6, the Saltdeep: a rocking 12/8 harp line, slow waves, a buoy bell and a ship's horn across the water |
| `music/music_floor7_blackshelf.ogg` | 64.00 (loop) | floor 7 run (pair with ambience_floor7). Floor 7, the Blackshelf: a sub drone and cold detuned glass in total dark, metal clanks far off and a slow toll |
| `music/music_floor8_first_light.ogg` | 60.95 (loop) | floor 8 run (pair with ambience_floor8). Floor 8, First Light: the lantern motif turned to D major over a long dawn swell, harp, choir on 'ah' and a soft heartbeat |
| `music/music_floor9_star_cairns.ogg` | 53.33 (loop) | floor 9 run (pair with ambience_floor9). Floor 9, the Star Cairns: an elegy for the golden era, the lantern motif echoing and once played backwards over shimmering glass |
| `music/music_floorb1_undercroft.ogg` | 60.00 (loop) | floor B1 run (pair with ambience_floorb1). Floor B1, the Undercroft: a baroque harpsichord line with a music-box counter-voice over a nearly silent clock and whispered choir |

### Music: rifts

| File | Seconds | Plays when |
|---|---|---|
| `music/music_rift_bastion_of_echoes.ogg` | 57.14 (loop) | inside the Bastion of Echoes rift (until Hael falls). Bastion of Echoes: every note answers itself; a dotted-eighth echo on the arpeggio and a motif that comes back five times |
| `music/music_rift_burning_court.ogg` | 64.00 (loop) | inside the Burning Court rift (Ocul the Seven-Eyed). The Burning Court: a furnace of brass and taiko, a seven-note ostinato in a polymeter that only resets at the loop point, seven glass eyes opening |
| `music/music_rift_gilded_ruin.ogg` | 64.00 (loop) | inside the Gilded Ruin rift (The Likeness). The Gilded Ruin: music box, glass and harp playing one tune as a canon |
| `music/music_rift_iron_barrow.ogg` | 57.60 (loop) | inside the Iron Barrow rift (Ferrun the Rivet Saint). The Iron Barrow: anvil strikes in three against four, a drone whose two sines drag against each other like a lodestone, a low horn |
| `music/music_rift_pale_sanctum.ogg` | 68.57 (loop) | inside the Pale Sanctum rift (The Last Vigil). The Pale Sanctum: a hushed high choir, a pale glass shimmer, and from bar 9 a pulse that quickens: the race is on |
| `music/music_rift_sanguine_bastion.ogg` | 68.57 (loop) | inside the Sanguine Bastion rift (Ser Halrec or Duke Veyran). Sanguine Bastion: a gothic organ and bass choir over a harpsichord, an A major dominant that never resolves, slow taiko |
| `music/music_rift_verdigris_shaft.ogg` | 72.00 (loop) | inside the Verdigris Shaft rift (The Foreman). The Verdigris Shaft: pizzicato gnome-steps, copper pings, a minecart ratchet and drips; the light thins as the second half begins |
| `music/music_rift_winter_court.ogg` | 76.80 (loop) | inside the Winter Court rift (the Thrice-Risen). The Winter Court: the Rimehollow's cold without a brazier; high glass pads, a thin choir, three rising tolls for the Thrice-Risen |

### Music: fights

| File | Seconds | Plays when |
|---|---|---|
| `music/music_raid_a.ogg` | 71.11 (loop) | floor-lord raid start (intensity 1); crossfade to intensity 2 at the last phase or enrage (same bar grid). Floor-lord raid, intensity 1: slow deep taiko, brass, bass choir and the big bell, the motif in low bells |
| `music/music_raid_b.ogg` | 71.11 (loop) | floor-lord raid start (intensity 1); crossfade to intensity 2 at the last phase or enrage (same bar grid). Floor-lord raid, intensity 2 |
| `music/music_warden_a.ogg` | 60.95 (loop) | warden fight start (intensity 1); crossfade to intensity 2 on the last phase, enrage or below 20% health (same bar grid). Warden fight, intensity 1 |
| `music/music_warden_b.ogg` | 60.95 (loop) | warden fight start (intensity 1); crossfade to intensity 2 on the last phase, enrage or below 20% health (same bar grid). Warden fight, intensity 2 |

### Music: stingers

| File | Seconds | Plays when |
|---|---|---|
| `sfx/stinger_bell_tolls.ogg` | 12.44 | the Bell rings: a new cohort descends. The Bell: three tolls of a great bronze bell with beating partials, the last one longest |
| `sfx/stinger_character_rolled.ogg` | 5.25 | character screen: a new character is rolled. A new character rolled: an ascending run of bells on the lantern motif's chord, resolving on an open D fifth |
| `sfx/stinger_epitaph.ogg` | 12.08 | a character's epitaph is written (death record) or read at a cairn. An epitaph: a bass choir and the lantern motif slow in bronze, ending unresolved on the fifth |
| `sfx/stinger_noonfall_closing.ogg` | 10.87 | the Noonfall countdown reaches zero (the floor closes). Noonfall closing: the day's last light going out; the lantern motif falling in bronze, then a low toll |
| `sfx/stinger_tithe_due.ogg` | 6.51 | the Tithe falls due in the city. The Tithe is due: two bronze tolls a semitone apart, a dry coin ring and a low horn |

471 files, 38.0 MB in all (music/ 16.4 MB, loops/ 4.8 MB, sfx/ 16.8 MB).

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

## How the game plays them

The client chooses every sound from `cues.json`, written by `tools/audio/write_cues.py` from the voice sets and boss
attacks of `voices_full.py`, the art's monster ids (`assets/sprites/families.json`) and the content data. Nothing in the
game's code names a monster, floor or rift to pick a sound: a new one is a row here.

* `voices`: every monster id the content or the art names -> its creature set and `pitch_scale` (Ogre = troll at 0.78);
  `alert` names a look-alike's own opener (the Hornblower's horn). Each creature adds +-3% by its entity id.
  `families`: the set a monster with no row speaks with. A creature's voices play on the **Voices** bus.
* `bosses`: each boss's sound prefix (Duke Veyran is `duke_veyran`), its fight (`warden` or `lord`) and move -> sound,
  borrowed moves included. Its roar plays at aggro and each phase start, a move on the first tick of its telegraph.
* `places`: music and ambience by floor number (1 to 10, 11 the Undercroft), by rift id and by screen (title,
  character and lobby play `music_lobby`; the city day and eve). Entering an open rift (`rift_enter`) crossfades to the
  rift's pair and `rift_leave` back to the floor's.
* `fights`: the warden and raid themes, intensity 1 and 2 with their tempo. When a boss wakes (its alert or roar) both
  tracks start together, the second silent, replacing the place's music; the last phase (the `phase` event), or the boss
  under 20% health (on a `hit`), crossfades to intensity 2 over one bar, by playhead, never restarted. The warden's death
  ends the theme (and the rift's music, as the notes ask). The Rimehollow has its own fight music, `music_rimehollow`,
  and walks its tunnel to the wind alone.
* `stingers` duck the score, ambience, effects and voices by 6 dB for their length: the Bell (`stinger_bell_tolls`, when
  a Bell descent starts), Noonfall (the `noonfall` event), a new character's reveal and an epitaph.
* `events`: every `Sim.events` type with its sound, where it plays and its **visual twin** (Controls and Feel: every
  sound cue has one), or `null` with the reason it is silent. The world checks fail when the sim emits a type with no row.
* `clock`: the floor clock's toll (`bell_toll`) each second of the last 300 ticks; amber at 3,600 and red at 1,800.
* `ui` and `moments`: every button clicks (back buttons sound `ui_back`) and hovers; the screens' moments (roll seal,
  reveal, class chosen, training point, verified, written) by name.

**Mixer.** Buses: Music (and Score under it, the music that ducks), Ambience, SFX, Voices, Cues (telegraph cues and
character moments, never ducked) and UI, at `cues.json` `buses`. A telegraph cue ducks the score, ambience, effects and
voices by 5 dB for 0.7 s. The player's five volumes (master, music, effects, voices, interface), mute and screen shake are
set on "Sound and screen" (the title, or Esc in a run) and kept in `user://settings.cfg`.

**Web.** Music and ambience stream as plain `.ogg` from the server when they start (`tools/art/web_packs.py`); creature and
boss sounds wait in their packs, except the voices of the content's monsters and the world events, which are in the first
load. A fight's second intensity that arrives later than the first joins at the first one's playhead.
