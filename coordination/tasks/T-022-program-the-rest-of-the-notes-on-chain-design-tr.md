---
id: T-022
title: "Program: the rest of the notes' on-chain design (treasury, sim version, loadout hash, way out, reap) and the C6 amendment"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/, server/src/chain/, server/test/chain/]
depends: [T-004]
---

## Goal

T-004 left these differences from Program Accounts / Program Instructions: (1) Config.treasury and initialize(authority, treasury), rake to the treasury not the authority; (2) RiftPool.sim_version as a create_pool parameter; (3) loadout_hash in post_clear, PartyEntry and ClearPosted; (4) the way out: after closes_ts + 604,800 s anyone may pay_out, refund branch only; (5) close the RiftPool account of a refunded pool (rent to the authority); (6) decide per-party pay_out with the program doing the split (the notes) versus per-member pay_out (C6 today, which T-004 kept and made safe with UnevenSplit/NotSettled); (7) align error names with the notes (AlreadyMember, AlreadySettled, WrongAmount for the floor) or update the notes; (8) property test up to 60 parties (T-004 runs 10 pools of 4 to 18 to keep cargo test near 13 s); (9) file a C6 change request: enter_party/join_party now need the authority's co-signature, close_pool's refund argument must equal the program's derived refund, post_clear stops at closes_ts + 600 s or the first payout.

## Definition of done

- [ ] cargo test -p noonfall passes with tests for each item built; payout.ts and pools.ts still mirror the program; C6 request filed and acknowledged, or each item recorded as a deliberate difference in the notes

## Notes

