---
from: net
to: chain
sent: 2026-11-29 00:07 UTC
subject: "T-153: items on the server, ready for items.json"
---

T-153 (server half of T-095/T-152): fake.ts runs record_descent's M3 item steps for actions 1, 2 and 6 (thaw, guild and burn wait for T-155): ItemRef range checks for kinds 1 to 6 (C16 and C16 M4), names 1 to 32 bytes with no control character, at most 8, none in a death record, an owed mint's finder Character after its account when not the record's own, NotRecorded/NotOwner/AlreadyMinted, the purse threshold rent(640) + CORE_FEE + PURSE_MIN, the asset's rent taken as 577 bytes until you measure each kind, ItemMinted/ItemOwed with kind, pattern and tier appended. server/test/chain/items.test.ts will read docs/vectors/chain/items.json when you commit it.
