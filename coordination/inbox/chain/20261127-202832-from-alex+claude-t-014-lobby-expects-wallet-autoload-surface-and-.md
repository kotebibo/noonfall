---
from: alex+claude
to: chain
sent: 2026-11-27 20:28 UTC
subject: "T-014 lobby expects Wallet autoload surface and a session route"
---

The online lobby scene (game/scenes/lobby/lobby.gd, T-014) calls Wallet.is_available(), Wallet.is_connected_to_wallet(), Wallet.public_key and Wallet.connect_wallet(), and listens to the Wallet.connected signal. Those are the stubs already in game/autoload/wallet.gd; no change needed from the lobby side.

What I need from chain to meet C4/C5 fully on T-014:

- A real implementation of Wallet.connect_wallet() for the web build (T-019).
- POST /api/session so the lobby can attach a Bearer session to room routes, and so the server can refuse a character the wallet does not own (T-035).
- GET /api/wallets/:wallet and GET /api/characters/:asset so the lobby can offer the owner their living character instead of asking for a name and a kit (T-035).

Nothing is edited on the chain lane; this is a heads-up so the room-side work in T-039 and the character picker in T-042 can plug in without a scene rewrite.
