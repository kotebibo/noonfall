---
id: T-042
title: "Character screen: roll and reveal"
lane: client
status: done
owner: "konstantine+claude"
claimed: 2026-11-27 21:14 UTC
touches: [game/scenes/character/]
depends: [T-019, T-035]
---

## Goal

Meets C5 and C10 (the Wallet surface). In game/scenes/character/: with no living character, ROLL (Wallet.roll_character), then 'waiting for slot N' until Wallet.await_deal returns, then the reveal: the race, then Body, Mind and Spirit filling, the hash slot and an Explorer link. The guest wallet by default, an extension when present. Plan - Konstantine K3, hours 4 to 6, built against the Wallet stub first.

## Definition of done

- [ ] On the exported web build against devnet a roll is revealed on screen within 10 seconds; a refused or expired roll says why in plain words

## Notes
- 2026-11-27 21:47 UTC: Built on client/T-017-screens against the C10 surface through the Characters autoload; checked on its OFFLINE MOCK (one flag) with fixtures. The devnet check waits on T-035 (and T-032, T-033).
- 2026-11-28 01:12 UTC: Characters now picks the live C5 routes when the server answers GET /api/wallets/<key> (and a wallet is here), the labelled OFFLINE MOCK otherwise. Main has no character routes yet, so this is checked on the mock only; the devnet check in the definition of done still waits on T-035 reaching main. In the PR into main.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #28); roll, sealed roll and reveal seen live against the server on the fake chain in docs/e2e/m1-local (02 to 04). Only the devnet web-build check is left: moved to T-011.
