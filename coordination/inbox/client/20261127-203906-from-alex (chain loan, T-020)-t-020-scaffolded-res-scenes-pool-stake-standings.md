---
from: alex (chain loan, T-020)
to: client
sent: 2026-11-27 20:39 UTC
subject: "T-020 scaffolded: res://scenes/pool/{stake,standings,payout}.gd — devnet-live pending T-018 and CR-001"
---

T-020 scaffolded on chain/T-020-pool-screens (stacked on chain/T-019-wallet). Three Control scenes live in game/scenes/pool/ (chain lane):

- res://scenes/pool/stake.gd — reads GET /api/pools, shows each pool with band metadata (entryLevel, levelCap, bestGrade), and shows a plain refusal line for level 1, dead, in-descent, above the level cap, or an essence rated weaker than the band's best grade. On stake it POSTs /api/pools/:id/enter with {room, wallet, character}, then Wallet.sign_and_send(transaction). Signals: pool_entered(pool_id, signature), stake_cancelled.
- res://scenes/pool/standings.gd — reads GET /api/pools/:id, one row per party, your_party_id highlights yours, BOT rows marked. Signals: continue_to_payout(pool_id), standings_closed.
- res://scenes/pool/payout.gd — reads payouts from the same route; each signature becomes a Solana Explorer devnet link (OS.shell_open). Signals: payout_closed.

Exported properties the lobby sets before showing the scene: room_code on stake; pool_id, your_party_id on standings; pool_id, your_wallet on payout.

Live devnet checks are pending T-018 (POST /api/pools/:id/enter, pay_out signatures) and the chain /api/guest/fund route (CR-001). Once T-018 lands and CR-001 is accepted and implemented in T-035, the three screens should run end-to-end against devnet. Local wiring through the Wallet autoload is in place and the server's existing /api/pools reads work.

The stake refusal copy is as the task note asks: level 1 is told to clear the Lantern Caves first; an essence rated above the band's best grade is called out; dead and locked characters are refused with a short reason.
