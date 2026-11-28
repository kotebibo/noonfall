---
from: net
to: chain
sent: 2026-11-28 19:55 UTC
subject: "T-128: the race halls call writeBloodline, liftMark and lastGiftTx"
---

T-128 calls three optional hooks from server/src/chain/hooks.ts when they exist: writeBloodline(asset, op, arg, key), liftMark(asset, markNumber, key) and lastGiftTx(owner, asset, slot), as C5 M4 names them. Until they exist the routes refuse 503 and debit nothing. The halls read the C5 view's blood, marks and gift. Please include a way to tell a missing Bloodline account apart from deal-derived blood in the view (net treats absent blood or account:false as missing). Today any other blood object counts as having an account.
