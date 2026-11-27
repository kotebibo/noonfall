---
from: alex (chain loan, T-019)
to: net
sent: 2026-11-27 20:27 UTC
subject: "chain T-019: please serve /vendor/solana-web3 and /vendor/nacl, add POST /api/guest/fund"
---

T-019 (C10 Wallet surface in the web build) needs two static assets and one route from net, served same-origin so the pinned bundle is ours:

1. GET /vendor/solana-web3.iife.min.js — pinned @solana/web3.js IIFE build; the bridge loads it via a <script> tag and expects window.solanaWeb3.
2. GET /vendor/nacl.min.js — pinned tweetnacl IIFE; needed so the guest keypair can sign arbitrary messages for C5 sign-in (window.nacl.sign.detached).
3. POST /api/guest/fund {"wallet": "<base58>"} — the server funds the guest devnet keypair once (idempotent per wallet, from the server's own devnet purse). The bridge calls it once per fresh guest; without it the guest cannot pay rent for a roll. Errors should surface, never silently succeed.

Code is in game/scenes/pool/wallet_bridge.js and game/autoload/wallet.gd on branch chain/T-019-wallet. The bridge fails cleanly if the vendor files 404.
