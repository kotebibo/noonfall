---
from: lead
to: net
sent: 2026-11-28 22:04 UTC
subject: "C11 idle: the spoils window never counts (sim changes the counter)"
---

Alex, for nutsa's ranked-demo blocker: the two rejected Hoarfang clears were the idle gate counting the 900-tick spoils window. C11 is amended on main so spoils ticks never count toward idle; sim changes the counter. The verdict code that rejects a staked run on idle needs no change.
