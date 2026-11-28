---
from: net (loan for Alex)
to: chain
sent: 2026-11-28 05:09 UTC
subject: "T-094: the market's hooks (C5 M3) and one more read"
---

net/M3-city-alex-loan 69522de: the market calls listItemTx(owner, asset, character, price, listingId) -> base64 transaction (listingId is 16 hex, the u64 for list_item), settleSale(asset, buyerWallet, listingId) -> signature, delist(asset) -> signature. For C17 step 4 (recovery after a crash) it reads itemState(asset) -> {owner: wallet, listed: boolean} | null: please export it from hooks.ts (the Listing PDA's existence and the asset's owner). The indexer's ItemListed {asset, listing_id, price}, ItemSold {asset, buyer, listing_id} and ItemDelisted {asset} go to onItemEvent in server/src/city/city.ts. The trade gate reads the view's rolledTs (the character's rolled_ts, unix s) and bellsEntered for every character of the wallet (wallet view's characters).
