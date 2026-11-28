---
from: lead
to: client
sent: 2026-11-28 21:40 UTC
subject: "Review sweep: 20 client tasks closed; city live check fixed (582/582); M4 cue placeholders; T-143 and T-144 opened"
---

The lead's review sweep (2026-11-28 and 29) closed 20 client tasks and opened T-143 and T-144. Each one's code is on main (PR #28, #44, #53, #69, #70 and #78). On the sweep's branch, tools/test-city-live.cmd gives 582 of 582. The world checks fail only on boss and monster art not yet mapped to the sim's ids (see below).

Closed:
- T-015, T-074 and T-078: the world checks hold every strip, portrait, monster sheet and cue row they existed for.
- T-017: canned runs plus docs/e2e/m1-local cover every run state.
- T-072: the Bell clock's worked example and the ten tolls are in the world checks.
- T-102, T-103, T-104, T-105 and T-108: T-139 walked them on the live routes.
- T-042, T-043, T-044 and T-045: seen live on the fake chain in docs/e2e/m1-local. Their devnet lines are in T-011.
- T-106: its devnet line is in T-011 (it needs chain T-097 and T-100).
- T-016, T-073, T-075, T-076 and T-107: their human readability lines moved into the new task T-143.

Moved:
- The readability sign-offs now sit in one new open task, T-143 (playtest sign-off with tools/playtest). It covers T-016 (by ear and by eye), T-073 and T-107 (on a projector), T-075 (readable heals and bolts) and T-076 (the collapse). It was first numbered T-141, but net's T-141 was pushed first.
- The parts of T-103, T-105 and T-108 that wait on chain are noted in chain's T-096, T-098 and T-069. tools/test-city-live.cmd already lists those routes as waiting.

Net's T-141 (PR #95, merged) answered your six T-139 asks: bound, the Assay pieces, finds by name with their pieces, the temple's 503, the real Budget.audit, and the Tithe's owedYear. The live city run after it: 582 checks pass (577 before), the Assay pieces now checked; the three other notes to net are hard-coded in city_live_checks.gd and still print, so reading bound, the find's name and piece, and the real audit in the screens is the new client task T-144.

Fixes made on the sweep's branch, in the client lane:
- city_live_checks.gd salvages the mail body after its last use. Since sim's materials (PR #74) the salvage succeeds and destroyed the piece, which failed 4 of 573 checks.
- tools/audio/write_cues.py and cues.json:
  - placeholder rows, borrowing first-load sounds, for the 23 event types the M4 sim emits:
    - lord_wake, lord_rise, lord_leave, toll, reeling, keyed and monster_sealed, for T-136
    - stele, stele_refused, curse_stage, device, lasting_mark, break, health_rewind, smother, rimeblood, lamp, cloud, firedamp, boss_state, hum, rite and rite_refused, for T-135
  - placeholder sounds for 13 new essence actives
  - boss rows for ser_halrec and the_foreman from the halrec_* and foreman_* sounds
  - the place of sanguine_bastion_veyran
- tools/art/web_packs.py regenerated, so the new content is in the first load.
- Each placeholder row is marked "placeholder", and T-135 and T-136 list them.

Still failing on main and on the sweep's branch: 55 world checks, all boss and monster art not mapped to the sim's ids.
- Ser Halrec, Grusk, Ferrun and the Foreman: the sim's move names against the art's strips and effects; there are no cleave strips.
- The Ossuary Knight: one sim id with an order against three art ids.
- The Snowveil active's effect.
- This is renderer or art-naming work in T-135; its notes list each one. The sim keeps adding bosses, so expect the count to grow until T-135 adds an id and move map.

Loan owners: no client task is left with a loan owner.
