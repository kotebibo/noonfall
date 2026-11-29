---
id: T-116
title: "Duke Veyran: Blood Thralls and the Feast, the Heart, Mist Step, and the Vampire essence with Undying Heart"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-29 00:09 UTC
touches: [game/sim/, game/data/monsters.json, game/data/essences.json, game/data/rifts.json]
depends: [T-115, T-085]
---

## Goal

Meets C7 M4. The Duke as sanguine_bastion's variant (a draw mod 100 below 10, the crimson rim, never rolled in a sealed rift) and as the warden of rift 6 sanguine_bastion_veyran, the band II sealed form a pool names. Rapier Thrusts, Crimson Arc and Mist Step on a mark; in phase 2 the Thralls by the pack row (bled Ossuary Knights in the six alcoves, in order) and the Feast at cycle tick 390 (3 times each Thrall's remaining health, at most 480 each); in phase 3 the Heart over the altar (5% of his maximum, holy 150; while it beats he cannot fall below 1 HP and regains 1% every 60 ticks to 20%). The Vampire essence (warden, 225 bp, `rated` 5 as T-047 settled, pending the owner's confirmation listed in T-112): Undying Heart as the one reprieve per descent of T-085, Blood Mark, Red Thirst and Borrowed Blood.

## Definition of done

- [x] The Feast and the Heart tested with the note's worked figures; the reprieve never stacks with a relic's
- [x] The Duke note's never-dodges figure against band II's 240 reproduced; SIM_VERSION bumped

## Notes

Milestone M4. Design: Boss - Duke Veyran, Vampire Essence, Warden and Floor-Lord Essences. Owner: the Vampire's band (T-112 recommends band II, rated 5).
- 2026-11-29 (lead, re-split for parallel work): Ids fixed by P11 (the art already uses them): duke_veyran with rapier_thrusts, crimson_arc, mist_step, feast and heart, and blood_thrall; essence actives blood_mark, red_thirst and borrowed_blood; boss_state heart (C1 M4). The client draws them meanwhile from C1's events and its fallback; joins at T-185.

2026-11-29 (andria+claude): part 1 of 2 on main (SIM_VERSION 53): duke_veyran (monsters 33: grade 5, 9,600 solo, radius 17 by the client footprint, the undead row without core plus fire 150, speed 3 px a tick) on warden.gd with his three phases and the note's rotations (360, 600, 360): Rapier Thrusts (three 49 x 12 lines, 12-tick telegraphs, 20 apart, 25 piercing, each at the nearest), Crimson Arc (120 degrees, 73 px, 76 slashing), Mist Step (untargetable for its 30 ticks, the 40 px circle on the threat target until 12 ticks before it lands, 76 dark); the Thralls (blood_thrall, monsters 34: 160, 1 px a tick, a 60 blunt swing after 24 ticks every 120; pack row 2 to 6 in the six alcoves in order) and the Feast at 390 (3 x each Thrall's health, at most 480, event feast {monster, healed}); the Heart (veyran_heart, monsters 35) rising as the 20% roar begins with 5% of his maximum, holy and blunt 150, boss_state heart: while it beats he cannot fall below 1 and regains 1% every 60 ticks to 20%. Rift 6 sanguine_bastion_veyran is the Bastion's full sheet, sealed, band II, the Duke at (256, 88); the Bastion's 10% variant now fields him. Next: the Vampire essence (Undying Heart as the one reprieve, Blood Mark, Red Thirst, Borrowed Blood).

2026-11-29 (andria+claude): part 2 of 2, done (SIM_VERSION 54): essences.json vampire (22: warden, grade 5, `rated` 5 so band II, 225 bp; REG 5, MR 3, RES_DARK 12, SOUL 2, PR 1, STR 2, AGI 2, MSN 3, RST -8, RES_HOLY -12, RES_FIRE -12). Undying Heart (passive kind undying) is the descent's one reprieve beside a reprieve relic (the relic's is taken first, never both): a lethal hit leaves 1 HP and he cannot fall below 1 for 30 ticks. Blood Mark (kind life_mark): the enemy nearest the aim within 160 px for 300 ticks, 10% of the damage dealt to it back, 6 a hit at most. Red Thirst (kind thirst_regen): a pulse every 30 ticks for 300, 1 + 1 per full 20% missing, 5 at most (35% health: 4 a pulse, 40 in all). Borrowed Blood (kind skill_theft) is refused unless its Blood-Marked target is a variant or Named with a `borrowed` skill; no monster carries one yet, so the theft itself lands with the first that does (Monster Classes and Variants). margin.gd honours an essence's `rated`.
