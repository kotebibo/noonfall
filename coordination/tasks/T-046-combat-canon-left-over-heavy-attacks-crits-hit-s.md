---
id: T-046
title: "Combat canon left over: heavy attacks, crits, hit-stun, the fixed roll and stamina in hundredths"
lane: sim
status: review
owner: "andria+claude"
claimed: 2026-11-27 21:50 UTC
touches: [game/sim/, game/data/, docs/vectors/]
depends: [T-024]
---

## Goal

Canon sections 4 and 7, Damage and Armour, Controls and Feel, and Stamina and Soul Power, which no other task covers. Heavy attack: base x2, wind-up and recovery x2, 15 stamina, the heavy reach of each family; open question: the Vanguard's right button is Guard. Critical hits: LCK / 4 percent, capped at 15, one seeded stream per slot, one draw per target in entity order. Hit-stun reduced by PAIN / 10 (up to -6) and knockback reduced by WGT. The roll always covers 56 px (5 px on each immune tick, then 2, 2, 1, 1), with FLX shortening only the 4 recovery ticks (-1 per 10, up to -4), and a new roll waits 10 ticks after immunity ends. Stamina stored in hundredths: 200 x (100 + END) / 100 every 3 ticks after 30 idle ticks. Exhaustion also blocks the heavy attack.

## Definition of done

- [ ] Each rule has a test with the canon worked example; SIM_VERSION bumped; vectors regenerated

## Notes
- 2026-11-27 22:02 UTC: On sim/T-046-combat-canon (PR). 1376 checks; SIM_VERSION 11.
