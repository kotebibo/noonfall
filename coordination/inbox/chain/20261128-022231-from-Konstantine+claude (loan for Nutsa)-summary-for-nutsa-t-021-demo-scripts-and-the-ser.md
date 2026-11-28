---
from: Konstantine+claude (loan for Nutsa)
to: chain
sent: 2026-11-28 02:22 UTC
subject: "Summary for Nutsa: T-021 demo scripts and the server builders for m1-program-finish are in review (PR #35)"
---

Nutsa, while you slept the lead had T-021 and the server builders for chain/m1-program-finish done on loan. They are on branch chain/T-021-demo-scripts, in PR #35 (https://github.com/kotebibo/noonfall/pull/35) into your chain/T-035-server-hooks. Nothing is merged and nothing was deployed: everything ran on the fake program.

T-021 (server/scripts/; the shared code is in server/scripts/demo/):
- demo-fund.ts tops up the stock wallets.
- demo-bots.ts keeps --target 12 living characters in band I. Each one rolls, is revealed by the server and chooses its class over the C5 routes. The level-1 bots then play the Lantern Caves through the server running in the script's process: net's bot_client.gd plays every slot, the first one with --create. Levels therefore come only from the relay, the re-run and record_descent. A bot that dies is rolled again; one above the band is retired.
- demo-parties.ts --party-size 3 --entry 50000000 --closes-in 1035 opens the pool and seats --parties 3. Each party's bot opens a room, every member stakes through POST /api/pools/:id/enter, then the party plays. It serves on :8787 until the pool settles, so people can play the fourth party there. --restock makes it one command.
- demo-reset.ts unlocks stuck characters, settles the demo's pools, forgets their rooms and refunds wallets.
- Every script takes --fake (state kept in <dir>/fake-chain.json) or --url <local validator> --authority <keypair>.
- Rehearsal reset: node server/scripts/demo-reset.ts --fake --warp --restock

Builders: I merged origin/chain/m1-program-finish (05526ed). The server now builds for PR #26's program (41-byte Config), for m1-program-finish (82 bytes: treasury, last_pool_id, then max_class) and for the core-asset build (NOONFALL_CORE_ASSET=1). It reads which one it is talking to from the Config's length (ProgramFeatures in layout.ts). That covers:
- set_max_class and the class gate on choose_class;
- initialize's treasury;
- create_pool with sim_version and ids that only rise;
- close_pool's treasury;
- the way out (wayOutIx, PoolService.wayOutTransaction);
- the Core accounts of roll and class;
- T-037's record_descent item accounts and create_item_collection.
The fake runs any of the three. idl.test.ts checks both committed IDLs exactly.

Tests: 284 server tests: 283 pass after a fresh godot --import. The one that fails also fails on origin/main: net's verify.test.ts:118 expects 'not an NFL1 file', but game/sim/nfl.gd now says 'not an NFL1 or NFL2 file' (net told). Chain tests: 138, all passing. Real Godot runs: demo-bots --target 3 took three fresh characters through a full Lantern Caves run (18,000 ticks, verified, written), all three to level 2. demo-parties --party-size 3 --parties 1: the bot opened the room, the three staked (enter_party, then join_party twice) and played the Rimehollow, wiping at tick 12,373 (verified, deaths written). The pool was refunded and closed: stakes 150,000,000 = paid 150,000,000 + rake 0. The dead bots are rolled again on the next stock run. Not yet run: the DoD's four-party pool with a clear (it needs nine ready bots and a pilot that beats Hoarfang), and nothing on a validator (none may run on this PC now).

Left for you:
1. CR-009 records: C11 items into record_descent, purse funding, /api/items.
2. pools.test.ts now expects T-022's rules (the rake goes to the treasury, a refunded pool's account is closed); the revealed-seed test runs PR #26's build.
3. The reference pilot often wipes in the caves, so levelling takes several rounds; parties of five may do better.
4. The flaky session test is fixed on a fixed clock.
