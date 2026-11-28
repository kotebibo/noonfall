---
id: CR-008
title: "T-036: the Core asset's accounts, its uri origin at build time, and Core's creation fee"
from: chain
contract: C10
status: accepted
opened: 2026-11-28 00:21 UTC
---

## What should change

Built on chain/T-022-program-finish (T-036), behind the core-asset feature; the fallback build is unchanged (same IDL accounts and args).

1. roll_character with core-asset: accounts owner, config, wallet record, asset (now writable: Core creates it, signed by the asset PDA), character, Core program (address CoREENxT6tW1HoK8ypY1SxRMZTcVPm7R94rH4PZNhX7d), system program. As C6 says, plus 'asset writable'.
2. choose_class with core-asset: owner (now writable: it pays the rent of the longer name), character, config, asset (writable, must be character.asset), Core program, and the system program. C6 lists config, asset, Core program; Core's UpdateV1 also needs the system program and a writable payer, so both are added.
3. METADATA_BASE is fixed at build time from the environment variable NOONFALL_METADATA_BASE (e.g. https://<host>/api/characters/); unset, it is http://localhost:8787/api/characters/. uri = METADATA_BASE + asset + /metadata.json as C10 says. The devnet build must set it to the server's public origin.
4. Rent figures: the asset with its one plugin is 249 bytes (2,623,920 lamports of rent, as C10 estimates), but Core (the mainnet build) also keeps a 1,500,000-lamport creation fee in the asset account, which Metaplex collects. So the asset adds about 0.0041 SOL to a roll, not 0.0026: a first roll is 9,531,840 lamports of rent and fee plus the transaction fee. The asset also grows by up to 7 bytes at choose_class (the name), paid by the owner.
5. Soulbound as written: one Permanent Freeze Delegate {frozen: true} held by the Config PDA, update authority Config. Tested: owner and stranger transfers and burns fail alive and dead, ordinary transfer and burn delegates the owner adds cannot move it, permanent delegates cannot be added after creation, the owner cannot rename it.

Consumers: chain server code only (the T-035 roll and class transaction builders, and the deploy build). No sim, net or client change.

## Why

See the task notes of T-036.

## Acknowledged by (tick your lane when your side is ready)

Lead decision (main `95bcf4d`, 2026-11-28 01:00 UTC): accepted. Rebuilt on chain/m1-program-finish on top of Nutsa's CR-007 work (merge `8067de8`): Config is now 82 bytes with the class gate of CR-003 after these fields (authority 8, bump 40, treasury 41, last_pool_id 73, max_class 81).

- [x] sim
- [ ] net
- [ ] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
