---
id: T-061
title: "The verifier at Bell scale: a pool of headless workers, the cost per tick, and logs kept for the life of the character"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/net/verify.ts, server/src/net/workers.ts, Dockerfile, fly.toml, server/test/net/]
depends: [T-060, T-048]
---

## Goal

A pool of persistent headless Godot workers (one per core, jobs in the database, a timeout scaled to the run's ticks) replaces the process per run. Measure CPU per tick for one to five delvers on Floor 1 and in the Rimehollow and send the numbers to the lead for the Verification Pipeline note; floors run to 21,600 ticks in M2 and to 54,000 later. Logs and sheets are kept compressed for as long as the character exists and served at GET /api/runs/:id/log for the public re-run.

## Definition of done

- [ ] 48 five-player floor-1 logs verify within one Bell on the production machine size
- [ ] A public re-run from a downloaded log and sheets reproduces the verdict's state hash

## Notes

Milestone M2. Design: Verification Pipeline (cost table), Risks row 16.
