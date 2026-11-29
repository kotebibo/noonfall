---
id: T-159
title: "The temple and the Tithe on chain (server): deleteEssence, cureCurses, recordTithe, condemn and the surrender route"
lane: net
status: review
owner: "alex+codex"
claimed: 2026-11-28 23:29 UTC
touches: [server/src/chain/hooks.ts, server/src/chain/routes.ts, server/src/chain/characters.ts, server/src/chain/fake.ts, server/test/chain/]
depends: []
---

## Goal

Shared goal (with T-158, from T-098): the temple and the Tithe on chain. This half: the server: the hooks deleteEssence, cureCurses, recordTithe and condemn for the city's services, the surrender route (POST /api/characters/:asset/surrender), and curses in the character view (Character v2's curse_stacks).

## Definition of done

- [ ] A temple deletion works end to end on the fake (tools/test-city-live stops listing temple/delete as waiting: acceptance left from client T-105); a Tithe can be followed to condemnation on the fake with TITHE_CONDEMN on (acceptance left from client T-108)
- [ ] fake.ts passes docs/vectors/chain/temple.json once committed

## Notes

- The character view reads the C10 temple fields on M3 builds. C10 M2 describes curses on v2 accounts generally, while this task permits pre-M3 views to return zero; this implementation gates all five fields on M3.
- Step 1 adds the four M3 instructions, builders, fake handlers and instruction tests. The contract does not name a separate error for an out-of-range deletion slot, so the fake treats it as `SlotEmpty`. Counter overflow is refused as `MathOverflow`. Baseline server suite: 445 pass, 0 fail, 18 skip; after step 1: 452 pass, 0 fail, 18 skip. The coordination CLI was inaccessible and the supervisor handles coordination.
- Step 2 adds the authority hooks, the surrender route and the city integration tests. A surrender needs the exact typed name, as the Last Gift does. A deletion or cure is keyed by the city's request key in memory (concurrent and in-process retries get the same signature; a failed write may be retried under the key); the city's `once` keeps a request to one run across restarts (C14). Tithe and condemnation are idempotent on the chain's own state (`tithe_year`, `death_cause`); a retry after a restart answers with the character's latest transaction signature. Pre-M3 builds refuse all four with 409. The vector loader skips while temple.json is absent. Full suite: 457 pass, 0 fail, 19 skip (17 Godot, heirs.json, temple.json).

- Builds against C6 M3 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/temple.json once chain commits it (parallel work amendment, P2); joins with T-158 (chain, program) when both land (lead's integration check, T-184).
- Character v2 is chain's T-066 (Nutsa, under way): builds against C10 M2 (contract) with the v2 layout layout.ts already declares; joins with T-066 when both land (lead's integration check, T-184).
- Split from T-098 on 2026-11-29; the other half is T-158 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
- 2026-11-28 23:41 UTC: Fake instructions with every refusal, hooks deleteEssence/cureCurses/recordTithe/condemn picked up by the city, surrender route, view fields; temple/delete works end to end on the M3 fake; Tithe to condemnation through the hooks; 457 pass, 0 fail

- 2026-11-29 (review, andria+claude on the net loan): the fake halves pass (deletion, cure, a Tithe followed to condemnation with TITHE_CONDEMN, surrender). PR #118 makes a pre-M3 build answer 503 unavailable, refunded, rather than 502 or 409. The city live checks are green again (584). Temple deletion still lists as waiting there, because the live harness runs the committed IDL's pre-M3 build: box 1's acceptance completes when chain commits the M3 IDL, and box 2 waits on temple.json. Stays in review for both.
