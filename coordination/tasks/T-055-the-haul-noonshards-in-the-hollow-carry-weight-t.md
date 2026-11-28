---
id: T-055
title: "The haul: noonshards in the Hollow, carry weight, the pickup split, and the contribution and idle counters"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-28 03:03 UTC
touches: [game/sim/sim.gd, game/sim/delver.gd, game/sim/shard.gd, game/sim/resim.gd, game/data/monsters.json]
depends: [T-048, T-025]
---

## Goal

Meets C11 as amended (each delver gains shards carried out, contribution counters and the idle flag). Noonshards drop on the kill tick in the fixed order of Monster Drops (first-kill XP, noonshard, essence roll), worth the grade's value (20 to 500,000; variant 150%, warden x30) scaled by the party's shard row (100/160/220/280/340%) and spread across a pack with the remainder on the last kill; picked up within 24 px and split across eligible members with the remainder carried forward. Carry capacity 30 kg + 1 kg per STR; Laden above 60% (speed x 90 ÷ 100, roll recovery 6 ticks) and Overloaded. What a living delver holds at Noonfall is its haul; the dead lose theirs (remains are M3). Counters per delver of damage dealt, healing given and damage blocked under Guard, and the idle rule: 900 consecutive neutral ticks on a living slot sets the run's idle flag (Anti-bot and Anti-collusion).

## Definition of done

- [x] A Lantern Caves run reports each delver's shards in result.json; the split and its remainder are tested
- [x] The counters and the idle flag are in the state hash and in C11; SIM_VERSION bumped

## Notes

Milestone M2. Design: Noonshards, Loot Rules, Party Scaling, Anti-bot and Anti-collusion. Shards are plain counts in the sim; earned and marked exist only on the server (C14).

2026-11-28 (andria+claude): landed. Shard (shard.gd) drops on every kill after first-kill XP and
before the essence roll: value x shards% / pack% (the pack's remainder on its last kill of that kind),
or the multiple (variant 150%, Named 300%, warden x30, lord x100) x shards% / 100; minions drop none.
Pickup within 24 px by an eligible member pays every eligible member (V + R) / m at once, the rest
carried forward. Shares weigh their grade's grams; load against 30 kg + STR: Laden over 60% (x90%
speed, roll recovery 6), Overloaded over 100% (exhausted). C11 shards (the living only), portals (empty
in M2), contribution {damage, healing, blocked} and idle (900 neutral records in a row; result idle
if any delver).
