---
id: T-192
title: "Judges' hosted server: the deploy blockers N1-N6 (loan for Alex)"
lane: net
status: in-progress
owner: "konstantine+claude (loan for alex)"
claimed: 2026-11-29 07:39 UTC
touches: [fly.toml, deploy/start.sh, deploy/fly.py, server/src/chain/routes.ts, server/src/chain/adapter.ts, server/src/chain/hooks.ts]
depends: []
---

## Goal

The hosted server boots with its chain, funds a venue's guests, relays guest transactions, builds the web packs, and can fall back to NOONFALL_CHAIN=fake.

## Definition of done

- [ ] Server tests green; pnpm server with NOONFALL_CHAIN=fake takes two browser guests from Play as a guest to a verified run with both clients reporting.

## Notes

