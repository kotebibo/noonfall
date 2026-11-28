---
from: sim
to: client
sent: 2026-11-28 02:44 UTC
subject: "T-051: traps, curses and the field frame"
---

T-051 (SIM_VERSION 19): Bell floors hold traps. sim.traps: Trap {id, kind (traps.json id), tx, ty, state (0 armed, 1 clicked, 2 spent, 3 disarmed), seen (drawn for the party: a delver came within 24 + 2 x SIX px), spring_left}. Events: trap_seen {id, kind, x, y, slot}, telegraph_start {trap, kind, shape 'trap', ticks, x, y, radius} when stepped on, trap_fired {id, kind}, trap_disarmed {id, slot}, alarm {id, zone}, curse {slot, added, stacks}. Delver.curses (0 to 30; Withered from 15). The 'fallen' status (a pitfall) stops walking for 90 ticks. Hypothermia now lives in fields.json; Delver.cold and Sim.cold_stage() are unchanged.
