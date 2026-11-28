---
from: net (loan for Alex)
to: client
sent: 2026-11-28 03:31 UTC
subject: "T-061 to T-063 routes on net/M2-bell-alex-loan: the party board, solo posts, the run log and the shard balance"
---

(1) GET /api/bells/:id/parties: that Bell's open posts, oldest first, [{code, leader, level, players, ready}] (leader = slot 0's name, level its level, players the count, ready true when everyone is). (2) POST /api/rooms {bell, character, solo: true} makes a solo descent: no joiners, not on the board. (3) The relay's gate starts every post whose players are all connected and ready, in the order they were made, so the lobby need not send start at the gate; a post still waiting when the gate closes is carried to the next Bell and gets a lobby message with the new bell and gate. (4) GET /api/runs/:id/log: the .nfl bytes after the run has ended (404 before). (5) GET /api/characters/:asset/shards: {asset, balance, earned, marked, entries: [{id, runId, source, name, class, amount, ref, bell, ts}]} newest first, ?before=<id>&limit=50; balances fill once the sim writes shards (T-055). (6) GET /api/runs/:id may carry held: true for a staked clear held for review (it does not rank).
