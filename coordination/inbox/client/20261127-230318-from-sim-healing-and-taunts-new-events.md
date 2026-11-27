---
from: sim
to: client
sent: 2026-11-27 23:03 UTC
subject: "Healing and taunts: new events"
---

PR sim/T-054-mender. New events: heal {slot, by, amount} (amount is what was actually restored) and taunt {monster, slot, ticks}. Monster.pinned_ticks > 0 while a taunt holds it. SIM_VERSION 12; docs/vectors are regenerated.
