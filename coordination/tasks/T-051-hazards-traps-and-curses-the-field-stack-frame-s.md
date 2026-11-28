---
id: T-051
title: "Hazards, traps and curses: the field-stack frame, six traps, detection and disarm, curse stacks and Withered"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-28 02:44 UTC
touches: [game/sim/hazards.gd, game/sim/traps.gd, game/sim/delver.gd, game/data/traps.json]
depends: [T-049, T-047]
---

## Goal

Meets C7 (traps.json) and C11 (curses). Generalises the slice's hypothermia into the field-stack frame of Hazards (gain and loss intervals and stages; Heat, Blight and Gloom as data for later floors). Traps: the goblin snare, spike plate (20/26/32/38/46 by band), dart wall, pitfall (15 fixed), alarm and curse rune (+3 stacks), each telegraphed for at least 15 ticks (24 for a trap worth half the Baseline HP); detection radius 24 + 2 x SIX, disarm 45 ticks, rooms / 3 + floor / 2 traps per zone. Curses by the rule the lead settles in T-047 (default: 30-stack limit, no effect below 15, Withered at 15 or more, stacks added n x (100 − MR ÷ 2) ÷ 100 and at least 1, stacks under 15 fade at Noonfall); the stacks that persist are reported per delver in C11 for the chain (T-066).

## Definition of done

- [x] Tests for each trap, the detection and disarm rules and Withered; a cursed delver's persistent stacks reach result.json
- [x] The Rimehollow's hypothermia tests pass unchanged on the new frame; SIM_VERSION bumped

## Notes

Milestone M2. Design: Hazards, Status Effects, Stats and Sub-stats. Needs the lead's curse decision (T-047).

2026-11-28 (andria+claude): landed. fields.json (hypothermia moved from rifts.json, with heat, blight
and gloom as data; Sim.field_step is the one counter rule), traps.json (six traps), Trap entities on a
Bell floor (rooms / 3 + floor / 2 a zone, edge pitfalls), detection at 24 + 2 x SIX, disarm by 45
ticks of Interact beside a drawn trap, curse stacks (MR resists, 30 at most, Withered from 15 at 90% of
every Body sub-stat), a sheet's `curses` start the run, and C11 `curses` in each delver's result.
Choices: Floor 1's trap kinds by region (north goblin snares, east spike plates and alarms, south spike
plates and dart walls, west curse runes and spike plates, the outer edge pitfalls); a dart wall's
lane is its room's row, three tiles tall, and each delver in it takes one dart; a fallen delver
holds the "fallen" status (no walking or rolling) for 90 ticks; the alarm calls the nearest
roaming pack. Heat, blight and gloom need exposure tiles that later floors bring.
