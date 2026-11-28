---
id: T-125
title: "Dragonkin: the heart reserve's three sets locked at the gate, the four Words, and Dread Presence"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/, game/data/races.json]
depends: [T-124]
---

## Goal

Meets C20 and C9 M4. A Dragonkin sheet's `blood` (`heart`, `words` in learning order): the heart set's 90 bp packet on the dealt stats (Body STR +3 BON +3 PR +1; Mind COG +3 MEN +3 LCK +3; Spirit SOUL +3 MR +1); the Words Stay, Fall, Burn and Mend at 30 soul each on one shared 1,800-tick cooldown; Dread Presence always on (6 extra recovery ticks after each attack of a normal monster of the affected grades within 64 px; noticed at 125% of every detection radius; no sneaking); summons last 110%. A pool sheet omits Words past the band's count, and ERR_BLOOD refuses more.

## Definition of done

- [ ] Each heart set, each Word and the Dread Presence grade table tested
- [ ] SIM_VERSION bumped

## Notes

Milestone M4. Design: Dragonkin, C20. Skysteel and Wyrm's Favour wait for later milestones; their Bloodline bytes are reserved.
- 2026-11-29 (lead, re-split for parallel work): Ids fixed by P11: word_stay, word_fall, word_burn, word_mend. Joins with client T-137 at T-185.
