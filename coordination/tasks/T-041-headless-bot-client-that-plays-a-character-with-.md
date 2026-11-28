---
id: T-041
title: "Headless bot client that plays a character with the reference pilot"
lane: net
status: in-progress
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 00:46 UTC
touches: [game/net/bot_client.gd, server/src/net/bot_sign.ts, server/test/net/bot_sign.test.ts, server/test/net/bot_client.test.ts]
depends: [T-029, T-039]
---

## Goal

Meets C4 and C5. game/net/bot_client.gd (headless; --url, --code, --wallet, --patience) signs in with its keypair, joins with its character, runs the same LockstepClient as a browser, submits Pilot.decide each tick and exits 0 on end. Used by the demo bot stock and the rival parties (T-021) and by the soak. Plan - Alex R9, hours 30 to 31.

## Definition of done

- [x] `game/net/bot_client.gd` (headless) parses `--url`, `--code`, `--wallet`, `--patience`, signs in through the C5 `/api/session`, reads the wallet's living character, joins the room and runs a LockstepClient; errors never echo the wallet file, the session or the room token
- [x] `server/src/net/bot_sign.ts` signs the C5 text with real ed25519 (node:crypto over a Solana 64-byte keypair file); the wallet path is the only argv forwarded
- [x] `server/test/net/bot_sign.test.ts` and `server/test/net/bot_client.test.ts` cover CLI validation, sign-in handshake against a mock C5 server, and the no-leak contract
- [ ] **Live demo (three bots clear the Rimehollow through the deployed relay and verify; a bot takes a fresh stock character to level 2 in a Lantern Caves run)**: **blocked**. Needs T-039 (characters in rooms and C5 sessions in the real server), T-029 (`Pilot.decide` and the reference pilots) and T-021 (the demo bot stock, funding and rival parties). The bot already calls `Pilot.decide` through a dynamic load that falls back to `Pilot.record`; when T-029 lands the switch is automatic. When T-039 lands the mock in the test can be replaced with the real server.

## Notes

- The bot never touches the private key in GDScript. `bot_sign.ts` is a short-lived child; stdout carries only the public key and the signature, and the seed is zeroed on exit.
- CLI parse errors, sign-in refusals and join refusals all emit `{"error": "..."}` to stderr with no session, token or wallet bytes in the string.
- The `--patience` value is already threaded (integer, or "never" for `Pilot.NEVER_DODGES`); the switch to `Pilot.decide` is a one-line change inside `_pilot_input` once T-029 is on `main`.
- 2026-11-27 21:10 UTC: The signed bot client and reference pilot are integrated. The public bot demonstration needs funded stock characters, Lantern Caves, Rimehollow and a reachable public relay.
- 2026-11-27 21:51 UTC: A signed three-character Lantern Caves run on the Linux relay delivered all three outcomes to the local C5 adapter. Public acceptance is waiting on funded characters (T-021), devnet hooks (T-035) and the public relay (T-011).
