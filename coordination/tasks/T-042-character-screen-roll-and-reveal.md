---
id: T-042
title: "Character screen: roll and reveal"
lane: client
status: in-progress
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

