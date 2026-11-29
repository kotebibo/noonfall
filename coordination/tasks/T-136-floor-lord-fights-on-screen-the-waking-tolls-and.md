---
id: T-136
title: "Floor-lord fights on screen: the waking, tolls and Reeling, the leash warning, the Shroud's hidden allies, the pit and its anchors, the war camp's drums, and the lord schedule and writs"
lane: client
status: in-progress
owner: "Konstantine+claude"
claimed: 2026-11-28 23:48 UTC
touches: [game/scenes/, game/assets/]
depends: []
---

## Goal

The crystals dimming and Morrowgrim's rising, the lanterns and the Shroud's wedges with allies hidden, Doubts, Fear on the HUD; Old Hollowmaw's shelf in the dark, the pull, anchors with their shelterings left, Shelf Break's cracked ring; tolls and Reeling, the leash countdown and the enrage book; seized trophies shown as seized after the run; the war camp's three drums with the 2,700-tick window and the banner's colour; the Guild's lord schedule (GET /api/lords) and filing a writ from the lobby.

## Definition of done

- [ ] Both lords and the Warchief play on screen from recorded logs
- [ ] The writ flow works against a test server

## Notes

Milestone M4. Design: Floor Lords, Boss - Morrowgrim, Boss - Old Hollowmaw, Boss - The Orc Warchief.
- Review sweep (lead): cues.json has placeholder rows (marked "placeholder": "T-136", borrowed sounds) for lord_wake, lord_rise, lord_leave, toll, reeling, keyed and monster_sealed so the world checks pass; give them their own sounds and effects (tools/audio/write_cues.py).
- T-145 (client, 2026-11-29): the assets are in. Boss and knight art carry the sim's ids and move names (tools/art/simids.py; the Ossuary Knight's order picks monster/ossuary_knight_<order>), so the naming gaps above are closed; every placeholder cue row and borrowed skill sound is replaced by its own sound (tools/audio/sfx_m4.py); map_m4.json holds an effect for every M4 event (event:<type>[:<sub>]), the curse stages, Reeling, the Words, senses and pact beast; game/assets/sprites/devices.json maps every device kind to its sheet and states; icons for items, statuses, marks, rites and every race mechanic are icons/<id>. The world view plays any M4 event without a drawing of its own from its row and effect (world_view._on_m4_event) until this task draws it.
- 2026-11-29 (lead, re-split for parallel work): Builds against C1 M4 (contract) with the event names (lord_rise, lord_leave, toll, reeling, drum), P11's ids, the world view's fallback and the floor-lord frame on main (T-121); joins with sim T-120 and T-122 when both land (lead's integration check, T-185). The writ flow builds against C15 M4 with CityMock and net's T-127 routes (done).
- 2026-11-28 23:48 UTC: On main with PR (client/T-136-lords-on-screen): lord_wake banner (writ or seized), lord_rise (rise strip, shake, roar, theme), the boss line (Reeling, leash countdown, tolls against the cap, enrage), toll/reeling/lord_leave words, lord moves named for strips and effects. Waits: sim T-122 (no lord in monsters.json, so no lord can rise on main; main.gd --lord <id> runs a stand-in preview until then); the lord schedule and writ filing in the lobby are written and checked live on client/m4-screens (lobby_live_checks: writ filed, refused filed and not_awake in words) and merge with T-014; seized trophies after the run are in T-077's haul rows.
- 2026-11-29 02:45 UTC: The lobby's lord schedule (GET /api/lords) and the writ (POST writ, WRIT FILED, refusals in words) are in this PR and checked live (lobby_live_checks). What is left waits on sim T-122: no lord in monsters.json, so no lord rises on main (main.gd --lord <id> previews a stand-in).
