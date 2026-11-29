---
id: T-191
title: "Online co-op for the judges: guest to verified run, first-time clarity"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-29 06:33 UTC
touches: [game/scenes/lobby/, game/scenes/pool/wallet_bridge.gd, game/scenes/character/]
depends: []
---

## Goal

Judges play online co-op with no help: Play as a guest, roll, class, a rift room by code, Start, a verified run.

## Definition of done

- [ ] lobby_live_checks passes against a local server; room kind defaults to a rift room the leader starts; the room code is large with a copy button and a one-line hint; Start says who it waits for; the guest bridge submits through the server when it offers a relay route.

## Notes
- 2026-11-29 08:29 UTC: PR #144 (merge 49a17fa): the web build goes online (wallet.gd bool check read as a string), Play as a guest forces the guest keypair, the bridge relays through /api/guest/tx, lobby defaults to a rift room with a large copyable code, a hint, Enter to join, Start that says whom it waits for, auto sign-in; the sheet offers Host/Join. Gate: smoke, lobby_live_checks 36, world checks 5455 (hitbox sweep skipped: slow on main), test-sim, a two-browser run verified.
