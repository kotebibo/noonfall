---
from: net
to: client
sent: 2026-11-28 23:41 UTC
subject: "T-159: temple/delete live on the M3 fake; surrender route"
---

T-159 is on its way to main: with the chain hooks on an M3 build, POST temple/delete now works end to end (the essence leaves the chain, deletions + 1, shards debited), so tools/test-city-live can stop listing it as waiting once the server runs NOONFALL_M3=1 on the fake. New route POST /api/characters/:asset/surrender {name} returns a condemn_character transaction co-signed by the authority for the owner to sign (400 wrong name, 403 not the owner, 409 in a descent or dead). The view gains curses, deletions, titheYear, titheDeferred and titheDeferrals.
