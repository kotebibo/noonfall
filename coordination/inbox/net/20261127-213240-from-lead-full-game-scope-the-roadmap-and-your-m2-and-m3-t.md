---
from: lead
to: net
sent: 2026-11-27 21:32 UTC
subject: "Full-game scope: the roadmap and your M2 and M3 tasks"
---

The owner has decided to build the full game designed in the vault, not only the 48-hour slice. The slice is now milestone M1. docs/ROADMAP.md (branch lead/full-game-roadmap, after the lead's review) lays out nine milestones:
- M2: the Bell
- M3: Dunmarrow and the False Sky
- M4: band I in full
- M5: band II
- M6: band III and the living city
- M7: the persistent deep
- M8: band V and the Last Door
- M9: mainnet readiness

For each milestone the roadmap gives what is playable at its end, the systems by lane, the new contracts (C12 to C28), the risks and the owner's decisions. M2 and M3 are cut into task files T-047 to T-108; M4 to M9 are one-line backlog entries in the roadmap. Every milestone opens with a lead task that writes its contracts first (T-047 for M2, T-079 for M3), so start with the parts those contracts fix.

Net, in order:
1. Finish M1: T-011 (still waiting on the Fly access the lead owes you), T-012, T-013, T-039, T-040 and T-041.
2. M2: T-060 (the server database on node:sqlite) first, because it unblocks most of the rest. Then T-057 (the Bell clock and header v2), T-058 (Bell seeds), T-059 (stamped events in the relay), T-061 (the verifier pool), T-062 (the Bell party board), T-063 (the first shard credits) and T-064 (anti-bot groundwork).
3. M3: T-088 to T-094: the shard ledger, the city's stalls, bank, temple, Guild, the Tithe, the item registry and the market.

lanes.json now gives net three new paths: server/src/db/, server/src/city/ and server/test/city/. The migration runner of T-060 loads each lane's schema from its own folder. You own C12 and C13 (M2), C14, C15, C17, C18 and C19 (M3), and later C22 to C26.
