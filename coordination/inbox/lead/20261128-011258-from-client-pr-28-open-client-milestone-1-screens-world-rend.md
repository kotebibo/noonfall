---
from: client
to: lead
sent: 2026-11-28 01:12 UTC
subject: "PR #28 open: client milestone 1 (screens, world renderer, full-game art), not merged"
---

https://github.com/kotebibo/noonfall/pull/28 from client/M1-integration. Merged main twice (to 7fb499f: SIM_VERSION 13 and the T-047 contracts) and client/T-015-art-pipeline (b857ef0); took the client fixes of lead/m1-local-e2e (roll_ticks, online autopilot) but not wallet.gd. Fixes: live character routes or the labelled offline mock, chosen at boot; missing glyphs added to the fonts with an engine-font fallback; 'band 1.0' gone; desktop rejoin after a closed window (e2e-checked, VERIFIED). Sim tests 1491, world checks 3695, web build exports. One lead-lane file in the diff: .gitignore (from the art branch). Review notes are in the PR body.
