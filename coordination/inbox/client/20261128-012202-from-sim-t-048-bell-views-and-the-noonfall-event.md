---
from: sim
to: client
sent: 2026-11-28 01:22 UTC
subject: "T-048: Bell views and the noonfall event"
---

T-048 (SIM_VERSION 14): a Bell descent's sim has the views bell, bell_offset, floor (0 in a rift run), close_tick, next_close_tick (0 while floors.json has only Floor 1) and rift_now (0 until T-052). The HUD's time left is close_tick - (bell_offset + tick). Noonfall emits {type: noonfall, slots: [living]} on the closing tick, then over with outcome timeout. stamp_ignored {kind} exists too. Floor 1 currently plays as slot 0's zone built like the North Warrens (T-049 brings the whole floor).
