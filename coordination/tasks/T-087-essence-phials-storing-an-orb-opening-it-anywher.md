---
id: T-087
title: "Essence phials: storing an orb, opening it anywhere, and the filled phial as a find"
lane: sim
status: done
owner: "Andria+Claude"
claimed: 2026-11-28 12:17 UTC
touches: [game/sim/orb.gd, game/sim/sim.gd, game/data/items.json]
depends: [T-053, T-085]
---

## Goal

Meets C7 and C11. An empty phial (a consumable bought in the city for 150,000 shards) stores an orb with an Interact hold, stopping its timer and keeping its colour; opened anywhere, it gives a fresh 1,800-tick orb owned by the opener and is spent. A filled phial carried out is a mintable find in C11 (an item asset by C16); one left in remains never mints. A first-lesson orb can be stored only by its owner.

## Definition of done

- [x] Tests for filling, opening, a phial in remains and a first-lesson orb in a phial

## Notes

Milestone M3. Design: Essence Rules, Essence Deletion and Exchange, Item Assets.
