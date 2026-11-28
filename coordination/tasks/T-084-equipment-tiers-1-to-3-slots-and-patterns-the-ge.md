---
id: T-084
title: "Equipment: tiers 1 to 3, slots and patterns, the gear audit, weight states and the 150-tick change"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/budget.gd, game/sim/delver.gd, game/sim/sheet.gd, game/data/items.json, game/sim/test_margin.gd]
depends: [T-079, T-056]
---

## Goal

Meets C7 (patterns and tiers in items.json) and C9 (items with slot, tier, pattern, asset and wear). Equipment Tiers: the slots weapon, off-hand, body, head, hands, feet and two trinkets; units 2/2/3/1/1/1/1/1 at 5 x tier bp; gear score at most 60 x the highest tier worn; offence only on the weapon line; weapon base 10/12/14 by tier with the family scaling. Budget.audit(sheet) in budget.gd (ERR_BASE, ERR_TRAINING, ERR_ESSENCE, ERR_GEAR, ERR_RITES, ERR_TOTAL) refuses a sheet at Sim.create, as the verifier and the server will. Weight states Light, Laden and Overloaded. Changing gear in the Hollow is a 150-tick channel standing still, refused if the audit would fail. test_margin adds gear corners at band I's tier.

## Definition of done

- [ ] Audit tests for each error; a sheet over budget is refused by Sim.create and by resim.gd
- [ ] test_margin passes with band I gear; SIM_VERSION bumped

## Notes

Milestone M3. Design: Equipment Tiers, Stat Budget.
