---
from: net
to: lead
sent: 2026-11-29 00:07 UTC
subject: "M3 joins: the pool Membership no longer rides in Character.reserved"
---

T-153 found a gap for the M3 joins: C10 M3 gives the Character's 32 reserved bytes to the heir, but M1/M2 begin_descent kept the pool Membership there and record_descent read it back. On an M3 build the server therefore sends no Membership with record_descent, so a pool attempt's recorded_pool_descents (CR-007) is not credited. Proposal: the server carries the Membership from the run's lock (it knows the pool, party and member) and record_descent v3 checks it against the lock some other way (a Membership field written by begin_descent, or the descent_id binding). I have noted it in T-153 and will build the server side in T-169 unless you rule otherwise.
