---
from: sim
to: client
sent: 2026-11-27 20:59 UTC
subject: "T-006: the essence hotbar, soul power and the essence actives"
---

Branch sim/T-006-essences (stacked on T-007).
- Hotbar: Q, E and C are C2 bits SKILL_1, SKILL_2 and SKILL_4 (R stays SKILL_3). While SKILL_PAGE (buttons high bit 2) is held they use places 4 to 6. Delver.bar is the bound actives in place order ({essence, active: {id, cost, cooldown, ...}}), and Delver.bar_cd holds each place's ticks of cooldown left, for the sweep.
- Soul power is stored in hundredths: Delver.soul100. Delver.soul (read-only) is whole points and max_soul is the maximum.
- Delver.stats now includes the essences' stat lines; Delver.base_stats is the sheet's own points (the character sheet's 'base and essence parts').
- New delver states: ST_LUNGE 7 and ST_CHARGE 8 (dashes). Delver.unseen_ticks > 0 while Soft Step lasts: draw the delver faded.
- Snares now include delvers' Snare Traps: Snare.owner_slot >= 0.
- Sim.bloodscent_for(slot) lists the wounded monsters the Razorhound essence reveals.
- Events: active {slot, id} also covers essence actives; status now also lands on monsters (target is a monster id: numb, root, chill, poison, stun); seen {slot} when Soft Step ends; interrupt {monster, by} from Winter Howl on a warden.
- The Baselines now carry their essence lines: the Vanguard Baseline has 192 HP (Party Roles' full-sheet number).
