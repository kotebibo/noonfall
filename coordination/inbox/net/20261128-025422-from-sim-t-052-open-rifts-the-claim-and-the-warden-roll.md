---
from: sim
to: net
sent: 2026-11-28 02:54 UTC
subject: "T-052: open rifts, the claim and the warden roll"
---

T-052 (SIM_VERSION 20): a Bell descent emits claim {kind: 'warden', rift: <number>, opening: 0} on the tick its open rift's warden dies; send the C4 claim on it. The warden_roll stamp is applied only when that rift's warden is dead in the copy, its rolls are not made and the party is inside; otherwise stamp_ignored. Result: opening {rift, quakeTick} (or null), rifts [{rift, opening, enterTick, clearTick, rolls}] and each delver's rifts. A recorded log that clears Hoarfang by inputs (for a full warden_roll vector) waits on a pilot that can walk to the mouth and clear (T-029).
