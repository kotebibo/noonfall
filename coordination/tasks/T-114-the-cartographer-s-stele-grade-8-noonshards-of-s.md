---
id: T-114
title: "The Cartographer's Stele: grade-8 noonshards of Stele monsters kept as offerings, and an offering that redraws the party's opening 70 to 10"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/, game/data/monsters.json, game/data/items.json, game/data/floors.json]
depends: [T-112, T-113, T-082]
---

## Goal

Meets C12 M4 and C7 M4. monsters.json `stele` names the rift a kind's grade-8 noonshard favours (Sabre Cat and Werewolf: the Rimehollow; Gravefiend: Sanguine Bastion; Cairn Golem: the Verdigris Shaft; Shale Wyrm: the Iron Barrow). Such a shard is picked up whole as the offering good `offering_<rift>` (items.json kind `offering`) outside the shard split and is carried out in `goods`. In the Stele chamber a delver carrying one holds Interact still for 30 ticks within 24 px of the Stele, before the copy's quake tick and before any mouth has opened, once per run: the offering is spent and the copy's opening is redrawn by C12 M4 (a rift always opens; the favoured rift weighs 70 and every other eligible rift 10; the quake tick and the anchor stay the scheduled ones). Refused and not spent when late, when the run already offered, or when the favoured rift's bit is set in `rift_cooldown`. Events `stele` and `stele_refused`; the result's `stele`.

## Definition of done

- [ ] Tests for the redraw on C12 M4's worked example and for each refusal
- [ ] An offering carried out, banked and carried in on a later Bell's sheet is laid on the Stele in a test run

## Notes

Milestone M4. Design: Hidden Pieces (the Stele table), Rift Rules, Noonshards. The lead settled Hidden Pieces' 70 to 10 over Rift Rules' +30 and Noonshards' 3 to 1 tickets, keyed by the dropping monster (T-112).
