---
id: T-126
title: "The Margin Rule for band I with the rites, every band I warden and the race mechanics at their 40 bp cap"
lane: sim
status: open
owner: ""
claimed: 
touches: [game/sim/tests/, docs/vectors/margins.json]
depends: [T-056, T-115, T-117, T-118, T-119, T-123, T-124, T-125]
---

## Goal

The Margin Rule for band I with M4's owned power: every band I warden (Hoarfang, Grusk, Ser Halrec, the Foreman, Ferrun) checked beside the benchmark; corner loadouts with both Iron Barrow rites (180 bp) and with the Forsworn Mark as a worst case; the warden Burrow Gnome, the one M4 warden essence that rates into band I; each race mechanic at band I's 40 bp cap (marks stage 2, beast stage 1 of each type, one Word, each heart set). The protocol is the one T-010 and T-056 settle with the lead (sim's proposal of 2026-11-28 12:42: the reference trio and a release-gate script).

## Definition of done

- [ ] test_margin passes with every M4 band I item and margins.json records each warden's clear times
- [ ] A broken bound is reported to the lead with its fix proposed as a band cap, never a cut to training

## Notes

Milestone M4. Design: The Margin Rule, Races Overview, Hidden Pieces. The lead's benchmark decision for T-010 and T-056 is pending.
- 2026-11-29 (lead, re-split for parallel work): The clear times use the client's reference pilots (T-180, T-181): builds against C1's pilot surface (P9) with Pilot.decide as on main; joins with them when both land (lead's integration check, T-185).
