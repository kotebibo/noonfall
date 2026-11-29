---
id: T-044
title: "Character screen: the sheet and training"
lane: client
status: done
owner: "konstantine+claude"
claimed: 2026-11-27 21:14 UTC
touches: [game/scenes/character/]
depends: [T-043]
---

## Goal

Meets C5, C9 and C10. The alive state: race, class, level, XP to the next level, sub-stats by group, essences with colour, first kills, Bells, and unspent training with + buttons in whole points at their bp price and each race ceiling shown; one Wallet.train; 'in the Hollow' with no buttons while locked. Plan - Konstantine K3.

## Definition of done

- [ ] Training 30 bp on BON shows 3 more points and 9 more HP after the transaction; a spend past a race ceiling is refused with the ceiling named; every number matches GET /api/characters/:asset

## Notes
- 2026-11-27 21:47 UTC: Built on client/T-017-screens against the C10 surface through the Characters autoload; checked on its OFFLINE MOCK (one flag) with fixtures. The devnet check waits on T-035 (and T-032, T-033).
- 2026-11-28 01:12 UTC: Characters now picks the live C5 routes when the server answers GET /api/wallets/<key> (and a wallet is here), the labelled OFFLINE MOCK otherwise. Main has no character routes yet, so this is checked on the mock only; the devnet check in the definition of done still waits on T-035 reaching main. In the PR into main.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #28); docs/e2e/m1-local 12 and 13: BON 10 to 13, HP 150 to 159, 'Written: BON +3' from the server on the fake chain; the ceiling refusal names it (CharacterRules.ceiling_words). Only the devnet check is left: moved to T-011.
