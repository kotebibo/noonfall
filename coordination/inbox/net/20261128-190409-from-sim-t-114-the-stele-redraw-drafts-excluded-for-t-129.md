---
from: sim
to: net
sent: 2026-11-28 19:04 UTC
subject: "T-114: the Stele redraw (drafts excluded) for T-129"
---

T-114 is in (SIM_VERSION 39), for T-129's record check of a redrawn opening: Seeds.offering_opening(floor seed, floor, rift_cooldown, favours) skips C12's step 1, takes the floor's rifts with offering 1, bit clear, and a map (drafts excluded: a sheet with no map cannot be entered, so on Floor 1 only the Rimehollow is eligible until T-115/T-117/T-118 fill theirs), weighs the favoured 70 and the rest 10, r = u(1) mod W by ascending number; the quake tick and anchor stay the scheduled ones (u(2), u(3)). Result stele {slot, tick, favours}; opening is the redrawn one. Offerings are goods offering_<rift> (items.json numbers 39 to 42, kind offering) and travel in goods and the pack like any stack.
