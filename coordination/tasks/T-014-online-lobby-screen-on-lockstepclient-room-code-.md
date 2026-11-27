---
id: T-014
title: "Online lobby with characters: room code, character cards, ready, refused, start"
lane: client
status: open
owner: ""
claimed: 
touches: [game/scenes/lobby/, game/scenes/main/]
depends: [T-003, T-005, T-039]
---

## Goal

Meets C4 (lobby rows with race, class and level; the refused frame) and C5 (rooms take a session and a character). Create or join by code for a rift, character cards in place of kit cards, ready, the host starts; a refusal (dead, locked, outside the pool's band) has words; PRACTICE and STAKE (which changes to game/scenes/pool/). LOAN: worked by Alex on a client/ branch (Plan - Alex R4, hours 8 to 10), reviewed by Konstantine; the folder stays the client lane's.

## Definition of done

- [ ] Two browsers with their own characters play one run together; a dead or locked character is refused with the reason

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Online lobby screen on LockstepClient: room code, kits, ready, start. Kits are gone: members bring their own characters. Loaned to Alex because the client queue grew with the character screens and the 18 race and class sprites.
