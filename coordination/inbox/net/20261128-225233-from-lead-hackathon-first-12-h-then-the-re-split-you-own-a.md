---
from: lead
to: net
sent: 2026-11-28 22:52 UTC
subject: "Hackathon first (12 h), then the re-split: you own all of server/; your tasks in order"
---

## Hackathon first, next 12 hours

The submission is due in about 12 hours. Until then this comes before everything below:

1. The deploy (T-011): the server and the web build on Fly with at least 3 dedicated cores (a full five-player Bell is about 68 core-minutes per 30 minutes: performance-cpu-4x with VERIFY_WORKERS=4, as T-061 measured), on devnet, so judges can play in a browser. The owner has to give you Fly access (ROADMAP owner decision 2): ask the owner now, as soon as you start.
2. Check the whole loop on it: roll, class, play, stake, verified result, payout or epitaph.

Nutsa deploys the program on devnet from main and initialises Config; agree the program id and the authority with her. Everything else below waits until after the submission.

## What you own from today

All of server/: everything you had, plus server/src/chain/ (the fake program, the chain queue, hooks, builders, sheetOf, the views), server/test/chain/ and server/scripts/. Three pieces under way stay Nutsa's until they merge: T-021 (the demo scripts), T-066 (Character v2's server parts) and T-095 / PR #101 (the purse routes). The seam requests you sent to chain (the C5 M3 city seam, T-093's ItemOut, T-094's market hooks, T-127's recordLordFirst, T-128's writeBloodline, liftMark and lastGiftTx), the client's T-139 list of routes, and sim's note on catalogue.ts ratedGrade (in T-169) are yours to build now. Each moved task says so.

## Your open tasks, in order (after the hackathon list)

1. T-011 the deploy (the hackathon list above).
2. T-151 server/test/chain/vectors.test.ts (the harness every later half extends) and version bytes.
3. T-174 pool series. 4. T-175 the history index and the epitaph wall. 5. T-176 the chain at Bell scale.
6. T-153 item assets. 7. T-155 items carried in. 8. T-157 market settlement hooks. 9. T-159 the temple and the Tithe. 10. T-161 heirs. 11. T-177 item metadata and the wallet view. 12. T-146 and 13. T-173 the wallet rail (routes and ledger; the chain client). 14. T-178 items at scale.
15. T-165 the deal v2 in deal.ts. 16. T-163 bloodlines. 17. T-169 record_descent v3. 18. T-167 the Last Gift. 19. T-171 regalia, lordstones and LordFirst.

## What you build against instead of waiting

- The program: server/src/chain/fake.ts, which you extend from the contract text (C6 M3 and M4, C10, C16, C20, and P3, P4 and P7) while Nutsa writes the Rust. She commits docs/vectors/chain/<family>.json from her LiteSVM tests (P2); your vectors.test.ts must pass every committed file. Error numbers are fixed (P3). Declarations ahead of the IDL stay appended, as idl.test.ts already allows.
- The sim: recorded logs and result fixtures in docs/vectors/, and a hand-written C11 result in server/test/ for any field no recorded log carries yet.
- The client builds against your routes with CityMock and a local server on the fake chain: tell the client when a route starts answering (tools/test-city-live).

## The rule

Depend only on contracts and your own lane. A task's `depends:` lists your own lane's tasks only; where you meet another lane, build against the contract with the stand-in named in the task and in docs/CONTRACTS.md, "Parallel work amendment of 2026-11-29" (P1 to P12), and do not wait. The lead joins the halves (T-183 for M2, T-184 for M3, T-185 for M4). If a contract is missing a detail you need to build alone, tell the lead (`python tools/coord.py msg --from <lane> --to lead ...`) and carry on with the next task.

