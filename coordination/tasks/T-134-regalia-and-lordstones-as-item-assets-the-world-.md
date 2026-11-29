---
id: T-134
title: "Regalia and lordstones as item assets, the world's first lord kills on chain, and pools for every band I sealed rift"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/, server/test/chain/]
depends: [T-133, T-095, T-068]
---

## Goal

Meets C16 M4 and C6 M4. ItemRef kinds 5 (regalia; number = its lords.json number) and 6 (lordstone; number = the floor), minted only by record_descent from a writ kill, never a seized one; both refused in a pool attempt (ItemAboveBand); a carried lordstone burnt when its rift opened. The LordFirst account at ['lord', lord number] by record_lord_first, once per lord, for the world's first writ kill (the hook recordLordFirst; GET /api/lords/:id/first). Pool series (T-068) for every sealed band I rift: sanguine_bastion (3), verdigris_shaft (4), iron_barrow (5) and the Rimehollow (1) at band I, and sanguine_bastion_veyran (6) at band II, each with its issue.

## Definition of done

- [ ] LiteSVM: mints of both kinds, the pool refusal, LordFirst once
- [ ] Devnet pools scheduled for the four rifts and the Duke's band II form

## Notes

Milestone M4. Design: Floor Lords, Rift Loot Rolls (lordstones), Item Assets, Rift Passes.
- 2026-11-28 22:49 UTC: split into T-170 (chain, program) and T-171 (net, server)
