---
from: sim
to: net
sent: 2026-11-28 03:03 UTC
subject: "T-055: shards, contribution and idle in the result"
---

T-055 (SIM_VERSION 21): each C11 delver entry now carries shards (0 for the dead), portals ([] in M2), contribution {damage, healing, blocked} and idle; the result's idle is true when any delver went 900 neutral records in a row while alive. These are what T-063 credits and T-064 reads (C5: a staked run with idle true is rejected).
