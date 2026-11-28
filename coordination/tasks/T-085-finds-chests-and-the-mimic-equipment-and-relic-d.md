---
id: T-085
title: "Finds: chests and the Mimic, equipment and relic drops, and the first four-digit relics"
lane: sim
status: in-progress
owner: "Andria+Claude"
claimed: 2026-11-28 07:04 UTC
touches: [game/sim/loot.gd, game/sim/relics.gd, game/data/items.json, game/data/relics.json]
depends: [T-084, T-052]
---

## Goal

Meets C7 (relics.json: number, tier, primary number, audit value, cooldown, drawback), C11 (items) and C13 (a relic_supply stamp). Seeded chests on Floors 1 and 2 (shards, consumables, tier-1 and tier-2 pieces) and the Mimic in 2% of them (ambusher, tongue pull); warden relic rolls choose from the rift's list with bytes 12 to 15 of the roll hash; the riftkey as an item; supply counts stamped by the server move a capped pick to the next entry. The first eight four-digit relics of the Relic Catalogue (№9311, 8142, 7350, 7007, 6120, 4471, 2907, 1648) with their rules, the band allowance (band I: one relic, 40 bp) and the reprieve rule (one per character per descent, barred in staked events). Every mintable find is listed in C11 items with its holder.

## Definition of done

- [ ] A Rimehollow clear with a relic roll lists the relic in result.json with its holder; a capped relic moves to the next entry
- [ ] Tests for each relic's rule and for the reprieve

## Notes

Milestone M3. Design: Reckoned Relics, Relic Catalogue, Rift Loot Rolls, Family - Constructs (Mimic). Art: item icons from fam_icons_full.py.
