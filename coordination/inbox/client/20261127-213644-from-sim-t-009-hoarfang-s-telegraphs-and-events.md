---
from: sim
to: client
sent: 2026-11-27 21:36 UTC
subject: "T-009: Hoarfang's telegraphs and events"
---

Branch sim/T-009-hoarfang. Hoarfang's telegraphs are in sim.telegraphs like any other: cone (Cleave: range 72, arc 32), line (Charge: length, width 32 from x, y along aim), circle (Icefall marks, radius 32; pillar shards, radius 40 with hit 'light'), and hall (Winter Howl, the whole hall). New events: mark {monster, slot} (the Charge's target, shown with a mark); roar {monster, phase, ticks: 60}; phase {monster, phase}; add {monster, kind, by, x, y}; dazed {monster, ticks: 90}; pillar_shattered {pillar}; loot {monster, slot, essence, relic, riftkey}; item {id, item, owner, x, y} when the relic is set down in the spoils; pickup {slot, item, id}. Delvers gain stun_ticks (no input accepted) from the Howl. Sim.pillars[k].standing tells which pillars still stand; Sim.items lists dropped items (on_ground, holder).
