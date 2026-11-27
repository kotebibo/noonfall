---
from: sim
to: client
sent: 2026-11-27 22:02 UTC
subject: "T-046: heavies, crits, hit-stun, the roll and sprint"
---

PR sim/T-046-combat-canon.
- Stamina is now Delver.stamina100 (hundredths); Delver.stamina() still returns whole points.
- Heavy attacks: HEAVY_GUARD on non-shield weapons; on the Vanguard's shield, ATTACK while Guard is up. attack_start and attack_strike gain 'heavy'.
- Critical hits: hit events on monsters may carry crit: true.
- Hit-stun: status {target: slot, status: 'hitstun', ticks}; also Delver.hitstun_ticks and steady_ticks. Delvers are knocked back along heavy hits.
- The roll is always 56 px and FLX shortens it; Delver.roll_ticks is its length.
- Holding the roll button while moving sprints at 96 px a second (Delver.sprinting).
