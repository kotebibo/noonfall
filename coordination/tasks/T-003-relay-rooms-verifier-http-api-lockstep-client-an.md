---
id: T-003
title: "Relay, rooms, verifier, HTTP API, lockstep client and an end-to-end bot run"
lane: net
status: done
owner: "alex+claude"
claimed: 2026-11-27 16:44 UTC
touches: [server/src/net/, server/src/index.ts, server/test/net/, game/net/]
depends: []
---

## Goal

Clients send inputs over WebSocket, the relay orders them per tick and writes the .nfl, the headless re-run verifies it.

## Definition of done

- [ ] Server tests pass, and bot clients play a run through the relay that ends verified

## Notes
- 2026-11-27 17:09 UTC: Relay (substitution, desync, end, .nfl), rooms, verifier, HTTP API with /ws, pools via chain hooks, static gzip; LockstepClient + NetProtocol; e2e: node server/src/net/e2e.ts verifies 1/2/3/5 bots; 83 server tests incl. headless Godot re-run of training_trio and net_tests.gd; tools/build-web.cmd/.sh (10.3 MB gzipped). pnpm scripts need the lead's allowBuilds fix (message sent).
- 2026-11-27 17:11 UTC: Lead review: server 83, net 50 and e2e verified on 2026-11-27
