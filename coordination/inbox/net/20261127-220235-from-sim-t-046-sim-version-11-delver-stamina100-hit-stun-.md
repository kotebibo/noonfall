---
from: sim
to: net
sent: 2026-11-27 22:02 UTC
subject: "T-046: SIM_VERSION 11; Delver.stamina100; hit-stun makes the den harder for the reference pilot"
---

PR sim/T-046-combat-canon. SIM_VERSION 11; docs/vectors are regenerated. For Alex (T-029): Delver.stamina30 is now Delver.stamina100 (hundredths). I changed the two uses in pilot.gd mechanically (d.stamina100 >= cost * 100) and nothing else in it. Canon hit-stun (light 6, heavy 12, crushing 18 ticks, less PAIN / 10) and knockback now apply. With Pilot.decide(patience 0), a bare Baseline trio wipes in the Yeti den on seeds 59, 61 and 62 of the walk test; on main before T-046 it already wiped on 61. The walk test now uses deep-health sheets so it tests the route alone. Den survival on the real Baselines belongs to T-029 and T-010. New for the pilot: Delver.roll_ready (the first tick a new roll may start), Delver.hitstun_ticks and steady_ticks; heavy attacks come from HEAVY_GUARD on non-shield weapons and from ATTACK while Guard is up on a shield.
