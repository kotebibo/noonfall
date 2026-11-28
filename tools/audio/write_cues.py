"""Writes game/assets/audio/cues.json: what the client plays for every monster, boss, place, fight and
sim event. The client reads only this file to choose a sound (scenes/world/cues.gd), so adding a
monster's voice, a floor's music or a rift's ambience is adding data here, not code.

    python tools/audio/write_cues.py

Inputs: the voice sets and boss attacks of voices_full.py (CREATURES, PITCH, ATTACKS), the slice's sets
of sfx.py, the art's monster ids by family and its bosses (assets/sprites/families.json), the content
data's monsters (data/monsters.json) and the audio manifest (every sound named must exist in it).
"""
from __future__ import annotations

import json
import re
import sys

sys.dont_write_bytecode = True

import voices_full
from dsp import MANIFEST, OUT_DIR

GAME = OUT_DIR.parents[1]
CUES = OUT_DIR / "cues.json"

# The slice's own creature sets (sfx.py): monster id -> set.
SLICE_SETS = {"goblin": "goblin", "goblin_slinger": "slinger", "razorhound": "razorhound", "yeti": "yeti"}

# Look-alikes the art draws that have no set of their own and no PITCH row: the set of the type they
# copy, at a pitch for their size (smaller is higher).
LOOK_ALIKES = {
    "goblin_runt": ("goblin", 1.18),
    "ghoul_thrall": ("ghoul", 1.1),
    "puppet": ("marionettist", 1.22),
    "slime_copy": ("slime", 1.22),         # the Slime's Split (T-050)
}

# A monster id the art and the voices do not know yet still speaks: its family's set.
FAMILY_SETS = {
    "aberrations": ("slime", 1.0), "beasts": ("razorhound", 1.0), "constructs": ("cairn_golem", 1.0),
    "fey": ("burrow_gnome", 1.0), "fiends": ("cinder_dead", 1.0), "giants": ("troll", 1.0),
    "goblins": ("goblin", 1.0), "machines": ("cogling", 1.0), "orcs": ("orc", 1.0), "scaled": ("drake", 1.0),
    "seaborn": ("tide_broker", 1.0), "undead": ("ghoul", 1.0),
}

# Boss ids of the art -> the prefix of their sounds (voices_full.ATTACKS keys; Hoarfang's are in sfx.py).
BOSS_PREFIX = {"veyran": "duke_veyran", "ser_halrec": "halrec", "the_foreman": "foreman"}  # sim ids that speak with the art's shorter names
# Moves a boss borrows from other sounds, and sim move ids whose sound has a longer name.
BOSS_MOVES = {
    "hoarfang": {"howl": "hoarfang_winter_howl"},
    "curator": {"snare_trap": "snare_trap_arm", "lunge": "lunge", "frost_slam": "frost_slam", "winter_howl": "winter_howl"},
}

FLOOR_PLACES = {
    1: ("music_caves", "cave_ambience"),
    2: ("music_floor2_false_sky", "ambience_floor2"),
    3: ("music_floor3_long_walk", "ambience_floor3"),
    4: ("music_floor4_stair", "ambience_floor4"),
    5: ("music_floor5_cinder_reach", "ambience_floor5"),
    6: ("music_floor6_saltdeep", "ambience_floor6"),
    7: ("music_floor7_blackshelf", "ambience_floor7"),
    8: ("music_floor8_first_light", "ambience_floor8"),
    9: ("music_floor9_star_cairns", "ambience_floor9"),
    10: ("music_floor10_last_door", "ambience_floor10"),
    11: ("music_floorb1_undercroft", "ambience_floorb1"),     # the Undercroft (floors.json number 11)
}

# Rifts by content id. The Rimehollow walks its tunnel to the wind alone and plays its own fight music
# from the warden's wake (AUDIO_NOTES); every other rift plays its piece until the warden wakes, then
# the warden pair. Rift 2 and the training yard sound like Floor 1.
RIFT_PLACES = {
    "rimehollow": {"music": "", "ambience": "rimehollow_wind", "fight": {"tracks": ["music_rimehollow"], "bpm": 140}, "surface": "snow"},
    "lantern_caves": {"music": "music_caves", "ambience": "cave_ambience", "surface": "stone"},
    "training": {"music": "music_caves", "ambience": "cave_ambience", "surface": "stone"},
    # rifts.json's draft 6, the Duke Veyran variant of the Sanguine Bastion (T-113): its rift's place until
    # T-116 and T-135 give it its own (placeholder, lead review sweep 2026-11-28)
    "sanguine_bastion_veyran": {"music": "music_rift_sanguine_bastion", "ambience": "ambience_rift_sanguine_bastion", "surface": "stone"},
}
NAMED_RIFTS = ["bastion_of_echoes", "burning_court", "gilded_ruin", "iron_barrow", "pale_sanctum",
               "sanguine_bastion", "verdigris_shaft", "winter_court"]

SCREENS = {"title": "music_lobby", "character": "music_lobby", "lobby": "music_lobby",
           "city_day": "music_dunmarrow_day", "city_eve": "music_dunmarrow_eve"}
# Intensity 1 and 2 of each theme: one tempo, key and bar length (music_full.py), crossfaded over one bar.
FIGHTS = {"warden": {"tracks": ["music_warden_a", "music_warden_b"], "bpm": 126},
          "lord": {"tracks": ["music_raid_a", "music_raid_b"], "bpm": 108}}
STINGERS = {"bell": "stinger_bell_tolls", "noonfall": "stinger_noonfall_closing", "rolled": "stinger_character_rolled",
            "epitaph": "stinger_epitaph", "tithe": "stinger_tithe_due"}

# Interface sounds by name, and the screens' moments (character screen, after-run, city).
UI = {"click": "ui_click", "hover": "ui_hover", "confirm": "ui_confirm", "back": "ui_back", "error": "ui_error"}
MOMENTS = {
    "roll_seal": "roll_seal", "reveal": "character_reveal", "class_confirm": "class_confirm",
    "training_point": "training_point", "verified": "stamp_verified", "written": "stamp_written",
    "payout": "payout_coins", "bank": "bank_vault", "clan": "clan_join", "codex": "codex_page",
    "guild": "guild_board", "buy": "market_buy", "sell": "market_sell", "temple": "temple", "tithe_paid": "tithe_paid",
}

# The weapon swing by weapon family (items.json family), and the sound of an active whose id is not a file name.
WEAPONS = {"axe_shield": "axe_swing", "twin_blades": "twinblade_swing", "spear": "twinblade_swing",
           "bow": "bow_release", "hammer": "hammer_swing", "focus": "focus_bolt"}
ACTIVES = {"snare_trap": "snare_trap_arm",
           # Floor 2's essence actives (T-083) with no sound of their own yet
           "pin": "pinning_shot", "raise_ghouls": "ghoul_alert", "warding_chant": "mend", "heat_sight": "essence_orb_appear",
           # the Mimic Essence's Hidden Hold (sim SIM_VERSION 35): the pack's stacks drawn in or let out
           "hidden_hold": "essence_absorb",
           # Sanguine Bastion's essence actives (sim SIM_VERSION 41), placeholders for T-135 (lead review sweep)
           "rewind": "mend", "flesh_burst": "frost_slam", "leech_strike": "hit_flesh", "marrow_lance": "lunge",
           "bone_ward": "guard_block",
           # T-119's essence actives (SIM_VERSION 43): the Rimefox, the Troll and Grusk, placeholders for T-135
           "frenzy": "enrage", "frost_fangs": "hit_flesh", "knit_flesh": "mend", "snowveil_skill": "essence_orb_appear",
           # T-117 and T-118's essence actives (the Shaft and the Barrow), placeholders for T-135
           "rooted_stance": "guard_block", "scree_burst": "frost_slam", "skewer_shot": "pinning_shot", "weak_point": "hit_armour"}

# Every event the simulation emits (C1 and its amendments): the sound it plays, where (`at`: the slot
# or monster named by `by`, the event's own x and y, or flat on the Cues bus), and its visual twin
# (Controls and Feel: every sound cue has one). `sound` may name a creature voice ("voice:alert") or a
# boss sound ("boss:roar"); null means the event is silent, and `why` says so. The world view and
# the HUD play these; scenes/world/tests/world_checks.gd checks that every event type the sim names
# has a row and every sound in it exists.
EVENTS = {
    "hit": {"sound": "hit_flesh", "at": "target", "twin": "flash, number and impact on the target", "code": "armour, arrow and voice by target"},
    "death": {"sound": "voice:death", "at": "target", "twin": "death strip and puff; 'fallen' over a delver", "code": "death_sting for the local delver"},
    "dodge": {"sound": "dodge_roll", "at": "slot", "twin": "roll dust and the roll strip"},
    "dodged": {"sound": None, "twin": "the word 'dodged'", "why": "the roll already sounded"},
    "blocked": {"sound": "guard_block", "at": "slot", "twin": "the blocked spark and the word"},
    "guard_up": {"sound": None, "twin": "the guard overlay", "why": "raising a guard is silent; the block sounds"},
    "guard_down": {"sound": None, "twin": "the guard overlay ends", "why": "silent"},
    "attack_start": {"sound": "bow_draw", "at": "slot", "twin": "the attack strip", "code": "the bow only"},
    "attack_strike": {"sound": "swing", "at": "slot", "twin": "the weapon trail", "code": "by class weapon"},
    "active": {"sound": "skill", "at": "slot", "twin": "the skill's effect from map_skills", "code": "the active's id"},
    "interrupt": {"sound": "hit_armour", "at": "monster", "db": -6, "twin": "the word 'interrupted'"},
    "stagger": {"sound": "boss:stagger", "at": "monster", "twin": "the stagger effect"},
    "status": {"sound": None, "twin": "the status overlay and its word", "why": "the hit that brought it sounded"},
    "cold": {"sound": None, "twin": "the hypothermia overlay and the frost edge", "why": "the wind carries the cold"},
    "alert": {"sound": "voice:alert", "at": "monster", "twin": "a '!' over the monster"},
    "telegraph_start": {"sound": "telegraph", "at": "flat", "twin": "the telegraph shape; lethal adds the edge flash", "code": "telegraph_heavy, _crushing or _lethal by class, and the voice"},
    "mark": {"sound": None, "twin": "the mark over its target", "why": "the warden's move sounds on its telegraph"},
    "roar": {"sound": "boss:roar", "at": "monster", "twin": "the roar effect and a 2 px shake"},
    "phase": {"sound": None, "twin": "the words 'phase n'", "why": "the roar at the phase start sounds"},
    "dazed": {"sound": "hoarfang_stagger", "at": "monster", "db": -4, "twin": "the stun overlay and 'dazed'"},
    "add": {"sound": "footstep_stone_1", "at": "xy", "db": -2, "twin": "landing dust"},
    "pillar_shattered": {"sound": "frost_slam", "at": "xy", "twin": "pillar shards and a shake"},
    "door_open": {"sound": "ui_click", "at": "xy", "twin": "landing dust at the door"},
    "brazier_lit": {"sound": "essence_orb_appear", "at": "xy", "db": -6, "twin": "the flame"},
    "brazier_out": {"sound": None, "twin": "a puff of smoke", "why": "a brazier going out is quiet; the cold returns"},
    "sealed": {"sound": "enrage", "at": "flat", "db": -6, "twin": "a shake and the HUD's sealed banner"},
    "item": {"sound": "spoils_open", "at": "xy", "db": -4, "twin": "the chest effect"},
    "pickup": {"sound": "essence_absorb", "at": "slot", "db": -6, "twin": "the word 'taken'"},
    "loot": {"sound": None, "twin": "the HUD's loot toast", "why": "the item event sounds"},
    "first_kill": {"sound": "first_kill", "at": "flat", "twin": "the first-kill toast"},
    "xp": {"sound": None, "twin": "+n XP", "why": "the first kill or level sounds"},
    "level": {"sound": "level_up", "at": "flat", "twin": "the level-up effect and toast"},
    "orb": {"sound": "essence_orb_appear", "at": "xy", "twin": "the orb"},
    "absorb": {"sound": "essence_absorb", "at": "flat", "twin": "the absorb effect and toast"},
    "spoils": {"sound": "spoils_open", "at": "flat", "twin": "the HUD's spoils banner"},
    "snare": {"sound": "snare_trap_arm", "at": "xy", "db": -2, "twin": "the snare on the ground"},
    "snare_triggered": {"sound": "trap_tell", "at": "slot", "twin": "the snare's warning ring"},
    "snare_sprung": {"sound": "snare_trap_snap", "at": "target", "twin": "the root effect"},
    "snare_disarmed": {"sound": "ui_click", "at": "slot", "twin": "the word 'disarmed'"},
    "seen": {"sound": None, "twin": "the word 'seen'", "why": "the monster's alert sounds"},
    "heal": {"sound": None, "twin": "+n in green", "why": "the Mend's own active sounds"},
    "taunt": {"sound": "voice:alert", "at": "monster", "db": -6, "twin": "a '!' over the monster"},
    "over": {"sound": "outcome", "at": "flat", "twin": "the after-run screen", "code": "rift_clear, wipe or enrage by outcome"},
    "stamp_ignored": {"sound": None, "twin": None, "why": "a server fact the state refused: nothing happened"},
    # The Bell (C1 amendment of 2026-11-28)
    "noonfall": {"sound": "stinger:noonfall", "at": "flat", "twin": "the HUD's Noonfall banner"},
    "quake": {"sound": "quake_rumble", "at": "flat", "twin": "a shake (if allowed) and 'the ground shakes'"},
    "mouth": {"sound": "rift_mouth", "at": "xy", "twin": "the mouth's mark at the edge of sight"},
    "rift_enter": {"sound": "rift_pass", "at": "flat", "twin": "the HUD's rift name", "code": "the rift's music and ambience"},
    "rift_leave": {"sound": "rift_pass", "at": "flat", "twin": "the HUD's floor name", "code": "the floor's music and ambience"},
    "collapse": {"sound": "rift_collapse", "at": "flat", "twin": "the collapse countdown and its number on every delver"},
    "channel_refused": {"sound": "ui_error", "at": "flat", "twin": "the names of the barred, over the mouth"},
    "claim": {"sound": None, "twin": None, "why": "for the relay (game/net sends the C4 claim)"},
    "warden_roll": {"sound": "warden_roll", "at": "flat", "twin": "the three rolls as icons"},
    # Floor 1's monsters (T-050)
    "collapsed": {"sound": "voice:death", "at": "monster", "db": -6, "twin": "the core lying where it fell, and 'collapsed'"},
    "rose": {"sound": "voice:alert", "at": "monster", "twin": "the body getting up, and 'risen'"},
    "revealed": {"sound": "voice:attack", "at": "monster", "twin": "the ambusher appearing, '!' and 'ambush' when it strikes"},
    "hidden": {"sound": None, "twin": "only an outline, inside a delver's detection", "why": "an ambusher hides in silence: that is the point"},
    "split": {"sound": "voice:hurt", "at": "monster", "twin": "the copy spilling out beside it"},
    "blink": {"sound": "sidestep", "at": "monster", "db": -4, "twin": "a puff where it stood"},
    "strike": {"sound": None, "twin": "the attack's effect at the locked shape", "why": "the attack voiced on its telegraph"},
    "horn": {"sound": "goblin_hornblower_alert", "at": "flat", "db": -8, "twin": "the HUD's toast: a pack gathers in that zone"},
    "roam_join": {"sound": None, "twin": "the HUD's toast: the roaming pack grows", "why": "the horn before it sounded"},
    "respawn": {"sound": None, "twin": None, "why": "packs return out of sight"},
    # Hazards, traps and curses (T-051)
    "trap_seen": {"sound": "ui_hover", "at": "xy", "db": -2, "twin": "the trap's icon where it lies, and 'trap'"},
    "trap_fired": {"sound": "snare_trap_snap", "at": "xy", "twin": "the trap's burst where it lies"},
    "trap_disarmed": {"sound": "ui_confirm", "at": "slot", "twin": "the trap's icon dims, and 'disarmed'"},
    "alarm": {"sound": "goblin_hornblower_alert", "at": "flat", "db": -4, "twin": "the HUD's toast: an alarm wakes a pack"},
    "curse": {"sound": "ui_error", "at": "slot", "db": -2, "twin": "+n curse over the delver and its frame's curse pips"},
    # Essences of Floor 1 (T-053)
    "zone": {"sound": None, "twin": "the pool on the ground for its ticks", "why": "the active that made it sounded"},
    "zone_end": {"sound": None, "twin": "the pool fades", "why": "silent"},
    # CR-010: absorbing takes touch plus a 20-tick Interact hold
    "absorb_start": {"sound": "essence_orb_appear", "at": "slot", "db": -10, "twin": "the hold ring round the orb"},
    "absorb_cancel": {"sound": "ui_back", "at": "slot", "db": -6, "twin": "the ring breaks, and the reason"},
    # The haul (T-055)
    "shard": {"sound": "payout_coins", "at": "xy", "db": -10, "twin": "the noonshard on the ground, glinting"},
    "shard_pickup": {"sound": "essence_absorb", "at": "slot", "db": -10, "twin": "+n shards over the taker"},
    "idle": {"sound": None, "twin": "the HUD's idle warning", "why": "a verdict for the server, not a moment in play"},
    # Light, hunger and consumables (T-080, C1 M3)
    "glint": {"sound": "trap_tell", "at": "xy", "db": 0, "twin": "the glint at the attack's origin, and an arrow at the screen's edge when it is off screen", "code": "placed at the attacker, so it is heard from its side"},
    "light": {"sound": "essence_orb_appear", "at": "xy", "db": -8, "twin": "the torch's flame on its bearer, or the flare's burst", "code": "torch_lit, torch_out or flare"},
    "hunger": {"sound": "ui_error", "at": "slot", "db": -6, "twin": "the hunger bar's word: hungry or starving"},
    "use": {"sound": "mend", "at": "slot", "db": -8, "twin": "the item button's flash and the item's name"},
    "use_refused": {"sound": "ui_error", "at": "slot", "db": -8, "twin": "the reason over the item button"},
    "rummage": {"sound": "ui_click", "at": "slot", "db": -4, "twin": "the item button's new icon"},
    # Portals and the False Sky (T-081)
    "portal_ring": {"sound": "rift_channel", "at": "flat", "twin": "the ring's glow and the HUD's 'hold the ring'"},
    "descend": {"sound": "rift_pass", "at": "flat", "twin": "the new floor, its name on the HUD, and +XP for a first opening"},
    # Gear, finds, wear and remains (T-084 to T-087, C1 M3): rows ahead of the sim
    "gear_change": {"sound": "ui_confirm", "at": "slot", "db": -6, "twin": "the HUD's gear change bar and its toast"},
    "chest": {"sound": "spoils_open", "at": "xy", "db": -4, "twin": "the chest, or the Mimic's teeth"},
    "drop": {"sound": "footstep_stone_1", "at": "xy", "db": -6, "twin": "the item on the ground"},
    "remains": {"sound": None, "twin": "the remains where the delver fell", "why": "the death sounded"},
    "take": {"sound": "essence_absorb", "at": "slot", "db": -8, "twin": "'taken' over the taker"},
    "wear": {"sound": "hit_armour", "at": "slot", "db": -8, "twin": "the HUD's 'fading' or 'broken' toast"},
    "phial": {"sound": "essence_orb_appear", "at": "slot", "db": -6, "twin": "the phial filling or opening"},
    "stash": {"sound": "essence_absorb", "at": "slot", "db": -8, "twin": "'stowed' or 'unpacked' over the delver"},
    "summon": {"sound": "voice:alert", "at": "monster", "db": -4, "twin": "the summon rising"},
    "unsummon": {"sound": None, "twin": "a puff where the summon stood", "why": "its death or end is enough"},
    # The Shale Wyrm (T-082)
    "surface": {"sound": "quake_rumble", "at": "monster", "db": -4, "twin": "dust where it breaks the ground, and 'surfaces!'"},
    # The sim's own names for Floor 1's monster moments (T-050, T-082), and the events after them (T-138)
    "rise": {"sound": "voice:alert", "at": "monster", "twin": "the body getting up, and 'risen'"},
    "reveal": {"sound": "voice:attack", "at": "monster", "twin": "the ambusher appearing, '!' and 'ambush!' when it strikes"},
    "hide": {"sound": None, "twin": "only an outline, inside a delver's detection", "why": "an ambusher hides in silence: that is the point"},
    "burrow": {"sound": "sidestep", "at": "monster", "db": -6, "twin": "dust, and 'burrows'"},
    "emerge": {"sound": "quake_rumble", "at": "monster", "db": -6, "twin": "dust where it comes up, and '!'"},
    "channel": {"sound": "rift_channel", "at": "flat", "db": -4, "twin": "the ring filling round the mouth"},
    "vanish": {"sound": None, "twin": "the item is gone from the ground", "why": "an item fading after its time is quiet"},
    "reprieve": {"sound": "level_up", "at": "slot", "db": -4, "twin": "'reprieve!' over the delver"},
    "shards_lost": {"sound": "ui_error", "at": "slot", "db": -6, "twin": "-n shards over the delver"},
    "dive": {"sound": "sidestep", "at": "monster", "db": -6, "twin": "dust, and the ripple while it is under"},
    # Placeholders (lead review sweep, 2026-11-28): M4 events the sim emits that had no row (T-114,
    # T-115, T-121). Each borrows the nearest sound already in the first load; T-136 gives the
    # floor-lord rows their own sounds and effects, T-135 the Stele, curse, font and mark rows.
    "lord_wake": {"sound": "quake_rumble", "at": "flat", "db": -4, "twin": "the HUD's toast: the floor lord wakes, and whether a writ holds it", "placeholder": "T-136"},
    "lord_rise": {"sound": "enrage", "at": "xy", "db": -2, "twin": "the lord rising where it stands, and its name", "placeholder": "T-136"},
    "lord_leave": {"sound": "rift_pass", "at": "flat", "db": -4, "twin": "the lord gone from sight, and 'leashed' or 'Noonfall'", "placeholder": "T-136"},
    "toll": {"sound": "bell_toll", "at": "flat", "db": -4, "twin": "-n% on the lord's health bar, and the fight's tolls so far", "placeholder": "T-136"},
    "reeling": {"sound": "hoarfang_stagger", "at": "flat", "db": -4, "twin": "'reeling' on the lord's bar for its ticks", "placeholder": "T-136"},
    "keyed": {"sound": "rift_channel", "at": "slot", "db": -4, "twin": "the lordstone's glow at the anchor, and 'keyed'", "placeholder": "T-136"},
    "monster_sealed": {"sound": "guard_block", "at": "monster", "db": -4, "twin": "the Rimeseal Ring's seal over the monster for its ticks", "placeholder": "T-136"},
    "stele": {"sound": "essence_orb_appear", "at": "slot", "db": -4, "twin": "the Stele lit, and the favoured rift's name", "placeholder": "T-135"},
    "stele_refused": {"sound": "ui_error", "at": "slot", "db": -6, "twin": "the reason over the Stele", "placeholder": "T-135"},
    "curse_stage": {"sound": "ui_error", "at": "slot", "db": -2, "twin": "the curse meter's new stage on the delver's frame", "placeholder": "T-135"},
    "device": {"sound": "mend", "at": "slot", "db": -6, "twin": "the font's glow and the stacks it took off", "code": "kind font (T-115)", "placeholder": "T-135"},
    "lasting_mark": {"sound": "enrage", "at": "slot", "db": -6, "twin": "the mark's sigil over the delver, and its line on the character card", "placeholder": "T-135"},
    "break": {"sound": "hoarfang_stagger", "at": "monster", "db": -2, "twin": "Ser Halrec's Oath brand shatters, and 'broken!'", "placeholder": "T-135"},
    "health_rewind": {"sound": "mend", "at": "monster", "db": -6, "twin": "the monster's health bar winding back to its hp", "placeholder": "T-135"},
    "smother": {"sound": "frost_slam", "at": "monster", "db": -4, "twin": "the brazier snuffed under frost, and 'smothered'", "placeholder": "T-135"},
    "rimeblood": {"sound": "mend", "at": "monster", "db": -6, "twin": "frost knitting over Grusk as his bar rises", "placeholder": "T-135"},
    # The Verdigris Shaft and the Iron Barrow (T-117, T-118), placeholders for T-135
    "lamp": {"sound": "essence_orb_appear", "at": "slot", "db": -8, "twin": "the lamp's flame on its bearer, and its oil on the HUD", "code": "what: lit, out, open, shut or filled", "placeholder": "T-135"},
    "cloud": {"sound": "quake_rumble", "at": "xy", "db": -8, "twin": "the damp cloud's edge for its ticks", "placeholder": "T-135"},
    "firedamp": {"sound": "foreman_firedamp", "at": "monster", "db": -2, "twin": "the Foreman's firedamp burst", "placeholder": "T-135"},
    "boss_state": {"sound": "enrage", "at": "monster", "db": -6, "twin": "'exposed' or 'hallowed' over the warden for its ticks", "placeholder": "T-135"},
    "hum": {"sound": "rift_channel", "at": "xy", "db": -8, "twin": "the lodestone's ripple toward its pull", "placeholder": "T-135"},
    "rite": {"sound": "level_up", "at": "slot", "db": -4, "twin": "the rite's sigil over the delver", "placeholder": "T-135"},
    "rite_refused": {"sound": "ui_error", "at": "slot", "db": -6, "twin": "the reason over the rite's altar", "placeholder": "T-135"},
}

# The floor clock (T-072): a toll each second of the last `toll` ticks, amber and red thresholds.
CLOCK = {"toll": 300, "amber": 3600, "red": 1800, "toll_sound": "bell_toll"}
BUSES = {"Music": -4.0, "Ambience": -6.0, "SFX": 0.0, "Voices": -1.0, "Cues": 0.0, "UI": -2.0}
DUCK = {"cue_db": -5.0, "cue_seconds": 0.7, "stinger_db": -6.0, "buses": ["Music", "Ambience", "SFX", "Voices"]}


def snake(name: str) -> str:
    s = re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")
    return s[4:] if s.startswith("the_") else s


def main() -> None:
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    sounds = {p.rsplit("/", 1)[-1].rsplit(".", 1)[0] for p in manifest}
    fam = json.loads((GAME / "assets/sprites/families.json").read_text(encoding="utf-8"))
    monsters = json.loads((GAME / "data/monsters.json").read_text(encoding="utf-8"))
    family_of = {mid: f for f, ids in fam["families"].items() for mid in ids}
    for mid, m in monsters.items():
        family_of.setdefault(mid, str(m.get("family", "")))
    for disp, (s, _) in voices_full.PITCH.items():         # types the voices name that the art draws under other ids
        family_of.setdefault(snake(disp), next((f for f, ids in fam["families"].items() if s in ids or snake(disp) in ids), ""))
    bosses ={b: kind for kind, ids in fam["bosses"].items() for b in ids}
    for mid, m in monsters.items():
        if m.get("behaviour") == "warden":
            bosses.setdefault(mid, "wardens")

    pitch_by_id = {snake(disp): sp for disp, sp in voices_full.PITCH.items()}
    own_sets = {s for s, (_, p) in voices_full.CREATURES.items() if p is not None} | set(SLICE_SETS.values())
    voices: dict[str, dict] = {}
    problems: list[str] = []
    for mid in sorted(family_of):
        if mid in bosses:
            continue
        if mid == "training_dummy":
            voices[mid] = {"set": "", "pitch": 1.0}          # a post of straw and wood: hits sound as hits
            continue
        row: dict
        if mid in SLICE_SETS:
            row = {"set": SLICE_SETS[mid], "pitch": 1.0}
        elif mid in own_sets:
            row = {"set": mid, "pitch": 1.0}
        elif mid in pitch_by_id:
            s, p = pitch_by_id[mid]
            row = {"set": s, "pitch": p}
        elif next((k for k in pitch_by_id if mid.startswith(k + "_")), None):
            s, p = pitch_by_id[next(k for k in pitch_by_id if mid.startswith(k + "_"))]
            row = {"set": s, "pitch": p}
        elif mid in LOOK_ALIKES:
            s, p = LOOK_ALIKES[mid]
            row = {"set": s, "pitch": p}
        else:
            s, p = FAMILY_SETS.get(family_of[mid], ("", 1.0))
            row = {"set": s, "pitch": p, "family": True}
            problems.append(f"{mid}: no voice of its own, speaks with its family's ({s})")
        if f"{mid}_alert" in sounds and row["set"] != mid:
            row["alert"] = f"{mid}_alert"                     # the Hornblower's horn, the Sapper's fuse
        for move in ("alert", "attack", "hurt", "death"):
            if f"{row['set']}_{move}" not in sounds:
                problems.append(f"{mid}: {row['set']}_{move} is not in the manifest")
        voices[mid] = row

    boss_rows: dict[str, dict] = {}
    for b in sorted(bosses):
        prefix = BOSS_PREFIX.get(b, b)
        moves = {n[len(prefix) + 1:]: n for n in sorted(sounds) if n.startswith(prefix + "_")
                 and not any(n.startswith(f"{other}_") for other in sounds_prefixes(bosses, prefix))}
        moves.update(BOSS_MOVES.get(b, {}))
        moves.pop("alert", None)
        row = {"prefix": prefix, "fight": "lord" if bosses[b] == "lords" else "warden", "moves": moves}
        for need in ("roar", "death"):
            if need not in moves:
                problems.append(f"boss {b}: no {prefix}_{need}")
        boss_rows[b] = row

    places = {"floors": {}, "rifts": {}, "screens": SCREENS}
    for n, (music, amb) in FLOOR_PLACES.items():
        places["floors"][str(n)] = {"music": music, "ambience": amb, "surface": "stone"}
    rifts = dict(RIFT_PLACES)
    for r in NAMED_RIFTS:
        rifts[r] = {"music": f"music_rift_{r}", "ambience": f"ambience_rift_{r}", "surface": "stone"}
    places["rifts"] = rifts

    doc = {
        "about": "What the client plays (python tools/audio/write_cues.py; read by scenes/world/cues.gd). "
                 "voices: monster id -> creature set and pitch_scale (+-3% per instance on top); families: the set "
                 "a monster with no row speaks with; bosses: sound prefix, fight theme and move -> sound; places: "
                 "music and ambience by floor number, rift id and screen; fights: intensity 1 and 2 of each theme "
                 "(one bar grid, crossfaded by playhead); events: every Sim.events type with its sound and visual twin.",
        "buses": BUSES, "duck": DUCK, "clock": CLOCK,
        "voices": voices,
        "families": {f: {"set": s, "pitch": p} for f, (s, p) in sorted(FAMILY_SETS.items())},
        "bosses": boss_rows, "places": places, "fights": FIGHTS, "stingers": STINGERS,
        "weapons": WEAPONS, "actives": ACTIVES,
        "ui": UI, "moments": MOMENTS, "events": EVENTS,
    }
    named = _named(doc)
    for s in sorted(named):
        if s not in sounds:
            problems.append(f"{s} is named but not in the manifest")
    CUES.write_text(json.dumps(doc, indent=1, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
    print(f"cues.json: {len(voices)} monster voices, {len(boss_rows)} bosses, {len(EVENTS)} events")
    for p in problems:
        print("  note:", p)


def sounds_prefixes(bosses: dict, prefix: str) -> list[str]:
    """Longer boss prefixes that start with this one (none today; keeps 'orc' from taking 'orc_warchief')."""
    return [BOSS_PREFIX.get(b, b) for b in bosses if BOSS_PREFIX.get(b, b).startswith(prefix + "_")]


def _named(doc: dict) -> set[str]:
    out: set[str] = set()
    for row in doc["voices"].values():
        if row["set"]:
            out |= {f"{row['set']}_{m}" for m in ("alert", "attack", "hurt", "death")}
        if "alert" in row:
            out.add(row["alert"])
    for row in doc["bosses"].values():
        out |= set(row["moves"].values())
    for group in ("floors", "rifts"):
        for row in doc["places"][group].values():
            out |= {row[k] for k in ("music", "ambience") if row.get(k)}
            out |= set(row.get("fight", {}).get("tracks", []))
    out |= set(doc["places"]["screens"].values())
    for theme in doc["fights"].values():
        out |= set(theme["tracks"])
    out |= set(doc["stingers"].values()) | set(doc["ui"].values()) | set(doc["moments"].values())
    out.add(doc["clock"]["toll_sound"])
    out |= set(doc["weapons"].values()) | set(doc["actives"].values())
    for row in doc["events"].values():
        s = row.get("sound")
        if s and ":" not in s and s not in ("swing", "skill", "telegraph", "outcome"):
            out.add(s)
    return out


if __name__ == "__main__":
    main()
