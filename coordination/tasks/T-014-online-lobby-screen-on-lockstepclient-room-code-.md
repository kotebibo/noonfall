---
id: T-014
title: "Online lobby with characters: room code, character cards, ready, refused, start"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 22:24 UTC
touches: [game/scenes/lobby/, game/scenes/main/]
depends: [T-005]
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
- 2026-11-29 (lead, re-split for parallel work): T-003 and T-039 (net) are done. Alex's loan ends (net holds all of server/ now), so the task is back in the client lane, unclaimed. Builds against C4 and C5 (contract) with a local server on the fake chain and the client's wallet bridge (T-179; the OFFLINE MOCK until it lands); joins with the server at the lead's integration check (T-183). The devnet two-browser check goes with the deploy (T-011).
- 2026-11-29 02:45 UTC: On client/m4-screens: the lobby rebuilt in the city's look (your card, the Bell party post, the solo descent, the rift room, the Bell's open posts with Join, members' cards, the Tether, the floor lords and writs), refusals in words and red. game/scenes/lobby/tests/lobby_live_checks.gd (run by tools/test-city-live.cmd on its own harness): two lobby scenes, each its own wallet and character, in one room through the real relay; both READY; the leader starts; both clients reach tick 90 of the same practice run with equal state hashes; the dead Ysolde refused at the door with the reason; another wallet's character refused (403); the board lists the Bell's post; 36 checks. Two lobbies in one process stand for two browsers (the web build runs the same scene). Screenshots tools/art/previews/m4-screens/lobby_*.png.
