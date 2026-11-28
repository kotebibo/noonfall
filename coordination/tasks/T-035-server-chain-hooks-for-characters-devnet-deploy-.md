---
id: T-035
title: "Server chain hooks for characters: devnet deploy, sessions, the character view, transactions, the reveal crank, the descent calls"
lane: chain
status: done
owner: "nutsa"
claimed: 2026-11-28 00:39 UTC
touches: [server/src/chain/, server/test/chain/, server/scripts/]
depends: [T-031]
---

## Goal

Meets C5 (the chain routes and the hooks seam), C9 (sheetOf) and C10. Devnet deploy with a committed IDL. In server/src/chain/: sessions (the sign-in text, 12 hours), the /api/wallets and /api/characters routes, the metadata JSON and the portrait route, unsigned transactions for roll, class, train and pool entry, the reveal crank with its 10-second sweep and recommit, checkCharacter, beginDescent (returns the sheets read after the lock), onRunVerified (post_clear first when the run ranks, then record_descent per delver) and onRunVoid. Also a one-time guest-wallet funding route, which needs a C5 request before it is added. Plan - Nutsa P2 (hours 5 to 6), P3 and P4.

## Definition of done

- [ ] On devnet a script rolls, the server reveals within 10 seconds, the script chooses a class, trains, begins and records a descent, and each step's character view matches the account; the server chain tests pass with a fake chain

## Notes

- 2026-11-27 23:15 UTC (Konstantine+claude, loan for Nutsa): Server side done on chain/T-035-server-hooks. **The devnet deploy is deferred by the owner**: nothing was deployed and no devnet SOL was spent; `server/scripts/deploy.ts` is written (local validator or devnet, refuses mainnet, needs `--yes-devnet` for devnet) but not run against devnet. Everything runs locally: the tests on the fake chain, manual runs on `solana-test-validator`.
  - Files in server/src/chain/: `layout.ts` (C10 accounts, PDAs, constants, errors, a Borsh codec declared in the IDL's shape), `instructions.ts` (every C6 instruction declared and built), `adapter.ts` (the ChainAdapter interface and the web3.js one), `fake.ts` (an in-memory program for tests: real transactions, signatures checked, the C6 rules and error names), `catalogue.ts` (content numbers both ways), `sheet.ts` (sheetOf to C9, the C5 view, the metadata JSON), `records.ts` (C11 to DescentRecord), `sessions.ts`, `characters.ts` (the service: views, the roll/class/train transactions, the reveal crank and sweep, checkCharacter, beginDescent, onRunVerified, onRunVoid), `routes.ts` (the HTTP routes, the portrait and the guest purse), `env.ts`, `hooks.ts` (the seam).
  - `server/test/chain/idl.test.ts` holds every declaration against target/idl/noonfall.json; the instructions T-031 to T-034 have not shipped are skipped until the IDL has them. The positions I assumed for PartyEntry.characters, Membership.character and ClearParams.descent_id were sent to the chain inbox.
  - Readings of C5 where it left a choice (no other lane changes): the view's `stats` holds all 37 codes, zeros too ("...": 0); the view adds `rolledTs`; `descent.id` is the run id; a death cause of 0 reads `unknown` and a hazard `hazard_<n>`; the metadata name is `Unrevealed delver` until the class is chosen (the Core asset keeps that name until choose_class); the portrait route serves the sealed door also when the portrait file is not drawn yet; reveal answers 404 before the roll's account exists (the sweep reveals it within 10 s); a name is trimmed of surrounding spaces; Mender and Caster are a 400. `onRunVerified` sends `post_clear` in one transaction with slot 0's record so a retry never posts a clear twice, never sends what the program refuses for ever (a first kill already set, a taken slot, an unknown id; the level comes from the XP table), and abandons a delver the re-run did not report.
  - CR-004 (C5): `roomPool(code)` in the seam so net can band-check and lock pool rooms, and `/api/guest` routed to the chain handler. CR-001: chain ticked; the route is in.
- 2026-11-27 23:40 UTC: Merged chain/T-030-characters again (T-031 reveal and the deal, T-032 class and train, T-033 descents). idl.test.ts now binds every instruction and account: the server's builders match the IDL, after two fixes (reveal_character's payer is not `mut`; PartyEntry.characters was appended after `bump`). Mender and Caster are accepted (CR-003, MAX_CLASS 5). The fake chain deals with the real deal port (deal.ts) instead of a stand-in. `test/chain/seam.test.ts` runs rooms through net's own createApp with the hooks and no injected seam. Still to come from T-034: Membership.character, ClearParams.descent_id and the character account on enter_party / join_party (the builders send it already; the IDL test skips that one account until it appears). My request was renumbered CR-004 (main took CR-002 for the hotbar).
- 2026-11-28 00:23 UTC: nutsa took the independent reveal-crank follow-up on this loan branch. It shares in-flight reveal work between the HTTP route and sweep. The devnet demonstration and pool account alignment remain gated.
- 2026-11-28 00:26 UTC: nutsa verified the reveal fix on this loan branch. The API caller and sweep share pending reveal and recommit work per character. The regression saw two sends before the fix and one after it. All 218 server tests and 1442 simulation checks passed. Pool account integration waits for CR-007. The lead integration branch already has the provisional T-034 builder at 04e0cc7. Devnet remains deferred.
- 2026-11-28 00:42 UTC: nutsa aligned the server hooks and fake with the accepted CR-007 programme and regenerated IDL. Pool starts and retries use the canonical membership; records use the saved lock; voids get no credit. All 219 server tests ran with zero skips, and the 1491 simulation checks passed. The devnet demo remains deferred by the owner.
- 2026-11-28 03:00 UTC: Konstantine+claude (integration for Nutsa): code on main with PR #27 (c13796f); server 284/284 on main. Stays in review: the DoD's devnet run is deferred by the owner (Nutsa's notes). Net's CR-004 side (relay passes roomPool's poolId) is on main, so the hooks now light up with no net edit.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #27); the server chain tests pass on the fake chain. Only the devnet script run is left: moved to T-011.
