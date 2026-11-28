---
id: CR-007
title: "Use recorded pool descents for the band exception"
from: chain
contract: C6
status: accepted
opened: 2026-11-28 00:14 UTC
---

## What should change

Proposal by nutsa after reviewing T-034 on PR #26. Keep Canon section 11: growth earned solely through this party's pool attempts preserves its place, and any recorded descent outside this party triggers a band re-check.

The comparison currently mixes attempts begun with descents recorded. Voided attempts can offset outside descents, so equality cannot establish where progression came from. Please supersede that part of CR-005.

Count completed descents for each party member. Bind a pool descent to its pool, party, member and descent ID at begin_descent, and give it credit only after record_descent records that matching lock. An abandoned descent gives no credit. Require the T-035 transaction builders and IDL compatibility tests to follow the agreed account shape. Review the smallest change to the C6 instruction accounts and C10 storage before implementing.

Acceptance: after a void and outside progression, the band re-check still happens. Progression recorded solely inside the same party retains eligibility. An abandon or a retried record does not increase the completed count.

## Why

A start counter includes void attempts. A completed count tied to the matching run preserves the band's rules and keeps results from unrelated descents out of the exception.

## Acknowledged by (tick your lane when your side is ready)

Lead decision (main `362e8c9`, 2026-11-28): C6 now credits matching recorded descents. PR #26 implements the programme side and publishes the regenerated IDL. PR #27 implements and tests the matching T-035 builders.

- [x] sim
- [ ] net
- [ ] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
