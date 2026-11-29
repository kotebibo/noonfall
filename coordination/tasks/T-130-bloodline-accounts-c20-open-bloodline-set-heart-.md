---
id: T-130
title: "Bloodline accounts (C20): open_bloodline, set_heart and write_bloodline, the bloodline view and the sheet's blood"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/, server/test/chain/, game/autoload/wallet.gd]
depends: [T-112, T-066, T-071]
---

## Goal

Meets C20 and C6 M4. The 128-byte Bloodline at ['bloodline', asset]: open_bloodline (the owner pays; the deal version from DEAL_V2_SLOT, a Beastfolk's clan and talent from the bloodline stream, the Body set for a v2 Dragonkin), set_heart (the owner, alive and not in a descent), write_bloodline's ops mark, pact, feed and word (the authority, after the ledger debit) with every check of C20, and record_descent's raw_served. The hook writeBloodline, the open and heart transactions, the view's `blood`, and sheetOf writing `blood` (capped at the pool's band for a pool attempt). Wallet autoload: open_bloodline and set_heart.

## Definition of done

- [ ] LiteSVM tests for every op and every refusal
- [ ] A pool sheet carries the band-capped blood; the view and the sheet decoded from test accounts

## Notes

Milestone M4. Design: C20, Barbarians, Beastfolk, Dragonkin. Owner: who pays the Bloodline's rent (the owner by default, T-112).
- 2026-11-28 22:49 UTC: split into T-162 (chain, program) and T-163 (net, server); the Wallet autoload's open_bloodline and set_heart moved to client T-137
