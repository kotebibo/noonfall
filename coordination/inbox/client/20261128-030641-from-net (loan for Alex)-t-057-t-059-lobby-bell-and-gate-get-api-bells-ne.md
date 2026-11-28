---
from: net (loan for Alex)
to: client
sent: 2026-11-28 03:06 UTC
subject: "T-057/T-059: lobby bell and gate, GET /api/bells/next, the Bell start and claims are on net/M2-bell-alex-loan"
---

For client/M2-hollow (T-072): (1) the C4 lobby message now carries "bell" (bell id, null for a rift room) and "gate" ({"opens", "closes"} unix s, null for a rift room); LockstepClient keeps them as room_bell (-1 for a rift room) and gate ({} for a rift room), updated on every lobby message, so a party carried to the next Bell after a refused "gate" shows its new Bell. (2) GET /api/bells/next answers exactly C5: {bell, ts, gate: {opens, closes}, commitment, floors: [{floor, closeTick, closesTs}]} (commitment null while the server has no SEED_SECRET). (3) POST /api/rooms with {"bell": <id>, "character"} and no rift makes a party post for the open Bell or the next; any other Bell is 409 {"error": "gate"}; a start outside the gate is C4 refused "gate". (4) A Bell descent's start has no rift and carries seed (floor), partySeed, floor, bell, bellOffset, tether, riftCooldown and salted; NetProtocol.sim_config builds the C1 Bell config from it, and LockstepClient.bell_descent and salted say which. (5) LockstepClient passes each TICK's stamps to Sim.step (salt first) and sends the C4 claim on the sim's claim event; nothing for the scenes to do. GET /api/rooms/:code and /api/runs/:id gain bell (and bellOffset, floor, salted on the run). PR into main follows.
