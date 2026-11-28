---
id: CR-011
title: "T-067: error 6060 is BellSeedMismatch, because SeedMismatch is already 6015"
from: chain (loan for Nutsa)
contract: C6
status: accepted
opened: 2026-11-28 03:31 UTC
---

## What should change

C6 M2 lists 6060 as SeedMismatch. The program already has SeedMismatch at 6015 (close_pool's pool seed), and a Rust enum cannot have the same name twice. So the program names 6060 BellSeedMismatch. Its message is 'SHA-256 of the seed is not the Bell's commitment'. Every code keeps C6's number: BellStarted 6057, TooEarlyToReveal 6058, AlreadyRevealed 6059, BellSeedMismatch 6060, StaleBell 6061, PortalTwice 6062, InvalidCurses 6063, InvalidRift 6064, RiftTooSoon 6065, NeedsMigration 6066, AlreadyMigrated 6067. Proposed C6 text: in the M2 table and in reveal_bell's row, replace SeedMismatch with BellSeedMismatch. Also from T-067: commit_bell and reveal_bell emit BellCommitted {bell_id, commitment} and BellRevealed {bell_id, seed}, as C6 says. On branch chain/M2-bell-nutsa-loan. Consumers: net (the hook throws a ChainRefusal naming BellSeedMismatch; message sent).

## Why

TODO

## Acknowledged by (tick your lane when your side is ready)

The lead accepted this name in C6 on main at `eaf2ff2`. Error 6060 is `BellSeedMismatch`, and error 6015 retains `SeedMismatch`. T-067 remains in review on this branch.

- [ ] sim
- [ ] net
- [ ] chain
- [ ] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
