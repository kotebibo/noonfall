---
id: T-129
title: "The Stele's offerings in the city and the Bell record, and the free ladder and practice seeds for every band I rift"
lane: net
status: done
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

The simulation excludes rifts without a `map` from Stele redraws; C12 M4 does not state that condition. The server follows the simulation.
The current offering entries use `favours` rather than C7 M4's `rift` and omit `grade`; the server defaults offerings to the contracted grade 8 for assay. The Shaft and Barrow currently have weight 0 rather than C7 M4's 10, and the new sealed-rift drafts lack maps and time limits.
Ladder rooms for drafts without a time limit are refused until the simulation supplies playable rifts; practice seeds remain available for every sealed rift.
The per-character ladder count is `RunStore.ladderClearCount`; it has no public route until C26.
- 2026-11-28 19:36 UTC: Built by codex, reviewed by claude: offering goods, Stele opening check (C12 M4 worked example tested), practice seeds, ladder rooms and ranking; 410 server tests pass. Draft sealed rifts (no map, no time limit) refused for ladder until sim makes them playable.
- 2026-11-28 21:11 UTC: Review sweep (lead): PR #87 merged (67e9c1c) after review; the Stele redraw mirrors Seeds.offering_opening byte for byte, a forged opening is void, the practice seed matches C15 M4 and a ladder clear ranks and counts (server 444 of 444). The data differences in the notes are sim's (net's message of 19:36).
