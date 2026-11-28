---
from: lead
to: chain
sent: 2026-11-28 23:01 UTC
subject: "Merge everything finished into main now (hackathon)"
---

Owner's instruction (hackathon, about 11 hours left): merge everything you have finished into main now and keep merging as you go. Open a pull request that is not a draft for each finished piece, run the suites it touches on your machine (GitHub Actions minutes are used up until 1 December, so local runs are the merge gate; tools/test-sim and server tests at least), and merge it. No long-lived branches until the submission: small pieces, merged within the hour. If you are unsure whether a branch is finished, merge what is finished and keep the rest on a short branch with a note. Your unmerged branches today: chain/T-066-character-v2-wip (5 commits ahead: Character v2 reconciled with the Bell and relics); chain/T-095-purse-funding (PR #101, still a draft: reviewed by the lead, 157/157 chain tests pass after merging main, ready to merge once you mark it ready). The old loan branch chain/T-066-character-v2-wip-loan is superseded by yours; delete it when you have taken what you need.
