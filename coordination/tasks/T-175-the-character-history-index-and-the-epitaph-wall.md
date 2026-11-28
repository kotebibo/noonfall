---
id: T-175
title: "The character history index and the epitaph wall"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/chain/indexer.ts, server/src/chain/migrations/, server/src/chain/hooks.ts, server/test/chain/]
depends: []
---

## Goal

Meets C5 as amended. An indexer follows the program's events (CharacterRolled to CharacterDied, and the pool events) into the database, so the server answers GET /api/characters/:asset/history and GET /api/epitaphs (dead characters by level, then recency, with cause, tick and input hash) without walking RPC history, and backfills by signature after a gap. This is the archive that public verifiability needs.

## Definition of done

- [ ] After a restart the index catches up with no gap and no double row (on the fake and a local validator)
- [ ] The epitaph wall lists every devnet death with its cause and input hash (with the deploy, T-011); the Noon Wall reads GET /api/epitaphs live (acceptance left from client T-108)

## Notes

- Builds against C6's events (contract) with server/src/chain/fake.ts, whose transactions emit them; T-060 (net) is done.
- Milestone M2. Design: Character Records, On-chain and Off-chain.
- Moved from chain T-069 on 2026-11-29. Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
