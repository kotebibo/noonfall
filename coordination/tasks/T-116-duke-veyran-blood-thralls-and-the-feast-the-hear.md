---
id: T-116
title: "Duke Veyran: Blood Thralls and the Feast, the Heart, Mist Step, and the Vampire essence with Undying Heart"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/, game/data/monsters.json, game/data/essences.json, game/data/rifts.json]
depends: [T-115, T-085]
---

## Goal

Meets C7 M4. The Duke as sanguine_bastion's variant (a draw mod 100 below 10, the crimson rim, never rolled in a sealed rift) and as the warden of rift 6 sanguine_bastion_veyran, the band II sealed form a pool names. Rapier Thrusts, Crimson Arc and Mist Step on a mark; in phase 2 the Thralls by the pack row (bled Ossuary Knights in the six alcoves, in order) and the Feast at cycle tick 390 (3 times each Thrall's remaining health, at most 480 each); in phase 3 the Heart over the altar (5% of his maximum, holy 150; while it beats he cannot fall below 1 HP and regains 1% every 60 ticks to 20%). The Vampire essence (warden, 225 bp, `rated` 5 as T-047 settled, pending the owner's confirmation listed in T-112): Undying Heart as the one reprieve per descent of T-085, Blood Mark, Red Thirst and Borrowed Blood.

## Definition of done

- [ ] The Feast and the Heart tested with the note's worked figures; the reprieve never stacks with a relic's
- [ ] The Duke note's never-dodges figure against band II's 240 reproduced; SIM_VERSION bumped

## Notes

Milestone M4. Design: Boss - Duke Veyran, Vampire Essence, Warden and Floor-Lord Essences. Owner: the Vampire's band (T-112 recommends band II, rated 5).
- 2026-11-29 (lead, re-split for parallel work): Ids fixed by P11 (the art already uses them): duke_veyran with rapier_thrusts, crimson_arc, mist_step, feast and heart, and blood_thrall; essence actives blood_mark, red_thirst and borrowed_blood; boss_state heart (C1 M4). The client draws them meanwhile from C1's events and its fallback; joins at T-185.
