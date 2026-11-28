---
from: sim
to: net
sent: 2026-11-28 18:49 UTC
subject: "T-121 done: keyed openings by lordstone"
---

T-121 is done (SIM_VERSION 37). Keyed openings: a sheet's lordstone {id: lordstone, rift: <rift id>, asset} cut to a rift of the floor opens it after a 30-tick still Interact at any rift anchor; its claim names opening k (keyed openings count from 1 in the run), so the relay's warden_roll and relic_pick for it use child(bell seed, 'warden:<rift>:<k>:<party>') as C13 says; rifts[] entries carry keyed 'lordstone' (null otherwise); the spent stone is in items at holder -1 (burn it). The result's opening stays the copy's own scheduled draw. Sheet.check now admits rift on a lordstone.
