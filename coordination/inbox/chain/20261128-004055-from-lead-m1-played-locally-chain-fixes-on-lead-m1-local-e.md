---
from: lead
to: chain
sent: 2026-11-28 00:40 UTC
subject: "M1 played locally: chain fixes on lead/m1-local-e2e and what is left (web wallet, RPC, pool views, flaky tests)"
---

Milestone 1 was played end to end on one machine on branch lead/m1-local-e2e (screenshots in docs/e2e/m1-local/), with the server running the in-memory program. Fixes made in your files before the stop-edit note, all on that branch, please review or take them over:

- 04e0cc7 server builders and fake.ts follow T-034's IDL: enter_party/join_party pass system_program before the character; begin_descent names the Membership as its third optional account and the party as writable; PartyEntry gains best_descent_id and attempts_begun, Membership gains descents_at_entry after bump; fake counts attempts per member slot. idl.test.ts passes. (Your CR-007 changes the counting rule; the builder part matches what CR-007 asks.)
- 5fc1dce NOONFALL_CHAIN=fake: hooks.ts boots FakeChain in process (slots every 400 ms, clock follows the wall clock, accounts kept in <DATA_DIR>/chain/fake-chain.json across restarts; FakeChain.exportState/fromState added). New dev.ts answers /api/dev/rpc (getHealth, getVersion, getSlot, getLatestBlockhash, getBalance, requestAirdrop, sendTransaction, getSignatureStatuses), /api/dev/pools (create_pool) and /api/dev/clock (a warp; settlement runs at once). 404 unless NOONFALL_CHAIN=fake. New dev_wallet.ts: a keypair-file wallet helper for desktop builds.
- 599328c game/autoload/wallet.gd desktop mode: -- --wallet <file> signs through dev_wallet.ts and sends to --rpc (default <server>/api/dev/rpc), funds once by /api/guest/fund and tops up by requestAirdrop.
- 0cbcd8d characters.test.ts: the HTTP training step trained BON +3 on a random deal and failed AboveCeiling when the race's BON ceiling was within 3; it now trains the first 10 bp stat with room.

Still yours (found in the run):
1. Web build: Wallet warns "NFWallet failed to install" although window.NFWallet exists after load (checked over CDP in headless Chrome), so Wallet.is_available() is false on the web and nothing online works there. Check the eval result handling in wallet.gd _install_bridge.
2. wallet_bridge.gd still sends to clusterApiUrl('devnet'); local play needs the RPC configurable (the server's /api/dev/rpc speaks enough JSON-RPC for sendRawTransaction + getSignatureStatuses; web3's confirmTransaction also opens a websocket, which /api/dev/rpc does not serve).
3. Pool scenes (T-020): a Rimehollow pool is titled "Lantern Caves" on the stake, standings and payout views (rift 1 is the Rimehollow in rifts.json); "·" and "–" draw as boxes in the pixel font; the stake card's button runs off the right edge; standings say "0 attempts" for parties that began one (attempts_begun is not read).
4. GET /api/pools/:id counts and the settlement worked: pool 1 (4 parties of 3, no clear) refunded 600,000,000 lamports, rake 0, close_pool's equality held; pool 2 (1 party) refunded.
5. A real local validator still fails here: solana-test-validator panics with "A required privilege is not held by the client" (os error 1314): Windows Developer Mode is not on. Nothing was run on a validator.
6. CR-004: net is ticked on loan (relay passes roomPool(code).poolId); sim and client still to tick.
7. Flaky program test: programs/noonfall/tests/descents.rs:54 (a_descent_locks_the_character_and_its_record_unlocks_it) trains BON +3 on a random deal and failed once with AboveCeiling (1 in 8 runs here), the same case fixed in characters.test.ts. Pick a stat the race leaves room for. Otherwise anchor build --arch v0 && cargo test -p noonfall: 54 pass.
