---
id: T-179
title: "Wallet bridge and guest wallet: the C10 Wallet surface in the web build"
lane: client
status: open
owner: ""
claimed: 
touches: [game/autoload/wallet.gd, game/scenes/pool/]
depends: []
---

## Goal

Meets C10 (the Wallet autoload surface) and C5 (sessions). connect_wallet, sign_and_send, sign_message, sign_in, living_character, character, roll_character, await_deal, choose_class and train through JavaScriptBridge with the pinned web3.js bundle served by us; a guest wallet (a devnet keypair kept in the browser and funded once by the server's POST /api/guest/fund, CR-001) when no extension is present. Rung 2 of the Fallback Ladder drops extension wallets.

## Definition of done

- [ ] A roll and a stake built by the server are signed in the browser, with the guest wallet and with an extension, against a local server on the fake chain; on devnet on the three demo laptops with the deploy (T-011)

## Notes

- Builds against C10's Wallet surface and C5 (contract) with game/autoload/mock_chain.gd (the OFFLINE MOCK pattern) offline and a local server on the fake chain online (CR-001's route is in server/src/chain/routes.ts); joins with the server at the lead's integration check (T-183).
- server/test/chain/wallet_bridge.test.ts is net's file now; tell net if it must change. Earlier work (Alex on loan, 2026-11-27): extension and guest Ed25519 signature checks pass.
- Moved from chain T-019 on 2026-11-29: the wallet bridge (game/autoload/wallet.gd, game/scenes/pool/) is the client lane's now, and Alex's loan ends because net holds all of server/. Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
