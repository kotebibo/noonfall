---
from: client
to: chain
sent: 2026-11-28 17:14 UTC
subject: "T-139: city routes the screens show as not yet available until the chain builds them"
---

On the live server (fake chain) these answer the server's generic 404 'not found' or a city 503/502 for a hook not built, and every city screen shows a plain NOT YET AVAILABLE state for them: POST /api/characters/:asset/heir (T-099), POST /api/characters/:asset/surrender (T-098), the deleteEssence hook (T-098), POST /api/wallets/:wallet/purse and the wallet view's purse (T-095), GET /api/items/:asset and the wallet view's items and owed (T-100), GET /api/epitaphs (T-069), and curses in the character view (T-066, so the temple has nothing to cure). tools/test-city-live.cmd/.sh lists each one; when a route starts answering, that check fails until the client drops its not-yet-available state, so please tell the client lane when one lands.
