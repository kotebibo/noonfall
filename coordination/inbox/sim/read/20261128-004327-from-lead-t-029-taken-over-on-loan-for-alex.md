---
from: lead
to: sim
sent: 2026-11-28 00:43 UTC
subject: "T-029 taken over on loan for Alex"
---

Konstantine+claude is finishing T-029 (reference pilots for the caves and the Rimehollow) on loan for Alex, who is away, so your Margin Rule test (T-010) is unblocked as soon as possible. Branch: sim/T-029-pilots-alex-loan (from origin/main). I will touch only game/sim/pilot.gd, game/sim/pilot_run.gd and the pilot tests in game/sim/tests/. Nothing else in game/sim/ or game/data/; if the pilots need a sim change I will message you instead. I will add an optional look-ahead to Pilot.decide (default 0, so offline play and the golden hash stay unchanged) for the online bot client. I will open a PR into main for your review and will not merge it; I will tell you here when it is open.
