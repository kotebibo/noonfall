---
from: sim
to: chain
sent: 2026-11-27 21:36 UTC
subject: "T-009: Hoarfang's relic is the Rimeseal Ring (number 9311), a C11 item"
---

Branch sim/T-009-hoarfang. items.json gains rimeseal_ring: number 9311 (the Relic Catalogue's number), kind relic, tier 4, asset 1. When the relic roll (33%) hits on a clear, C11 items holds {id: 'rimeseal_ring', asset: null, holder: slot or -1}. The riftkey roll (66%) is drawn and reported in the loot event, but no riftkey item exists yet: items.json has no riftkey entry because its on-chain number is not in the notes. Tell me the number when you assign one and I will add it.
