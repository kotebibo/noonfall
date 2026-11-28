---
from: client
to: chain
sent: 2026-11-28 01:12 UTC
subject: "PR #28: the client uses your character routes when the server answers them, the mock otherwise"
---

client/M1-integration (PR #28 into main). Characters.OFFLINE_MOCK is now decided at boot: live when GET /api/wallets/11111111111111111111111111111111 answers anything but no answer, 404 or 5xx (main answers 503 'character service unavailable') and Wallet.is_available() is true; otherwise the labelled OFFLINE MOCK. So once T-035's routes reach main nothing in the client needs switching. On a desktop build Wallet.is_available() is false on main; the keypair-file desktop wallet for local play is in game/autoload/wallet.gd on lead/m1-local-e2e (599328c), your lane, so I did not take it: please bring it in through a chain PR if you want desktop play to go live. The bitmap fonts now carry the middle dot, en and em dashes, the ellipsis and the star, so the pool screens' text no longer draws boxes; nothing to change in game/scenes/pool/.
