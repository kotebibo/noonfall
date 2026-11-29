---
id: T-115
title: "Sanguine Bastion: the Forsworn Curse and fonts, the Forsworn Mark, Ser Halrec's Oath of Ruin and its break window; Ossuary Knight, Charnel Golem and Hollow Mail with their essences"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-28 19:06 UTC
touches: [game/sim/, game/data/rifts.json, game/data/monsters.json, game/data/essences.json, game/data/fields.json, game/data/marks.json]
depends: [T-113, T-051]
---

## Goal

Meets C7 M4, C9 M4 and C11 M4. The sheet of sanguine_bastion (rift 3; weight 0, offering 1): gatehouse, bailey, chapel and the great hall. The Forsworn Curse as fields.json `forsworn`: one stack per damaging hit taken, blocked hits too, not damage over time or the collapse; at 5, 10 and 15 stacks damage dealt is 90, 80 and 70%; under 15 they clear on leaving. Two fonts (devices: a 30-tick channel, 5 stacks off, once per delver each). The Forsworn Mark (marks.json number 1: STR -3, BON -3) reported in C11 `marks` for a delver who leaves the rift with 15 stacks, and applied from a sheet's `marks`. Ser Halrec on warden.gd: Oathblade Cut, Perjury Lunge, Shackle Ring and the Oath of Ruin with break points (a rear heavy 2, any other heavy 1, a warden interrupt 2) in each phase's window, the 3 x 16 dark and 3 stacks on a failure; the 10% Duke variant drawn at the opening with the iron grey and crimson tells (the Duke himself is T-116). Hollow Mail, Charnel Golem and Ossuary Knight with their essences at 5% inside; Halrec's essence roll gives the warden Ossuary Knight (150 bp, rated 5, band II).

## Definition of done

- [x] Halrec's rotations and break windows tested tick by tick (the solo pilot clear that breaks every Oath moved to client T-181)
- [x] A 15-stack delver's Mark reaches C11 and a sheet with `marks` plays with the packet; SIM_VERSION bumped

## Notes

Milestone M4. Design: Rift - Sanguine Bastion, Boss - Ser Halrec the Forsworn, Ossuary Knight Essence (warden form written in T-112), Charnel Golem Essence, Hollow Mail Essence. Interrupt and break windows are the roadmap's M4 primitive, reused by the Last Vigil and the Mute Sovereign.

2026-11-28 (andria+claude): part 1 of 4 on main (SIM_VERSION 40): fields.json forsworn (a stack per monster hit, blocked too, to 15; 90/80/70% dealt), the font device (30-tick channel, 5 off, once per delver per font; the map lists device places), marks.json forsworn (number 1, STR -3, BON -3, lift 2,000), the sheet key marks (C9 M4) with its packet, C11 marks (and rites [] and rawServed 0 for the shape), events curse_stage, device, lasting_mark. Next: the three monsters and essences, then Ser Halrec and the map, then the pilot.

2026-11-28 (andria+claude): part 2 of 4 on main (SIM_VERSION 41): monsters.json hollow_mail (23: plate ambusher, Portcullis Cut, Rewind once a life by trait health_rewind), charnel_golem (24: undead ambusher at the altar, Flesh Burst, acid on melee attackers by trait acid_splash, a Forsworn hit), ossuary_knight (25: three orders seeded at spawn: red heals 10%, white Marrow Lance, grey a 30% ward each 150 ticks); essences.json hollow_mail (13: Bloodless, Rewind of the gear record 900 to 1,199 ticks old), charnel_golem (14: Acid Blood, Flesh Burst), ossuary_knight (15: Bloodless; red Leech Strike, white Marrow Lance, grey Bone Ward). Next: Ser Halrec and the map, then the pilot.

2026-11-28 (andria+claude): part 3 of 4 on main (SIM_VERSION 42): the sanguine_bastion sheet (gatehouse, bailey, chapel, great hall; doors on clears; the well and the chapel font; fields forsworn; monsters 810 solo against the warden's 3,300; warden ser_halrec; tell iron_grey; variant duke_veyran at 10, crimson; relics gravecheat), RiftSheet.check passing; Ser Halrec (monsters.json 26, the undead row without its core) on warden.gd with Oathblade Cut, Perjury Lunge (a charge whose line follows its mark to 12 ticks before the dash, 160 px), Shackle Ring (a ring 40 to 104 px) and the Oath of Ruin (stride, 90-tick channel, per-phase windows 60-89, 66-89, 42-89 needing 2, 2, 4 points: a rear heavy 2, another heavy 1, a warden interrupt 2; a failure is three hits of 16 dark and a Forsworn stack each), 45-tick kneels between phases, stalk by threat; his essence the warden Ossuary Knight (16, 150 bp, rainbow). The Duke variant draw waits for T-116 (no monster yet). Left: the reference pilot that breaks every Oath and clears solo.

2026-11-28 (andria+claude): part 4 (the reference pilot) waits: the generic flawless pilot dies solo in the gatehouse by tick 464 (Vanguard) and 638 (Striker) to the two Hollow Mails (PR 50, slashing 50%: an axe does a third). A pilot that clears the keep alone and breaks every Oath is the pilot work asked about on the Margin gate; Halrec's rotations and break windows are tested tick by tick (the first half of box 1).
- 2026-11-29 (lead, re-split for parallel work): The pilot clear moved to client T-181 (pilot work is the client lane's). `break` carries needed and broken and is also sent for a failed Oath (C1 M4, P10; the client's message of 2026-11-28 22:17); the fonts' device fields are in T-182. T-112 (lead) is done. Joins with client T-135 and T-181 at the lead's integration check (T-185).

2026-11-29 (andria+claude): done. `break` carries `needed` and `broken` (C1 M4, P10): sent with broken true when the points reach the window's need, and with broken false on the channel's last tick when an Oath fails (before its three hits); tested both ways. Events only, so SIM_VERSION stays. The Duke variant draw is T-116's; the solo pilot clear is client T-181's.
