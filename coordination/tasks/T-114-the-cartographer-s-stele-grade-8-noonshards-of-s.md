---
id: T-114
title: "The Cartographer's Stele: grade-8 noonshards of Stele monsters kept as offerings, and an offering that redraws the party's opening 70 to 10"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-28 19:00 UTC
touches: [game/sim/, game/data/monsters.json, game/data/items.json, game/data/floors.json]
depends: [T-112, T-113, T-082]
---

## Goal

Meets C12 M4 and C7 M4. monsters.json `stele` names the rift a kind's grade-8 noonshard favours (Sabre Cat and Werewolf: the Rimehollow; Gravefiend: Sanguine Bastion; Cairn Golem: the Verdigris Shaft; Shale Wyrm: the Iron Barrow). Such a shard is picked up whole as the offering good `offering_<rift>` (items.json kind `offering`) outside the shard split and is carried out in `goods`. In the Stele chamber a delver carrying one holds Interact still for 30 ticks within 24 px of the Stele, before the copy's quake tick and before any mouth has opened, once per run: the offering is spent and the copy's opening is redrawn by C12 M4 (a rift always opens; the favoured rift weighs 70 and every other eligible rift 10; the quake tick and the anchor stay the scheduled ones). Refused and not spent when late, when the run already offered, or when the favoured rift's bit is set in `rift_cooldown`. Events `stele` and `stele_refused`; the result's `stele`.

## Definition of done

- [x] Tests for the redraw on C12 M4's worked example and for each refusal
- [x] An offering carried out, banked and carried in on a later Bell's sheet is laid on the Stele in a test run

## Notes

Milestone M4. Design: Hidden Pieces (the Stele table), Rift Rules, Noonshards. The lead settled Hidden Pieces' 70 to 10 over Rift Rules' +30 and Noonshards' 3 to 1 tickets, keyed by the dropping monster (T-112).

2026-11-28 (andria+claude): on main (SIM_VERSION 39). monsters.json stele (Sabre Cat and Werewolf: the Rimehollow; Gravefiend: Sanguine Bastion; Cairn Golem: the Verdigris Shaft; Shale Wyrm: the Iron Barrow); items.json offering_<rift> (numbers 39 to 42, kind offering, favours, 50 g); a Stele monster's grade-8 shard is picked up whole as its offering, outside the split, and carried out in goods; at the Stele, Interact held still 30 ticks within 24 px lays it: Seeds.offering_opening redraws by C12 M4 (70 to 10, quake and anchor kept), or stele_refused with why late, offered or cooldown, the offering kept. Choice to confirm: the eligible rifts skip drafts (a sheet with no map cannot be entered), so on Floor 1 only the Rimehollow is eligible until T-115, T-117 and T-118 fill theirs.
