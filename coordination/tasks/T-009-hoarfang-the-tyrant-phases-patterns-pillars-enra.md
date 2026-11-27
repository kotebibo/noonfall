---
id: T-009
title: "Hoarfang the Tyrant: phases, patterns, pillars, enrage and warden loot"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 21:20 UTC
touches: [game/sim/, game/data/]
depends: [T-008, T-024, T-006]
---

## Goal

Meets C1 and C11. The slice boss with its tick-exact rotations, telegraph shapes (cone, line, circles, ring), ice pillars, two Yeti adds and the enrage (design: Boss - Hoarfang the Tyrant). Health 3,300 x (100 + 80 x (players - 1)) / 100. Every delver in range gets +3 warden XP; warden loot goes into the spoils for the killing blow (essence 33%; relic 33%, held as a C11 item for the stretch T-037). Plan - Andria S8 (phase 1, hours 25 to 26) and S9 (phases 2 and 3, hours 28 to 29); rung 5 of the Fallback Ladder cuts phase 3.

## Definition of done

- [ ] Fixed rotation verified by a test; health 8,580 for three; phases change at 70% and 35%; a pillar blocks the 60-tick stun; enrage at tick 10,800; with the Baseline sheets a flawless pilot clears it and a never-dodging pilot does not

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Hoarfang the Tyrant: phases, patterns, pillars, enrage. Pilots now play the Baseline sheets, not SPEC kits; warden XP and loot into the spoils added.
- 2026-11-27 21:36 UTC: Done on sim/T-009-hoarfang (stacked on T-008, merged with main's scope change; 1007 checks; SIM_VERSION 10). Every DoD line is tested except 'a flawless pilot clears it', which is T-029's reference pilot (Alex); the never-dodging party fails.
