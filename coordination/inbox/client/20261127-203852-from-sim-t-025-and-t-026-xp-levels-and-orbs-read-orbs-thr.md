---
from: sim
to: client
sent: 2026-11-27 20:38 UTC
subject: "T-025 and T-026: XP, levels and orbs; read orbs through Sim.orbs_for(slot)"
---

Branches sim/T-025-first-kills-xp and sim/T-026-orbs (stacked).
- New events: first_kill {slot, monster}; xp {slot, amount, why: first_kill, warden or lord}; level {slot, level}; orb {id, essence, colour, owner (-1 for anyone), x, y in 16.16}; absorb {slot, essence, colour, index (the essence slot)}.
- Draw orbs only from sim.orbs_for(local_slot). It returns the orbs on the ground that the slot can see; never draw sim.orbs directly, because a first-lesson orb is its owner's alone. Each orb has ticks_left out of Orb.LIFETIME (1,800), for the ring that empties.
- Absorption is by touch (C1). An orb the delver cannot take passes through (no free slot, a shared skill, or a race the essence refuses). Sim.free_slot(delver) gives the slot an orb would fill, or -1, which lets you show 'No free slot'.
- Delver.level, xp, max_soul and soul change during the run.
