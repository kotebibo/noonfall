---
id: T-181
title: "Reference pilots for the M4 fights: every Oath broken solo, the Verdigris side tunnel, and five pilots against both floor lords"
lane: client
status: open
owner: ""
claimed: 
touches: [game/sim/pilot.gd, game/sim/pilot_run.gd, game/sim/tests/pilot_acceptance.py, game/sim/tests/pilot_checks.gd]
depends: [T-180]
---

## Goal

The pilot work that leaves the M4 sim tasks: T-115's solo pilot that breaks every Oath and clears the Sanguine Bastion; T-117's pilot run of the Verdigris Shaft through the side tunnel; T-122's five reference pilots measuring each floor lord's clear time at five players against its 12,600-tick enrage (Risks row 8: a five-player Morrowgrim needs about 34 damage per delver per second); and pilots that play devices, the dark and the race mechanics well enough for T-126's band I Margin Rule.

## Definition of done

- [ ] A solo pilot clears the Sanguine Bastion breaking every Oath (T-115's first box)
- [ ] A pilot run of the Verdigris Shaft through the side tunnel saves ticks against the main path (T-117's second box)
- [ ] Five pilots' clear times for Morrowgrim and Old Hollowmaw at five players against 12,600 ticks, sent to the lead before the numbers freeze (T-122's second box)

## Notes

- Builds against C1 M4 and P9 (contract) with the content on main (pilot_run.gd --rift); the lords are sim's T-122, not landed: build their play against T-121's floor-lord frame (on main) and join with T-122 when both land (lead's integration check, T-185). The Bastion and the Shaft are on main (T-115 part 3, T-117).
- New on 2026-11-29 for the re-split: pilot work is the client lane's (game/sim/pilot.gd, pilot_run.gd). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
