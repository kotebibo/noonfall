---
id: T-055
title: "The haul: noonshards in the Hollow, carry weight, the pickup split, and the contribution and idle counters"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/sim.gd, game/sim/delver.gd, game/sim/shard.gd, game/sim/resim.gd, game/data/monsters.json]
depends: [T-048, T-025]
---

## Goal

Meets C11 as amended (each delver gains shards carried out, contribution counters and the idle flag). Noonshards drop on the kill tick in the fixed order of Monster Drops (first-kill XP, noonshard, essence roll), worth the grade's value (20 to 500,000; variant 150%, warden x30) scaled by the party's shard row (100/160/220/280/340%) and spread across a pack with the remainder on the last kill; picked up within 24 px and split across eligible members with the remainder carried forward. Carry capacity 30 kg + 1 kg per STR; Laden above 60% (speed x 90 ÷ 100, roll recovery 6 ticks) and Overloaded. What a living delver holds at Noonfall is its haul; the dead lose theirs (remains are M3). Counters per delver of damage dealt, healing given and damage blocked under Guard, and the idle rule: 900 consecutive neutral ticks on a living slot sets the run's idle flag (Anti-bot and Anti-collusion).

## Definition of done

- [ ] A Lantern Caves run reports each delver's shards in result.json; the split and its remainder are tested
- [ ] The counters and the idle flag are in the state hash and in C11; SIM_VERSION bumped

## Notes

Milestone M2. Design: Noonshards, Loot Rules, Party Scaling, Anti-bot and Anti-collusion. Shards are plain counts in the sim; earned and marked exist only on the server (C14).
