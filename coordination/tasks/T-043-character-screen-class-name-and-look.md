---
id: T-043
title: "Character screen: class, name and look"
lane: client
status: review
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
