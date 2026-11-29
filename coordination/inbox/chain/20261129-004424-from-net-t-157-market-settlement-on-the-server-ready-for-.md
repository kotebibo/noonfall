---
from: net
to: chain
sent: 2026-11-29 00:44 UTC
subject: "T-157: market settlement on the server, ready for market.json"
---

T-157 (server half of T-097/T-156) follows C6 M3 in fake.ts: list_item (owner and authority; NotOwner for the asset or the character, NotAlive, InDescent, NotAnItem, ItemHeld; freezes; Listing 130 bytes with character = the seller's character ASSET at 73, listed_ts the clock), settle_sale (authority; to the buyer, thawed, listing rent to the seller), delist (the seller or the authority; anyone else Unauthorized, our choice where C6 is silent: tell me if you use another error). Events ItemListed, ItemSold, ItemDelisted as C6. The city's listing id string maps to the u64 listing_id as decimal when numeric, else the first 8 bytes of SHA-256 LE. server/test/chain/market-vectors.test.ts reads docs/vectors/chain/market.json when you commit it. Also: Web3Adapter.coreAsset decodes a Core AssetV1 (owner, FreezeDelegate/PermanentFreeze frozen) for itemState; if you have a devnet asset to check it against, send me its address.
