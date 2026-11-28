---
id: T-104
title: "Inventory and equipment: slots, patterns, the audit preview, weight and wear"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 04:34 UTC
touches: [game/scenes/city/, game/scenes/hud/]
depends: [T-084, T-093]
---

## Goal

The equipment screen: eight slots, patterns and lines, the gear score against 60 x tier, an audit preview that names the error before the player commits, weight states, wear bars with the fade, repair at the forge panel; in the Hollow, the 150-tick change channel.

## Definition of done

- [ ] Equipping tier-1 and tier-2 pieces shows the same audit result as Budget.audit

## Notes

Milestone M3. Design: Equipment Tiers, Wear and Repair.

## Client status (2026-11-28, Konstantine+claude)

Built on the stand-in, ready for review: `equipment_panel.gd` (the eight slots with wear bars, each candidate's pattern line at its tier with the fade, the gear score against 60 x the highest tier worn, offence against 20 x tier, the relic count and allowance, the load, and an audit preview that names the error before PUT loadout), `forge_panel.gd` (tier-1 and tier-2 pieces ready-made at units x the tier's unit price; repair at missing x list / (2 x maximum), at most three; a relic mended on assay; salvage), `gear_audit.gd` (the preview: it calls the sim's `Budget.audit(sheet)` read-only the moment the class exists, and applies Equipment Tiers' rules 1, 3, 5 and 7 until then), `city_items.gd` (the patterns, lines, weights and `bands.json` gear tables of Equipment Tiers as a stand-in that gives way to `items.json`'s entries once T-084 adds them), and in the Hollow the HUD's 150-tick gear change bar and its `gear_change` and `wear` toasts. `city_checks.gd` checks the worked repair (8,000), the fade (90% at 124 of 540), plate at tier 3 (45), a bow with a shield and a grip with an axe refused, and the load.

Waits on: sim T-084 (the equipment entries and patterns in `items.json`, `bands.json` `gear`, `Budget.audit` and `docs/vectors/audit.json`, the delver's gear change field, the `gear_change` event) and T-086 (`wear`); net T-093 (the registry's wear, repairs and salvage). The DoD's "same audit result as Budget.audit" is met by construction once T-084 lands: the preview then shows the sim's verdict.
- 2026-11-28 04:37 UTC: On the stand-in: equipment, audit preview, forge, HUD gear channel; waits on sim T-084/T-086 and net T-093
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #53); the audit preview calls Budget.audit now that T-084 is on main, and the live check holds the preview's code equal to the server's.
