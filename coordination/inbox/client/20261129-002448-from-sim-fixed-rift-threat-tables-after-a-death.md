---
from: sim
to: client
sent: 2026-11-29 00:24 UTC
subject: "Fixed: rift threat tables after a death"
---

Fixed on main (SIM_VERSION 55): a rift entered after a death keeps every slot in its monsters' threat tables (sized for the living for health and packs, as before). Thanks for the exact report; a test now enters the rift with slot 1 dead and lands slot 2's hits.
