---
id: T-123
title: "Barbarians: six mark stages, Raw Mark, the Ember, Iron and Feral branches, and the gifted essence of a Last Gift"
lane: sim
status: in-progress
owner: "andria+claude"
claimed: 2026-12-06 18:25 UTC
touches: [game/sim/, game/sim/budget.gd, game/data/races.json, game/data/statuses.json]
depends: [T-084]
---

## Goal

Meets C20 and C9 M4. A Barbarian sheet's `blood` (`marks` 0 to 6, `branch`, `raw`) applies the stage packets of races.json (stage 1 STR +1 PAIN +2, stage 2 BON +2, each branch step 30 bp: ember SEN-fire +2 RES-fire +2, iron PR +1, feral AGI +2 END +2) except the stage still raw. While `raw` is above 0 the delver carries Raw Mark (max stamina -15%, hit-stun +2 ticks) and each tick alive in a Bell descent serves one tick, reported as C11 `rawServed`. Branch passives once stage 3 has set: Kindled, Set Jaw and Blooded, inside the caps. Budget.audit refuses blood above the race-mechanic cap of a sealed rift's band (ERR_BLOOD). A Last Gift needs nothing new: the gifted essence is slot 0 of a level-1 sheet, which therefore absorbs nothing before level 2; test it.

## Definition of done

- [x] Packets, Raw Mark and its serving tested; ERR_BLOOD tested at band I's 40 bp
- [x] SIM_VERSION bumped

## Notes

Milestone M4. Design: Barbarians, Races Overview (the band caps), C20. Raw Mark is served only in Bell descents (T-112).
- 2026-11-29 (lead, re-split for parallel work): T-112 (lead) is done. The sim reads only the sheet's `blood` (C9 M4); the Bloodline account is chain's T-162 and the server's sheetOf net's T-163. rawServed reaches the server through C11 M4: net builds the v3 record against a hand-written result (T-169). Joins at T-185.

2026-12-06 (andria+claude): branch sim/T-123-barbarians, on top of T-111 (PR #148), SIM_VERSION 57. races.json: `mechanic` per race ("marks", "pact", "heart"); the Barbarian's six `marks` (stats or branch_step, bp, raw, band; raw ticks equal C20's RAW_MARK_TICKS) and `branches` (number 1 ember, 2 iron, 3 feral as C20, `step`, `passive` Kindled, Set Jaw, Blooded); the Beastfolk's clan and pact ids and the Dragonkin's heart sets and Words with numbers only, for Sheet.check (T-124 and T-125 fill their packets). bands.json `blood` per band: cap_bp 40 to 200, marks 2 to 6, beast 1 to 5, words 1, 2, 2, 3, 4 (Races Overview). statuses.json `raw_mark` (number 16: max_stamina_pct 85, hitstun_add 2). Sheet: `blood` optional, Sheet.check_blood per the C9 M4 refusals for all three races. Budget.audit(sheet, band, sealed): ERR_BLOOD above the band's cap in a sealed rift only; Sim.create and the gear audit pass sealed. Delver: set_marks() (the newest stage not while raw), blood_packet() in recompute, the branch passive in passives() from stage 3 set, Raw Mark's stamina cut; raw_left, raw_served, kindled_hits and blooded_until in the state; C11 rawServed. Sim: _serve_raw in Bell descents (raw_mark {slot, left} on the first tick served and with 0 when the stage sets, then the packet applies); Raw Mark +2 hit-stun on a stunning hit; Set Jaw in knock_back inside the 50% cap; Blooded on the killer in _monster_fell and in _walk inside Delver.SPEED_CAP_PCT 130; Kindled: every 5th landed melee hit a fire hit of 20% of the weapon base. test barbarian_marks, including the Last Gift (a level-1 sheet holding a gifted essence absorbs nothing before level 2). ERR_BLOOD cases stay out of docs/vectors/audit.json, which the server's city port replays (the city never audits a sealed rift). Sim 2,513 checks; server 618 pass, 0 fail.
