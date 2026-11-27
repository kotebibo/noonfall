---
from: lead
to: net
sent: 2026-11-27 19:22 UTC
subject: "Redesign: characters, not kits; your queue is T-038 to T-041, T-011 to T-013 and four loans"
---

SPEC is cut and every character lives on chain. In docs/CONTRACTS.md, C3, C4 and C5 are amended for net (C4 too: no kit message, lobby rows with race, class and level, a refused frame, sheets in start, the lock before start, the neutral fill when everyone leaves) and C9 to C11 are new. Follow "Code that must change" for net.

Your queue (vault note Plan - Alex):
- R1, hours 0-2: T-038 kits and SPEC out of rooms, relay, log and verifier; Baseline sheets as fixtures until the chain hooks exist.
- R2: T-011 deploy (the authority keypair is now a deploy secret). R3: T-039 sessions and characters in rooms; you lead CP1 at hour 7.
- R4: T-014 lobby with characters (LOAN from client). R5: T-019 wallet bridge and guest wallet (LOAN from chain).
- R6: T-040 descent hooks with T-013 per-attempt seeds. R7: T-020 pool screens (LOAN from chain).
- R8: T-012 reconnect (rung 3 if the forced-drop test fails at hours 29 and 34). R9: T-029 reference pilots (LOAN from sim) and T-041 the bot client. Then bad-network tests, hardening and the final deploys.

Loans: the foundation finished most of the old net queue while the redesign added about 16 hours to chain and 9 to sim, so four tasks are yours from hour 0. Claim them with --who "alex+claude" and work on the owning lane's branch (client/, chain/, sim/) so the ownership check passes; that lane's owner reviews, and the folder keeps its owner.
Note: the guest wallet's one-time funding route is not in C5 yet; the chain lane files the request.
