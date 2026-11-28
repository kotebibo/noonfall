---
id: T-061
title: "The verifier at Bell scale: a pool of headless workers, the cost per tick, and logs kept for the life of the character"
lane: net
status: done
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

**Measured (2026-11-28, game/net/tests/verify_cost.gd, SIM_VERSION 20, i7-13620H dev machine, one core):** the re-run as the server runs it (salt each tick, a state hash every 30 ticks) of logs the reference pilot played, capped at 3,000 ticks (the pilot wipes on Floor 1 at 1,300 to 1,800).

| Delvers | Floor 1, mean (worst) per tick | The Rimehollow, mean (worst) per tick |
|---|---|---|
| 1 | 1.35 ms (11 ms) | 0.11 ms (0.5 ms) |
| 2 | 1.70 ms (18 ms) | 0.89 ms (33 ms) |
| 3 | 2.52 ms (18 ms) | 0.24 ms (1.5 ms) |
| 4 | 3.20 ms (25 ms) | 0.35 ms (2.2 ms) |
| 5 | 3.95 ms (57 ms) | 0.42 ms (5.0 ms) |

A five-player 21,600-tick Floor 1 is about 85 s of one core. 48 of them in a Bell is about 68 core-minutes against 30 minutes: at least three dedicated cores, so the shared-cpu-2x machine of fly.toml cannot keep up with a full Bell (sent to the lead with the proposal of a performance-cpu-4x machine and VERIFY_WORKERS=4, or verifier machines beside the relay).
- 2026-11-28 03:38 UTC: pool, durable jobs, log route and cost done on net/M2-bell-alex-loan; the 48-log Bell check waits on the production machine (T-011) and a bigger machine (see the lead note)
- 2026-11-28 19:21 UTC: Review sweep (lead): worker pool, durable jobs, the log route and the cost table on main (PR #47); the public re-run box is checked. The 48-log Bell check waits on the production machine: moved to T-011 with the sizing note (at least 3 dedicated cores).
