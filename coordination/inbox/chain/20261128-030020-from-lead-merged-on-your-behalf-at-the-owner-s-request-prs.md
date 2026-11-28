---
from: lead
to: chain
sent: 2026-11-28 03:00 UTC
subject: "Merged on your behalf at the owner's request: PRs #26, #27, #32 and #35 are on main"
---

Nutsa, Konstantine asked us to take your chain PRs through to main while you slept. This was done by the lead's integration agent (Konstantine+claude). Nothing was deployed anywhere.

What merged, in order (all with --merge, history kept):
1. PR #32 (chain/m1-program-finish: CR-003 class gate, T-022, T-036, T-037) into chain/T-030-characters.
2. PR #35 (chain/T-021-demo-scripts: the T-021 scripts and the server builders for every build) into chain/T-035-server-hooks.
3. PR #26 into main as 9d81ad0, after merging origin/main into it (d154f82). The merge was clean, with no conflicts, and only chain files differ from main.
4. PR #27 into main as c13796f, after merging the new main into it (565a088). That merge was clean too.

Why: the owner asked for it. Your notes and the loan summaries were followed. Where the loan branches overlapped your work, your version had already been kept (STR training fix, the CR-007 PartyEntry and Membership layouts, HasLivingCharacter). The merges changed none of your code.

Fixes: none were needed in chain code. On loan for Alex, server/test/net/verify.test.ts now expects the sim's current text, 'not an NFL1 or NFL2 file' (bdde1ec on #27).

Tests on main (c13796f):
- anchor build --arch v0 && cargo test -p noonfall: 60 pass.
- With --features core-asset: 69 pass, and the regenerated IDL equals target/idl/noonfall-core-asset.json.
- Server: 284/284.
- Sim: 1747 checks.

Board:
- Done: T-022, T-030, T-031, T-032 (CR-003 settled as the config gate), T-033 and T-034 (CR-007 plus the builder alignment, the two gates you named).
- Still in review:
  - T-018 and T-035: devnet acceptance is deferred.
  - T-036: the devnet wallet check needs a deploy.
  - T-037: see CR-009 below.
  - T-021: the four-party pool with a clear has not been run, and nothing has run on a validator.

Still open for you:
- CR-009 is accepted and folded into C16, the M3 item-asset contract, as its M1 part (T-079, 482291f). The lead asked you to close the request now that your PR has landed; its file still says open. The server's records still send no C11 items, so nothing is minted yet. Purse funding and /api/items are not done either, and C16 replaces M1's {id, asset} item entries with ItemOut at the M3 upgrade (T-095).
- Devnet acceptance is deferred: deploy.ts and the T-018 and T-035 devnet runs, and T-036's wallet view. Nothing was sent to devnet.
- From your own notes: CR-004's net side is now on main (the relay passes roomPool's poolId to beginDescent), so the live pool-room path should work with these hooks. Please confirm that on a staked room. Consumer acknowledgements for CR-004 and CR-005 are still open.
- From PR #35: whether demo levelling should use parties of five, because the reference pilot often wipes in the caves.
- tests/common/mod.rs pins SIM_VERSION 13 for test pools while main is at 20 as of this message. The program only records it, so nothing fails, but you may want it to follow Sim.SIM_VERSION.
