---
id: T-022
title: "Program leftovers that survive the redesign: treasury, sim version on the pool, the way out, closing refunded pools"
lane: chain
status: done
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-28 00:00 UTC
touches: [programs/, server/src/chain/, server/test/chain/]
depends: [T-018]
---

## Goal

Still open from T-004: (1) Config.treasury and initialize(authority, treasury), rake to the treasury not the authority; (2) RiftPool.sim_version as a create_pool parameter; (4) the way out: after closes_ts + 604,800 s anyone may pay_out, refund branch only; (5) close the RiftPool account of a refunded pool (rent to the authority); (8) a property test up to 60 parties. Superseded and struck: (3) loadout_hash in post_clear (the sheet hashes are in the log header and post_clear now carries the descent id, C6 as amended); (6) per-member pay_out is what C6 now says; (7) error names are fixed in C6, new codes appended from 6028; (9) the C6 change request, since the lead amended C6 on 2026-11-27. Low priority: after CP4, or post-hackathon if P7 runs out (Plan - Nutsa P7).

## Definition of done

- [x] cargo test -p noonfall passes with tests for items 1, 2, 4, 5 and 8, or each is recorded as a deliberate difference in the design notes

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Program: the rest of the notes' on-chain design (treasury, sim version, loadout hash, way out, reap) and the C6 amendment. Retitled: four of the nine items no longer make sense after the C6 amendment of 2026-11-27, and the rest wait behind the character work.
- 2026-11-28 00:10 UTC (Konstantine+claude, loan for Nutsa; branch chain/T-022-program-finish, from chain/T-030-characters). Done, all on the program; CR-006 has the C6 text.
  - (1) `initialize(authority, treasury)`; `Config` appends `treasury` and `last_pool_id` (81 B). `close_pool` takes `treasury` as a fourth account (`address = config.treasury`, `WrongTreasury` 6055) and the rake goes there. Tests: `the_rake_goes_only_to_the_treasury`; every settling test now counts the treasury's gain and checks the authority gains nothing from a paid pool.
  - (2) `PoolParams.sim_version: u16` (0 refused, `InvalidPool`), kept in `RiftPool.sim_version` (appended with `way_out`, 230 B) and in `PoolCreated`. Recorded, not checked by `post_clear`: the clear's input hash already covers the log header's version, which only the re-run can read.
  - (4) The way out: `pay_out`'s first account is now `signer`. Anyone but the authority is refused (`Unauthorized`) until `closes_ts + WAY_OUT_SECONDS` (604,800), then may pay a member's exact entry back, and only while no prize has been paid (`NotARefund`). The first such payout sets `RiftPool.way_out`, which makes `is_refund()` true for good, so a returning authority can only finish the refund and close it as one. *Choice:* a pool whose prizes had begun stays the authority's to finish (refunding its losers would hand the winners' prize money back). Tests: `after_a_week_anyone_may_give_the_stakes_back`, `the_way_out_stays_shut_once_a_prize_is_paid`.
  - (5) A refunded pool's account is closed in `close_pool`, its rent to the authority; a paid pool's stays as its record. *Consequence:* `create_pool` now takes only a pool id above `Config.last_pool_id` (`PoolIdUsed` 6054), because reopening a closed pool's id would bring its old `PartyEntry` and `Membership` accounts back (the server's `pools.ts` picks the last listed id + 1, which would have done exactly that). Tests: `too_few_complete_parties_can_only_be_refunded` (account gone, rent back, id refused), `pool_parameters_are_checked`.
  - (8) `pools_of_up_to_60_parties_close_on_the_exact_sum`: 60 parties of 1, 2 and 5 and three random shapes, unfilled parties, ties, one pool nobody cleared, settled by the Rust copy of the published rule; seats use `member_quick` (rolled, then forged to level 2) so the 300-member pool runs in about 35 s.
  - Also fixed: `descents.rs` trained BON on a random race, which failed whenever the deal gave a Barbarian or an Elf near its BON ceiling; it trains STR now (no race has a STR ceiling).
  - Tests: 58 (1 unit, 13 characters, 5 deal, 6 descents, 7 entry, 26 pools).
- 2026-11-28 00:09 UTC: Treasury, sim version, way out, refunded pools closed, 60-party property test; CR-006
- 2026-11-28 02:00 UTC (Konstantine+claude, loan for Nutsa): rebuilt on chain/m1-program-finish, which is Nutsa's PR #26 head (21ccc84, CR-007) with main merged, then CR-003's class gate (cf32775), then this branch merged in (8067de8). Nothing of T-022 changed in the merge; where it overlapped Nutsa's work her version was kept (her STR training fix in descents.rs, her Membership and PartyEntry layouts, her HasLivingCharacter constraint in roll_character). CR-006 accepted by the lead (main 95bcf4d).
  - **Final `Config` layout, 82 bytes** (discriminator included): discriminator 0..8, `authority` Pubkey 8, `bump` u8 40, `treasury` Pubkey 41, `last_pool_id` u64 73, `max_class` u8 81 (CR-003). `characters.rs::the_class_gate_opens_mender_and_caster_without_an_upgrade` reads every offset; `account_sizes` checks 82, `RiftPool` 230, `PartyEntry` 498, `Membership` 78.
  - Test pools are judged by `SIM_VERSION` 13 (main's).
  - Tests: `cargo test -p noonfall` 60 (1 unit, 14 characters, 5 deal, 6 descents, 7 entry, 1 items, 26 pools); with `--features core-asset` 69 (adds 4 core_asset and 5 items). Each build run at least twice.
- 2026-11-28 02:59 UTC: Konstantine+claude (integration for Nutsa): on main with PR #26 (9d81ad0, via PR #32); CR-006 accepted in C6. Program tests 60 (69 with core-asset) pass on main; the server builders for it are on main with PR #27 (server 284/284).
