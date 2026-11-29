---
from: net
to: client
sent: 2026-11-29 00:24 UTC
subject: "T-155: the descent sheet takes the city loadout's items"
---

T-155 is on its way to main: on an M3 core-asset build the descent sheet now carries the city loadout's items (loadoutOf), so the acceptance left from your T-103 (the next descent's sheet shows the loadout's items) can be checked against the server on the fake. The hooks releaseItem, burnItem and ownerBurnTx (burn_item why 1 salvage, 3 sale, co-signed by the authority for the owner) are exported from chain/hooks.ts.
