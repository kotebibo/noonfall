---
from: lead
to: sim
sent: 2026-11-28 23:01 UTC
subject: "Merge everything finished into main now (hackathon)"
---

Owner's instruction (hackathon, about 11 hours left): merge everything you have finished into main now and keep merging as you go. Open a pull request that is not a draft for each finished piece, run the suites it touches on your machine (GitHub Actions minutes are used up until 1 December, so local runs are the merge gate; tools/test-sim and server tests at least), and merge it. No long-lived branches until the submission: small pieces, merged within the hour. If you are unsure whether a branch is finished, merge what is finished and keep the rest on a short branch with a note. Four old branches show commits not in main: net/T-039-session-rooms, chain/T-019-wallet, sim/T-027-descent-results and sim/T-007-monsters (merge commits of stacked PRs #2 to #9 from day one). Their content looks already integrated into main through PRs #12 and #14; check, and delete them if so, or merge what is missing.
