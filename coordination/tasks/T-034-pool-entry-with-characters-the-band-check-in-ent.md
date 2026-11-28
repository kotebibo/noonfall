---
id: T-034
title: "Pool entry with characters: the band check in enter_party and join_party"
lane: chain
status: done
owner: "nutsa"
claimed: 2026-11-28 00:33 UTC
touches: [programs/]
depends: [T-033]
---

## Goal

Meets C6 (the entry check) and C10. enter_party and join_party take the member's Character and refuse NotOwner, InDescent, NotAlive, BelowBand (below BAND_ENTRY_LEVEL: level 2 for band I), AboveBand and EssenceAboveBand (a rated grade better than BAND_BEST_GRADE; Hoarfang's essence rates 6); PartyEntry gains characters and Membership character; create_pool accepts class 1 only; post_clear carries the descent id and the clear tick. Plan - Nutsa P5, hours 15 to 17; rung 6 moves the checks to the server if this is not green at hour 17.

## Definition of done

- [x] Tests at each band I edge: a level-1 character and one holding Hoarfang's essence are refused, levels 2 and 3 are accepted; a class-0 pool is refused; the exact-sum close tests still pass

## Notes

- 2026-11-28 (Konstantine+claude, on loan for Nutsa): built on branch chain/T-030-characters; tests in tests/entry.rs (7), and every pool test now enters real characters.
  - `enter_party` and `join_party` take the member's `Character` as their last account (so the accounts before it keep their places) and refuse, after the pool's open check and in C6's order, `NotOwner`, `InDescent`, `NotAlive`, `BelowBand`, `AboveBand`, `EssenceAboveBand` (rated grade only). `PartyEntry.characters` (slot order) and `Membership.character` record it; `PartyEntered` and `PartyJoined` gain `character`. `create_pool` accepts class 1 (OPEN) only; `CLASS_SPEC` is gone.
  - `post_clear`: `ClearParams` gains `descent_id` (appended), kept as `PartyEntry.best_descent_id` with the best clear and sent in `ClearPosted`; `ticks` is documented as the clear tick.
  - The amended C6 rule (main 22bdca7, the lead's decision on canon section 11): `begin_descent` for a pool attempt skips checks 3 and 4 when `Character.descents == Membership.descents_at_entry + PartyEntry.attempts_begun[slot]`, else checks strictly. *Readings chosen* (CR-005): the Membership is a third optional account of `begin_descent`; attempts are counted per member slot, because each member's begin is its own instruction and one party counter would count a party of three's attempt three times; a void (abandoned) attempt counts as begun but adds no descent, so the member is checked strictly after it (the safe side). Both of the lead's paths are tested: band II power taken inside attempt 1 still begins attempts 2 and 3; an outside descent that levels above the cap is refused `AboveBand`.
  - Layout: `PartyEntry` 330 → 503 bytes (characters, best_descent_id, attempts_begun appended after `bump`), `Membership` 42 → 76 (character, descents_at_entry). No earlier offset moves.
  - The pool tests' harness gives every member a level-2 character through real instructions (roll, reveal, class, one descent), so they take about 40 s instead of 13 s; the exact-sum and property tests pass unchanged in substance.
  - Server: `server/src/chain/pools.ts` still accepts class 0 (C5 says class 1 only); left for the server-hooks work (T-035, T-018) so as not to collide with it.
- 2026-11-28 00:14 UTC: nutsa verified entry checks, ranked clear data and the exact-sum settlement tests. The begin_descent band exception compares different populations and can skip a required re-check after voids and outside progression. CR-007 proposes counting matched, recorded pool descents. The T-035 builder on its loan branch also lacks the membership account used here.
- 2026-11-28 00:37 UTC: nutsa implemented accepted CR-007. Begin binds the canonical membership and run ID; only a matching record earns credit. LiteSVM covers void plus outside progression, same-pool progression, incorrect membership or descent ID and duplicate records. Exact-sum pool tests remain green.
- 2026-11-28 02:59 UTC: Konstantine+claude (integration for Nutsa): on main with PR #26 (9d81ad0). Both gates Nutsa named are met: CR-007 is implemented and accepted, and the server builders are aligned (PR #27, c13796f). Program 60 (69 with core-asset), server 284/284 on main.
