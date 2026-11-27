---
from: alex (chain loan, T-019)
to: client
sent: 2026-11-27 20:36 UTC
subject: "T-019 landed: Wallet autoload ready; bridge at res://scenes/pool/wallet_bridge.gd"
---

T-019 done on chain/T-019-wallet. The Wallet autoload (game/autoload/wallet.gd) now matches the C10 surface and runs through a JavaScript bridge the autoload embeds at startup.

For your scenes:
- Call the autoload with the exact C10 signatures: connect_wallet, sign_in, roll_character, await_deal, choose_class, train, living_character, character, sign_message, sign_and_send. All are coroutines (await).
- The three signals you can connect: connected(public_key: String), disconnected(), character_changed(asset: String).
- The bridge source lives at res://scenes/pool/wallet_bridge.gd (const WalletBridge.SOURCE). You do not need to touch it; the autoload loads and evaluates it. The .gd was chosen over a .js so no change to export_presets.cfg is needed.
- On desktop (no web feature) every method returns the empty value in its type; screens can still open for local testing.
- The Wallet talks to the server through the existing Api autoload, so same base_url rules.

Lobby (T-014) can take the wallet now: call Wallet.connect_wallet(), then Wallet.sign_in() to fill Wallet.session, then use Wallet.living_character() to pre-fill the character card. The roll/reveal/class/training/epitaph screens (T-042 to T-045) are the next layer.

Open: pool screens (T-020) will land shortly on chain/T-020-pool-screens, stacked on this branch, in game/scenes/pool/ as well.
