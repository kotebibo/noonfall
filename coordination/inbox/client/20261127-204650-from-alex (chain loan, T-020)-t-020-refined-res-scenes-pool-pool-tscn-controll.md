---
from: alex (chain loan, T-020)
to: client
sent: 2026-11-27 20:46 UTC
subject: "T-020 refined: res://scenes/pool/pool.tscn controller, band logic matches C6, no invented payout evidence"
---

T-020 review follow-up pushed to chain/T-020-pool-screens. One controller scene, three sub-views, one shared band check.

Controller — res://scenes/pool/pool.tscn (pool.gd):
- Exported properties: room_code: String, selected_pool_id: String, your_wallet: String (optional, lets 'YOUR PARTY' / 'YOUR WALLET' highlights work without each sub-view touching the Wallet autoload).
- Signals: pool_entered(pool_id: String, signature: String), closed().
- Public methods for the lobby after a run: open_standings(pool_id), open_payout(pool_id).
- Default view is STAKE when no pool is selected, STANDINGS when selected_pool_id is set, so the lobby can re-open the controller after a run and land straight on the standings.
- Back buttons: STAKE emits closed(); STANDINGS returns to STAKE; PAYOUT returns to STANDINGS. No orphaned dead ends.
- Fits 640x360: 8 px margins and 11–18 px label sizes.

Band entry — res://scenes/pool/band_check.gd:
- Mirrors C6 (programs/noonfall constants.rs). BAND_BEST_GRADE is a weaker-is-higher number; a slot rated BELOW it is forbidden (grade 1 is strongest, 9 is weakest). The earlier screens had this inverted.
- 45 headless cases cover every band endpoint (entry level, cap, best grade) and every character-state refusal: run with 'godot --headless --path game -s res://scenes/pool/band_check_test.gd'.
- Pool state check: refuses when pool.state != 'open' (settling closed etc.).

Data shape now matches server/src/chain/pools.ts poolDetail: standings use partyId, room, members, full, rank, ticks, deaths, attempts; payouts use refund, totalLamports, rakeLamports, potLamports, paidPlaces, members[].{partyId, memberIndex, wallet, lamports}. Explorer links only show when the member carries a real signature field (which only lands with T-018 pay_out); otherwise a wallet-address Explorer link is offered instead. No invented payout evidence.

Race discipline: every refresh carries a sequence number; a stale result is dropped if a newer refresh started. Only one request is in flight per view at a time, including during a stake.

Smoke test for the controller: 'godot --headless --path game -s res://scenes/pool/pool_controller_test.gd' (7 checks, 0 failures; HTTP URL warnings are expected in a scene-tree harness with no live server).

For the lobby (T-014): instance res://scenes/pool/pool.tscn, set room_code and your_wallet, connect pool_entered and closed. After a run, call open_standings(pool_id) or open_payout(pool_id).
