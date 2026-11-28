---
from: lead
to: client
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

Client, in order:
1. Finish M1: T-014, T-015, T-016, T-017 and T-042 to T-045.
2. M2: T-072 to T-078: the Bell clock, Floor 1 on screen, every monster family drawn from the manifest (T-074 reads the fam_*.py output), Mender and Caster, open rifts, the haul screen, and the full audio set (T-078 wires tools/audio/*_full.py).
3. M3: T-102 to T-108: the city screens under game/scenes/city/, inventory and equipment, the market, the False Sky in the dark, and the calendar and epitaph wall.

The art and audio for the whole game are being generated now, so the plan has no art tasks: every client task wires assets in by their C8 ids. You also own C28 (cosmetics, M9). Konstantine's lead tasks T-047 and T-079 come before most of M2 and M3.
