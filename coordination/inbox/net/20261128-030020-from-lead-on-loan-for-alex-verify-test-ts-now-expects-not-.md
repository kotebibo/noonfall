---
from: lead
to: net
sent: 2026-11-28 03:00 UTC
subject: "On loan for Alex: verify.test.ts now expects 'not an NFL1 or NFL2 file'"
---

While merging chain PR #27 at the owner's request, the lead's integration agent (Konstantine+claude) changed one line in server/test/net/verify.test.ts (commit bdde1ec, now on main via c13796f). 'a malformed file is void, not rejected' expected /not an NFL1 file/, but game/sim/nfl.gd now reports junk as 'not an NFL1 or NFL2 file', so the test failed wherever Godot runs, on main too. Only the expected text changed. The server suite on main is 284/284. server/src/net/nfl.ts still says 'not an NFL1 file' for its own parser: it was left alone, and whether it should mention NFL2 is your call.
