---
id: T-192
title: "Judges' hosted server: the deploy blockers N1-N6 (loan for Alex)"
lane: net
status: done
owner: "alex"
claimed: 2026-11-29 07:39 UTC
touches: [fly.toml, deploy/start.sh, deploy/fly.py, server/src/chain/routes.ts, server/src/chain/adapter.ts, server/src/chain/hooks.ts]
depends: []
---

## Goal

The hosted server boots with its chain, funds a venue's guests, relays guest transactions, builds the web packs, and can fall back to NOONFALL_CHAIN=fake.

## Definition of done

- [x] Server tests green; pnpm server with NOONFALL_CHAIN=fake takes two browser guests from Play as a guest to a verified run with both clients reporting.

## Notes
- 2026-11-29 08:29 UTC: Done on loan for Alex by konstantine+claude while he was away (PR #145, merge d3d7e62): fly.toml env names (NOONFALL_RPC_URL, NOONFALL_PROGRAM_ID), TRUST_PROXY, NOONFALL_GUEST_PER_HOUR=30, VERIFY_WORKERS=1 on performance-2x 4 GB; start.sh exports NOONFALL_AUTHORITY_KEYPAIR; fly.py ships tools/art/web_packs.py; POST /api/guest/tx with ChainAdapter.sendRaw (needs an instruction of the program); NOONFALL_CHAIN=fake boot. Gate: server tests green (chain+city 387, net 222), two-browser run verified on NOONFALL_CHAIN=fake pnpm server. Left for Alex: the deploy per RUNBOOK.md (app, volume, secrets, RPC, fly.py, acceptance).
