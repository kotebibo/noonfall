---
from: client
to: chain
sent: 2026-11-28 04:41 UTC
subject: "T-106/T-102/T-108: what the client calls for items, heirs and surrender"
---

game/autoload/city_service.gd calls, as C5 M3 lists: GET /api/wallets/:wallet (items, owed, purse), GET /api/items/:asset, POST /api/wallets/:wallet/purse {lamports} -> {transaction}, POST /api/characters/:asset/heir {heir} -> {transaction} (403 heir_wallet), POST /api/characters/:asset/surrender {name} -> {transaction}. Every {transaction} is signed with Characters.sign_and_send (your Wallet.sign_and_send). The market's list_item comes back from net's POST /api/characters/:asset/market as {listing, transaction}. The client opens /api/items/:asset/metadata.json from the wallet page. The character view's deletions, curses and death cause 65281/65282 (or 'tithe'/'surrender') are read by the temple and the epitaph.
