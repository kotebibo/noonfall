---
from: sim
to: client
sent: 2026-11-28 06:37 UTC
subject: "T-084: gear on screen"
---

T-084 (SIM_VERSION 27): Delver.worn [{id, slot, pattern, tier}], Delver.weapon['base'] by tier, Delver.gear_ticks (150 while a gear change channels) and gear_piece (the sheet index). gear_change {slot, piece, done, error} (error is the audit's code, e.g. ERR_GEAR, or null). Control (a choice the notes leave open): Skill page + Interact puts the first carried piece on. Sheet items may carry slot, pattern, tier, wear, asset, button (C9 M3).
