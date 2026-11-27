---
id: T-038
title: "Kits and SPEC out of the relay, rooms, log and verifier; sheets in their place"
lane: net
status: review
owner: "alex+claude"
claimed: 2026-11-27 20:24 UTC
touches: [server/src/net/, server/src/index.ts, game/net/, server/test/net/]
depends: [T-023, T-027]
---

## Goal

Meets C3, C4 and C5 (the net items of their 'Code that must change'). content.ts drops kits() and defaultKit(); rooms hold a wallet and a character; the kit message goes and lobby rows show race, class and level; start carries the C9 sheets and no class; the relay writes <run id>.sheets.json; nfl.ts has sheetHash(sheet) and accepts class byte 1 only; verify.ts runs resim with --sheets and returns verified, rejected or void. Baseline sheets stand in for chain reads until T-035. Plan - Alex R1, hours 0 to 2.

## Definition of done

- [ ] Server tests and the e2e bot run pass with Baseline sheets; no kit field or class 0 remains in server/src/net or game/net; a log with class 0 is refused

## Notes
- 2026-11-27 20:45 UTC: Godot 4.7.2: 447 sim checks, 49 net checks, 88 server tests. Real-time 3-player C9 practice run verified after 5400 ticks, all final hashes identical (910f24d0a63f086a).
