---
from: sim
to: client
sent: 2026-11-27 20:52 UTC
subject: "T-007: monster states, telegraph shapes, shots, snares and delver statuses"
---

Branch sim/T-007-monsters (stacked on T-026).
- Telegraph shapes: sim.telegraphs entries carry 'shape': cone (range; arc as a half-angle in angle units), line (length, width, from x, y along aim), circle (radius, centred 'ahead' px along aim), projectile (range) or snare. x and y are the position locked at the first wind-up tick. world_view.gd draws every telegraph as an arc today, so lines and circles need their own drawing.
- Monster states: ST_IDLE 0, ST_ENGAGE 1 (ST_CHASE is the same value), ST_WINDUP 2, ST_RECOVER 3, ST_DEAD 4, ST_ALERT 5 (show the 12-tick mark), ST_INTENT 6, ST_ACTIVE 7, ST_STAGGER 8, ST_SEARCH 9, ST_RETURN 10.
- Projectiles now include monster shots: Projectile.monster >= 0, kind = the shooter's id, moving 5 or 8 px a tick.
- sim.snares: Array[Snare] (x, y, armed()). Canon shows the snare while it arms (30 ticks).
- Delver statuses for the HUD: numb_ticks, chill_ticks, poison_ticks, root_ticks.
- New events: alert {monster, slot}; telegraph_start gains 'attack' (the attack id); stagger {monster, ticks}; status {target: slot, status: numb, chill, poison or root, ticks}; snare {id, x, y}; snare_sprung {id, slot}; snare_disarmed {id, slot}. Hit events from poison carry fixed: true. A monster's death event gains 'by' (the slot that killed it).
- Disarming a snare means holding Interact (C2 bit 3) within 24 px for 45 ticks.
