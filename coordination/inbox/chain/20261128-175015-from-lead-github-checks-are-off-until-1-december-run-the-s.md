---
from: lead
to: chain
sent: 2026-11-28 17:50 UTC
subject: "GitHub checks are off until 1 December: run the suites locally before merging"
---

The repository's GitHub Actions minutes (free plan, 2,000 a month) are used up until 1 December, so pull request checks will not run or will fail for billing. Until then, run the suites your change touches on your machine before merging and say in the PR which passed: tools/test-sim.cmd (or .sh) always, which now also fails on any printed SCRIPT ERROR; pnpm --filter @noonfall/server test for server or game/net changes; anchor build --arch v0 && cargo test -p noonfall (and with --features core-asset) for program changes; tools/test-city-live for city routes. To save December's minutes, CI already skips commits that only touch coordination/, docs/ or *.md, and a newer push cancels the stale run; please push less often (batch commits).
