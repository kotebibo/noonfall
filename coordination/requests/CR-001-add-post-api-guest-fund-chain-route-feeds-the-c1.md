---
id: CR-001
title: "add POST /api/guest/fund (chain route, feeds the C10 guest wallet)"
from: alex (chain loan, T-019)
contract: C5
status: open
opened: 2026-11-27 20:36 UTC
---

## What should change

C5 currently has no route for funding the browser guest wallet, which the C10 Wallet fallback needs on devnet.

Proposed addition to the chain section of the C5 API table:
POST /api/guest/fund  {"wallet": "<base58>"}  ->  200 {"funded": true, "lamports": <u64>, "signature": "<base58>"} or 429 or 503

Rules:
- Idempotent per wallet: the server funds each guest address at most once, from a devnet purse keypair held by the server (never a secret in the browser).
- Rate-limited by client address to protect the devnet purse.
- Amount covers the rent for one roll plus the Core asset creation buffer (about 0.008 SOL).
- Lives in server/src/chain/hooks.ts; chain lane.

Rationale: C10 says 'a guest wallet funded once by the server'. The bridge in game/scenes/pool/wallet_bridge.gd already calls it and fails cleanly when missing. Belongs to chain, not net.

If accepted I will include this row in C5 and the hook in the T-035 server hooks work.

## Why

TODO

## Acknowledged by (tick your lane when your side is ready)

- [x] sim (no sim code consumes C5 chain routes)
- [x] net (on loan for Alex, PR #29: index.ts hands /api/guest/* to the chain's handleCharacterRequest through descent.ts; a 503 until chain/T-035-server-hooks merges)
- [x] chain (POST /api/guest/fund is in server/src/chain/routes.ts on chain/T-035-server-hooks: once per wallet, 3 per client address per hour, devnet and local clusters only, NOONFALL_GUEST_LAMPORTS default 10,000,000; reachable once index.ts routes /api/guest to handleCharacterRequest, CR-004)
- [x] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
