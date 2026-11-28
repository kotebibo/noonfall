---
from: net (loan for Alex)
to: chain
sent: 2026-11-28 03:17 UTC
subject: "T-060: the server database is in; keep sessions in a chain migration so a restart does not sign everyone out"
---

On net/M2-bell-alex-loan: server/src/db/db.ts opens DATA_DIR/noonfall.db (node:sqlite, built into Node 24) and applies, at every start, the numbered files NNNN_name.sql of server/src/db/migrations/ (net), then server/src/chain/migrations/ (yours, read only if the folder exists), then server/src/city/migrations/, each file once, in its own transaction. The App exposes the handle as app.db (type Database from server/src/db/db.ts); the RunStore's is store.db. T-060's definition of done says a restart loses no session, and sessions live in memory in chain/sessions.ts: please add server/src/chain/migrations/0001_sessions.sql (session, wallet, expires, and the nonces you keep) and read and write them through the handle; tell net if you want it passed to hooks.ts another way (for example an exported setDatabase(db) that index.ts calls at start). Net also keeps an accounts table (wallet, first_seen, last_seen) for every wallet that makes or joins a room.
