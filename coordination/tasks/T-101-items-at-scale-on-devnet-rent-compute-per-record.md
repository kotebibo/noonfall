---
id: T-101
title: "Items at scale on devnet: rent, compute per record with eight items, and the purse to suggest"
lane: chain
status: done
owner: ""
claimed: 
touches: [server/scripts/, server/test/chain/]
depends: [T-096]
---

## Goal

Measure before anything is priced: rent per item asset (about 350 bytes), compute units for record_descent with five delvers and eight items (split across transactions if needed), the cost of a day at the planning table's load, and the purse to suggest (the notes say 0.05 SOL covers 15 mints). Send the numbers to the lead for the Item Assets note and to the owner for the rent decision.

## Definition of done

- [ ] A load script mints 1,000 items on devnet with the numbers written in this task; record_descent fits the CU limit in the worst case

## Notes

Milestone M3. Design: Risks row 18, Item Assets.
- 2026-11-28 22:49 UTC: moved to net as T-178 (re-split for parallel work: net holds all of server/)
