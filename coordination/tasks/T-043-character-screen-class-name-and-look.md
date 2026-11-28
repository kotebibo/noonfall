---
id: T-043
title: "Character screen: class, name and look"
lane: client
status: done
owner: "konstantine+claude"
claimed: 2026-11-27 21:14 UTC
touches: [game/scenes/character/]
depends: [T-042, T-032]
---

## Goal

Meets C5, C8 (portraits) and C10. After the reveal: three class cards (weapon, passive, R active; no Mender or Caster), a name field (1 to 24 bytes) and four looks shown on the portrait, and a confirmation that says the choice is for life; Wallet.choose_class. Plan - Konstantine K3.

## Definition of done

- [ ] A dealt character becomes alive with the chosen class, name and look, and the screen shows the account's values

## Notes
- 2026-11-27 21:47 UTC: Built on client/T-017-screens against the C10 surface through the Characters autoload; checked on its OFFLINE MOCK (one flag) with fixtures. The devnet check waits on T-035 (and T-032, T-033).
- 2026-11-28 01:12 UTC: Characters now picks the live C5 routes when the server answers GET /api/wallets/<key> (and a wallet is here), the labelled OFFLINE MOCK otherwise. Main has no character routes yet, so this is checked on the mock only; the devnet check in the definition of done still waits on T-035 reaching main. In the PR into main.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #28); a dealt character became alive with its class, name and look, shown from the account, live against the server on the fake chain in docs/e2e/m1-local (05 to 07). The devnet repeat is in T-011.
