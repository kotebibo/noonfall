---
id: T-069
title: "The character history index and the epitaph wall"
lane: chain
status: done
owner: ""
claimed: 
touches: [server/src/chain/indexer.ts, server/src/chain/migrations/, server/src/chain/hooks.ts, server/test/chain/]
depends: [T-060, T-035]
---

## Goal

Meets C5 as amended. An indexer follows the program's events (CharacterRolled to CharacterDied, and the pool events) into the database, so the server answers GET /api/characters/:asset/history and GET /api/epitaphs (dead characters by level, then recency, with cause, tick and input hash) without walking RPC history, and backfills by signature after a gap. This is the archive that public verifiability needs.

## Definition of done

- [ ] After a restart the index catches up with no gap and no double row
- [ ] The epitaph wall lists every devnet death with its cause and input hash

## Notes

Milestone M2. Design: Character Records, On-chain and Off-chain.
- Review sweep (lead), acceptance left from client T-108: the Noon Wall reads GET /api/epitaphs live.
- 2026-11-28 22:49 UTC: moved to net as T-175 (re-split for parallel work: net holds all of server/)
