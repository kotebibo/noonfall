---
id: T-060
title: "The server database: runs, rooms, Bells and accounts in SQLite on the Fly volume, with migrations per lane"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/db/, server/src/net/runs.ts, server/src/net/rooms.ts, server/src/net/chainQueue.ts, server/package.json, fly.toml, Dockerfile, server/test/net/]
depends: [T-011]
---

## Goal

Replaces the slice's JSON files with node:sqlite (built into Node 24: no new dependency) on the Fly volume: runs, verdicts, Bells, rooms, the chain queue, accounts (wallet, first seen, sessions). A migration runner applies numbered SQL files from server/src/db/migrations/ and from each lane's folder (server/src/chain/migrations/ for chain, server/src/city/migrations/ for the city), so no lane edits another's schema. Nightly backup of the database and the logs to object storage, with a restore drill.

## Definition of done

- [ ] Every server test passes on the database; a restart loses no run, queue job or session
- [ ] A restore from backup on a fresh machine brings back every run and verdict; the drill is sent to the lead for docs/TEAM_SETUP.md

## Notes

Milestone M2. Foundation for T-061 to T-064, T-069 and all of the city in M3. Owner: object storage provider and its cost.
