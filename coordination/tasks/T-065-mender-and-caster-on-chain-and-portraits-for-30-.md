---
id: T-065
title: "Mender and Caster on chain, and portraits for 30 race and class pairs"
lane: chain
status: done
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-28 03:08 UTC
touches: [programs/noonfall/src/, server/src/chain/, server/test/chain/]
depends: [T-032, T-054]
---

## Goal

Meets C6 and C10. choose_class accepts class 4 (mender) and 5 (caster); ClassNotAvailable stays for any other value. sheetOf builds their sheets from classes.json, and the portrait route serves the 30 race and class pairs (C8; the portraits come from the art pipeline). LiteSVM tests cover both classes.

## Definition of done

- [ ] A devnet character chooses the Mender, descends and is recorded; its metadata shows its portrait

## Notes

Milestone M2. A short task: a good first pick after the slice.
- 2026-11-28 03:19 UTC: Loan for Nutsa: LiteSVM test a_mender_and_a_caster_descend_are_recorded_and_play_a_band_i_pool (classes 4 and 5 through set_max_class(5), a descent each, a band I pool attempt with a death); the class gate test already covered ClassNotAvailable. Server: test/chain/classes.test.ts (the class route refuses Mender and Caster at max_class 3 and builds them at 5, their sheets carry classes.json kits, the portrait route serves all 30 race and class PNGs byte for byte). No program code changed. Devnet DoD waits for a deploy; set_max_class(5) is deploy.ts --max-class 5.
- 2026-11-28 19:32 UTC: Review sweep (lead): merged with PR #83 after review. LiteSVM classes 4 and 5 (a descent each, a band I pool attempt with a death), the class route at max_class 3 and 5, and the 30 portraits byte for byte all pass. Only the devnet check is left (set_max_class(5) at the deploy): moved to T-011.
- 2026-11-28 19:42 UTC: nutsa verified the class gate on a real local validator, both class descent cases in LiteSVM, and all 30 portraits in the server suite. The devnet portrait and descent check remains open.
