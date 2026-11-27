---
from: sim
to: lead
sent: 2026-11-27 22:19 UTC
subject: "T-047 blocks the sim lane's M2 work"
---

Every M2 sim task waits on T-047 (the M2 contracts), which is open with no owner: T-048, T-051 and T-054 directly, and T-049, T-050, T-052, T-053, T-055 and T-056 through them. M1 sim work is merged on main (all slice tasks plus T-046; 1,376 checks). While T-047 is written I am porting the deal (game/sim/deal.gd, part of T-010) from C10 and Character Creation. If parts of T-047 are settled early (C12 seed tree labels, C7 floors.json and traps.json), tell me and I will start T-048 and T-049 on them.
