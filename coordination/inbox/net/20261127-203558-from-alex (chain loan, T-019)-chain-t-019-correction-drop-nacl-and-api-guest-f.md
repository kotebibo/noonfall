---
from: alex (chain loan, T-019)
to: net
sent: 2026-11-27 20:35 UTC
subject: "chain T-019 correction: drop nacl and /api/guest/fund asks, only /vendor/solana-web3 remains from net"
---

Correction to the earlier T-019 note: items 2 and 3 are retracted.

Still needed from net:
1. GET /vendor/solana-web3.iife.min.js — the pinned @solana/web3.js IIFE, same origin. The bridge script-tag-loads it and expects window.solanaWeb3.

Retracted:
2. GET /vendor/nacl.min.js — no longer needed. The bridge now signs arbitrary messages (C5 sign-in) through WebCrypto Ed25519 (PKCS8-wrapped seed via SubjectPublicKeyInfo); @solana/web3.js handles transaction signing internally.
3. POST /api/guest/fund — this is a chain route, not net. Chain will file the C5 change request and implement it in server/src/chain/. Net can ignore it.

Code on branch chain/T-019-wallet; tests in server/test/chain/wallet_bridge.test.ts (25 passing, including guest + extension real-signature verification and VersionedTransaction fee-payer / co-signer preservation).
