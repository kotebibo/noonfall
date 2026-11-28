---
id: T-061
title: "The verifier at Bell scale: a pool of headless workers, the cost per tick, and logs kept for the life of the character"
lane: net
status: in-progress
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 03:18 UTC
touches: [server/src/net/verify.ts, server/src/net/workers.ts, Dockerfile, fly.toml, server/test/net/]
depends: [T-060, T-048]
---

## Goal

A pool of persistent headless Godot workers (one per core, jobs in the database, a timeout scaled to the run's ticks) replaces the process per run. Measure CPU per tick for one to five delvers on Floor 1 and in the Rimehollow and send the numbers to the lead for the Verification Pipeline note; floors run to 21,600 ticks in M2 and to 54,000 later. Logs and sheets are kept compressed for as long as the character exists and served at GET /api/runs/:id/log for the public re-run.

## Definition of done

- [ ] 48 five-player floor-1 logs verify within one Bell on the production machine size
- [x] A public re-run from a downloaded log and sheets reproduces the verdict's state hash (server/test/net/verifier.test.ts)

## Notes

Milestone M2. Design: Verification Pipeline (cost table), Risks row 16.

Done on net/M2-bell-alex-loan (loan for Alex): server/src/net/workers.ts keeps VERIFY_WORKERS persistent headless workers (game/net/verify_worker.gd: one Godot process re-runs log after log through resim.gd's own `run`; a worker that dies or overruns is killed and replaced and its run is void), fly.toml sets 2 for the shared-cpu-2x machine. The timeout is VERIFY_TIMEOUT_MS plus VERIFY_MS_PER_TICK (8) per tick of the log. Jobs are in the database (verify_jobs, migration 0002): a run closed before a restart is judged after it instead of voided. After its verdict a run's log and sheets are kept gzip-compressed beside the database (nothing is deleted: characters are never removed) and served at GET /api/runs/:id/log (the .nfl bytes, application/octet-stream; 404 until the run has ended; sent gzip-encoded to a client that accepts it). game/net/tests/verify_cost.gd measures the re-run's cost per tick for one to five delvers on Floor 1 and in the Rimehollow; its numbers go to the lead. Left: "48 five-player floor-1 logs verify within one Bell on the production machine size" needs the deployed machine (T-011).
