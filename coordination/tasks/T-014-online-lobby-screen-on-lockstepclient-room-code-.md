---
id: T-014
title: "Online lobby with characters: room code, character cards, ready, refused, start"
lane: client
status: in-progress
owner: "Konstantine+claude"
claimed: 2026-11-28 22:24 UTC
touches: [game/scenes/lobby/, game/scenes/main/]
depends: [T-003, T-005, T-039]
---

## Goal

Meets C4 (lobby rows with race, class and level; the refused frame) and C5 (rooms take a session and a character). Create or join by code for a rift, character cards in place of kit cards, ready, the host starts; a refusal (dead, locked, outside the pool's band) has words; PRACTICE and STAKE (which changes to game/scenes/pool/). LOAN: worked by Alex on a client/ branch (Plan - Alex R4, hours 8 to 10), reviewed by Konstantine; the folder stays the client lane's.

## Definition of done

- [ ] Two browsers with their own characters play one run together; a dead or locked character is refused with the reason

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Online lobby screen on LockstepClient: room code, kits, ready, start. Kits are gone: members bring their own characters. Loaned to Alex because the client queue grew with the character screens and the 18 race and class sprites.
- 2026-11-27 20:28 UTC: Lobby scene scaffolded under game/scenes/lobby/; menu entries wired in main.gd. Done-criterion (two browsers with characters, refused reasons) blocked on net T-038 (refused signal + character fields) and chain T-019/T-035 (wallet + session). Sim tests not run: no Godot binary available on this host.
- 2026-11-27 20:34 UTC: Lobby rewritten to amended C4/C5: wallet sign-in required, Bearer session, character asset, rift/stake/pool pickers, pool entry via Wallet.sign_and_send, refused signal via has_signal check (lands with net/T-038). Offline path kept. Sim tests pass against GODOT_BIN=Godot 4.7.2.
- 2026-11-27 21:10 UTC: The browser lobby, signed session requests, room reload and character cards are integrated. Two independent devnet wallets need T-035 and a public relay.
- 2026-11-28 01:12 UTC: On client/M1-integration: a desktop client rejoins its run after its window closes (user://room.json from run start, T-012 same-token reconnect; e2e-checked, run VERIFIED); pool line 'band I, 0.05 SOL'; lobby says when the server has no character routes. Still blocked on T-039 and the chain's routes on main.
