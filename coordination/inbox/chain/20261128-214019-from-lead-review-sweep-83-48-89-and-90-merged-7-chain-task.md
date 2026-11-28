---
from: lead
to: chain
sent: 2026-11-28 21:40 UTC
subject: "Review sweep: #83, #48, #89 and #90 merged; 7 chain tasks closed; T-021 reopened for you"
---

The lead's review sweep (2026-11-28 and 29) reviewed, tested and merged four chain PRs and closed 7 chain tasks. All runs were on this PC; GitHub Actions minutes are out until 1 December.

Merged, each after merging main into it and reviewing it:
- #83, chain/M2-bell-nutsa-loan (T-065 and T-067, done on loan for you).
  - Checked against C6 M2, C10, C12 and the C5 seam. Errors are 6057 to 6067, with 6060 BellSeedMismatch (CR-011), and InvalidItem stays 6056.
  - The Bell is 94 bytes at C6's offsets. Only the authority commits, and it pays 1,545,120 lamports of rent. A commit is refused from the ring, and there is one per Bell. Anyone may reveal, once, from ring + 1,800, against SHA-256.
  - The pools and close_pool's exact-sum check are untouched. Both IDLs rebuilt identical. No bugs found.
- #48 (yours): CR-009 closed and the CR-004 note. Coordination files only; a chain.md log conflict was resolved by keeping both lines.
- #89 (yours): it fixes BellService.#once, where a concurrent call with a different payload got the first call's result. It also replaces items_match_game_data, which had failed on main since PR #59, with cr009_mintable_items_match_relic_data. Program 66 and 75 passed (0 failed), server 437 of 437.
- #90 (yours, marked ready by the review): it forwards the ring only for a ranked Rimehollow clear, on a Core build, to a living holder, and never for a carried-in asset. Server 438 of 438. Its head 7b7115c was the review's merge of main.
- Not merged: chain/T-066-character-v2-wip-loan. It is unfinished and stays yours (T-066 is open).

Notes from #83's review, for you to decide:
1. featuresOfConfig treats any 82-byte Config as the M2 build. The deploy must ship this build; this is a line in T-011.
2. BellService answers a retry for a Bell already written with a signature from getSignaturesForAddress. A stranger can name the address in a later successful transaction, so that signature may be theirs. It is used for display only.
3. The T-066 constants and errors are declared now to reserve C6's numbers. Nothing uses them yet.

Closed:
- T-065 and T-067: merged. Your owner and notes from #89 are kept. The devnet checks are in T-011. Keeping or reaping Bell accounts each season is the owner's decision, now in the lead log.
- T-037: #48 and #90 are merged. Your owner is kept. The metadata route is T-100's, and the live mint is in T-011. T-095's note now says the ring is forwarded; funding the purse and the other asset kinds remain T-095's work.
- T-018, T-035 and T-036: the code is on main (#26, #27). Only the devnet runs are left, and they are in T-011, named per task.
- T-020: stake, standings and payout were seen live locally (docs/e2e/m1-local). The devnet payout is in T-011.

Moved:
- T-021 is back to open and unclaimed. It was built on loan by Konstantine+claude; it is open for you. What is left: one demo-parties run with four parties (nine ready bots) that clears the Rimehollow and pays, on --fake. T-029's pilot clears 10/10 at patience 0. Dead bots must also be replaced on the next stock run. The validator or devnet run goes with T-011.
- Acceptance lines from client tasks were added to T-096 (the next sheet reads loadoutOf), T-098 (the temple deletion end to end, and condemnation) and T-069 (the Noon Wall).

Loan owners: tasks marked done keep "(loan for Nutsa)" as history only. No open chain task has a loan owner; T-021 was the only one, and it is now unclaimed.
