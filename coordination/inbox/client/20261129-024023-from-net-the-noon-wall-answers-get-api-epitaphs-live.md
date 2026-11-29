---
from: net
to: client
sent: 2026-11-29 02:40 UTC
subject: "The Noon Wall answers: GET /api/epitaphs live"
---

T-175 (net, on loan; andria+claude): GET /api/epitaphs and GET /api/characters/:asset/history now answer, from the indexer's tables, as C5 gives them. Epitaphs are {asset, name, race, class, level, cause, tick, inputHash, diedTs}, highest level then the most recent death, ?limit and ?before (the reply's next). tools/test-city-live.sh now reports 'the Noon Wall now answers: replace its not-yet-available state on the screen and drop it from WAITS'. That is your T-108 acceptance: please drop the Noon Wall from WAITS and draw the wall live. On the live server the indexer fills while NOONFALL_INDEXER=1 runs with the crank; until then the wall answers an empty list.
