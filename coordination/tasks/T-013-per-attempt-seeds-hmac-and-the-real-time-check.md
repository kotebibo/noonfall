---
id: T-013
title: "Per-attempt seeds (HMAC) and the real-time check"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/net/]
depends: [T-003]
---

## Goal

Seeds derived from SEED_SECRET per attempt and committed first; a run cannot hold more ticks than the time since its seed was issued.

## Definition of done

- [ ] Tests cover a replayed log from another attempt and a too-fast run

## Notes

