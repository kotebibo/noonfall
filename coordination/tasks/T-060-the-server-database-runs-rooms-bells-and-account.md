---
id: T-060
title: "The server database: runs, rooms, Bells and accounts in SQLite on the Fly volume, with migrations per lane"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 03:11 UTC
touches: [server/src/db/, server/src/net/runs.ts, server/src/net/rooms.ts, server/src/net/chainQueue.ts, server/package.json, fly.toml, Dockerfile, server/test/net/]
depends: [T-011]
---

## Goal

Replaces the slice's JSON files with node:sqlite (built into Node 24: no new dependency) on the Fly volume: runs, verdicts, Bells, rooms, the chain queue, accounts (wallet, first seen, sessions). A migration runner applies numbered SQL files from server/src/db/migrations/ and from each lane's folder (server/src/chain/migrations/ for chain, server/src/city/migrations/ for the city), so no lane edits another's schema. Nightly backup of the database and the logs to object storage, with a restore drill.

## Definition of done

- [x] Every server test passes on the database; a restart loses no run, queue job or session (server/test/net/db.test.ts; sessions are the chain lane's and still in memory, see Notes)
- [x] A restore from backup on a fresh machine brings back every run and verdict; the drill is sent to the lead for docs/TEAM_SETUP.md

## Notes

Milestone M2. Foundation for T-061 to T-064, T-069 and all of the city in M3. Owner: object storage provider and its cost.

Done on net/M2-bell-alex-loan (loan for Alex): server/src/db/db.ts opens dataDir/noonfall.db with node:sqlite (WAL), applies numbered migrations per lane (net server/src/db/migrations/, chain server/src/chain/migrations/, city server/src/city/migrations/), each file in its own transaction and recorded in schema_migrations. 0001_net_core.sql: runs (the C5 record as JSON plus status, practice, bell), run_characters, chain_jobs, bells, rooms, accounts. RunStore, ChainQueue and BellBook run on it (the slice's JSON run records and .chain.json jobs are read in once); lobbies are kept, so a party post outlives a restart and its players reopen their sockets with the same tokens; accounts get first and last seen. server/src/db/backup.ts: VACUUM INTO snapshot plus the logs into BACKUP_DIR nightly at BACKUP_HOUR, shipped by BACKUP_COMMAND; restore into an empty data directory, checked against backup.json. Logs stay files. Left: sessions live in the chain lane's sessions.ts memory (message sent to chain to keep them in a chain migration); the object storage provider and its cost are the owner's (BACKUP_COMMAND); T-011 owns the Fly deploy itself, and the volume needs no change (DATA_DIR is already /data).
- 2026-11-28 03:38 UTC: PR from net/M2-bell-alex-loan (loan for Alex); Alex to review
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #47); both boxes checked. The restore drill is in deploy/README.md and now linked from docs/TEAM_SETUP.md.
