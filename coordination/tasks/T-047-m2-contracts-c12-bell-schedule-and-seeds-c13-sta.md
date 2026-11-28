---
id: T-047
title: "M2 contracts: C12 Bell schedule and seeds, C13 stamped events, and the M2 amendments to C1, C3, C4, C5, C7, C9, C10 and C11"
lane: lead
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 00:43 UTC
touches: [docs/CONTRACTS.md]
depends: []
---

## Goal

Write the contracts M2 is built against, ahead of the code as on 2026-11-27, each ending with Code that must change by lane. C12: bell_id = unix seconds / 1800, the 9,000-tick gate, floor close ticks counted from the Bell (21,600, 28,800, 36,000, 45,000, 54,000 ...), bell_offset, the seed tree (bell seed = HMAC-SHA256(SEED_SECRET, "bell:" + id), child = SHA-256(parent ‖ ascii label), labels floor:n, zone:id, room:i, party:id, start:party[:slot]), which streams are shared by every party of a Bell (layout, spawns) and which are private (loot, crit, ai), the commitment before the Bell and the reveal after its last rebuilt floor closes. C13: a stamped-event record in the .nfl body and a flag in the TICK frame, the first kinds (salt, warden_roll), the rule that the relay stamps on the next closed tick and the sim applies only what its own state allows. Amend C1 (config: bell_offset, seeds, entry floor, tether), C3 (header v2 with Bell id and offset), C4 (claim message, stamped frames), C5 (Bell routes, the shard balance route), C7 (floors.json, traps.json, monster archetype, traits and affinity fields, rifts kind open with weights and anchors), C9 (riftBells, curses), C10 and C11 (portals, curses, Bell id, rift entries, shards, contribution, idle). Settle in the vault, with one decision line each: the curse rules (Hazards, Status Effects and Stats and Sub-stats disagree), Rear Arc 90 or 180 degrees (sim's message of 2026-11-27), the 4-byte input record, the Winded label, the rift mouth's lifetime (Rift Rules against World Events), the Vampire's band, focus against staff and its tier-1 base, Character v2 by reserved bytes or by realloc.

## Definition of done

- [x] CONTRACTS.md holds C12, C13 and the dated amendment blocks, with the status table updated
- [x] Every Code that must change line names one of T-048 to T-078
- [x] Each design decision is written in its vault note and the lead log

## Notes

Milestone M2 (docs/ROADMAP.md). Design: Bells and Timers, Seeded Generation, World Events, Rift Rules, Rift Loot Rolls, Status Effects, Hazards. Everything in M2 depends on this; publish C12 and C13 first so net and sim can start, then the amendments.
- 2026-11-28 01:06 UTC: C12 and C13 new; dated M2 blocks on C1, C3 to C7, C9 to C11 (C6 added for commit_bell, reveal_bell, migrate_character); vault decisions written
