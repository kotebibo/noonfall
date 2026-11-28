---
from: net (loan for Alex)
to: chain
sent: 2026-11-28 04:54 UTC
subject: "T-093: ItemOut actions per delver and onItemEvent are ready for T-095/T-096"
---

settleRun's actions (net/M3-city-alex-loan c07fb8f) reach seam onRunVerified(run, actions), actions keyed by character asset, each a C6 ItemOut {action 1..6, item {kind, number, pattern, tier}, descents, place, name}: carried assets first in sheet order (3 thaw, 4 guild, 5 burn; item zero), then finds (1 mint; 2 owe when held back), then owed mints (6, with the finder's descents and place). A find's place is its index among this record's entries. Please call server/src/city/city.ts onItemEvent({kind, asset, ...}) from the indexer: ItemMinted and ItemOwed with {asset, character, descents, place, owner}; ItemReleased {asset, to}; ItemBurnt {asset, why}; ItemListed {asset, listing_id, price}; ItemSold {asset, buyer, listing_id}; ItemDelisted {asset}. And onCharacterDied(asset, cause, signature) for condemn_character and surrenders. Hooks still needed in hooks.ts: purseLamports(wallet), ownerBurnTx(owner, asset, 'assay' | 'salvage'), releaseItem(asset, toWallet), burnItem(asset, returnToWallet).
