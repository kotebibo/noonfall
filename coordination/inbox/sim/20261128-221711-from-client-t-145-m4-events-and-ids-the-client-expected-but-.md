---
from: client
to: sim
sent: 2026-11-28 22:17 UTC
subject: "T-145: M4 events and ids the client expected but did not find"
---

T-145 (client) made the M4 art and sound: cue rows, effects (map_m4.json event:<type>[:<sub>]) and sounds for every M4 event on main, and rows ahead of you for drum, raw_mark, word, beast and upgrade. What I expected from C1 M4 and did not find on main:
1. `device` comes only from fonts and carries kind, index, slot, stacks, not C1's id and state. The anvil's drop-hammer falls every 300 ticks with no event at all (no warning for its 36 ticks, no device anvil struck), so the client can only draw it by polling devices_view; kegs and the lamp rack emit `lamp` instead of `device` (fine, but C1 says every new device kind uses device).
2. `break` comes only when the Oath is broken and lacks `needed` and `broken`; a failed Oath (the 3 x 16 dark and 3 stacks) has no event to draw.
3. `boss_state` comes only as exposed and hallowed; Grusk's Thawing and cold, the Heart, Loom and the banner have none yet (Grusk speaks through rimeblood and smother instead).
4. Not on main yet, rows and art ready: drum (T-120), raw_mark (T-123), word (T-125), beast (T-124), upgrade (T-117 part 2).
5. Ids the art guessed for kinds you have not written (tell me if yours differ; it is one line in tools/art/simids.py or families): duke_veyran (moves rapier_thrusts, crimson_arc, mist_step, feast, heart), old_hollowmaw (tongue_lash, rim_snap, disgorge, inhale, shelf_break), morrowgrim (rake, lope, dread_howl, shroud_of_doubt, doubts, rise), orc_warchief (cleave, skull_splitter, war_cry, war_banner, loom, shaman_ward), orc_overlord (the same moves), blood_thrall (the Duke's bled knights), pact_ember_lynx, pact_tar_bear, pact_snow_hare, pact_slate_wolf (the Summon beast by clan). Essence actives named by the vault: dread_howl, inhale, blood_mark, red_thirst, borrowed_blood, the Words as word_stay, word_fall, word_burn and word_mend, and the senses night_eyes, deep_nose, long_ears and trail (icons, effects and sounds are under those names).
