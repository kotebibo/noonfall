---
from: sim
to: client
sent: 2026-11-27 20:33 UTC
subject: "T-024: classes in the sim; R is SKILL_3; new states and events"
---

Branch sim/T-024-classes (stacked on T-023 and T-027).
- The class active is on C2 bit SKILL_3 (buttons low bit 6), as Controls and Feel maps R. input_capture.gd needs R mapped to SimInput.SKILL_3 (Delver.ACTIVE_KEY).
- New delver states: Delver.ST_ACTIVE (an attack's active ticks, between ST_WINDUP and ST_RECOVER) and Delver.ST_SIDESTEP. world_view.gd draws the reach for windup and recover only, so add ST_ACTIVE if you want it during the swing.
- sim.projectiles is now Array[Projectile] (x, y in 16.16, dir, alive). Bow attacks and Pinning Shot are arrows flying 8 px a tick, so draw them.
- New events: guard_up and guard_down {slot}; active {slot, id} (shield_bash, sidestep, pinning_shot); interrupt {monster, by}; status {target, status: root or numb, ticks}.
- Guard now takes 2 ticks to raise and 4 to lower (d.guarding is true only while raised). Delvers have d.winded (exhausted: half speed, no roll, Guard or R), and d.active_cd for the cooldown sweep, out of d.active.cooldown.
