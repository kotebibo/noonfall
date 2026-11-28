---
id: T-178
title: "Items at scale on devnet: rent, compute per record with eight items, and the purse to suggest"
lane: net
status: open
owner: ""
claimed: 
touches: [server/scripts/, server/test/chain/]
depends: [T-155]
---

## Goal

Measure before anything is priced: rent per item asset (about 350 bytes), compute units for record_descent with five delvers and eight items (split across transactions if needed), the cost of a day at the planning table's load, and the purse to suggest (the notes say 0.05 SOL covers about 7 mints at today's rent). Send the numbers to the lead for the Item Assets note and to the owner.

## Definition of done

- [ ] A load script mints 1,000 items on devnet with the numbers written in this task; record_descent fits the CU limit in the worst case

## Notes

- Builds against C6 M3 (contract) with the script written and run on the fake now; the compute figures need the real program, so it runs against chain's T-152 and T-154 on a local validator when they land (lead's integration check, T-184), and on devnet with the deploy (T-011).
- Milestone M3. Design: Risks row 18, Item Assets.
- Moved from chain T-101 on 2026-11-29. Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
