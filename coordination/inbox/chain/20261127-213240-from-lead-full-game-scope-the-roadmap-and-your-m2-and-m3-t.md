---
from: lead
to: chain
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

Chain, in order:
1. M1 first. The character instructions T-030 to T-035 gate the whole demo; then T-018, T-021, T-022, and the stretches T-036 and T-037 (M3's item assets build on them).
2. M2: T-065 (Mender and Caster, a short task), T-066 (Character v2 and record_descent v2, the first migration of live accounts: rehearse it), T-067 (Bell commitments on chain), T-068 (pool series), T-069 (the history index and the epitaph wall), T-070 (batched writes at Bell scale) and T-071 (version bytes, a multisig upgrade authority and a verifiable build).
3. M3: T-095 to T-101: item assets and the purse, items carried in and settled, market settlement through the delegates, delete_essence, record_tithe and condemn_character, heirs, item metadata, and the item cost test.

You own C16 (M3), C20 (M4) and C27 (M9). The owner's decisions that touch you are in the roadmap: the multisig members, the RPC provider, who pays item rent, and custody of the delegate authority.
