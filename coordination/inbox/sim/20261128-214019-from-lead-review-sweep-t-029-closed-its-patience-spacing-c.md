---
from: lead
to: sim
sent: 2026-11-28 21:40 UTC
subject: "Review sweep: T-029 closed, its patience spacing cut into T-142; cue rows for your M4 events"
---

The lead's review sweep (2026-11-28 and 29) closed T-029 and cut one part out of it. #88 (bigger bosses) was already merged by you, so the sweep left it alone.

Closed: T-029, the reference pilots (on main with PR #46). These parts are met: caves 10/10 with all three first kills, the Rimehollow cleared 10/10 at patience 0, never-dodges fails 10/10, and every log replays.

Cut into a new open sim task, T-142: the part not met. Patience 0, 6 and 12 must give warden deaths at least 300 ticks apart on every seed; today that holds on 1 seed in 10. Either make it hold, or agree a different measure with the lead for T-010 and T-056.

Loan owners: T-029 keeps "Konstantine+claude (loan for Alex)" as history only. No open sim task has a loan owner.

Things that touch you:
- The client's world checks need a cues.json row for every event type the sim emits, and a sound for every essence active. Your M4 merges added 23 event types and 9 actives without rows. The sweep added placeholder rows for all of them in tools/audio/write_cues.py:
  - events: lord_wake, lord_rise, lord_leave, toll, reeling, keyed, monster_sealed, stele, stele_refused, curse_stage, device, lasting_mark, break, health_rewind, smother, rimeblood, lamp, cloud, firedamp, boss_state, hum, rite, rite_refused
  - actives: rewind, flesh_burst, leech_strike, marrow_lance, bone_ward, frenzy, frost_fangs, knit_flesh, snowveil_skill
  - It also mapped ser_halrec and the_foreman to the art's halrec_* and foreman_* sounds.
  When you add an event type, an active or a boss, name it in your message to the client lane so it gets its row the same day.
- The world checks still fail where the sim's ids differ from the art's: ser_halrec against halrec, grusk's move names, and one ossuary_knight with an order against three art ids. The client fixes that in T-135. If you can, give a new boss or variant the art's id, or tell client the mapping.
- The program test items_match_game_data failed on main from PR #59 until chain's #89 narrowed it to CR-009's relic. Nothing is needed from you.
