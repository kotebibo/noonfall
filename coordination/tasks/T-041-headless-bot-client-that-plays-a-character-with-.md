---
id: T-041
title: "Headless bot client that plays a character with the reference pilot"
lane: net
status: done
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
- 2026-11-28 01:11 UTC: On loan (Konstantine+claude for Alex), branch net/T-039-alex-loan: a refused start ends the bot with exit 3 and it leaves the room (tested through the real relay); --create <rift> --party <n> opens bot rooms (T-021); the input look-ahead is measured from the relay's own echo (game/net/input_lag.gd) and passed as Pilot.decide(sim, slot, patience, lead_ticks) when the pilot has that parameter, which the T-029 pilot PR (sim/T-029-pilots-alex-loan) adds; until then the 3-argument pilot is called as before. Measured: 21 bots in 7 training descents on one machine, about 2,200 samples, every input landed on the next tick (lag 0, so the lag-4 probe does not model a local relay); through a proxy adding 60 ms each way the bots measured a look-ahead of 4 to 5 (peak 7 to 9). Still blocked: the live demo (three bots clear the Rimehollow through the deployed relay and verify; a stock character to level 2) needs T-021, T-011, T-035 and a pilot that clears Hoarfang (T-029).
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #8, #29); its three code boxes are checked and the bot runs locally. Only the live demo through the deployed relay is left: moved to T-011.
