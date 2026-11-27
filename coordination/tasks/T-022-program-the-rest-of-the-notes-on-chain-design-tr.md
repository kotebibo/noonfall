---
id: T-022
title: "Program leftovers that survive the redesign: treasury, sim version on the pool, the way out, closing refunded pools"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/, server/src/chain/, server/test/chain/]
depends: [T-018]
---

## Goal

Still open from T-004: (1) Config.treasury and initialize(authority, treasury), rake to the treasury not the authority; (2) RiftPool.sim_version as a create_pool parameter; (4) the way out: after closes_ts + 604,800 s anyone may pay_out, refund branch only; (5) close the RiftPool account of a refunded pool (rent to the authority); (8) a property test up to 60 parties. Superseded and struck: (3) loadout_hash in post_clear (the sheet hashes are in the log header and post_clear now carries the descent id, C6 as amended); (6) per-member pay_out is what C6 now says; (7) error names are fixed in C6, new codes appended from 6028; (9) the C6 change request, since the lead amended C6 on 2026-11-27. Low priority: after CP4, or post-hackathon if P7 runs out (Plan - Nutsa P7).

## Definition of done

- [ ] cargo test -p noonfall passes with tests for items 1, 2, 4, 5 and 8, or each is recorded as a deliberate difference in the design notes

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Program: the rest of the notes' on-chain design (treasury, sim version, loadout hash, way out, reap) and the C6 amendment. Retitled: four of the nine items no longer make sense after the C6 amendment of 2026-11-27, and the rest wait behind the character work.
