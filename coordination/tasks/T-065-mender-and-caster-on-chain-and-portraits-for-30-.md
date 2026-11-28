---
id: T-065
title: "Mender and Caster on chain, and portraits for 30 race and class pairs"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/, server/test/chain/]
depends: [T-032, T-054]
---

## Goal

Meets C6 and C10. choose_class accepts class 4 (mender) and 5 (caster); ClassNotAvailable stays for any other value. sheetOf builds their sheets from classes.json, and the portrait route serves the 30 race and class pairs (C8; the portraits come from the art pipeline). LiteSVM tests cover both classes.

## Definition of done

- [ ] A devnet character chooses the Mender, descends and is recorded; its metadata shows its portrait

## Notes

Milestone M2. A short task: a good first pick after the slice.
