---
id: T-110
title: "Status Effects as one table: status.gd and statuses.json for delvers and monsters (T-053's hard control and DoT primitive, ahead of T-050)"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-27 23:55 UTC
touches: [game/sim/status.gd, game/data/statuses.json, game/sim/sim.gd, game/sim/delver.gd, game/sim/monster.gd]
depends: [T-006]
---

## Goal

Status Effects' rules in one place, so the M2 essences and monsters add statuses as data: lengths after resistance with the 25% floor, refresh / none / stacks, hard control with 90 ticks of immunity per status, wardens immune and variants at half, family element resistance and immunity, damage over time with band columns, light to heavy poison, Adaptability's fade, the slow cap, Pin broken by damage, Paralysis.

## Definition of done

- [x] Root, Stun, Pin, Paralysis, Numb, Chill, light and heavy poison and Bleeding run from statuses.json on delvers and monsters; status tests for each rule; SIM_VERSION bumped; vectors regenerated

## Notes

