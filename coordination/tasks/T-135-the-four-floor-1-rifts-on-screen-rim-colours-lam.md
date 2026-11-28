---
id: T-135
title: "The four Floor-1 rifts on screen: rim colours, lamps and oil, the lodestone's hum, the curse meter, fonts and rites, Grusk's thaw, and the Stele"
lane: client
status: open
owner: ""
claimed: 
touches: [game/scenes/, game/assets/]
depends: [T-114, T-115, T-117, T-118, T-119, T-076]
---

## Goal

From Sim.events and the read-only views (C1 M4): the portal's rim (iron grey for Halrec, crimson for the Duke) and the troll in the ice seen from the door; the Forsworn Curse meter with its stages and the Mark on the character card; fonts, the basin and the anvil with their channels and the rite's moment; lamps, oil gauges, shutters and Blackdamp clouds in the dark; the lodestone's hum and slide; Exposed and Hallowed; Grusk's Thawing tell; the Stele chamber, the offering and its refusal. The effects map gains each new attack (the art exists).

## Definition of done

- [ ] Each rift plays on screen from a recorded log
- [ ] Every new M4 rift event is drawn or heard

## Notes

Milestone M4. Design: the four rift notes and their wardens, Telegraphs and Fairness.
- Review sweep (lead): cues.json has placeholder rows (marked "placeholder": "T-135", borrowed sounds) for stele, stele_refused, curse_stage, device (font), lasting_mark, break and health_rewind so the world checks pass; give them their own sounds and effects (tools/audio/write_cues.py).
