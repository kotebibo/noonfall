---
id: T-034
title: "Pool entry with characters: the band check in enter_party and join_party"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/]
depends: [T-033]
---

## Goal

Meets C6 (the entry check) and C10. enter_party and join_party take the member's Character and refuse NotOwner, InDescent, NotAlive, BelowBand (below BAND_ENTRY_LEVEL: level 2 for band I), AboveBand and EssenceAboveBand (a rated grade better than BAND_BEST_GRADE; Hoarfang's essence rates 6); PartyEntry gains characters and Membership character; create_pool accepts class 1 only; post_clear carries the descent id and the clear tick. Plan - Nutsa P5, hours 15 to 17; rung 6 moves the checks to the server if this is not green at hour 17.

## Definition of done

- [ ] Tests at each band I edge: a level-1 character and one holding Hoarfang's essence are refused, levels 2 and 3 are accepted; a class-0 pool is refused; the exact-sum close tests still pass

## Notes

