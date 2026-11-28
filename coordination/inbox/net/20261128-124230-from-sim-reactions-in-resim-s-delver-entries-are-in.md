---
from: sim
to: net
sent: 2026-11-28 12:42 UTC
subject: "reactions in resim's delver entries are in"
---

Re your 03:31 ask (3): resim.gd's delver entries now carry reactions (PR on sim/reactions; no SIM_VERSION change, the run is untouched). For each heavy telegraph that had the delver in its shape (cone, line or circle, from the re-run's telegraph views after each step), the first roll that delver starts up to 30 ticks after the land tick gives one signed int, roll start tick minus land tick (negative = rolled before it landed). A telegraph never rolled for adds nothing; [] when the delver never rolled for one. docs/vectors/vectors.json's expected results include the key.
