---
id: CR-006
title: "T-022: treasury, sim version on the pool, rising pool ids, the way out, refunded pools closed"
from: chain
contract: C6
status: accepted
opened: 2026-11-28 00:09 UTC
---

## What should change

Built on chain/T-022-program-finish (T-022).

1. initialize(authority, treasury). Config appends treasury: Pubkey and last_pool_id: u64 after bump (81 bytes; authority and bump keep their offsets). The treasury signs nothing; it receives the rake (and later the item royalty).
2. create_pool: PoolParams appends sim_version: u16 (Sim.SIM_VERSION, the u16 of the C3 header; 0 is InvalidPool). RiftPool appends sim_version: u16 and way_out: bool after bump (230 bytes). PoolCreated appends sim_version. config becomes writable: pool_id must be above Config.last_pool_id (new error 6054 PoolIdUsed), so ids only rise. Reason: a refunded pool's account is now closed, and reopening its id would bring its old PartyEntry and Membership accounts back. The server must take the next id from Config.last_pool_id + 1, not from the pools it can list.
3. close_pool takes a fourth account, treasury (writable, must be Config.treasury, new error 6055 WrongTreasury). The rake goes there, not to the authority. A refunded pool's RiftPool account is closed at the close, its rent to the authority; PoolSettled is its record. A paid pool's account stays.
4. The way out: pay_out's first account is renamed signer. The authority as before; anyone else only from closes_ts + WAY_OUT_SECONDS (604,800), else Unauthorized; only while no prize has been paid (paid = refunded), else NotARefund; and only the refund branch (the exact entry, WrongAmount otherwise). Its first use sets RiftPool.way_out, after which is_refund() is true for good: every stake goes back and the close is a refund with no rake.

Struck as in the task: loadout hash, per-member pay_out, error names, the old C6 request.

Consumers: chain server code only (T-018/T-035 builders and deploy script). No sim, net or client change.

## Why

See the task notes (T-022 for CR-006, T-036 for CR-008).

## Acknowledged by (tick your lane when your side is ready)

Lead decision (main `95bcf4d`, 2026-11-28 01:00 UTC): accepted. Rebuilt on chain/m1-program-finish on top of Nutsa's CR-007 work (merge `8067de8`): Config is now 82 bytes with the class gate of CR-003 after these fields (authority 8, bump 40, treasury 41, last_pool_id 73, max_class 81).

- [x] sim
- [ ] net
- [ ] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
