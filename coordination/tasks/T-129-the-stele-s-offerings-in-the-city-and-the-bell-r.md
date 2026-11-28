---
id: T-129
title: "The Stele's offerings in the city and the Bell record, and the free ladder and practice seeds for every band I rift"
lane: net
status: in-progress
owner: "alex+codex"
claimed: 2026-11-28 19:24 UTC
touches: [server/src/city/, server/src/net/, server/test/city/, server/test/net/]
depends: [T-112, T-058, T-089]
---

## Goal

Meets C12 M4, C15 M4 and C5 M4. Offering goods (items.json kind `offering`) come back in `goods`, bank, carry, list as stacks of up to 20 and sell at the Assay House for their grade's shard (100). The Bell record check accepts a result whose `stele` redrew its opening when the redraw matches C12 M4 from the record, else the run is void. Practice seeds for every sealed rift (SHA-256('noonfall-practice:<rift number>:<week>'), GET /api/rifts/:id/practice) and the free ladder: a room with `ladder` true runs a real descent of a sealed rift on a fresh per-attempt seed, unstaked, ranked at GET /api/ladder/:rift by band and week, and counted per character for C26's entry gate (M9).

## Definition of done

- [ ] Server tests: a Stele result passes the record check and a forged one is void
- [ ] Practice seeds match the C15 M4 vector; a ladder clear ranks and counts

## Notes

Milestone M4. Design: Hidden Pieces, Sealed Rifts (practice), Rift Passes (the free ladder), Anti-bot and Anti-collusion (the entry gate).
