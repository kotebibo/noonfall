---
id: T-003
title: "Relay, rooms, verifier, HTTP API, lockstep client and an end-to-end bot run"
lane: net
status: in-progress
owner: "alex+claude"
claimed: 2026-11-27 16:25 UTC
touches: [server/src/net/, server/src/index.ts, server/test/net/, game/net/]
depends: []
---

## Goal

Clients send inputs over WebSocket, the relay orders them per tick and writes the .nfl, the headless re-run verifies it.

## Definition of done

- [ ] Server tests pass, and bot clients play a run through the relay that ends verified

## Notes

