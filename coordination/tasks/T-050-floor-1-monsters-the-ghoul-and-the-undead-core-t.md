---
id: T-050
title: "Floor 1 monsters: the Ghoul and the undead core, the Burrow Gnome, the Slime and its Split, roaming packs and respawn"
lane: sim
status: done
owner: "andria+claude"
claimed: 2026-11-28 02:09 UTC
touches: [game/sim/ai.gd, game/sim/monster.gd, game/sim/combat.gd, game/data/monsters.json]
depends: [T-049, T-007]
---

## Goal

Meets C7 (monsters.json gains archetype, traits, affinity overrides and a data-driven attack list). The rest of Floor 1's roster from the family notes: the Ghoul (undead core: collapse for 90 ticks at 0 HP, core HP 20% of max, fire x150 on the core, a holy killing blow skips it, XP and loot at true death only), the Burrow Gnome (ambusher: hidden outside light and outside 24 + 2 x SIX px, rehides after 300 ticks, its opening strike lost if struck first) and the Slime (anywhere: Split, Corroded −2 PR a stack up to 5, trails −20% speed, blunt and piercing resisted). The family affinity matrix and the Ethereal, Rime and Shade traits as data. Roaming packs walk a seeded loop at half speed, sound a horn 90 ticks before each growth step (members = min(base + 3, base + ticks ÷ G), G = close ÷ 6, base 2 on Floor 1). Respawn: a room pack 3,600 ticks after its last member dies if no delver is within 480 px, else checked every 150 ticks.

## Definition of done

- [x] Each monster's signature rule has a test with the family note's numbers; first-kill XP and the first-lesson orb work for the Burrow Gnome and the Slime
- [x] A five-player run of the whole floor stays inside the per-tick budget measured in T-061; the number is written in this task

## Notes

Milestone M2. Design: Family - Undead, Family - Fey, Family - Aberrations, Monster Behaviours, Monster Drops, Damage Types and Affinities. Variants, elder strains and the Named wait for M5.

2026-11-28 (andria+claude): landed. families.json (the twelve rows of Damage Types and Affinities),
traits.json (ethereal, rime, shade, undead_core, glimmer, split), monsters.json archetype / traits /
affinity (the resist and weak lists are gone), the Ghoul (core), the Burrow Gnome (ambusher, Glimmer),
the Slime (Corroded, trails, Split into slime_copy), roaming packs, room-pack respawn.

**Per-tick cost (the number for T-061).** A five-player Bell descent of the whole Floor 1 (192
monsters at the start, the reference pilot, game/sim/tests/floor_cost.gd) costs 2.3 ms per tick on
average and 12.5 ms at worst on an i7-13620H, headless, sim only; state_hash is 4.5 ms (every 30
ticks). A whole 21,600-tick floor re-runs in about 50 s on one core. Most of it is monster AI;
the biggest single item is A* (Grid.find_path, about 7 ms for a 94-tile path), the first thing to
speed up if T-061's budget needs it.

Choices where the notes are silent: one Slime in each of the six regions (the four zones, the
centre, the outer edge), its room from child(region seed, "single"); a roaming pack's route is its
zone's rooms in an order from child(zone seed, "roam"), which also draws each member's kind; the
leader paths once per leg and the others walk 24 px behind the one ahead. The variant leader at the
third growth step waits for variants (M5). The Burrow Gnome and Slime essences have their stat lines
and colours (so first-lesson orbs drop); their skills come with T-053. The Ghoul has no essence.
