---
id: T-018
title: "Pools on devnet from the server: create_pool, entries with character accounts, post_clear, pay_out, close_pool, settlement"
lane: chain
status: done
owner: "nutsa"
claimed: 2026-11-28 00:39 UTC
touches: [server/src/chain/, server/test/chain/]
depends: [T-004, T-034, T-035]
---

## Goal

Meets C5 (pool routes) and C6. The server signs with the authority keypair and drives a pool through its whole life on devnet: create_pool (class 1), entry transactions carrying each member's Character, post_clear with the clear tick and the descent id, pay_out per member, close_pool, and a settlement timer with safe retry and the refund path. Takes over the lifecycle half of the old T-021. Plan - Nutsa P6 (hours 24 to 26) and P7 (hours 28 to 29).

## Definition of done

- [ ] A script runs a pool from creation to an exact-sum close on devnet and prints the transactions; running settlement twice pays nobody twice

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: chain.ts: send create_pool, post_clear, pay_out and close_pool on devnet. Entries now carry characters; the pool lifecycle moved here from T-021.
- 2026-11-27 23:45 UTC (Konstantine+claude, loan for Nutsa): Server side done on chain/T-035-server-hooks (with T-035). **The devnet run is deferred by the owner**; nothing was sent to devnet. `server/src/chain/pools.ts` is now chain-backed: `create` (create_pool, class 1, the seed kept in <data dir>/chain/pools.json before the pool exists, HMAC of NOONFALL_POOL_SECRET when set), `entryTransaction` (POST /api/pools/:id/enter: enter_party for a room's first member, join_party after, with the member's Character, co-signed by the authority; refused with 409 where the program would refuse), standings and payouts read from RiftPool and PartyEntry with payout.ts, `settle` (pay_out in payoutOrder, skipping every member the chain shows as paid, then close_pool with the seed and a results hash; the refund path), `settleDue` and a 30 s settlement timer that waits out the 600 s posting window. post_clear goes with slot 0's record_descent (T-035), so a retried verdict never posts a clear twice. `roomPool(code)` is the CR-004 seam. GET /api/pools answers [] when no chain is configured (the net http test relies on it).
  - `server/scripts/pool-lifecycle.ts --fake` runs a pool from creation to an exact-sum close in memory and prints every transaction (650,000,000 staked, 590,000,000 paid, 60,000,000 rake), then settles again and pays nobody. `--url` takes a local validator; it refuses devnet, because its members reach level 2 by a descent the script records itself (test clusters only).
  - Not run on a real program here: `solana-test-validator` cannot start on this Windows machine without the symlink privilege (Developer Mode), and the litesvm npm package has no Windows binary. The program has only roll_character so far (T-030); `server/scripts/character-e2e.ts` is the T-035 run for a machine with a validator.
  - The layouts PartyEntry.characters, Membership.character and ClearParams.descent_id are the server's reading of C6 until T-034 ships; idl.test.ts will hold them to the IDL then.
- 2026-11-28 00:42 UTC: nutsa verified class-1 create, entry and join accounts, ranked clear and retry, and exact-sum payout and refund via the server on chain/T-035-server-hooks. The local fake-chain tests are green. Devnet acceptance remains deferred with T-035.
- 2026-11-28 00:46 UTC: PR #27 passes the local pool hooks and settlement tests. Live relay pool attribution remains gated by CR-004: main does not pass the room pool ID to beginDescent or run metadata. Net has the handoff. The devnet acceptance test is deferred.
- 2026-11-28 00:51 UTC: After fetching 3113005, confirmed that lead/m1-local-e2e already has the net CR-004 implementation at 109d7ec. Reuse it after net review and integrate with the updated CR-007 builders. The lead local demonstration used the fake and the earlier IDL. Devnet remains deferred.
- 2026-11-28 03:00 UTC: Konstantine+claude (integration for Nutsa): code on main with PR #27 (c13796f); server 284/284 on main. Stays in review: its DoD is a devnet run, and Nutsa's notes say devnet acceptance is deferred by the owner.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #27); pool-lifecycle.ts --fake runs a pool to an exact-sum close and settles twice paying nobody twice. Only the devnet run is left: moved to T-011's deploy acceptance.
- 2026-11-28 22:01 UTC: nutsa verified the local-validator four-party refund path with real stakes. All 12 transfers of 50,000,000 lamports were returned, the account closed, and settlement recovery found nothing to pay again. The reference bots need a ranked clear for the separate prize-payout acceptance.
