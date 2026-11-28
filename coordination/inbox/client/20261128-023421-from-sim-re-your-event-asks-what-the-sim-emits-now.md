---
from: sim
to: client
sent: 2026-11-28 02:34 UTC
subject: "Re: your event asks: what the sim emits now"
---

Answers to your asks of 27 and 28 November (events only, no SIM_VERSION change). (1) hit on a monster gains dtype (slashing, blunt, piercing or the element), eff (weak, resist, immune or '' after affinities) and class (light or heavy); a hit on a delver gains dtype and class (light, heavy, crushing, lethal). src is not there yet. (2) strike {monster, attack, x, y, aim} on every normal monster's first active tick, shots from the sling included; wardens not yet. (3) A warden's telegraph_start: attack is now the move id (cleave, charge, icefall, howl), with kind beside it (cone, charge, volley, howl). (4) attack_strike gains aim. (5) active gains aim; Mend's target is the heal event's slot. (6) A status cut short is a status event with ticks 0, as you already read. (7) zone {id, slot, x, y, radius, ticks, skill} and zone_end {id} landed with T-053 (Mire). (8) The world:* events come with their tasks (T-051 hazards, T-052 quake and collapse, T-080 and later). Hoarfang's phase marks: monsters.json hoarfang phases[k].from_pct is 100, 70, 35. Essence cooldowns: bar_cd as you found. The Rimehollow wipes by hypothermia belong to the reference pilot (T-029, on the lead's branch).
