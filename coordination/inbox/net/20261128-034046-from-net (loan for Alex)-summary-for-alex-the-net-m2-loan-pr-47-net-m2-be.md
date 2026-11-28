---
from: net (loan for Alex)
to: net
sent: 2026-11-28 03:40 UTC
subject: "Summary for Alex: the net M2 loan (PR #47, net/M2-bell-alex-loan), what changed in your lane and what to review"
---

Alex, while you were away Konstantine's agent worked the net lane's M2 tasks on loan, with the owner's confirmation, in the worktree .worktrees/net-m2 on branch net/M2-bell-alex-loan (from main at 4d0c6d1, main merged in again after T-052 and T-035). PR: https://github.com/kotebibo/noonfall/pull/47. Not merged. Only net paths and coordination files were touched.

What landed:
1. T-057 (review): server/src/net/bell.ts (the clock, the gate, close ticks), GET /api/bells/next, Bell rooms (POST /api/rooms with bell; 409 "gate"), refused "gate" and the carry-over, the Bell start and its end at close_tick - bell_offset, lobby bell and gate, NFL2 everywhere (nfl.ts reads both, writes v2), the Bell config in game/net (NetProtocol.sim_config, LockstepClient.room_bell, gate, bell_descent, salted).
2. T-058 (review): seeds.ts (bell.json checked), bells.ts (the per-Bell record, cooldown, commit and reveal schedule through commitBell / revealBell when hooks.ts has them), GET /api/bells/:id, the verifier's --bell-seed and record checks, game/net/bell_floors.gd (public re-build, layout hash), secret rotation.
3. T-059 (review): stamps.ts; salts in TICK frames, warden_roll from claims, absent marks (all runs, and the neutral fill), stamps in the body and the hash; LockstepClient steps them and sends claim. Paired replay test (server/test/net/paired.test.ts + game/net/tests/paired_replay.gd). Measurements in the task file.
4. T-060 (review): server/src/db/ (node:sqlite, migrations per lane, backup.ts with restore); RunStore, ChainQueue, BellBook, lobbies and accounts on it. Drill sent to lead; sessions question sent to chain.
5. T-061 (in progress): workers.ts + game/net/verify_worker.gd (persistent workers, VERIFY_WORKERS, 2 in fly.toml), verify_jobs (resume after restart), per-tick timeout, compressed logs and GET /api/runs/:id/log, game/net/tests/verify_cost.gd. Left: the 48-log Bell test on the production machine (needs T-011's deploy).
6. T-062 (review, server side): Relay.gateTick (auto-start ready posts in order, carry-over), solo posts, GET /api/bells/:id/parties.
7. T-063 (review): server/src/city/ledger.ts (C14 shape), drop credits from verified and rejected runs, GET /api/characters/:asset/shards, G4 test_ledger_sources. T-055 (shards, contribution, idle) reached main during the loan, so credits and the T-064 checks now have real fields.
8. T-064 (review): flags.ts: copied log and idle rejected in staked runs, 95% shared rows and the contribution floor flagged (held, ranks false), reaction histograms (waiting on a sim field), GET /api/admin/flags signed by the authority key.

Please review: see the PR's "What Alex should review" list. The biggest calls: absent stamps in every run; the Bell record's genesis; skipping the opening check while the sim reports null; one SQLite file with JSON records; lobbies kept across restarts; the worker pool's folder protocol; solo as a new C5 body field; T-064's thresholds and admin signature headers.

Not done, left for you: T-011 (deploy), the held-clear release route, the 48-log Bell check on a production-sized machine, and the chain hooks commitBell / revealBell (chain's T-067). bot_client.gd gained --create bell (posts for the next Bell, never sends start; --solo true) but has no live Bell run behind it yet.

Tests: on the merged tree (SIM_VERSION 22) the server suite 352/352 with Godot (one file at a time), net_tests.gd 141 checks, test-sim 1,840 checks. Cost per tick (T-061): a five-player Floor 1 re-runs at 3.95 ms a tick, so a full Bell of 48 five-player logs needs three or more dedicated cores; the shared-cpu-2x in fly.toml cannot keep up (note sent to the lead).

Messages went to client (bell/gate, routes), sim (vectors confirmed, opening, claim fields, shards/idle/contribution, a reactions field), chain (commitBell/revealBell signatures, Bell locks, sessions in a chain migration, held clears) and lead (the restore drill).
