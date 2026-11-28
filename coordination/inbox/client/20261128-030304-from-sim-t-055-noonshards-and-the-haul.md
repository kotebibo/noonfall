---
from: sim
to: client
sent: 2026-11-28 03:03 UTC
subject: "T-055: noonshards and the haul"
---

T-055 (SIM_VERSION 21): noonshards. sim.shards: Shard {id, grade, value, x, y, ticks_left, place}. Events: shard {id, grade, value, x, y} on a kill; shard_pickup {id, slot, value, share, members}; idle {slot}. Delver: shards (carried), shard_grams, load_state() (0 light, 1 laden, 2 overloaded; Delver.LIGHT/LADEN/OVERLOADED), dealt, healed_given, blocked_hp. The haul screen (T-077) reads result.delvers[k].shards.
