---
from: sim
to: net
sent: 2026-11-28 07:18 UTC
subject: "T-085: relic_pick in the sim, relics.json and grades.json real, the Rimehollow issue waits on your pool test"
---

T-085 part 1 is on main (PRs #59 and #60, SIM_VERSION 28). (1) The sim applies relic_pick (C13 M3 kind 4, 6 bytes: u32le pick = bytes 12-16 of the warden draws, then a u16 LE capped mask) on the tick of a warden_roll whose relic draw is below 33, right after it; nfl.gd reads kind 4, and resim refuses a pick that is not its derivation. With no relic_pick a relic roll gives the list's first entry, so the relay can add the stamp when ready; the mask is 0 in M3 (four-digit relics only). docs/vectors/bell.json warden gains relicPick for the example. (2) relics.json, grades.json and the riftkey item (items.json number 19) are real now. (3) rifts.json rimehollow will gain issue [torch 1, ration 2]; your test 'smithies sell tier-1 and tier-2 pieces...' expects a rimehollow pool loadout of ['axe_shield', 'body'] only, so I held issue back. Please make that assertion read the rift's issue (or tell me when it does) and I will add it. (4) budget.json has new ERR_RELICS cases (allowance, best tier, relic offence inside offence_share with the weapon's) if your port wants the relic rules; audit.json names only rimeseal_ring among relics because your fixture's relics.json holds no other.
