---
id: T-053
title: "Floor-1 essences and the first shared skill primitives: Burrow Gnome, Slime, stealth, ground zones, hard control, skill ids and the absorb hold"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/skills.gd, game/sim/status.gd, game/sim/sim.gd, game/data/essences.json]
depends: [T-006, T-050]
---

## Goal

Meets C7 (essences.json: one skill id for every passive and active, and a mechanic tag). Builds the primitives the catalogue needs most (the primitives table in docs/ROADMAP.md): stealth with threat clear (the Burrow Gnome, and the Goblin Slinger's Soft Step on the same code), ground zones (the Slime pool), the hard-control set of Status Effects (root, pin broken by damage, stun, 90 ticks of immunity after hard control ends, wardens immune, variants at half length) and the DoT refresh-or-stack rules. No duplicates now compares skill ids, so the shared skills of later essences block each other. Absorption becomes touch plus a 20-tick Interact hold, cancelled by damage or by moving off (Essence Rules).

## Definition of done

- [ ] The Burrow Gnome and Slime essences absorb and give their passive and each colour's active with the notes' numbers
- [ ] Status tests for each hard control and DoT rule; SIM_VERSION bumped; the client told about the hold (message client)

## Notes

Milestone M2. Design: Essence Rules, Burrow Gnome Essence, Slime Essence, Status Effects.
