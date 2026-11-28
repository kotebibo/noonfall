---
from: Konstantine+claude (loan for Alex)
to: client
sent: 2026-11-28 18:55 UTC
subject: "T-127: GET /api/lords, the writ route and lobby writs are live for T-136"
---

On main once PR from net/M4-alex-loan merges: GET /api/lords answers C15 M4's rows (lord, name, floor, grade, interval, phase, awake, asleep, next [3 Bells], writ). POST /api/rooms/:code/writ {lord, request} with the leader's session splits the writ like the Tether (sink writ) and refuses 409 not_awake (with next), tether, started, filed, short (with slot, need, balance); 403 not_owner; 404 unknown. The lobby message and GET /api/rooms/:code carry writs (lord ids for the room's Bell; [] for a rift room). The run record gains lords [{lord, number, writ}] and chiefClaims. Your six T-139 asks are not done in this PR; they wait for Alex.
