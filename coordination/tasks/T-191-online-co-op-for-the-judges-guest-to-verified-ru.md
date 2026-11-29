---
id: T-191
title: "Online co-op for the judges: guest to verified run, first-time clarity"
lane: client
status: in-progress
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

