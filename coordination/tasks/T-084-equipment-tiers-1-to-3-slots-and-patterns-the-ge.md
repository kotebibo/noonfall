---
id: T-084
title: "Equipment: tiers 1 to 3, slots and patterns, the gear audit, weight states and the 150-tick change"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-28 06:37 UTC
touches: [game/sim/budget.gd, game/sim/delver.gd, game/sim/sheet.gd, game/data/items.json, game/sim/test_margin.gd]
depends: [T-079, T-056]
---

## Goal

Meets C7 (patterns and tiers in items.json) and C9 (items with slot, tier, pattern, asset and wear). Equipment Tiers: the slots weapon, off-hand, body, head, hands, feet and two trinkets; units 2/2/3/1/1/1/1/1 at 5 x tier bp; gear score at most 60 x the highest tier worn; offence only on the weapon line; weapon base 10/12/14 by tier with the family scaling. Budget.audit(sheet) in budget.gd (ERR_BASE, ERR_TRAINING, ERR_ESSENCE, ERR_GEAR, ERR_RITES, ERR_TOTAL) refuses a sheet at Sim.create, as the verifier and the server will. Weight states Light, Laden and Overloaded. Changing gear in the Hollow is a 150-tick channel standing still, refused if the audit would fail. test_margin adds gear corners at band I's tier.

## Definition of done

- [x] Audit tests for each error; a sheet over budget is refused by Sim.create and by resim.gd
- [x] test_margin passes with band I gear; SIM_VERSION bumped

## Notes

Milestone M3. Design: Equipment Tiers, Stat Budget.

2026-11-28 (andria+claude): landed. items.json: weapons with slot, units 2, share, hands and the edge /
brute / balance patterns; offhand, body, head, hands, feet and trinket entries with their patterns
(every line nets 5 x units x tier bp, positives at most twice); the grip (a two-hander's off-hand half).
bands.json gear {tier, base, unit_price, durability, material}, relics {worn, allowance, best},
offence_share. Sheet.check: slot, pattern, tier, wear, asset, button, essence, colour, rift and the
refusals of C9 M3. Budget.audit (budget.gd): ERR_BASE, ERR_TRAINING, ERR_ESSENCE, ERR_GEAR, ERR_RELICS, run
by Sim.config_error (so by Sim.create and resim.gd) against the place's band. Worn lines and tiered
weapon bases; weight by pattern. The gear change: Skill page + Interact, 150 ticks still, refused when
the audit would fail. docs/vectors/audit.json (19 cases). Choices: the audit cannot check race
ceilings (a C9 sheet sums dealt and trained points, and a dealt point may stand above a ceiling), so
the program's train enforces them; ERR_RITES and ERR_TOTAL wait for rites and totals on the sheet.
