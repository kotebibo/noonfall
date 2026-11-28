---
id: T-080
title: "Light, hunger and consumables: torches, flares, rations, draughts, the item buttons and the dark telegraph rule"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-28 03:21 UTC
touches: [game/sim/light.gd, game/sim/delver.gd, game/sim/sim.gd, game/data/items.json]
depends: [T-048, T-079]
---

## Goal

Meets C7 (consumables in items.json with price, weight and carry limit) and C9 (items carried). Light and Hunger: 32 px unlit, 96 px with a lit torch, plus VIS (cap 48); a lit torch adds 32 px to the distance at which monsters notice its carrier, relighting takes 30 ticks and deep water puts it out; flares light 240 px for 600 ticks, are thrown 160 px, land after 15 ticks and lure idle monsters within 320 px; light is shared per party by distance only. Satiety starts at 1,000 at the gate and drains 1 per 30 ticks: Hungry at 250 (stamina regeneration 15 per second, natural regeneration every 600 ticks), Starving at 0 (10 per second, 1 fixed per 90 ticks, never below 1 HP); a ration is a 60-tick stand broken by damage, +400. Draughts (small, medium, great, grand, soul) with their staggers and the 900-tick refusal, antidote, bandage. ITEM_1 and ITEM_2 use the two set buttons; a 60-tick rummage swaps them. An attack that starts outside every light warns for at least 24 ticks and emits a glint event.

## Definition of done

- [x] Tests for each light and hunger number and every consumable
- [x] A party on a dark test floor gets glint events for every attack from the dark; SIM_VERSION bumped

## Notes

Milestone M3. Design: Light and Hunger, Consumables and Tools, Telegraphs and Fairness.

2026-11-28 (andria+claude): landed. Satiety 1,000 at every start (C1 M3), the drain, Hungry and Starving
(stamina 15 and 10 a second, natural regeneration REG every 300 / 600 ticks, a quarter in a fight; 1
fixed a 90 ticks never below 1 HP); light (32 / 96 + VIS to 48), lights() and is_lit() (rifts and
practice spaces lit; a Bell floor lit in its crystal rooms and by every source); the dark rule (at
least 24 ticks and a glint); torches (+32 px notice); flares; rations, draughts (stagger, 900-tick
refusal), antidote, bandage, soul draught; ITEM_1 and ITEM_2 from the sheet's button; the rummage;
items.json price, weight, carry, limit and sold. Choices, sent to the lead: a torch is lit or put out
by holding Interact still for 30 ticks away from a trap or the mouth (the notes give it no button);
a rummage is SKILL_PAGE + ITEM_n and moves the next consumable stack in pack order onto button n (C2
cannot name a stack); damage breaks a ration and a rummage, not an antidote or bandage channel (or
heavy poison's own pulses would make the antidote useless); Floor 1's corridors are dark between
its crystal rooms.
