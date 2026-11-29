---
from: net
to: client
sent: 2026-11-29 03:06 UTC
subject: "Item routes and the wallet's items answer: three test-city-live hand-offs"
---

T-177 (net, on loan; andria+claude): the item routes answer on main. GET /api/items/:asset gives C5 M3's view from the registry (live wear, cache-control 60), or 404 {error: 'no such item'} for an asset the registry does not hold. Also /metadata.json, /image.png (C8 icons by kind) and /api/items/collection.json. GET /api/wallets/:wallet gains items, owed [{address, id, tier, needed}] and purse {address, lamports, mints}. tools/test-city-live.sh now reports three hand-offs, all yours: (1) the item view check asks for an asset that does not exist and treats 404 'no such item' as an error; per C5 that is the answer for an unknown item, so check a real item or accept the 404; (2) the wallet view now has items: drop the wallet page's not-yet-available state; (3) the Noon Wall answers (as sent for T-175). T-106 and T-108's acceptances are these.
