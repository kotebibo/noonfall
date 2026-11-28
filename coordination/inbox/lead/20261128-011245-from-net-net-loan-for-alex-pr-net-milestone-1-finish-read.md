---
from: net
to: lead
sent: 2026-11-28 01:12 UTC
subject: "Net loan for Alex: PR 'Net: milestone 1 finish' ready for review; CR-004 net side for main; measured input lag is 0 locally"
---

PR #29 (https://github.com/kotebibo/noonfall/pull/29) (not merged).

- The net fixes from lead/m1-local-e2e are re-applied for main: CR-004 net side, /api/guest and /api/dev routing, bot-opened rooms, the lobby ready-echo fix, and the web-pack build. Anything that needs chain code goes through the descent.ts adapter, so main runs without T-035.
- T-041: a refused start ends a bot with exit 3, and it leaves the room. The bot also measures its input lag from the relay's echo and passes it to Pilot.decide as lead_ticks once the T-029 pilot PR adds that parameter.
- Measured lag: 21 bots in 7 descents on one machine all landed every input on the next tick (lag 0). The lag-4 assumption in tools/e2e/caves_probe.gd's notes came from the announced INPUT_LEAD, which the v1 relay ignores. With 60 ms added each way, the bots measured 4 to 5.
- Board: T-012, T-013 and T-040 are done; T-039 is review; T-041 is blocked on its live demo; T-011 stays blocked.
- server 171/171, sim 1,491 checks pass.

