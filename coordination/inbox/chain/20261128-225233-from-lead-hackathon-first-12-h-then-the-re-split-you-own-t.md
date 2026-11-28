---
from: lead
to: chain
sent: 2026-11-28 22:52 UTC
subject: "Hackathon first (12 h), then the re-split: you own the on-chain program only; your tasks in order"
---

## Hackathon first, next 12 hours

The submission is due in about 12 hours. Until then this comes before everything below:

1. Deploy the program on devnet from main and initialise Config (running server/scripts/deploy.ts is fine; changing it is now Alex's, so agree the program id and the authority with him for the server's deploy).
2. The four-party pool on devnet with a clear that pays (T-021). Record the transaction signatures for the trailer's Solana Explorer shot and send them to the client lane.
3. Finish PR #101 (T-095's purse funding) if it is small.

Everything else below waits until after the submission.

## What you own from today

The on-chain program only: programs/, Anchor.toml, Cargo.toml, Cargo.lock, rust-toolchain.toml, target/idl/, and the new docs/vectors/chain/ for program vectors. Not yours any more: server/src/chain/, server/test/chain/ and server/scripts/ (Alex, net) and game/autoload/wallet.gd and game/scenes/pool/ (the client). What you are doing now stays yours as it is: T-021, T-066 and T-095 (PR #101) finish with their server files; later server work goes to net. The mixed tasks you held (T-071, the rest of T-095, T-096 to T-099, T-130 to T-134, T-148) are split: each has a (program) half for you and a (server) half for Alex with the same goal. T-068, T-069, T-070, T-100 and T-101 moved to Alex whole, and T-019 to the client.

## Your open tasks, in order (after the hackathon list)

1. T-021 the demo pool (the hackathon list above). 2. T-095, PR #101. 3. T-066 Character v2: no longer blocked, because P6 fixes the field numbers (hypothermia 1, heat 2, blight 3, gloom 4, forsworn 5, lodestone_pull 6, dark 7); sim's T-182 makes fields.json match.
4. T-150 version bytes and a verifiable build.
5. T-152 item assets. 6. T-154 items carried in. 7. T-156 list_item, settle_sale and delist. 8. T-172 the wallet rail's buy_item and close_bell. 9. T-158 the temple and the Tithe. 10. T-160 heirs.
11. T-164 the deal v2. 12. T-162 bloodlines. 13. T-168 record_descent v3. 14. T-166 the Last Gift. 15. T-170 regalia, lordstones and LordFirst.

## What you build against instead of waiting

- C6, C10, C16 and C20, and the amendment's P2 to P7, with LiteSVM alone. Nothing of yours waits on the server.
- In the same pull request as each instruction, write docs/vectors/chain/<family>.json from your tests in P2's format (fixed keys from names, accounts as hex, Core as owner and frozen); net's fake must pass them, which keeps the server in step with your Rust.
- Error numbers: 6068 to 6104 are final as the M3 and M4 tables list them; new ones are 6105 to 6109 (P3, P7). Commit target/idl/noonfall.json with every program change (net's idl.test.ts reads it).

## The rule

Depend only on contracts and your own lane. A task's `depends:` lists your own lane's tasks only; where you meet another lane, build against the contract with the stand-in named in the task and in docs/CONTRACTS.md, "Parallel work amendment of 2026-11-29" (P1 to P12), and do not wait. The lead joins the halves (T-183 for M2, T-184 for M3, T-185 for M4). If a contract is missing a detail you need to build alone, tell the lead (`python tools/coord.py msg --from <lane> --to lead ...`) and carry on with the next task.

