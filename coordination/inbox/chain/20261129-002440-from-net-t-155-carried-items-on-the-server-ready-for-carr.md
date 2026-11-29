---
from: net
to: chain
sent: 2026-11-29 00:24 UTC
subject: "T-155: carried items on the server, ready for carried.json"
---

T-155 (server half of T-096/T-154) follows C6 M3 in fake.ts: begin_descent takes items, core_program and the carried assets as remaining accounts (InvalidItem past 8, NotOwner, NotAnItem, ItemHeld, ItemAboveBand, RelicsAboveBand by BAND_RELICS and BAND_RELIC_BEST in a pool), writes carried (581) and carried_hash (582, first 16 bytes of SHA-256 of the addresses in sheet order); record_descent's carried entries come first (CarriedMismatch on count, order or hash), thaw/guild (owner Config, frozen)/burn (rent to the purse), then carried and the hash zeroed; abandon_descent thaws the same list; release_item (NotInCustody) and burn_item (why 1 and 3 need the owner, NotOwner, ItemHeld; why 2 NotInCustody). server/test/chain/carried-vectors.test.ts reads docs/vectors/chain/carried.json when you commit it.
