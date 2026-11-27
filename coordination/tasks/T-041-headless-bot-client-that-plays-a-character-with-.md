---
id: T-041
title: "Headless bot client that plays a character with the reference pilot"
lane: net
status: open
owner: ""
claimed: 
touches: [game/net/, server/src/net/e2e.ts]
depends: [T-029, T-039]
---

## Goal

Meets C4 and C5. game/net/bot_client.gd (headless; --url, --code, --wallet, --patience) signs in with its keypair, joins with its character, runs the same LockstepClient as a browser, submits Pilot.decide each tick and exits 0 on end. Used by the demo bot stock and the rival parties (T-021) and by the soak. Plan - Alex R9, hours 30 to 31.

## Definition of done

- [ ] Three bot clients clear the Rimehollow through the deployed relay and verify; a bot takes a fresh stock character to level 2 in a Lantern Caves run

## Notes

