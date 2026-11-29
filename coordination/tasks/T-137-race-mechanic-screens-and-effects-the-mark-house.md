---
id: T-137
title: "Race mechanic screens and effects: the mark-house, the pact-ring, the brood-house, heart sets and Words, Raw Mark, clan senses and the beast, and the Last Gift"
lane: client
status: in-progress
owner: "Konstantine+claude"
claimed: 2026-11-28 23:48 UTC
touches: [game/scenes/, game/assets/, game/autoload/wallet.gd, game/autoload/mock_chain.gd]
depends: []
---

## Goal

The three halls on the ward map with their next step, price and needs (C15 M4); signing open_bloodline, set_heart and last_gift through the Wallet autoload (C10 M4); the heart set chooser between Bells; Raw Mark on the HUD with the ticks left to serve; the clan sense, the pact beast (the summon's sprite, the empower burst, the sharpened sense) and the Words on the skill pages; Dread Presence's radius; the Last Gift desk with the typed name and the second confirmation, its epitaph, and the next roll revealed holding the gift.

## Definition of done

- [ ] Each hall's flow against a test server and devnet
- [ ] Each race's effects from Sim.events

## Notes

Milestone M4. Design: Barbarians, Beastfolk, Dragonkin, Dunmarrow, C20.
- T-145 (client, 2026-11-29): the assets are in. Boss and knight art carry the sim's ids and move names (tools/art/simids.py; the Ossuary Knight's order picks monster/ossuary_knight_<order>), so the naming gaps above are closed; every placeholder cue row and borrowed skill sound is replaced by its own sound (tools/audio/sfx_m4.py); map_m4.json holds an effect for every M4 event (event:<type>[:<sub>]), the curse stages, Reeling, the Words, senses and pact beast; game/assets/sprites/devices.json maps every device kind to its sheet and states; icons for items, statuses, marks, rites and every race mechanic are icons/<id>. The world view plays any M4 event without a drawing of its own from its row and effect (world_view._on_m4_event) until this task draws it.
- 2026-11-29 (lead, re-split for parallel work): The Wallet autoload's open_bloodline and set_heart (from chain T-130) and last_gift (from chain T-132) are this task's now. Builds against C10 M4 and C20 (contract) with game/autoload/mock_chain.gd (the OFFLINE MOCK pattern); the halls against C15 M4 with CityMock and net's T-128 routes (done); the race effects against C1 M4's raw_mark, word and beast with the world view's fallback. Joins with chain T-162 and T-166, net T-163 and T-167, and sim T-123 to T-125 when they land (lead's integration check, T-185).
- 2026-11-28 23:48 UTC: On main with PR (client/T-136-lords-on-screen): BloodLayer draws C9 M4 blood (Barbarian marks on the sprite by stage and branch, raw glow; the pact beast at its side one size a stage with the clan sense ring; the Dragonkin heart by set and Dread Presence), the Last Gift epitaph (65,283) and the reveal's gift. Waits: sim T-123 to T-125 (Sheet.OPTIONAL_KEYS lacks blood, no beast summon), so drawing reads BloodLayer.preview from main.gd --party ... --blood until then; chain T-130 to T-132 for the halls' signing (the halls' screens on the net T-128 routes are next).
- 2026-11-29 02:45 UTC: This PR adds the race halls (Mark House, Pact-ring, Brood-house) on net's T-128 routes with the heart set and the Last Gift desk, and Wallet.open_bloodline, set_heart and last_gift (C10 M4). Waits: sim T-123 to T-125 (blood in the sheet), net's bloodline and heart routes and the program's T-130 to T-132 for signing.
