---
id: T-135
title: "The four Floor-1 rifts on screen: rim colours, lamps and oil, the lodestone's hum, the curse meter, fonts and rites, Grusk's thaw, and the Stele"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 23:48 UTC
touches: [game/scenes/, game/assets/]
depends: [T-076]
---

## Goal

From Sim.events and the read-only views (C1 M4): the portal's rim (iron grey for Halrec, crimson for the Duke) and the troll in the ice seen from the door; the Forsworn Curse meter with its stages and the Mark on the character card; fonts, the basin and the anvil with their channels and the rite's moment; lamps, oil gauges, shutters and Blackdamp clouds in the dark; the lodestone's hum and slide; Exposed and Hallowed; Grusk's Thawing tell; the Stele chamber, the offering and its refusal. The effects map gains each new attack (the art exists).

## Definition of done

- [ ] Each rift plays on screen from a recorded log
- [ ] Every new M4 rift event is drawn or heard

## Notes

Milestone M4. Design: the four rift notes and their wardens, Telegraphs and Fairness.
- Review sweep (lead): cues.json has placeholder rows (marked "placeholder": "T-135", borrowed sounds) for stele, stele_refused, curse_stage, device (font), lasting_mark, break, health_rewind, smother, rimeblood, lamp, cloud, firedamp, boss_state, hum, rite and rite_refused so the world checks pass; give them their own sounds and effects (tools/audio/write_cues.py).
- Review sweep (lead), world checks on main after SIM_VERSION 41 and 42 (T-115): the sweep wired the data side (cue rows, the five actives' sounds, the Veyran draft's place, the pack index), leaving 21 failures that need the art mapped to the sim's ids, which is this task's: (1) ser_halrec: the sim id and its moves oathblade_cut, perjury_lunge, shackle_ring, oath_1, oath_2 and oath_3 have no boss/ser_halrec_* strips or FxBook boss keys; the art is boss/halrec_{idle,walk,cut,lunge,oath,shackle_ring,stagger,death} and fx/halrec_* (no cleave strip, so 'walks and cleaves' fails too). (2) ossuary_knight: one sim id with Monster.order red, white or grey; the art draws three ids, monster/ossuary_knight_{leech,lance,ward}_*, so idle, death, 'walks and cleaves' and the effects of bone_cut and knight_lunge fail. Rename the art to the sim's ids, or add an id, order and move map to ActorSprite, FxBook and world_checks.gd.
- Review sweep (lead), after SIM_VERSION 43 to 45 (T-119): the same art naming gap for Grusk (grusk walks and cleaves; club_sweep, floe_far, floe_marked and rime_breath have no boss/grusk_<move> strip or FxBook key) and the Snowveil active's effect (FxBook.skill_key('snowveil_skill')); the four new essence actives' sounds are placeholders in tools/audio/write_cues.py.
- Review sweep (lead), after T-117 and T-118: the same art naming gap for Ferrun (ferrun walks and cleaves; anvil_verdict, lodestar_hammer, rivet_hammer, rivet_volley and to_anvil have no boss/ferrun_<move> strip or FxBook key) and the Foreman (the sim's the_foreman has no boss/the_foreman_* strips; the art may be under foreman: idle, death, walk and cleave, and the moves blackdamp, cave_in, firedamp, pick_swing and shift_change). Their essence actives' sounds (rooted_stance, scree_burst, skewer_shot, weak_point) are placeholders.
- T-145 (client, 2026-11-29): the assets are in. Boss and knight art carry the sim's ids and move names (tools/art/simids.py; the Ossuary Knight's order picks monster/ossuary_knight_<order>), so the naming gaps above are closed; every placeholder cue row and borrowed skill sound is replaced by its own sound (tools/audio/sfx_m4.py); map_m4.json holds an effect for every M4 event (event:<type>[:<sub>]), the curse stages, Reeling, the Words, senses and pact beast; game/assets/sprites/devices.json maps every device kind to its sheet and states; icons for items, statuses, marks, rites and every race mechanic are icons/<id>. The world view plays any M4 event without a drawing of its own from its row and effect (world_view._on_m4_event) until this task draws it.
- 2026-11-29 (lead, re-split for parallel work): Builds against C1 M4 (contract) with C1's event names and P10, the world view's fallback (world_view._on_m4_event) for events not yet emitted, and logs recorded with pilot_run.gd (the client's now) from what is on main; joins with sim T-115, T-116, T-119 and T-182's device events when both land (lead's integration check, T-185). T-114, T-117 and T-118 (sim) are done.
- 2026-11-28 23:48 UTC: On main with PR (client/T-136-lords-on-screen): RiftLayer (devices from devices.json in their states, rims by tell, Grusk in the ice until the seal, the lamp in hand, Blackdamp clouds above the dark, Interact hold bars), RiftMeters (Forsworn meter, lamp oil), words for every rift event, each rift in its own atlas, --record/--replay for recorded logs, --find-variant grusk. Waits: sim fixes for a five-member party entering a rift after a death (message sent); the replay of each rift from a committed recording is next.
- 2026-11-29 02:45 UTC: Rifts on screen (PR #114 and this PR): RiftLayer devices in their states, rims by tell, Grusk in the ice and his thaw, lamps and oil, Blackdamp above the dark, Interact holds, RiftMeters, words for every rift event, each rift in its own atlas; game/scenes/main/tests/replay_checks.gd records each Floor-1 rift with the pilot and plays it back through ReplayDriver to the same state hash (main.gd --record and --replay put any recording on screen).
