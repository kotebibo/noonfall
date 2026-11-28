---
id: T-054
title: "Mender and Caster: hammer and focus, Mend and Lampbearer, Spark and Attuned, healing received and healing threat"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-27 23:00 UTC
touches: [game/sim/delver.gd, game/sim/combat.gd, game/sim/ai.gd, game/data/classes.json, game/data/items.json, game/data/baselines.json]
depends: [T-024, T-047]
---

## Goal

Meets C7 (classes.json: mender and caster playable; baselines mender_b1 and caster_b1) and C9. Mender: the hammer (base 14, blunt), Lampbearer (+20% healing given), Mend (one ally within 64 px, 30 HP, 20 soul power, 600 ticks); healing = amount x (100 + RST) ÷ 100 with RST capped at 50; healing threat (healed ÷ 2 ÷ engaged monsters, added on each engaged monster: Threat rule 3) and the taunt rule 7 ready for essences. Caster: the focus (the sixth weapon family; base and timings from the T-047 decision), Attuned (+10% damage of the attuned element), Spark (120 px bolt, 100% weapon base as the attuned element, 10 soul power, 90 ticks), magic through element sensitivity and MR. Two band I Baseline sheets keep the five-class mean HP at 170.

## Definition of done

- [x] A party of the five classes plays the training yard and the Lantern Caves; tests for Mend, healing threat, Spark's element and the RST cap
- [x] Every Baseline survives exactly three heavy hits of 52; SIM_VERSION bumped

## Notes

Milestone M2. Design: Classes, Party Roles, Threat. The Triune Lamp vows and priests are M6; here the Mender is open to every race.
- 2026-11-27 23:03 UTC: The Mender half is on main via this PR (Mend as a heal kind, Lampbearer, RST, healing threat, the taunt rule). Left: the Caster (focus and its base wait on T-047's decision), Spark and Attuned, and the mender_b1 and caster_b1 Baselines keeping the five-class mean HP at 170.

2026-11-28 (andria+claude): the Caster half landed. The focus (type 3 magic, base 10, 96 px bolt at
6 px a tick, 8/1/14, heavy 16/1/28) fires in the attuned element through SEN and MR; Attuned x110 on
the attuned element; Spark a 120 px bolt of 100%. classes.json: playable 1 for all five. Baselines
(the notes give none; the four Baseline rules hold): mender_b1 BON 18 (174 HP, goblin + razorhound)
and caster_b1 BON 16 (168 HP, goblin_slinger + goblin), each 900 bp, LCK 0, level 2. Integer BON
cannot make the mean exactly 170 (850 - 510 = 340 is not 240 plus a multiple of 3); the five sum to
852, 170 in integer division. Both survive exactly three heavy hits of 52.
