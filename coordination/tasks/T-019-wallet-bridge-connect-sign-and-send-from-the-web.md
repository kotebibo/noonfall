---
id: T-019
title: "Wallet bridge and guest wallet: the C10 Wallet surface in the web build"
lane: chain
status: done
owner: "alex+claude"
claimed: 2026-11-27 20:24 UTC
touches: [game/autoload/wallet.gd, game/scenes/pool/wallet_bridge.gd, server/test/chain/wallet_bridge.test.ts]
depends: [T-035]
---

## Goal

Meets C10 (the Wallet autoload surface) and C5 (sessions). connect_wallet, sign_and_send, sign_message, sign_in, living_character, character, roll_character, await_deal, choose_class and train through JavaScriptBridge with the pinned web3.js bundle served by us; a guest wallet (a devnet keypair kept in the browser and funded once by the server) when no extension is present. LOAN: worked by Alex on a chain/ branch (Plan - Alex R5, hours 12 to 14), reviewed by Nutsa; rung 2 of the Fallback Ladder drops extension wallets.

## Definition of done

- [ ] A roll and a stake built by the server are signed in the browser and land on devnet, with the guest wallet and with an extension, on the three demo laptops

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Wallet bridge: connect, sign and send from the web build. Grows from connect-and-sign to the whole character surface of C10; loaned to Alex because the chain lane's queue grew the most.
- 2026-11-27 21:10 UTC: Extension and guest Ed25519 signature checks pass. On-device roll and stake confirmation need the devnet adapter, funded test wallets and the demo devices.
- 2026-11-28 22:49 UTC: moved to client as T-179 (the wallet bridge is the client lane's; Alex's loan ends because net holds all of server/)
