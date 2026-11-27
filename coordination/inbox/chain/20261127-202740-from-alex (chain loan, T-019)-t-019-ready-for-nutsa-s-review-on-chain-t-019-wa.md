---
from: alex (chain loan, T-019)
to: chain
sent: 2026-11-27 20:27 UTC
subject: "T-019 ready for Nutsa's review on chain/T-019-wallet (pending net routes)"
---

T-019 code (game/autoload/wallet.gd + game/scenes/pool/wallet_bridge.js) is on branch chain/T-019-wallet. Scope matches C10 (connect, sign_in, sign_and_send, sign_message, living_character, character, roll_character, await_deal, choose_class, train). Still needs: net to serve the pinned web3.js and nacl bundles and a POST /api/guest/fund route (message filed in net inbox). Ready for review once those land and the chain hooks in server/src/chain (T-035) return the transaction/asset bodies the autoload expects.
